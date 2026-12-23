// Scrolling graph of a neuron's level on the 480x272 LCD: the last 480 steps,
// newest on the right. Blue fill is the level, the red line is the firing
// threshold, and yellow marks along the top show each spike.
module level_graph #(
    parameter THRESHOLD_HEIGHT = 250  // threshold line, pixels above the bottom
) (
    input  wire       pclk,
    input  wire       tick,    // record one sample
    input  wire [7:0] height,  // level in pixels above the bottom
    input  wire       spike,
    input  wire       de,
    input  wire [9:0] x,
    input  wire [9:0] y,
    output wire [4:0] r,
    output wire [5:0] g,
    output wire [4:0] b
);
    localparam W = 480, H = 272;

    reg [8:0] samples [0:W-1];  // {spike, height}, a ring of the last W steps
    reg [8:0] head   = 0;       // next slot to overwrite, which is the oldest
    reg [8:0] sample = 0;       // the sample for the pixel being drawn

    // Memory answers one clock late, so fetch the column one pixel ahead.
    wire [9:0] col  = de ? x + 1'b1 : 10'd0;
    wire [9:0] sum  = head + col;
    wire [8:0] addr = sum >= W ? sum - W : sum;

    always @(posedge pclk) begin
        if (tick) begin
            samples[head] <= {spike, height};
            head <= head == W - 1 ? 9'd0 : head + 1'b1;
        end
        sample <= samples[addr];
    end

    wire [9:0] row   = H - 1 - y;  // pixels above the bottom
    wire water = de && row < sample[7:0];
    wire line  = de && row == THRESHOLD_HEIGHT;
    wire mark  = de && sample[8] && y < 12;

    assign r = (line || mark) ? 5'd31 : 5'd0;
    assign g = mark ? 6'd63 : water ? 6'd40 : 6'd0;
    assign b = water ? 5'd31 : 5'd0;
endmodule
