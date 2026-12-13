SEEDS ?= 17 101 2027
.PHONY: all test synth waves
all: test synth network
.PHONY: network

build:
	mkdir -p build

build/sim: rtl/int8_accel.sv sim/tb.sv | build
	iverilog -g2012 -Wall -s tb -o $@ $^

test: build/sim
	@set -e; for seed in $(SEEDS); do \
		python3 sim/vectors.py $$seed build/vectors.txt; \
		vvp build/sim +seed=$$seed > build/run-$$seed.log || { cat build/run-$$seed.log; exit 1; }; \
		cat build/run-$$seed.log; \
		grep -q '^PASS ' build/run-$$seed.log; \
	done

waves: build/sim build/network
	python3 sim/network.py
	vvp build/network +demo
	python3 sim/vectors.py 17 build/vectors.txt
	vvp build/sim +seed=17 +waves

synth: | build
	yosys -ql build/synthesis.log -p 'read_verilog -sv rtl/int8_accel.sv; synth -top int8_accel; check -assert; stat; write_json build/netlist.json'
	tail -35 build/synthesis.log

build/network: rtl/int8_accel.sv rtl/int8_network.sv sim/tb_network.sv | build
	iverilog -g2012 -Wall -s tb_network -o $@ $^

network: build/network
	python3 sim/network.py
	vvp build/network > build/network.log || { cat build/network.log; exit 1; }
	cat build/network.log
	grep -q '^PASS network' build/network.log
	yosys -ql build/network-synth.log -p 'read_verilog -sv rtl/int8_accel.sv rtl/int8_network.sv; synth -top int8_network; check -assert; stat; write_json build/network.json'

.PHONY: ppa
ppa:
	$(MAKE) test SEEDS="17 101 2027"
	sh ppa/run.sh
