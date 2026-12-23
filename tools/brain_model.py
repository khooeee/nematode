"""Reference model of the chip's brain, step for step and bit for bit.

Usage: brain_model.py [EXPECTED_HEX]

Runs the test schedule (touch, rest, food, rest), prints how active the brain
was in each part, and optionally writes the cells that fired each step for
tb/brain_tb.v to compare against: per step, a count followed by the cells.
The constants must match rtl/brain.v; the testbench fails if they drift.
"""
import sys

from brain_data import BACKWARD, FOOD, FORWARD, SLOTS, TOUCH, load

THRESHOLD = 32000
LEAK_SHIFT = 4
WEIGHT_SHIFT = 8
STIMULUS = 16500
GLOW = 15

SCHEDULE = [("touch", 30), ("rest", 30), ("food", 30), ("rest", 30)]
EXPECTED_WORDS = 65536  # size of the array in tb/brain_tb.v


def lif_update(v, current):
    leaked = v - ((v >> LEAK_SHIFT) | (v != 0))
    total = leaked + current
    fire = total >= THRESHOLD
    return (0 if fire or total < 0 else total), fire


class Model:
    def __init__(self, brain):
        self.brain = brain
        self.v = [0] * SLOTS
        self.acc = [0] * SLOTS

    def step(self, touch, food):
        names = self.brain.names
        fired = []
        for cell in range(SLOTS):
            current = self.acc[cell]
            current += STIMULUS if touch and names[cell] in TOUCH else 0
            current += STIMULUS if food and names[cell] in FOOD else 0
            self.v[cell], fire = lif_update(self.v[cell], current)
            self.acc[cell] = 0
            if fire:
                fired.append(cell)
        for cell in fired:
            for target, w in self.brain.out[cell]:
                total = self.acc[target] + (w << WEIGHT_SHIFT)
                self.acc[target] = max(-32768, min(32767, total))
        return fired


def main(expected=None):
    brain = load()
    model = Model(brain)
    words = []
    for part, steps in SCHEDULE:
        spikes = backward = forward = 0
        for _ in range(steps):
            fired = model.step(part == "touch", part == "food")
            words += [len(fired)] + fired
            names = {brain.names[c] for c in fired}
            spikes += len(fired)
            backward += bool(names & BACKWARD)
            forward += bool(names & FORWARD)
        print(f"{part:5}: {spikes / steps:5.1f} spikes/step, "
              f"backward {backward:2}/{steps} steps, forward {forward:2}/{steps}")
    if expected:
        words += [0] * (EXPECTED_WORDS - len(words))  # fill tb's whole array
        with open(expected, "w") as f:
            f.write("".join(f"{w:03x}\n" for w in words))


if __name__ == "__main__":
    main(*sys.argv[1:])
