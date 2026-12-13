# INT8 compute tile comparison

| Metric | Baseline | Operand isolation | Change |
|---|---:|---:|---:|
| Cell area (µm²) | 7642.18000 | 7824.12400 | +2.38% |
| Setup period estimate (ns) | 5.27954 | 5.12161 | -2.99% |
| Setup frequency estimate (MHz) | 189.41044 | 195.25110 | +3.08% |
| Setup slack (ns) | 4.72046 | 4.87839 | +3.35% |
| Internal (mW) | 0.90443 | 0.88664 | -1.97% |
| Net switching (mW) | 0.16796 | 0.16878 | +0.49% |
| Leakage (mW) | 0.16353 | 0.16650 | +1.81% |
| Total (mW) | 1.23593 | 1.22192 | -1.13% |
| Energy per clock (pJ) | 12.35928 | 12.21920 | -1.13% |

## Multiplier input transitions

| Zero MAC fraction | Baseline | Operand isolation | Change |
|---|---:|---:|---:|
| 0% | 196180 | 196180 | +0.00% |
| 50% | 173166 | 98798 | -42.95% |
| 75% | 141905 | 49359 | -65.22% |

## Conditions

Four lanes, ISOLATE=0 versus 1, Nangate45 typical at 1.10 V and 25 °C. Both use an ideal 100 MHz clock, 200 ps I/O budgets, 50 ps input slew and 5 fF output loads. The period estimate subtracts worst setup slack from 10 ns for the mapped design. Power uses propagated vectorless input activity of 0.10 transitions per cycle and 50% duty. Energy is total power divided by 100 MHz. These pre-layout estimates exclude extracted wires, clock distribution, SRAM, wrapper and routing. Small changes can vary with synthesis.

The separate RTL transition counts sum seeds 17, 101 and 2027 over 24,576 candidate MACs per group. They describe operand activity only. They do not establish workload-specific whole-chip power savings.

Run `make ppa` with GNU Make, Icarus, Python 3, curl, Yosys/ABC, sha256sum and OpenSTA (sta). The script checks the downloaded Liberty file by SHA-256. See build/ppa for the mapped netlists, critical paths and power breakdowns.

Yosys 0.52 (git sha1 fee39a3284c90249e1d9684cf6944ffbbcbb8f90) · OpenSTA 2.0.17 GITDIR-NOT Copyright (c) 2019, Parallax Software, Inc.
