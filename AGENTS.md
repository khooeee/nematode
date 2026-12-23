# Nematode

The *C. elegans* connectome as a spiking neural network on a Sipeed Tang Nano 9K (Gowin GW1NR-9).

## Check

`make` builds `rtl/$(TOP).v` (default `blink`) with the OSS CAD Suite in `~/oss-cad-suite` (override with `TOOLS=`). `make load` sends the build to a plugged-in board; it is lost on power-off. `make test` runs every `tb/<name>_tb.v` in Icarus Verilog; each test checks itself and fails the run on a mismatch. The brain's memory files and the model's expected spikes are generated into `build/brain/`, and the body's into `build/body/`, by Python 3.

## Code map

- `rtl/` — Verilog, one module per file.
  - `blink.v` counts on the LEDs to check the board.
  - `lcd_test.v` draws colour bars to check the 4.3" LCD.
  - `neuron_demo.v` is one neuron driven by the buttons, shown on the LEDs and LCD.
  - `lif_update.v` is one time step of a leaky integrate-and-fire neuron, with no state of its own.
  - `button.v` gives a push button's held state and one pulse per press; `level_graph.v` scrolls a level graph on the LCD.
  - `worm_brain.v` runs the whole connectome with the buttons as touch and food, shown on the LCD.
  - `brain.v` is the connectome engine: one shared neuron update over all cells, then spikes spread along the synapse list. It also gives each cell's motor role. `brain_view.v` draws its cells as a dot grid, full screen or as a small map (`SHIFT`).
  - `worm.v` is the whole worm: brain, then `motor_readout.v` counts motor spikes by role, then `body.v` moves a 64-segment body, then `worm_render.v` draws it into a double-buffered picture. `sine_table.v` is their shared sine lookup.
  - `lcd_timing.v` scans the LCD's 480x272 pixels; `pixel_clock.v` makes its 9 MHz clock.
- `tb/` — unit tests. `brain_tb.v` checks the engine spike for spike against `tools/brain_model.py`. `body_tb.v` checks the body's every step and some drawn pictures against `tools/worm_sim.py`.
- `tools/` — `brain_data.py` lays out cells and synapses from `data/`; `build_brain.py` writes the chip's memory files; `brain_model.py` is the bit-exact reference model. Its constants must match `rtl/brain.v`. `body_model.py` is the same for the body and its picture (must match `rtl/body.v` and `rtl/worm_render.v`); `worm_sim.py` runs brain and body together and writes the body test's data to `build/body/`.
- `data/` — the connectome and neuron types from OpenWorm, with provenance in its README.
- `tangnano9k.cst` — board pin map (clock, buttons, LEDs, LCD). Pins a design doesn't use are ignored.
- `Makefile` — build, load, and flash.
- `README.md` — setup and how to load designs. Add each new design to its table.
