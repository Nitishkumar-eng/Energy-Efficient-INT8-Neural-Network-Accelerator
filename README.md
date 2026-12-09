# Energy-Efficient INT8 Neural Network Accelerator

[![RTL regression and synthesis](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/workflows/rtl.yml/badge.svg)](https://github.com/Nitishkumar-eng/Energy-Efficient-INT8-Neural-Network-Accelerator/actions/workflows/rtl.yml)

A streaming SystemVerilog core computes four dense-layer outputs in parallel. Each lane holds its multiplier inputs when a weight or activation is zero. The regression compares the optimized core with an always-loading baseline on identical inputs and checks both against a Python integer model.

[Architecture and interface](docs/architecture.md) · [Verification and activity measurements](docs/results.md) · [RTL](rtl/int8_accel.sv)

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

The regression checks 1,056 four-output packets against Python and runs an end-to-end 2 → 4 → 2 network on 81 distinct input pairs. [See the test conditions and synthesis report](docs/results.md).

## Run locally

On Ubuntu, install Python 3, Make, Icarus Verilog and Yosys. GTKWave is optional.

```bash
sudo apt-get install python3 make iverilog yosys
make all
make waves
gtkwave build/accelerator.vcd
```

Run `make test SEEDS=17` for a single regression. The [Python model](sim/vectors.py) generates the vectors, and the [SystemVerilog testbench](sim/tb.sv) checks each output, tests pipeline stalls and runs a two-layer example. The default seeds are 17, 101 and 2027. GitHub Actions saves the logs, waveform and synthesized JSON netlist in the **accelerator-results** artifact.

## Reading the waveform

Inspect `in_valid`, `in_ready`, `activation`, `weights`, `dut.enabled`, `dut.x_reg`, `dut.w_reg`, `in_last`, `out_valid`, `out_ready` and `result`. Compare an inactive lane against the same lane under `baseline`. A zero activation holds all four optimized operand pairs. A zero weight holds just its own lane.

## Design scope

The datapath supports variable-length vectors, signed INT32 bias, rounded right shifts and saturating INT8 output. It processes one input column per unstalled cycle. A host streams weights and schedules layers. The benchmark measures RTL switching on multiplier inputs. Device power, energy per inference and maximum clock frequency require a physical target and implementation flow.
