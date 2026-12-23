"""Writes the brain's memory files for the chip.

Usage: build_brain.py OUT_DIR

  info.hex      per cell: {role, forward, backward, food, touch, kind}
  first.hex     per cell, plus one: index of its first synapse; cell i owns
                synapses first[i] .. first[i+1]-1
  synapses.hex  {weight (7-bit signed), target cell (9 bits)}
  cells.txt     slot, name, and outgoing connection count, for reference
  sine.hex      sin of each 8-bit angle (256 per turn), signed, times 127
"""
import math
import sys
from pathlib import Path

from brain_data import MAX_SYNAPSES, SLOTS, load


def sine(angle):
    return round(127 * math.sin(2 * math.pi * angle / 256))


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    brain = load()

    first, synapses = [], []
    for cell in range(SLOTS):
        first.append(len(synapses))
        synapses += [(w & 0x7F) << 9 | target for target, w in brain.out[cell]]
    first.append(len(synapses))

    def write(name, words, digits):
        (out / name).write_text("".join(f"{w:0{digits}x}\n" for w in words))

    write("info.hex", brain.info, 3)
    write("sine.hex", [sine(a) & 0xFF for a in range(256)], 2)
    write("first.hex", first, 4)
    write("synapses.hex", synapses + [0] * (MAX_SYNAPSES - len(synapses)), 4)
    (out / "cells.txt").write_text("".join(
        f"{s}\t{n}\t{len(brain.out[s])}\n" for s, n in enumerate(brain.names) if n))

    cells = sum(1 for n in brain.names if n)
    print(f"{cells} cells, {len(synapses)} connections -> {out}")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
