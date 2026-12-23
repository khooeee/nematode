// Draws every brain cell as a dot in a 30x17 grid from the screen's top-left
// corner, where cell number = row * 30 + column. With SHIFT 4 the squares are
// 16 pixels and fill the screen; with SHIFT 2 they are 4 pixels, a small map.
// Colour shows the kind: sensory cyan, interneuron yellow, motor magenta,
// muscle orange. A dot glows bright when its cell fires and fades over the
// next steps.
module brain_view #(
    parameter SHIFT = 4  // square size: 16 pixels (4) or 4 pixels (2)
) (
    input  wire       pclk,
    input  wire       updated,  // from brain: store this cell's glow
    input  wire [8:0] cell_id,
    input  wire [3:0] glow,
    input  wire       de,
    input  wire [9:0] x,
    input  wire [9:0] y,
    output wire       show,     // a dot covers this pixel
    output wire [4:0] r,
    output wire [5:0] g,
    output wire [4:0] b
);
    localparam CELL = 1 << SHIFT;
    localparam LO = SHIFT == 4 ? 3 : 0;          // dot spans LO..HI in its square
    localparam HI = SHIFT == 4 ? 12 : CELL - 2;

    reg [3:0] glows [0:511];
    reg [9:0] info  [0:511];  // {.., kind[2:0]}, same file as brain's

    integer n;
    initial begin
        $readmemh("build/brain/info.hex", info);
        for (n = 0; n < 512; n = n + 1)
            glows[n] = 0;
    end

    // Memory answers one clock late, so look up the cell one pixel ahead.
    wire [9:0] ahead = de ? x + 1'b1 : 10'd0;
    wire [9:0] row   = y >> SHIFT;
    wire [9:0] slot  = row * 30 + (ahead >> SHIFT);

    reg [3:0] glow_rd = 0;
    reg [2:0] kind_rd = 0;

    always @(posedge pclk) begin
        if (updated)
            glows[cell_id] <= glow;
        glow_rd <= glows[slot[8:0]];
        kind_rd <= info[slot[8:0]][2:0];
    end

    // A dot in each square; the big ones have their corners clipped.
    wire [9:0] dx = x & (CELL - 1), dy = y & (CELL - 1);
    wire in_grid = (x >> SHIFT) < 30 && row < 17;
    wire corner  = SHIFT == 4 && (dx == LO || dx == HI) && (dy == LO || dy == HI);
    wire dot = de && in_grid && dx >= LO && dx <= HI && dy >= LO && dy <= HI && !corner;

    // Dim when quiet, brighter with glow.
    wire [4:0] hi  = glow_rd == 0 ? 5'd3 : {glow_rd, 1'b1};
    wire [5:0] hi6 = {hi, hi[4]};

    localparam SENSORY = 1, INTER = 2, MOTOR = 3, MUSCLE = 4;
    assign show = dot && kind_rd != 0;

    assign r = show && (kind_rd == INTER || kind_rd == MOTOR || kind_rd == MUSCLE) ? hi : 5'd0;
    assign g = show && (kind_rd == SENSORY || kind_rd == INTER) ? hi6
             : show && kind_rd == MUSCLE ? {2'b00, hi6[5:2]} : 6'd0;
    assign b = show && (kind_rd == SENSORY || kind_rd == MOTOR) ? hi : 5'd0;
endmodule
