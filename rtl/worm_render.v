// Draws the worm's body into a 240x136 picture (half the screen's resolution)
// and shows it full screen. Two pictures take turns: one is shown while the
// other is cleared and drawn, then they swap at the start of a frame.
// The body is a disc at each of its 64 joints, thinner at the ends.
// Matches raster() in tools/body_model.py.
module worm_render (
    input  wire               clk,
    input  wire               draw,         // pulse: draw the body as it is now
    input  wire               frame_start,  // pulse: the screen starts a frame
    input  wire signed [17:0] head_x,       // 1/128 screen pixel
    input  wire signed [17:0] head_y,
    output reg         [5:0]  seg = 0,      // body segment to read...
    input  wire        [7:0]  seg_dir,      // ...its direction
    output wire               busy,
    output reg                back = 1,     // the picture being drawn
    input  wire               de,
    input  wire        [9:0]  x,
    input  wire        [9:0]  y,
    output reg                worm = 0      // the worm covers this pixel
);
    localparam W = 240, H = 136;

    reg pic [0:65535];  // two pictures of 32768 bits, one per value of the top bit

    localparam IDLE = 0, CLEAR = 1, DISC = 2, NEXT = 3, READY = 4;
    reg [2:0]  state = IDLE;
    reg [14:0] addr = 0;
    reg signed [17:0] jx = 0, jy = 0;  // current joint
    reg signed [2:0]  dx = -2, dy = -2;
    reg [6:0] joint = 0;

    assign busy = state != IDLE && state != READY;

    // The disc around the current joint, one pixel per clock.
    wire signed [9:0] cx = jx >>> 8, cy = jy >>> 8;  // half-resolution pixels
    wire signed [9:0] px = cx + dx, py = cy + dy;
    wire signed [5:0] dx6 = dx, dy6 = dy;
    wire [5:0] dist2 = dx6 * dx6 + dy6 * dy6;
    wire [5:0] limit = joint == 0 || joint >= 61 ? 6'd2 : 6'd6;  // r(r+1): r 1 or 2
    wire in_disc = dist2 <= limit;
    wire on_pic  = px >= 0 && px < W && py >= 0 && py < H;
    wire [14:0] px_addr = py * W + px;

    // Step to the next joint along the segment's direction.
    wire signed [7:0] cos_v, sin_v;
    sine_table sines (.a(seg_dir + 8'd64), .b(seg_dir), .sin_a(cos_v), .sin_b(sin_v));

    always @(posedge clk) begin
        case (state)
            IDLE, READY: if (draw) begin
                addr  <= 0;
                state <= CLEAR;
            end else if (state == READY && frame_start) begin
                back  <= ~back;
                state <= IDLE;
            end
            CLEAR: begin
                pic[{back, addr}] <= 0;
                addr <= addr + 1'b1;
                if (addr == W * H - 1) begin
                    jx <= head_x;
                    jy <= head_y;
                    joint <= 0;
                    seg <= 0;
                    dx <= -2;
                    dy <= -2;
                    state <= DISC;
                end
            end
            DISC: begin
                if (in_disc && on_pic)
                    pic[{back, px_addr}] <= 1;
                dx <= dx == 2 ? -3'sd2 : dx + 1'b1;
                if (dx == 2) begin
                    dy <= dy == 2 ? -3'sd2 : dy + 1'b1;
                    if (dy == 2)
                        state <= NEXT;
                end
            end
            NEXT: begin
                jx <= jx - (cos_v <<< 1);
                jy <= jy - (sin_v <<< 1);
                joint <= joint + 1'b1;
                seg <= seg + 1'b1;
                state <= joint == 63 ? READY : DISC;
            end
        endcase
    end

    // Show the other picture. Memory answers one clock late, so look one
    // pixel ahead.
    wire [9:0]  ahead = de ? x + 1'b1 : 10'd0;
    wire [14:0] show_addr = y[8:1] * W + ahead[9:1];

    always @(posedge clk)
        worm <= pic[{~back, show_addr}];
endmodule
