# Nematode

The *C. elegans* connectome as a spiking neural network on a Sipeed Tang Nano 9K (Gowin GW1NR-9).

## Check

`make` builds `rtl/$(TOP).v` (default `blink`) with the OSS CAD Suite in `~/oss-cad-suite` (override with `TOOLS=`). `make load` sends the build to a plugged-in board; it is lost on power-off. `make test` runs the unit tests: each `tb/<module>_tb.v` is simulated with `rtl/<module>.v` in Icarus Verilog.

## Code map

- `rtl/` — Verilog, one module per file.
  - `blink.v` counts on the LEDs to check the board.
  - `lcd_test.v` draws colour bars to check the 4.3" LCD.
  - `neuron_demo.v` is one neuron driven by the buttons, shown on the LEDs and LCD.
  - `lif_update.v` is one time step of a leaky integrate-and-fire neuron, with no state of its own.
  - `button.v` turns a push button into one pulse per press; `level_graph.v` scrolls a level graph on the LCD.
  - `lcd_timing.v` scans the LCD's 480x272 pixels; `pixel_clock.v` makes its 9 MHz clock.
- `tb/` — unit tests, one per module, named `<module>_tb.v`.
- `tangnano9k.cst` — board pin map (clock, buttons, LEDs, LCD). Pins a design doesn't use are ignored.
- `Makefile` — build, load, and flash.
- `README.md` — setup and how to load designs. Add each new design to its table.
