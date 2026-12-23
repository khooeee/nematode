# Worm data

Both files come unchanged from OpenWorm's [c302](https://github.com/openworm/c302) project (MIT licence), folder `c302/data/`.

- `herm_full_edgelist.csv` — every synapse in the adult hermaphrodite, from Cook et al. 2019, *Whole-animal connectomes of both Caenorhabditis elegans sexes*, Nature 571. One row per source, target, and type (`chemical` or `electrical`, the latter being gap junctions), with the synapse count as its weight. Fetched at c302 commit `49acae1`.
- `owmeta_cache.json` — the 302 neurons with their types (sensory, interneuron, motor) and neurotransmitters, exported from owmeta. Used to colour neurons and to make GABA neurons inhibitory. Fetched at c302 commit `3a233d5`.

`tools/build_brain.py` turns these into the chip's memory files.
