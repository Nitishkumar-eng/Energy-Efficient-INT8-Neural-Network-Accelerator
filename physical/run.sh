#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
image=${ORFS_IMAGE:-openroad/orfs@sha256:f9aecc32b6c4557b4744998ac249704057c9962327a0437b569736573cb001a3}
mkdir -p build
docker pull "$image"
docker image inspect "$image" --format '{{index .RepoDigests 0}}' | tee build/image.txt
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e QT_QPA_PLATFORM=offscreen \
    -v "$PWD:/project:ro" -v "$PWD/build:/work" \
    -w /OpenROAD-flow-scripts/flow "$image" \
    make DESIGN_CONFIG=/project/physical/config.mk WORK_HOME=/work NUM_CORES=2 all
out=build/results/nangate45/int8_accel/base
for ext in gds def v sdc; do test -s "$out/6_final.$ext"; done
sha256sum "$out/6_final.gds" | tee build/gds.sha256
test -s "$out/6_final.spef"
docker run --rm -v "$PWD/build:/work" "$image" cat /OpenROAD-flow-scripts/flow/platforms/nangate45/lib/NangateOpenCellLibrary_typical.lib >build/gates.lib
yosys -ql build/models.log -p 'read_liberty -ignore_miss_func -ignore_miss_dir -ignore_miss_data_latch build/gates.lib; write_verilog -noattr build/gates.v'
iverilog -g2012 -s tb -o build/gate build/gates.v "$out/6_final.v" physical/traffic.sv
vvp build/gate
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/project:ro" -v "$PWD/build:/work" \
    "$image" /OpenROAD-flow-scripts/tools/install/OpenROAD/bin/openroad -exit -no_init -threads 2 /project/physical/measure.tcl | tee build/measured.log
