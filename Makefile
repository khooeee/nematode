# Build a design for the Tang Nano 9K and load it.
#   make            build rtl/$(TOP).v into build/$(TOP).fs
#   make load       send it to the board (lost on power-off)
#   make flash      write it to the board's flash (survives power-off)
#   make test       run every tb/<name>_tb.v (each checks itself)
#
# The brain's wiring is generated from data/ by tools/build_brain.py; the
# tests' expected results come from the Python models in tools/.

TOP    ?= blink
TOOLS  ?= $(HOME)/oss-cad-suite/bin
DEVICE := GW1NR-LV9QN88PC6/I5
FAMILY := GW1N-9C
BOARD  := tangnano9k
PYTHON ?= python3

SRC   := $(wildcard rtl/*.v)
TESTS := $(patsubst tb/%.v,build/%.vvp,$(wildcard tb/*_tb.v))
BRAIN := build/brain/info.hex
MODEL := build/brain/expected.hex
BODY  := build/body/body_in.hex
BRAIN_SRC := tools/brain_data.py $(wildcard data/*.csv data/*.json)

all: build/$(TOP).fs

build/$(TOP).json: $(SRC) $(BRAIN)
	@mkdir -p build
	$(TOOLS)/yosys -q -p "read_verilog $(SRC); synth_gowin -top $(TOP) -json $@"

build/$(TOP).pnr.json: build/$(TOP).json $(BOARD).cst
	$(TOOLS)/nextpnr-himbaechel -q --json $< --write $@ \
		--device $(DEVICE) --vopt family=$(FAMILY) --vopt cst=$(BOARD).cst

build/$(TOP).fs: build/$(TOP).pnr.json
	$(TOOLS)/gowin_pack -d $(FAMILY) -o $@ $<

load: build/$(TOP).fs
	$(TOOLS)/openFPGALoader -b $(BOARD) $<

flash: build/$(TOP).fs
	$(TOOLS)/openFPGALoader -b $(BOARD) -f $<

test: $(TESTS)
	@for t in $^; do $(TOOLS)/vvp -n $$t || exit 1; done

build/%_tb.vvp: tb/%_tb.v $(SRC) $(BRAIN) $(MODEL) $(BODY)
	$(TOOLS)/iverilog -s $*_tb -o $@ $< $(SRC)

# Writes info.hex, first.hex and synapses.hex together.
$(BRAIN): tools/build_brain.py $(BRAIN_SRC)
	$(PYTHON) tools/build_brain.py build/brain

$(MODEL): tools/brain_model.py $(BRAIN_SRC)
	@mkdir -p build/brain
	$(PYTHON) tools/brain_model.py $@

# Writes body_in.hex, body_out.hex and frames.hex together.
$(BODY): tools/worm_sim.py tools/body_model.py tools/brain_model.py tools/build_brain.py $(BRAIN_SRC)
	$(PYTHON) tools/worm_sim.py build/body

clean:
	rm -rf build

.PHONY: all load flash test clean
