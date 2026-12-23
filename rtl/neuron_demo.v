// Step 3: one leaky-bucket neuron. One button pours a spike in, the other
// drains some out. Five LEDs show the level, the sixth flashes when the
// neuron fires, and the LCD graphs the level over the last 4.8 seconds.
module neuron_demo (
    input  wire       clk,       // 27 MHz crystal
    input  wire       btn_a_n,
    input  wire       btn_b_n,
    output wire [5:0] led,       // active low
    output wire       lcd_clk,
    output wire       lcd_hsync,
    output wire       lcd_vsync,
    output wire       lcd_de,
    output wire [4:0] lcd_r,
    output wire [5:0] lcd_g,
    output wire [4:0] lcd_b
);
    localparam THRESHOLD = 32000;
    localparam WEIGHT    = 14400;   // one press fills 45% of the way to firing
    localparam STEPS     = 100;     // neuron time steps per second

    // Everything runs on the 9 MHz pixel clock.
    wire pclk;
    pixel_clock pll (.clock_in(clk), .clock_out(pclk), .locked());
    assign lcd_clk = pclk;

    reg  [16:0] div = 0;
    wire tick = div == 9_000_000 / STEPS - 1;
    always @(posedge pclk) div <= tick ? 17'd0 : div + 1'b1;

    wire pour, drain;
    button pour_button  (.clk(pclk), .tick(tick), .raw_n(btn_a_n), .held(), .pressed(pour));
    button drain_button (.clk(pclk), .tick(tick), .raw_n(btn_b_n), .held(), .pressed(drain));

    // The neuron. With a 1/128 leak per step the level halves in about
    // 0.9 s, so three quick presses fire it and three slow ones don't.
    reg  [15:0] v = 0;
    wire [15:0] v_next;
    wire        fire;
    wire signed [16:0] current = pour ? WEIGHT : drain ? -WEIGHT : 0;

    lif_update #(.THRESHOLD(THRESHOLD)) neuron (
        .v(v), .current(current), .v_next(v_next), .fire(fire)
    );

    reg [3:0] flash = 0;  // steps left on the spike LED
    always @(posedge pclk)
        if (tick) begin
            v     <= v_next;
            flash <= fire ? 4'd15 : flash - (flash != 0);
        end

    genvar i;
    generate
        for (i = 0; i < 5; i = i + 1) begin : bar
            assign led[i] = ~(v >= (i + 1) * THRESHOLD / 6);
        end
    endgenerate
    assign led[5] = ~(flash != 0);

    // The screen. A spike is drawn reaching the threshold before it empties.
    wire [9:0]  x, y;
    wire [15:0] shown = fire ? THRESHOLD : v_next;

    lcd_timing timing (
        .pclk(pclk), .hsync(lcd_hsync), .vsync(lcd_vsync),
        .de(lcd_de), .x(x), .y(y)
    );

    level_graph #(.THRESHOLD_HEIGHT(THRESHOLD >> 7)) graph (
        .pclk(pclk), .tick(tick), .height(shown[14:7]), .spike(fire),
        .de(lcd_de), .x(x), .y(y), .r(lcd_r), .g(lcd_g), .b(lcd_b)
    );
endmodule
