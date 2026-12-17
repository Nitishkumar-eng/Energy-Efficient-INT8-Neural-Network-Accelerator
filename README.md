# ![Energy-Efficient INT8 Neural Network Accelerator · 337 RTL inferences](docs/overview.svg)

[![CI status](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/workflows/rtl.yml/badge.svg?branch=main)](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/workflows/rtl.yml) [![MIT](https://img.shields.io/badge/license-MIT-087f70)](LICENSE)

**[Why did operand isolation increase estimated power on the sparse trace?](ppa/routed.md)**  
[Compute tile](#compute-tile) · [Run locally](#run-locally) · [Engineering portfolio](https://github.com/Nitishkumar-eng)

[The network controller](rtl/int8_network.sv) runs a **4 → 4 → 4** fully connected network in hardware. Load the model once, then send one packed feature vector per inference. The controller reuses one compute tile for both layers and feeds the hidden ReLU result back internally.

A streaming SystemVerilog core computes four dense-layer outputs in parallel. Each lane holds its multiplier inputs when a weight or activation is zero. The regression compares the optimized core with an always-loading baseline on identical inputs and checks both against a Python integer model.

[Architecture and interface](docs/architecture.md) · [Verification and activity measurements](docs/results.md) · [RTL](rtl/int8_accel.sv)

[Waveforms](#output-waveforms) · [Mapped PPA](ppa/results.md) · [Routed PPA](ppa/routed.md) · [Releases](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/releases)

| Verification | Details |
|---|---|
| [Run locally](#run-locally) | `make all` after setup |
| Regression | 1,056 tile packets and 337 network inferences across 17 models. |
| Scope | Power estimates refer to the four-lane tile at the documented activity and process corner. |

## Comparative PPA

[Post-route comparison](ppa/routed.md) · Both tiles met 10 ns. Under identical sparse gate-level traffic, isolation increased estimated power from 0.803 to 0.831 mW (+3.51%).

[Mapped tile comparison](ppa/results.md) · [Baseline timing and power](ppa/0.sta) · [Isolated timing and power](ppa/1.sta)

At the Nangate45 typical corner, operand isolation increased mapped cell area by 2.38%, improved the estimated setup frequency by 3.08% and lowered vectorless power by 1.13%. These estimates cover the four-lane tile at 100 MHz. The sparse RTL activity experiment below measures a different quantity. Run `make ppa` to reproduce both analyses.

## Output waveforms

[Download the Icarus VCD](https://raw.githubusercontent.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/main/docs/waveforms/inference.vcd) · [Simulation run](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/runs/48381363094) · [Rendering script](sim/render.py)

The demo accepts **(−3, 2, 0, 0)** and computes **(0, 3, 2, 0)** in the hidden layer. Only the final **(3, 2, 0, 0)** is valid externally. The result becomes available just after edge 11 and remains stable until the receiver accepts it on edge 15. Each column shows the values immediately before its rising edge.

![Inference through both layers and three cycles of output backpressure](docs/waveforms/inference.svg)

The activation registers show lanes 0 through 3 from left to right. The enable mask uses bit 0 on the right. At edge 3 the activation is zero, so all four lanes retain their previous operands. The registered mask shows the effect at edge 4. Read activation and column only during Hidden and Output.

![Zero activation holds the multiplier input registers](docs/waveforms/isolation.svg)

## Compute tile

```mermaid
flowchart TD
  A[Activation and weight column] --> Z[Per-lane zero detection]
  Z --> R[Enabled operand registers]
  R --> M[Four signed INT8 multipliers]
  Z --> E[Registered enable mask]
  E --> S[INT32 accumulators]
  M --> S
  B[Per-neuron bias] --> S
  S --> Q[Rounding, optional ReLU and saturation]
  Q --> O[Four INT8 outputs]
```

## Measured results

Across three simulation seeds, operand isolation reduced multiplier-input bit transitions by **42.95% at 50% activation sparsity** and **65.22% at 75% sparsity**. The dense control produced identical transition counts. These figures measure switching activity in the operand registers.

The regression checks 1,056 four-output packets against Python and tests the hardware controller on **337 inferences across 17 models**. [See the test conditions and synthesis report](docs/results.md).

## Run locally

On Ubuntu, install Python 3, Make, Icarus Verilog and Yosys. GTKWave is optional.

```bash
sudo apt-get install python3 make iverilog yosys
make all
make waves
python3 sim/render.py
gtkwave build/inference.vcd
```

Run `make test SEEDS=17` for a single regression. The [Python model](sim/vectors.py) generates the vectors, and the [SystemVerilog testbench](sim/tb.sv) checks each output, tests pipeline stalls and runs a two-layer example. The default seeds are 17, 101 and 2027. GitHub Actions saves the logs, waveform and synthesized JSON netlist in the **accelerator-results** artifact.

## Inspecting the full tile trace

Open `build/accelerator.vcd` in GTKWave to compare the two tile variants.

Inspect `in_valid`, `in_ready`, `activation`, `weights`, `dut.enabled`, `dut.x_reg`, `dut.w_reg`, `in_last`, `out_valid`, `out_ready` and `result`. Compare an inactive lane against the same lane under `baseline`. A zero activation holds all four optimized operand pairs. A zero weight holds just its own lane.

## Design scope

The datapath supports variable-length vectors, signed INT32 bias, rounded right shifts and saturating INT8 output. It processes one input column per unstalled cycle. The standalone tile requires a host to stream weights and schedule layers. The network wrapper stores two layers locally and handles scheduling. It supports one inference at a time. The benchmark measures RTL switching on multiplier inputs. Device power, energy per inference and maximum clock frequency require a physical target and implementation flow.
