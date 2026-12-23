// Counts, over one brain step, how many cells of each body role fire:
// backward (A-type) and forward (B-type) motor neurons, and dorsal and
// ventral head muscles. Hands the counts to the body when the step ends.
module motor_readout (
    input  wire       clk,
    input  wire       busy,      // from brain: high during a step
    input  wire       updated,   // from brain: one cell updated
    input  wire       fired,
    input  wire [2:0] role,
    output reg        ready = 0, // one clock when the counts below are final
    output reg  [4:0] back = 0,
    output reg  [4:0] fwd = 0,
    output reg  [4:0] dorsal = 0,
    output reg  [4:0] ventral = 0
);
    localparam FORWARD = 1, BACKWARD = 2, DORSAL = 3, VENTRAL = 4;

    reg was_busy = 0;

    always @(posedge clk) begin
        was_busy <= busy;
        ready    <= was_busy && !busy;
        if (busy && !was_busy) begin
            back <= 0; fwd <= 0; dorsal <= 0; ventral <= 0;
        end else if (updated && fired)
            case (role)
                BACKWARD: back    <= back + 1'b1;
                FORWARD:  fwd     <= fwd + 1'b1;
                DORSAL:   dorsal  <= dorsal + 1'b1;
                VENTRAL:  ventral <= ventral + 1'b1;
                default: ;
            endcase
    end
endmodule
