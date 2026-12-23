// Screen check: eight colour bars on the 4.3" LCD. Left to right:
// white, yellow, cyan, green, magenta, red, blue, black.
module lcd_test (
    input  wire       clk,  // 27 MHz crystal
    output wire       lcd_clk,
    output wire       lcd_hsync,
    output wire       lcd_vsync,
    output wire       lcd_de,
    output wire [4:0] lcd_r,
    output wire [5:0] lcd_g,
    output wire [4:0] lcd_b
);
    wire [9:0] x, y;

    pixel_clock pll (.clock_in(clk), .clock_out(lcd_clk), .locked());

    lcd_timing timing (
        .pclk(lcd_clk), .hsync(lcd_hsync), .vsync(lcd_vsync),
        .de(lcd_de), .x(x), .y(y)
    );

    // Each bar is 60 pixels wide. Its number's bits switch red, green and
    // blue fully on or off, so every colour wire to the panel gets exercised.
    wire [2:0] bar = x / 60;
    wire red   = ~bar[1];
    wire green = ~bar[2];
    wire blue  = ~bar[0];

    assign lcd_r = {5{lcd_de & red}};
    assign lcd_g = {6{lcd_de & green}};
    assign lcd_b = {5{lcd_de & blue}};
endmodule
