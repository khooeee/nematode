# Build a design for the Tang Nano 9K and load it.
#   make            build rtl/$(TOP).v into build/$(TOP).fs
#   make load       send it to the board (lost on power-off)
#   make flash      write it to the board's flash (survives power-off)
#   make test       run every tb/<module>_tb.v against rtl/<module>.v

TOP    ?= blink
TOOLS  ?= $(HOME)/oss-cad-suite/bin
DEVICE := GW1NR-LV9QN88PC6/I5
FAMILY := GW1N-9C
BOARD  := tangnano9k

SRC   := $(wildcard rtl/*.v)
TESTS := $(patsubst tb/%.v,build/%.vvp,$(wildcard tb/*_tb.v))

all: build/$(TOP).fs

build/$(TOP).json: $(SRC)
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

build/%_tb.vvp: tb/%_tb.v rtl/%.v
	@mkdir -p build
	$(TOOLS)/iverilog -o $@ $^

clean:
	rm -rf build

.PHONY: all load flash test clean
