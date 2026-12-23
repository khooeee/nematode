"""The whole worm in a closed loop: brain, motor readout, body, and walls.

Usage: worm_sim.py [OUT_DIR]

Prints how the worm behaves over a minute with no buttons pressed. With
OUT_DIR, also writes the files tb/body_tb.v checks the chip against:

  body_in.hex     per step: {dorsal, ventral, forward, backward} spike counts
  body_out.hex    per step: the body's state after the step (see state_words)
  frames.hex      per checked frame: its pixel words, 16 pixels each
"""
import sys
from pathlib import Path

from body_model import FRAME_H, FRAME_W, Body, raster
from brain_data import ROLE, load
from brain_model import Model

STEPS = 3000          # one minute at 50 steps a second
FRAMES = (1, 500, 1500, 2999)  # steps after which the test checks a frame
TEST_STEPS = 3000


def counts(brain, fired):
    c = [0, 0, 0, 0]  # backward, forward, dorsal, ventral
    order = [ROLE["backward motor"], ROLE["forward motor"],
             ROLE["head dorsal"], ROLE["head ventral"]]
    for cell in fired:
        role = brain.info[cell] >> 7
        if role in order:
            c[order.index(role)] += 1
    return c


def state_words(body):
    """What the testbench compares after each step, as 8 hex words."""
    return [body.x & 0x3FFFF, body.y & 0x3FFFF, body.base, body.turn & 0xFFFF,
            body.phase, body.speed & 0x3FF, body.progress & 0x3FF, int(body.wall)]


def main(out=None):
    brain = load()
    model, body = Model(brain), Body()
    ins, outs, frames = [], [], []
    walls = reversals = moving_back = 0
    visited = set()
    for step in range(STEPS):
        fired = model.step(body.wall, False)
        back, fwd, dorsal, ventral = counts(brain, fired)
        body.step(back, fwd, dorsal, ventral)
        ins.append(dorsal << 24 | ventral << 16 | fwd << 8 | back)
        outs += state_words(body)
        if step in FRAMES:
            on = raster(body)
            for w in range(FRAME_W * FRAME_H // 16):
                frames.append(sum(1 << b for b in range(16) if w * 16 + b in on))
        walls += body.wall
        reversals += body.speed < 0 and not moving_back
        moving_back = body.speed < 0
        visited.add((body.x // (40 * 128), body.y // (34 * 128)))
    print(f"{STEPS} steps: nose at a wall {100 * walls / STEPS:.0f}% of the time, "
          f"{reversals} reversals, visited {len(visited)} of 96 screen squares")
    if out:
        out = Path(out)
        out.mkdir(parents=True, exist_ok=True)
        (out / "body_in.hex").write_text("".join(f"{w:08x}\n" for w in ins))
        (out / "body_out.hex").write_text("".join(f"{w:05x}\n" for w in outs))
        (out / "frames.hex").write_text("".join(f"{w:04x}\n" for w in frames))


if __name__ == "__main__":
    main(*sys.argv[1:])
