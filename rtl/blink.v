// Board check: the six LEDs count up in binary, about six steps a second.
module blink (
    input  wire       clk,  // 27 MHz crystal
    output wire [5:0] led   // active low: 0 lights the LED
);
    reg [27:0] count = 0;

    always @(posedge clk)
        count <= count + 1;

    // The top six bits step every 2^22 ticks: 27 MHz / 2^22 ≈ 6.4 a second.
    assign led = ~count[27:22];
endmodule
