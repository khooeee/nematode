// Draws every brain cell as a dot on the 480x272 LCD: a 30x17 grid of
// 16-pixel squares, where cell number = row * 30 + column. Colour shows the
// kind: sensory cyan, interneuron yellow, motor magenta, muscle orange. A dot
// glows bright when its cell fires and fades over the next steps.
module brain_view (
    input  wire       pclk,
    input  wire       updated,  // from brain: store this cell's glow
    input  wire [8:0] cell_id,
    input  wire [3:0] glow,
    input  wire       de,
    input  wire [9:0] x,
    input  wire [9:0] y,
    output wire [4:0] r,
    output wire [5:0] g,
    output wire [4:0] b
);
    reg [3:0] glows [0:511];
    reg [6:0] info  [0:511];  // {.., kind[2:0]}, same file as brain's

    integer n;
    initial begin
        $readmemh("build/brain/info.hex", info);
        for (n = 0; n < 512; n = n + 1)
            glows[n] = 0;
    end

    // Memory answers one clock late, so look up the cell one pixel ahead.
    wire [9:0] ahead = de ? x + 1'b1 : 10'd0;
    wire [9:0] slot  = y[8:4] * 30 + ahead[9:4];

    reg [3:0] glow_rd = 0;
    reg [2:0] kind_rd = 0;

    always @(posedge pclk) begin
        if (updated)
            glows[cell_id] <= glow;
        glow_rd <= glows[slot[8:0]];
        kind_rd <= info[slot[8:0]][2:0];
    end

    // A 10x10 dot with its corners clipped, centred in each 16x16 square.
    wire [3:0] dx = x[3:0], dy = y[3:0];
    wire edge_x = dx == 3 || dx == 12;
    wire edge_y = dy == 3 || dy == 12;
    wire dot = de && dx >= 3 && dx <= 12 && dy >= 3 && dy <= 12 && !(edge_x && edge_y);

    // Dim when quiet, brighter with glow.
    wire [4:0] hi = glow_rd == 0 ? 5'd3 : {glow_rd, 1'b1};
    wire [5:0] hi6 = {hi, hi[4]};

    localparam SENSORY = 1, INTER = 2, MOTOR = 3, MUSCLE = 4;
    wire show = dot && kind_rd != 0;

    assign r = show && (kind_rd == INTER || kind_rd == MOTOR || kind_rd == MUSCLE) ? hi : 5'd0;
    assign g = show && (kind_rd == SENSORY || kind_rd == INTER) ? hi6
             : show && kind_rd == MUSCLE ? {2'b00, hi6[5:2]} : 6'd0;
    assign b = show && (kind_rd == SENSORY || kind_rd == MOTOR) ? hi : 5'd0;
endmodule
