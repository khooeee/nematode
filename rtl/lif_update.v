// One time step of a leaky integrate-and-fire neuron: the leaky bucket.
// The level leaks a little, this step's input is added (negative input
// drains it), and if it reaches the threshold the neuron fires and empties.
// Pure logic with no memory, so one copy can later update many neurons in turn.
module lif_update #(
    parameter THRESHOLD  = 32000,
    parameter LEAK_SHIFT = 7        // leak 1/128 of the level each step
) (
    input  wire        [15:0] v,        // membrane voltage: the water level
    input  wire signed [16:0] current,  // input this step; negative drains
    output wire        [15:0] v_next,
    output wire               fire
);
    // Leak a fraction of the level, and at least 1 so it can reach empty.
    wire        [15:0] leak   = (v >> LEAK_SHIFT) | (v != 0);
    wire        [15:0] leaked = v - leak;
    wire signed [17:0] sum    = $signed({2'b00, leaked}) + current;

    assign fire   = sum >= THRESHOLD;
    assign v_next = fire || sum < 0 ? 16'd0 : sum[15:0];
endmodule
