"""Reference model of the worm's body on the chip, bit for bit.

The body is 64 two-pixel segments that follow the head's path. Each brain
step, motor neurons set a speed: a built-in forward crawl, plus B-type motor
neurons pushing forward and A-type pushing backward. Each time the worm has
travelled one segment it shifts: forward, a new head segment is laid down
bent from the last one by a built-in side-to-side wiggle plus a gentle turn
that the head muscles steer (dorsal one way, ventral the other) with a little
random drift; backward, the head retraces its own track and the tail extends
straight. When a reversal ends the worm makes a sharp turn (like the real
worm's omega turn) toward the side its head was steering. A shift that would put the head off screen doesn't happen. A head
near the edge feels touch, which lasts a moment after it leaves.

Positions are in 1/128 of a screen pixel; angles are 8-bit (256 per turn).
The constants must match rtl/body.v; tb/body_tb.v checks they do.
"""
from build_brain import sine

SEGMENTS = 64
SEG_LEN = 2                 # screen pixels
WIDTH, HEIGHT = 480, 272    # screen pixels
UNIT = 128                  # position units per pixel
WALL = 16                   # pixels from the edge where the nose feels touch

CRAWL = 128                 # built-in forward drive, in 1/256 segment per step
PUSH_FORWARD = 32           # drive per B-type motor neuron spike
PUSH_BACKWARD = 64          # drive per A-type motor neuron spike
WALL_HOLD = 50              # steps a wall touch lasts after leaving the edge
STEER = 32                  # turn per head muscle spike, in 1/16 angle units
TURN_LEAK = 4               # the turn fades by 1/16 each step
WIGGLE = 24                 # amplitude of the side-to-side wiggle
WIGGLE_STEP = 4             # wiggle phase per segment: one wave per body
MAX_BEND = 8                # largest turn between neighbouring segments
STEER_MAX = 1               # largest bend the head muscles steer per segment
OMEGA = 12                  # segments of sharp turn after a reversal ends

SIN = [sine(a) for a in range(256)]


def cos(a):
    return SIN[(a + 64) & 255]


def wave(phase):
    return (SIN[phase & 255] * WIGGLE) >> 7


def clamp(x, lo, hi):
    return max(lo, min(hi, x))


class Body:
    def __init__(self):
        self.x = WIDTH // 2 * UNIT + SEGMENTS * SEG_LEN // 2 * UNIT
        self.y = HEIGHT // 2 * UNIT
        self.dirs = [128] * SEGMENTS  # pointing left; ring indexed from base
        self.base = 0
        self.turn = 0                 # in 1/16 angle units per segment
        self.phase = 0
        self.speed = 0
        self.progress = 0
        self.lfsr = 0xACE1
        self.wall_timer = 0
        self.wall = False
        self.omega = 0                # segments of sharp turn left
        self.omega_left = False

    def dir(self, i):
        return self.dirs[(self.base + i) % SEGMENTS]

    def inside(self, x, y):
        return 0 <= x < WIDTH * UNIT and 0 <= y < HEIGHT * UNIT

    def step(self, back, fwd, dorsal, ventral):
        """One brain step's motor spike counts in; moves the body."""
        drive = clamp(CRAWL + fwd * PUSH_FORWARD - back * PUSH_BACKWARD, -255, 255)
        was_back = self.speed < 0
        self.speed += (drive - self.speed) >> 2
        if was_back and self.speed >= 0:
            self.omega = OMEGA
            self.omega_left = self.turn < 0

        noise = (8 if self.lfsr & 2 else -8) if self.lfsr & 1 else 0
        self.lfsr = (self.lfsr >> 1) ^ (0xB400 if self.lfsr & 1 else 0)
        self.turn += (dorsal - ventral) * STEER + noise - (self.turn >> TURN_LEAK)

        self.progress += self.speed
        if self.progress >= 256:
            self.progress -= 256
            self.forward()
        elif self.progress <= -256:
            self.progress += 256
            self.backward()

        w = WALL * UNIT
        at_edge = not (w <= self.x < (WIDTH - WALL) * UNIT
                       and w <= self.y < (HEIGHT - WALL) * UNIT)
        self.wall_timer = WALL_HOLD if at_edge else max(self.wall_timer - 1, 0)
        self.wall = self.wall_timer > 0

    def forward(self):
        wiggle = wave(self.phase + WIGGLE_STEP) - wave(self.phase)
        steer = clamp(self.turn >> 4, -STEER_MAX, STEER_MAX)
        if self.omega:
            self.omega -= 1
            steer = -MAX_BEND if self.omega_left else MAX_BEND
        bend = clamp(wiggle + steer, -MAX_BEND, MAX_BEND)
        new = (self.dir(0) + bend) & 255
        x = self.x + cos(new) * SEG_LEN
        y = self.y + SIN[new] * SEG_LEN
        if not self.inside(x, y):
            self.progress = 0
            return
        self.base = (self.base - 1) % SEGMENTS
        self.dirs[self.base] = new
        self.x, self.y = x, y
        self.phase = (self.phase + WIGGLE_STEP) & 255

    def backward(self):
        old = self.dir(0)
        x = self.x - cos(old) * SEG_LEN
        y = self.y - SIN[old] * SEG_LEN
        if not self.inside(x, y):
            self.progress = 0
            return
        tail = self.dir(SEGMENTS - 1)
        self.dirs[self.base] = tail
        self.base = (self.base + 1) % SEGMENTS
        self.x, self.y = x, y
        self.phase = (self.phase - WIGGLE_STEP) & 255

    def joints(self):
        """Disc centres from head to tail, in position units."""
        x, y = self.x, self.y
        for i in range(SEGMENTS):
            yield x, y
            d = self.dir(i)
            x -= cos(d) * SEG_LEN
            y -= SIN[d] * SEG_LEN


FRAME_W, FRAME_H = WIDTH // 2, HEIGHT // 2  # drawn at half resolution


def radius(i):
    return 1 if i == 0 or i >= SEGMENTS - 3 else 2


def raster(body):
    """The set of half-resolution pixels the chip draws for this body."""
    on = set()
    for i, (x, y) in enumerate(body.joints()):
        cx, cy, r = x >> 8, y >> 8, radius(i)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                px, py = cx + dx, cy + dy
                if (dx * dx + dy * dy <= r * (r + 1)
                        and 0 <= px < FRAME_W and 0 <= py < FRAME_H):
                    on.add(py * FRAME_W + px)
    return on
