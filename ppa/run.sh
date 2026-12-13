#!/bin/sh
set -eu
mkdir -p build/ppa
lib=build/ppa/typ.lib
if [ ! -s "$lib" ]; then
    curl -fsSL https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/master/flow/platforms/nangate45/lib/NangateOpenCellLibrary_typical.lib -o "$lib"
fi
echo "8d540a4d4cf6d09d27c87ad067857a9c0c2eeb023ab7a56e058cd3113db4e9b1  $lib" | sha256sum -c -
for mode in 0 1; do
    export mode
    base=build/ppa/$mode
    yosys -ql "$base.map" -p "read_verilog -sv rtl/int8_accel.sv; chparam -set ISOLATE $mode int8_accel; synth -top int8_accel -noabc; dfflibmap -liberty $lib; abc -liberty $lib; clean -purge; splitnets; stat -liberty $lib; write_verilog -simple-lhs -noattr -noexpr -nohex -nodec $base.v"
    sta -no_init -exit ppa/analyze.tcl >"$base.sta" 2>&1
    if grep -i '^Error' "$base.sta"; then exit 1; fi
done
python3 ppa/report.py
