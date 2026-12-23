// sin of an 8-bit angle (256 per turn), as a signed number times 127.
// Two lookups at once, read without waiting for a clock.
module sine_table (
    input  wire        [7:0] a,
    input  wire        [7:0] b,
    output wire signed [7:0] sin_a,
    output wire signed [7:0] sin_b
);
    reg [7:0] table_rom [0:255];
    initial $readmemh("build/brain/sine.hex", table_rom);

    assign sin_a = table_rom[a];
    assign sin_b = table_rom[b];
endmodule
