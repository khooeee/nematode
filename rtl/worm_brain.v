// Step 4: the worm's whole nervous system running on the chip, 50 steps a
// second. Each of its 302 neurons and 95 body muscles is a dot on the LCD
// that lights when it fires. Hold S1 to touch the worm's nose, S2 to let it
// smell food. LEDs, from the first: touch held, food held, -, -, moving
// forward (AVB firing), reversing (AVA firing).
module worm_brain (
    input  wire       clk,  // 27 MHz crystal
    input  wire       btn_s1_n,
    input  wire       btn_s2_n,
    output wire [5:0] led,  // active low
    output wire       lcd_clk,
    output wire       lcd_hsync,
    output wire       lcd_vsync,
    output wire       lcd_de,
    output wire [4:0] lcd_r,
    output wire [5:0] lcd_g,
    output wire [4:0] lcd_b
);
    localparam STEPS = 50;

    // Everything runs on the 9 MHz pixel clock.
    wire pclk;
    pixel_clock pll (.clock_in(clk), .clock_out(pclk), .locked());
    assign lcd_clk = pclk;

    reg  [17:0] div = 0;
    wire tick = div == 9_000_000 / STEPS - 1;
    always @(posedge pclk) div <= tick ? 18'd0 : div + 1'b1;

    wire touch, food;
    button s1 (.clk(pclk), .tick(tick), .raw_n(btn_s1_n), .held(touch), .pressed());
    button s2 (.clk(pclk), .tick(tick), .raw_n(btn_s2_n), .held(food),  .pressed());

    wire       updated, fired, backward, forward;
    wire [8:0] cell_id;
    wire [3:0] glow;

    brain worm (
        .clk(pclk), .step(tick), .touch(touch), .food(food), .busy(),
        .updated(updated), .cell_id(cell_id), .fired(fired), .glow(glow),
        .role(), .backward(backward), .forward(forward)
    );

    // Hold the direction LEDs for 8 steps so brief firing is visible.
    reg [2:0] back_hold = 0, fwd_hold = 0;
    always @(posedge pclk)
        if (tick) begin
            back_hold <= backward ? 3'd7 : back_hold - (back_hold != 0);
            fwd_hold  <= forward  ? 3'd7 : fwd_hold  - (fwd_hold  != 0);
        end

    assign led = ~{back_hold != 0, fwd_hold != 0, 2'b00, food, touch};

    wire [9:0] x, y;

    lcd_timing timing (
        .pclk(pclk), .hsync(lcd_hsync), .vsync(lcd_vsync),
        .de(lcd_de), .x(x), .y(y)
    );

    brain_view view (
        .pclk(pclk), .updated(updated), .cell_id(cell_id), .glow(glow),
        .de(lcd_de), .x(x), .y(y), .show(), .r(lcd_r), .g(lcd_g), .b(lcd_b)
    );
endmodule
