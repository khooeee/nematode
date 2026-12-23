// A push button, sampled once per tick, which also ignores contact bounce.
// `held` is high while it's down; `pressed` is high for one tick period
// after each press.
module button (
    input  wire clk,
    input  wire tick,
    input  wire raw_n,       // low while held
    output reg  held = 0,
    output reg  pressed = 0
);
    reg [1:0] sync = 0;      // settle the outside signal into this clock

    always @(posedge clk) begin
        sync <= {sync[0], ~raw_n};
        if (tick) begin
            pressed <= sync[1] & ~held;
            held    <= sync[1];
        end
    end
endmodule
