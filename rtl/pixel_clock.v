// 27 MHz crystal in, 9 MHz LCD pixel clock out.
// Settings from: gowin_pll -i 27 -o 9 -d "GW1NR-9 C6/I5"
module pixel_clock (
    input  wire clock_in,
    output wire clock_out,
    output wire locked
);
    rPLL #(
        .FCLKIN("27.0"),
        .IDIV_SEL(2),   // PFD = 9 MHz
        .FBDIV_SEL(0),  // CLKOUT = 9 MHz
        .ODIV_SEL(48)   // VCO = 432 MHz
    ) pll (
        .CLKIN(clock_in), .CLKOUT(clock_out), .LOCK(locked),
        .CLKOUTP(), .CLKOUTD(), .CLKOUTD3(),
        .RESET(1'b0), .RESET_P(1'b0), .CLKFB(1'b0),
        .FBDSEL(6'b0), .IDSEL(6'b0), .ODSEL(6'b0),
        .PSDA(4'b0), .DUTYDA(4'b0), .FDLY(4'b0)
    );
endmodule
