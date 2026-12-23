// Scan timing for the 4.3" 480x272 RGB LCD: walks every pixel, line by line,
// and says which one is being drawn. Porches match Sipeed's example for this panel.
module lcd_timing (
    input  wire       pclk,   // 9 MHz pixel clock
    output wire       hsync,  // active low, start of each line
    output wire       vsync,  // active low, start of each frame
    output wire       de,     // high while (x, y) is on screen
    output wire [9:0] x,      // 0..479 while de is high
    output wire [9:0] y       // 0..271 while de is high
);
    localparam H_BACK = 30, H_ACTIVE = 480, H_FRONT = 50, H_SYNC = 4;
    localparam V_BACK = 5,  V_ACTIVE = 272, V_FRONT = 20, V_SYNC = 2;
    localparam H_TOTAL = H_BACK + H_ACTIVE + H_FRONT;  // 560
    localparam V_TOTAL = V_BACK + V_ACTIVE + V_FRONT;  // 297, ~54 frames/s

    reg [9:0] h = 0;
    reg [9:0] v = 0;

    always @(posedge pclk) begin
        if (h == H_TOTAL - 1) begin
            h <= 0;
            v <= (v == V_TOTAL - 1) ? 10'd0 : v + 1'b1;
        end else
            h <= h + 1'b1;
    end

    assign hsync = h >= H_SYNC;
    assign vsync = v >= V_SYNC;
    assign de    = h >= H_BACK && h < H_BACK + H_ACTIVE
                && v >= V_BACK && v < V_BACK + V_ACTIVE;
    assign x = h - H_BACK;
    assign y = v - V_BACK;
endmodule
