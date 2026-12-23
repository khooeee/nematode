# Nematode

The roundworm *C. elegans* brain, all 302 neurons, running as a spiking neural network on a Sipeed Tang Nano 9K FPGA. The worm moves on the board's 4.3" LCD and backs away when a button touches its nose.

## Setup

Install the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build/releases) to `~/oss-cad-suite` (or point `TOOLS=` at its `bin` folder), then plug the board in over USB-C.

## Load a design

Pick a design with `TOP`:

```bash
make TOP=lcd_test load    # temporary: gone when you unplug
make TOP=lcd_test flash   # permanent: runs every time the board powers on
make TOP=blink load       # switch back to the LED counter
```

| Design     | What you see                                    |
|------------|-------------------------------------------------|
| `blink`    | The six LEDs count up in binary                 |
| `lcd_test` | Eight colour bars on the 4.3" LCD               |
| `neuron_demo` | One leaky-bucket neuron: one button pours, the other drains; LEDs show the level and flash on a spike; the LCD graphs it |

`load` never touches what's saved on the board. Unplug it and it goes back to whatever was last flashed (Sipeed's factory demo, or one of yours). `flash` replaces that saved design.

## Load someone else's design

Send a ready-made `.fs` file, such as one from [Sipeed's examples](https://github.com/sipeed/TangNano-9K-example), straight to the board:

```bash
~/oss-cad-suite/bin/openFPGALoader -b tangnano9k some_design.fs      # temporary
~/oss-cad-suite/bin/openFPGALoader -b tangnano9k -f some_design.fs   # permanent
```
