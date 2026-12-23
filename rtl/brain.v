// The worm's nervous system: its 302 neurons and 95 body muscles, each a
// leaky-bucket neuron wired to the cells it connects to in the real worm.
// One time step has two phases. Update: one shared lif_update visits every
// cell in turn, adding the input gathered last step. Spread: each cell that
// fired adds its connection weights to its targets' input for the next step.
// Cell numbers are screen slots (see tools/brain_data.py); empty slots never fire.
// The constants must match tools/brain_model.py, which tb/brain_tb.v checks.
module brain (
    input  wire       clk,
    input  wire       step,      // pulse: run one time step (ignored while busy)
    input  wire       touch,     // stimulate the nose-touch neurons this step
    input  wire       food,      // stimulate the food-sensing neurons this step
    output wire       busy,
    output reg        updated = 0,  // one clock per cell during the update phase
    output reg  [8:0] cell_id = 0,  // ...naming the cell
    output reg        fired = 0,    // ...whether it fired
    output reg  [3:0] glow = 0,     // ...15 just after firing, fading to 0
    output reg  [2:0] role = 0,     // ...and its role for the body
    output reg        backward = 0, // AVA fired last step: the worm reverses
    output reg        forward = 0   // AVB fired last step: the worm moves forward
);
    localparam CELLS        = 512;
    localparam THRESHOLD    = 32000;
    localparam LEAK_SHIFT   = 4;      // leak 1/16 of the level each step
    localparam WEIGHT_SHIFT = 8;      // one synapse adds 256: 125 to fire
    localparam STIMULUS     = 16500;  // fires a stimulated sensor every other step

    // Fixed wiring, from tools/build_brain.py.
    reg [9:0]  info  [0:CELLS-1];  // {role, forward, backward, food, touch, kind}
    reg [12:0] first [0:CELLS];    // cell i owns synapses first[i]..first[i+1]-1
    reg [15:0] syn   [0:8191];     // {weight: 7-bit signed, target cell}
    // Changing state.
    reg [19:0] state [0:CELLS-1];  // {glow, v}
    reg [15:0] acc   [0:CELLS-1];  // signed input gathered for the next step
    reg [8:0]  queue [0:CELLS-1];  // cells that fired this step

    integer n;
    initial begin
        $readmemh("build/brain/info.hex", info);
        $readmemh("build/brain/first.hex", first);
        $readmemh("build/brain/synapses.hex", syn);
        for (n = 0; n < CELLS; n = n + 1) begin
            state[n] = 0;
            acc[n]   = 0;
        end
    end

    localparam IDLE = 0, U_READ = 1, U_WRITE = 2, S_NEXT = 3, S_FIRST = 4,
               S_LAST = 5, S_RANGE = 6, S_SYN = 7, S_ACC = 8, S_ADD = 9;

    reg [3:0]  phase = IDLE;
    reg [8:0]  i = 0;                  // cell being updated
    reg [9:0]  fired_count = 0, q = 0; // queue length, and position in it
    reg [12:0] k = 0, k_end = 0;       // synapse range being spread
    reg [8:0]  target = 0;
    reg signed [6:0] weight = 0;
    reg        touch_on = 0, food_on = 0, saw_backward = 0, saw_forward = 0;

    // Memory reads arrive one clock after the address.
    reg [9:0]  info_rd  = 0;
    reg [19:0] state_rd = 0;
    reg [15:0] acc_rd   = 0;
    reg [12:0] first_rd = 0;
    reg [15:0] syn_rd   = 0;
    reg [8:0]  queue_rd = 0;

    wire [8:0] acc_addr   = phase == S_ACC ? syn_rd[8:0] : i;
    wire [9:0] first_addr = phase == S_LAST ? queue_rd + 1'b1 : queue_rd;

    always @(posedge clk) begin
        info_rd  <= info[i];
        state_rd <= state[i];
        acc_rd   <= acc[acc_addr];
        first_rd <= first[first_addr];
        syn_rd   <= syn[k];
        queue_rd <= queue[q];
    end

    // Update phase: one cell's leaky bucket.
    wire signed [16:0] current = $signed(acc_rd)
        + (touch_on && info_rd[3] ? STIMULUS : 0)
        + (food_on  && info_rd[4] ? STIMULUS : 0);
    wire [15:0] v_next;
    wire        fire;

    lif_update #(.THRESHOLD(THRESHOLD), .LEAK_SHIFT(LEAK_SHIFT)) neuron (
        .v(state_rd[15:0]), .current(current), .v_next(v_next), .fire(fire)
    );

    wire [3:0] glow_now  = state_rd[19:16];
    wire [3:0] glow_next = fire ? 4'd15 : glow_now - (glow_now != 0);

    // Spread phase: one synapse's weight onto its target, saturating.
    wire signed [17:0] sum = $signed(acc_rd) + ($signed(weight) <<< WEIGHT_SHIFT);
    wire [15:0] sum_sat = sum > 32767 ? 16'h7fff : sum < -32768 ? 16'h8000 : sum[15:0];

    assign busy = phase != IDLE;

    always @(posedge clk) begin
        updated <= 0;
        case (phase)
            IDLE: if (step) begin
                touch_on <= touch;
                food_on  <= food;
                saw_backward <= 0;
                saw_forward  <= 0;
                i <= 0;
                fired_count <= 0;
                phase <= U_READ;
            end
            U_READ: phase <= U_WRITE;
            U_WRITE: begin
                state[i] <= {glow_next, v_next};
                acc[i]   <= 0;
                updated  <= 1;
                cell_id     <= i;
                fired    <= fire;
                glow     <= glow_next;
                role     <= info_rd[9:7];
                if (fire) begin
                    queue[fired_count[8:0]] <= i;
                    fired_count  <= fired_count + 1'b1;
                    saw_backward <= saw_backward | info_rd[5];
                    saw_forward  <= saw_forward  | info_rd[6];
                end
                i <= i + 1'b1;
                q <= 0;
                phase <= i == CELLS - 1 ? S_NEXT : U_READ;
            end
            S_NEXT: if (q == fired_count) begin
                backward <= saw_backward;
                forward  <= saw_forward;
                phase <= IDLE;
            end else
                phase <= S_FIRST;
            S_FIRST: phase <= S_LAST;
            S_LAST: begin
                k <= first_rd;
                phase <= S_RANGE;
            end
            S_RANGE: begin
                k_end <= first_rd;
                phase <= S_SYN;
            end
            S_SYN: if (k == k_end) begin
                q <= q + 1'b1;
                phase <= S_NEXT;
            end else
                phase <= S_ACC;
            S_ACC: begin
                target <= syn_rd[8:0];
                weight <= syn_rd[15:9];
                phase  <= S_ADD;
            end
            S_ADD: begin
                acc[target] <= sum_sat;
                k <= k + 1'b1;
                phase <= S_SYN;
            end
        endcase
    end
endmodule
