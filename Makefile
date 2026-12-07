IVERILOG ?= iverilog
VVP ?= vvp
GTKWAVE ?= gtkwave
PYTHON ?= python3
RISCV_PREFIX ?= riscv64-unknown-elf-
RTL := $(wildcard rtl/*.v)
IVFLAGS := -g2005 -Wall
CORE_FIXTURE := tb/core_fixture.v
BOARD := fpga/basys3/basys3_top.v

.PHONY: test core traps board wave view firmware traces

test: core traps board

core: build/tb_core
	$(VVP) $< +image=tb/programs/isa.mem +trace=tb/programs/isa.trace
	$(VVP) $< +image=tb/programs/pipeline.mem +trace=tb/programs/pipeline.trace +hazards

traps: build/tb_traps
	$(VVP) $<

board: build/tb_basys3
	$(VVP) $<

wave: build/tb_core
	$(VVP) $< +image=tb/programs/pipeline.mem +trace=tb/programs/pipeline.trace +hazards +vcd

view: wave
	$(GTKWAVE) build/pipeline.vcd tb/pipeline.gtkw

build:
	mkdir -p $@

build/tb_core: $(RTL) $(CORE_FIXTURE) tb/tb_core.v | build
	$(IVERILOG) $(IVFLAGS) -s tb_core -o $@ $^

build/tb_traps: $(RTL) $(CORE_FIXTURE) tb/tb_traps.v | build
	$(IVERILOG) $(IVFLAGS) -s tb_traps -o $@ $^

build/tb_basys3: $(RTL) $(BOARD) tb/tb_basys3.v | build
	$(IVERILOG) $(IVFLAGS) -s tb_basys3 -o $@ $^

firmware:
	$(PYTHON) tools/build_images.py --prefix $(RISCV_PREFIX) firmware/demo.S tb/programs/isa.S tb/programs/pipeline.S

traces:
	$(PYTHON) tools/make_trace.py tb/programs/isa.mem tb/programs/pipeline.mem
