// Step 5: the whole worm. Its connectome runs 50 steps a second and moves a
// body crawling around the screen. Touching the nose, by holding S1 or by
// crawling into the screen's edge, makes it reverse and turn away. S2 lets it
// smell food. A small map of all its cells glows in the top-left corner.
// LEDs, from the first: touch, food, -, -, AVB firing, AVA firing.
module worm (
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

    wire pressed_touch, food;
    button s1 (.clk(pclk), .tick(tick), .raw_n(btn_s1_n), .held(pressed_touch), .pressed());
    button s2 (.clk(pclk), .tick(tick), .raw_n(btn_s2_n), .held(food), .pressed());

    // Brain, then motor readout, then body, then drawing, once per step.
    wire       wall;
    wire       touch = pressed_touch | wall;
    wire       busy, updated, fired, backward, forward;
    wire [8:0] cell_id;
    wire [3:0] glow;
    wire [2:0] role;

    brain worm_brain (
        .clk(pclk), .step(tick), .touch(touch), .food(food), .busy(busy),
        .updated(updated), .cell_id(cell_id), .fired(fired), .glow(glow),
        .role(role), .backward(backward), .forward(forward)
    );

    wire       counts_ready;
    wire [4:0] back, fwd, dorsal, ventral;

    motor_readout readout (
        .clk(pclk), .busy(busy), .updated(updated), .fired(fired), .role(role),
        .ready(counts_ready), .back(back), .fwd(fwd), .dorsal(dorsal), .ventral(ventral)
    );

    wire              moved;
    wire signed [17:0] head_x, head_y;
    wire [5:0]        seg;
    wire [7:0]        seg_dir;

    body worm_body (
        .clk(pclk), .go(counts_ready), .back(back), .fwd(fwd),
        .dorsal(dorsal), .ventral(ventral), .done(moved),
        .x(head_x), .y(head_y), .seg(seg), .seg_dir(seg_dir), .wall(wall),
        .base(), .turn(), .phase(), .speed(), .progress()
    );

    // Screen.
    wire [9:0] x, y;

    lcd_timing timing (
        .pclk(pclk), .hsync(lcd_hsync), .vsync(lcd_vsync),
        .de(lcd_de), .x(x), .y(y)
    );

    reg  vsync_was = 1;
    always @(posedge pclk) vsync_was <= lcd_vsync;
    wire frame_start = vsync_was && !lcd_vsync;

    wire worm_px;

    worm_render render (
        .clk(pclk), .draw(moved), .frame_start(frame_start),
        .head_x(head_x), .head_y(head_y), .seg(seg), .seg_dir(seg_dir),
        .busy(), .back(), .de(lcd_de), .x(x), .y(y), .worm(worm_px)
    );

    wire       dot;
    wire [4:0] map_r, map_b;
    wire [5:0] map_g;

    brain_view #(.SHIFT(2)) map (
        .pclk(pclk), .updated(updated), .cell_id(cell_id), .glow(glow),
        .de(lcd_de), .x(x), .y(y), .show(dot), .r(map_r), .g(map_g), .b(map_b)
    );

    // Map dots on top, then the worm (pale), then the dish (dark).
    assign lcd_r = !lcd_de ? 5'd0 : dot ? map_r : worm_px ? 5'd28 : 5'd1;
    assign lcd_g = !lcd_de ? 6'd0 : dot ? map_g : worm_px ? 6'd48 : 6'd3;
    assign lcd_b = !lcd_de ? 5'd0 : dot ? map_b : worm_px ? 5'd20 : 5'd2;

    // Hold the direction LEDs for 8 steps so brief firing is visible.
    reg [2:0] back_hold = 0, fwd_hold = 0;
    always @(posedge pclk)
        if (tick) begin
            back_hold <= backward ? 3'd7 : back_hold - (back_hold != 0);
            fwd_hold  <= forward  ? 3'd7 : fwd_hold  - (fwd_hold  != 0);
        end

    assign led = ~{back_hold != 0, fwd_hold != 0, 2'b00, food, touch};
endmodule
