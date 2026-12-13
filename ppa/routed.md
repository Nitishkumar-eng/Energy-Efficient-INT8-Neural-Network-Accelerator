# Post-route timing and power of the four-lane INT8 tile

Both variants met the 10 ns clock constraint. **Operand isolation increased estimated total power by 3.51%** for this workload. The baseline is the lower-power choice for this trace.

| Metric | Baseline | Isolated |
|---|---:|---:|
| Reported design area (µm²) | 11,410 | 11,369 |
| Final detailed routing violations | 0 | 0 |
| Setup slack (ns) | +6.7374 | +6.7202 |
| Hold slack (ns) | +0.0093 | +0.0080 |
| Internal (mW) | 0.372669 | 0.384304 |
| Switching (mW) | 0.192843 | 0.209433 |
| Leakage (mW) | 0.237471 | 0.237453 |
| Total (mW) | 0.802983 | 0.831189 |
| Pins with VCD activity | 27,956 | 27,047 |
| Unannotated pins | 2 | 2 |
| Checked packets | 256 | 256 |

[Baseline report](routed-baseline.txt) · [Isolated report](routed-isolated.txt) · [Baseline CI](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/runs/49162642923) · [Isolated CI](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/runs/49162031841)

## What changed

The [pre-layout experiment](results.md) estimated a 1.13% reduction with vectorless activity. A separate RTL counter measured transitions only at multiplier inputs. In the routed comparison internal power rose by about 11.6 µW and net switching by 16.6 µW, while leakage barely changed. The aggregate report cannot identify which gates caused the increase. Additional control logic and routed capacitance are candidates for a per-instance investigation.

## Reproduce

Run the [baseline workflow](../.github/workflows/baseline.yml) and [isolated workflow](../.github/workflows/layout.yml) in separate clean checkouts. Each uses [the same pinned physical flow](../physical/run.sh). Only the baseline changes the ISOLATE default to 0 before synthesis. Both produce GDSII, simulate the final gate netlist, check every output and export the VCD. The linked text excerpts retain report units of watts.

The [stimulus](../physical/traffic.sv) sends four beats per packet with one activation of 4 and three zeros. All lanes get identical varying weights. Bias is zero, shift is two, ReLU is disabled and the output is always ready. Activity recording begins after reset. This is deterministic sparse traffic separate from the Iris test.

[OpenROAD](../physical/measure.tcl) reads the final database, SDC and extracted SPEF, propagates clocks and annotates tb/dut from zero-delay gate simulation. The Nangate45 typical corner uses 1.1 V and 25 °C. Hold margin is only 8 ps on the isolated tile. These single-corner estimates exclude delay-dependent glitches and do not establish silicon power, multi-corner signoff or whole-SoC timing.
