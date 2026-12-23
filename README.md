# Nematode

The roundworm *C. elegans* brain, all 302 neurons, running as a spiking neural network on a Sipeed Tang Nano 9K FPGA. The worm moves on the board's 4.3" LCD and backs away when a button touches its nose.

## Setup

Install the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build/releases) to `~/oss-cad-suite` (or point `TOOLS=` at its `bin` folder), then plug the board in over USB-C. Building the worm's brain also needs Python 3.

## Load a design

Pick a design with `TOP`:

```bash
make TOP=lcd_test load    # temporary: gone when you unplug
make TOP=lcd_test flash   # permanent: runs every time the board powers on
make TOP=blink load       # switch back to the LED counter
```

| Design        | What you see |
|---------------|--------------|
| `blink`       | The six LEDs count up in binary |
| `lcd_test`    | Eight colour bars on the 4.3" LCD |
| `neuron_demo` | One leaky-bucket neuron: S1 pours, S2 drains; LEDs show the level and flash on a spike; the LCD graphs it |
| `worm_brain`  | The whole worm nervous system as dots on the LCD (see below) |

`load` never touches what's saved on the board. Unplug it and it goes back to whatever was last flashed (Sipeed's factory demo, or one of yours). `flash` replaces that saved design.

## The worm's brain

`worm_brain` runs all 302 neurons and 95 body muscles of the adult hermaphrodite, wired as in the real worm ([data](data/README.md)), 50 steps a second. Each cell is a dot that lights up when it fires and fades after:

- **Top rows, cyan:** sensory neurons
- **Yellow:** interneurons
- **Magenta:** motor neurons
- **Bottom four rows, orange:** body wall muscles, head on the left (dorsal left, dorsal right, ventral left, ventral right)

The buttons are labelled on the board, either side of the USB port. Hold **S1** to touch the worm's nose, or **S2** to let it smell food. One LED shows each button held. Two more light while the command neurons for moving forward (AVB) and reversing (AVA) fire. They stay on briefly after each spike, so frequent firing looks steady. Touch lights all three almost at once. Food takes about a second to reach the command neurons, and then they blink now and then.

Each cell is a leaky-bucket neuron. A synapse adds its count of contacts to its target, and synapses from the worm's 26 GABA neurons subtract instead. With no input the brain falls quiet.

## Load someone else's design

Send a ready-made `.fs` file, such as one from [Sipeed's examples](https://github.com/sipeed/TangNano-9K-example), straight to the board:

```bash
~/oss-cad-suite/bin/openFPGALoader -b tangnano9k some_design.fs      # temporary
~/oss-cad-suite/bin/openFPGALoader -b tangnano9k -f some_design.fs   # permanent
```
