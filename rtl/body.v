// The worm's body: 64 two-pixel segments that follow the head's path.
// Each brain step, motor spike counts set a speed (a built-in forward crawl,
// pushed forward by B-type and backward by A-type motor neurons) and head
// muscle spikes steer a gentle turn. Every segment's worth of travel the body
// shifts: forward lays a new head segment, bent by a built-in wiggle plus the
// turn; backward retraces the track and extends the tail straight. When a
// reversal ends it makes a sharp turn toward the side it was steering. A shift
// that would put the head off screen doesn't happen. A head near the edge
// feels touch, which lasts a moment after it leaves.
// Positions are 1/128 pixel; angles 256 per turn. Matches tools/body_model.py.
module body (
    input  wire        clk,
    input  wire        go,          // pulse: apply one step's spike counts
    input  wire [4:0]  back,
    input  wire [4:0]  fwd,
    input  wire [4:0]  dorsal,
    input  wire [4:0]  ventral,
    output reg         done = 0,    // one clock when the step is applied
    output reg  signed [17:0] x = (480 / 2 + 64) * 128,  // head
    output reg  signed [17:0] y = 272 / 2 * 128,
    input  wire [5:0]  seg,         // ask for segment seg's direction...
    output wire [7:0]  seg_dir,     // ...counted from the head
    output wire        wall,        // the nose feels the edge
    // Remaining state, for the testbench.
    output reg  [5:0]  base = 0,
    output reg  signed [15:0] turn = 0,
    output reg  [7:0]  phase = 0,
    output reg  signed [9:0]  speed = 0,
    output reg  signed [9:0]  progress = 0
);
    localparam signed CRAWL = 128, PUSH_FORWARD = 32, PUSH_BACKWARD = 64;
    localparam signed STEER = 32, WIGGLE = 24, MAX_BEND = 8, STEER_MAX = 1;
    localparam OMEGA = 12;
    localparam [7:0] WIGGLE_STEP = 4;
    localparam WALL_HOLD = 50;
    localparam signed X_END = 480 * 128, Y_END = 272 * 128;
    localparam signed EDGE = 16 * 128;

    reg [7:0] dirs [0:63];  // ring: segment i is dirs[base + i]
    integer n;
    initial for (n = 0; n < 64; n = n + 1) dirs[n] = 128;  // pointing left

    assign seg_dir = dirs[base + seg];
    wire [7:0] head_dir = dirs[base];
    wire [7:0] tail_dir = dirs[base + 6'd63];

    reg [15:0] lfsr = 16'hACE1;
    reg [5:0]  wall_timer = 0;
    reg [4:0]  omega = 0;       // segments of sharp turn left
    reg        omega_left = 0;
    assign wall = wall_timer != 0;

    // Two sine lookups: the wiggle before and after one segment, or the
    // cos and sin of a direction.
    localparam IDLE = 0, SPEED = 1, MOVE = 2, DECIDE = 3, BEND = 4,
               AHEAD = 5, BEHIND = 6, EDGE_CHECK = 7;
    reg [2:0] state = IDLE;
    reg [7:0] new_dir = 0;

    wire [7:0] angle = state == BEND ? phase : state == AHEAD ? new_dir : head_dir;
    wire signed [7:0] s_a, s_b;
    sine_table sines (
        .a(state == BEND ? phase + WIGGLE_STEP : angle + 8'd64), .b(angle),
        .sin_a(s_a), .sin_b(s_b)
    );
    wire signed [7:0] cos_v = s_a, sin_v = s_b;

    // SPEED: drive and turn from the counts.
    wire signed [12:0] drive_raw = CRAWL + $signed({1'b0, fwd}) * PUSH_FORWARD
                                         - $signed({1'b0, back}) * PUSH_BACKWARD;
    wire signed [9:0]  drive = drive_raw > 255 ? 10'sd255 : drive_raw < -255 ? -10'sd255 : drive_raw[9:0];
    wire signed [10:0] speed_gap = drive - speed;
    wire signed [9:0]  new_speed = speed + (speed_gap >>> 2);
    wire signed [7:0]  noise = !lfsr[0] ? 8'sd0 : lfsr[1] ? 8'sd8 : -8'sd8;
    wire signed [15:0] steer = ($signed({1'b0, dorsal}) - $signed({1'b0, ventral})) * STEER;

    // BEND: the new head segment's direction.
    wire signed [15:0] wave_next = (s_a * WIGGLE) >>> 7;
    wire signed [15:0] wave_now  = (s_b * WIGGLE) >>> 7;
    wire signed [15:0] steer_raw = turn >>> 4;
    wire signed [15:0] steer_cap = steer_raw > STEER_MAX ? STEER_MAX : steer_raw < -STEER_MAX ? -STEER_MAX : steer_raw;
    wire signed [15:0] steer_now = omega == 0 ? steer_cap : omega_left ? -MAX_BEND : MAX_BEND;
    wire signed [15:0] bend_raw  = wave_next - wave_now + steer_now;
    wire signed [7:0]  bend = bend_raw > MAX_BEND ? MAX_BEND : bend_raw < -MAX_BEND ? -MAX_BEND : bend_raw[7:0];

    // AHEAD / BEHIND: where the head would go.
    wire signed [17:0] dx = cos_v <<< 1, dy = sin_v <<< 1;
    wire signed [17:0] ahead_x  = x + dx, ahead_y  = y + dy;
    wire signed [17:0] behind_x = x - dx, behind_y = y - dy;
    wire ahead_ok  = ahead_x  >= 0 && ahead_x  < X_END && ahead_y  >= 0 && ahead_y  < Y_END;
    wire behind_ok = behind_x >= 0 && behind_x < X_END && behind_y >= 0 && behind_y < Y_END;

    wire at_edge = !(x >= EDGE && x < X_END - EDGE && y >= EDGE && y < Y_END - EDGE);

    always @(posedge clk) begin
        done <= 0;
        case (state)
            IDLE: if (go) state <= SPEED;
            SPEED: begin
                speed <= new_speed;
                if (speed < 0 && new_speed >= 0) begin
                    omega      <= OMEGA;
                    omega_left <= turn < 0;
                end
                turn  <= turn + steer + noise - (turn >>> 4);
                lfsr  <= {1'b0, lfsr[15:1]} ^ (lfsr[0] ? 16'hB400 : 16'h0000);
                state <= MOVE;
            end
            MOVE: begin
                progress <= progress + speed;
                state <= DECIDE;
            end
            DECIDE:
                if (progress >= 256) begin
                    progress <= progress - 10'sd256;
                    state <= BEND;
                end else if (progress <= -256) begin
                    progress <= progress + 10'sd256;
                    state <= BEHIND;
                end else
                    state <= EDGE_CHECK;
            BEND: begin
                new_dir <= head_dir + bend;
                omega   <= omega - (omega != 0);
                state <= AHEAD;
            end
            AHEAD: begin
                if (ahead_ok) begin
                    dirs[base - 1'b1] <= new_dir;
                    base  <= base - 1'b1;
                    x     <= ahead_x;
                    y     <= ahead_y;
                    phase <= phase + WIGGLE_STEP;
                end else
                    progress <= 0;
                state <= EDGE_CHECK;
            end
            BEHIND: begin
                if (behind_ok) begin
                    dirs[base] <= tail_dir;
                    base  <= base + 1'b1;
                    x     <= behind_x;
                    y     <= behind_y;
                    phase <= phase - WIGGLE_STEP;
                end else
                    progress <= 0;
                state <= EDGE_CHECK;
            end
            EDGE_CHECK: begin
                wall_timer <= at_edge ? WALL_HOLD : wall_timer - (wall_timer != 0);
                done  <= 1;
                state <= IDLE;
            end
        endcase
    end
endmodule
