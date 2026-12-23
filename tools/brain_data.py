"""The worm's brain, laid out for the chip.

Cells are numbered by their slot on the LCD's 30x17 dot grid, so the chip can
draw cell i at slot i. Sensory neurons come first, then interneurons, then
motor neurons, each group starting on a new row and sorted by name. Four rows
of body wall muscles follow (dorsal left, dorsal right, ventral left, ventral
right), each running head to tail. Other slots are empty.

Each cell also has a role for the body: B-type motor neurons (DB, VB)
drive forward, A-type (DA, VA) drive backward, and head muscles bend the
head dorsally or ventrally.

A connection's weight is its synapse count, chemical plus electrical, and
chemical synapses from GABA neurons count as negative (inhibitory). Only
neurons send; targets outside the nervous system and body wall are dropped.
"""
import csv
import json
import re
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"

COLUMNS, ROWS, SLOTS = 30, 17, 512
MUSCLE_ROW, MUSCLE_COLUMN = 12, 3
MAX_SYNAPSES = 8192
WEIGHT_MIN, WEIGHT_MAX = -64, 63  # 7-bit signed in the synapse memory

KIND = {"empty": 0, "sensory": 1, "inter": 2, "motor": 3, "muscle": 4}
ROLE = {"none": 0, "forward motor": 1, "backward motor": 2,
        "head dorsal": 3, "head ventral": 4}
HEAD_MUSCLES = 8  # muscles 1-8 in each quadrant bend the head and neck

# Stimulus and readout neurons, the sets used by earlier connectome robots.
TOUCH = {"FLPL", "FLPR", "ASHL", "ASHR", "IL1VL", "IL1VR",
         "OLQDL", "OLQDR", "OLQVL", "OLQVR"}
FOOD = {"ADFL", "ADFR", "ASGL", "ASGR", "ASIL", "ASIR", "ASJL", "ASJR"}
BACKWARD = {"AVAL", "AVAR"}  # command interneurons for reversing
FORWARD = {"AVBL", "AVBR"}   # command interneurons for moving forward


@dataclass
class Brain:
    names: list = field(default_factory=lambda: [""] * SLOTS)
    info: list = field(default_factory=lambda: [0] * SLOTS)  # see info_bits
    out: list = field(default_factory=lambda: [[] for _ in range(SLOTS)])

    def slot(self, name):
        return self.names.index(name)


def role_of(name):
    """How the body reads a cell: which way it drives, or which way it bends."""
    if re.fullmatch(r"(DB|VB)\d+", name):
        return ROLE["forward motor"]
    if re.fullmatch(r"(DA|VA)\d+", name):
        return ROLE["backward motor"]
    m = re.fullmatch(r"([dv])BWM[LR](\d+)", name)
    if m and int(m[2]) <= HEAD_MUSCLES:
        return ROLE["head dorsal" if m[1] == "d" else "head ventral"]
    return ROLE["none"]


def info_bits(kind, name):
    """{role[2:0], forward, backward, food, touch, kind[2:0]}, as the chip reads it."""
    return (KIND[kind] | (name in TOUCH) << 3 | (name in FOOD) << 4
            | (name in BACKWARD) << 5 | (name in FORWARD) << 6
            | role_of(name) << 7)


def neuron_name(name):
    """Cook's DA01 is owmeta's DA1."""
    return re.sub(r"0(\d)$", r"\1", name.strip())


def natural(name):
    return [int(p) if p.isdigit() else p for p in re.split(r"(\d+)", name)]


def kind_of(types):
    if "sensory" in types:
        return "sensory"
    if "motor" in types:
        return "motor"
    return "inter"


def muscle_slot(name):
    m = re.fullmatch(r"([dv])BWM([LR])(\d+)", name)
    quadrant = ["dL", "dR", "vL", "vR"].index(m[1] + m[2])
    return (MUSCLE_ROW + quadrant) * COLUMNS + MUSCLE_COLUMN + int(m[3]) - 1


def load():
    neurons = json.loads((DATA / "owmeta_cache.json").read_text())["neuron_info"]
    with open(DATA / "herm_full_edgelist.csv", encoding="utf-8-sig") as f:
        edges = [[c.strip() for c in row] for row in list(csv.reader(f))[1:]]

    brain = Brain()
    kinds = {n: kind_of(v[1]) for n, v in neurons.items()}
    gaba = {n for n, v in neurons.items() if any("GABA" in t for t in v[3])}

    row = 0
    for group in ("sensory", "inter", "motor"):
        names = sorted((n for n, k in kinds.items() if k == group), key=natural)
        for i, name in enumerate(names):
            slot = row * COLUMNS + i
            brain.names[slot], brain.info[slot] = name, info_bits(group, name)
        row += -(-len(names) // COLUMNS)
    assert row <= MUSCLE_ROW, "neurons overflow into the muscle rows"

    for name in {e[1] for e in edges if "BWM" in e[1]}:
        slot = muscle_slot(name)
        brain.names[slot], brain.info[slot] = name, info_bits("muscle", name)

    slot_of = {n: s for s, n in enumerate(brain.names) if n}
    weights = defaultdict(int)
    for source, target, count, kind in edges:
        source = neuron_name(source)
        target = target if "BWM" in target else neuron_name(target)
        if source not in kinds or target not in slot_of:
            continue
        sign = -1 if kind == "chemical" and source in gaba else 1
        weights[slot_of[source], slot_of[target]] += sign * int(count)

    for (source, target), w in sorted(weights.items()):
        if w:
            brain.out[source].append(
                (target, max(WEIGHT_MIN, min(WEIGHT_MAX, w))))

    assert sum(map(len, brain.out)) <= MAX_SYNAPSES
    assert not TOUCH & FOOD, "a cell may not get both stimuli"
    return brain
