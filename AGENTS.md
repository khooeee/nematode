# Nematode

The *C. elegans* connectome as a spiking neural network on a Sipeed Tang Nano 9K (Gowin GW1NR-9).

## Check

`make` builds `rtl/$(TOP).v` (default `blink`) with the OSS CAD Suite in `~/oss-cad-suite` (override with `TOOLS=`). `make load` sends the build to a plugged-in board; it is lost on power-off.

## Code map

- `rtl/` — Verilog, one module per file. `blink.v` counts on the LEDs to check the board.
- `tangnano9k.cst` — board pin map.
- `Makefile` — build, load, and flash.
