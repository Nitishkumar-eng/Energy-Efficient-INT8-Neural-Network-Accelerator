# Verification and switching activity

[Reproducible GitHub Actions run](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/runs/48378422246) · [Testbench](../sim/tb.sv) · [Vector generator](../sim/vectors.py)

## Hardware inference

[Passing network simulation and synthesis](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/runs/48381363094) · [Network testbench](../sim/tb_network.sv) · [Captured VCD](waveforms/inference.vcd)

The controller completed 337 inferences with 11 cycles from accepted input to registered output valid. One model runs the 81-point absolute-value grid with zero padding. Sixteen additional models each run 16 random feature vectors using seed 2027. The bench compares hidden and final bytes with Python, pauses configuration, resets during computation and stalls the output for up to three cycles. These checks are separate from the standalone tile regression below.

Run `make network` to generate `build/network.log`, `build/network-synth.log` and `build/network.json`. Both synthesis targets run Yosys structural checks. To recreate the plots, run `make waves` followed by `python3 sim/render.py`. The figures omit model loading and use the first grid sample.

## What changed when inputs became sparse?

| Zero activations | Enabled lane operations / candidate operations | Baseline bit flips | Isolated bit flips | Reduction |
|---|---:|---:|---:|---:|
| 0% | 24576 / 24576 | 196180 | 196180 | 0.00% |
| 50% | 12288 / 24576 | 173166 | 98798 | 42.95% |
| 75% | 6144 / 24576 | 141905 | 49359 | 65.22% |

Each row combines seeds 17, 101 and 2027. Each seed uses 32 vectors of 64 activations and four output lanes per sparsity level. All benchmark weights are nonzero. Each vector contains exactly 0, 32 or 48 zero activations. Both cores consume identical inputs within each comparison. The dense control checks that isolation has no effect on operand activity when all products are useful.

The bench starts both sets of operand registers at zero before each group. After each accepted beat, it counts the changed bits in the four registered activation/weight pairs (64 bits) relative to the preceding sample. It excludes reset transitions and idle cycles. The reported reduction is one minus the ratio of summed isolated transitions to summed baseline transitions. The seed-17 waveform replay is excluded from the aggregate.

This metric describes switching at the RTL multiplier inputs. It excludes clock distribution, memories, control logic, internal glitches and the cost of zero detection. Sparsity suppresses updates while retaining the cycle schedule. A mapped power study would need a cell library, timing constraints, representative workloads and activity annotation.

## Functional regression

| Check | Pass condition |
|---|---|
| Python reference | 352 four-output packets per seed match exactly, giving 1,056 packets and 4,224 checked output bytes across the three runs. |
| Arithmetic boundaries | Signed extrema, INT32 wraparound, ties away from zero, clipping, shifts 0 and 31, and ReLU agree with the integer model. |
| Control | Reset cancels a partial packet and a blocked output. Consecutive packets with different scale and bias produce the expected values. |
| Backpressure | Held output stays stable for at least 384 stalled cycles per run in aggregate. Baseline and isolated handshakes agree. |
| Network | All 81 distinct points in a 9 × 9 grid return the two correct absolute-value scores. The same grid runs for each seed. |
| Activity | Every group exercises 8,192 candidate MACs per seed. Enabled counts are 8,192, 4,096 and 2,048 respectively. Both sparse cases reduce operand transitions. |

## Generic synthesis

Yosys 0.52 synthesized the default four-lane design into 6,899 generic cells. The build runs `check -assert` and saves a JSON netlist and synthesis log. The cell count depends on the tool version and mapping. The synthesis target is generic logic, with no FPGA part, standard-cell area or timing constraint assumed.

## Reproduce

Run `make all`. Inspect the three `build/run-*.log` files for ACTIVITY and PASS rows and `build/synthesis.log` for the cell breakdown. Run `make waves` to replay seed 17 in GTKWave. In the GitHub Actions run, download **accelerator-results** for the same files.
