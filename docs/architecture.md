# Architecture and integration

The accelerator computes a tile of output neurons for a fully connected layer. For a weight matrix with four rows and K columns, present one column and the corresponding activation on each accepted input edge. Larger layers use consecutive tiles, replaying the activation vector for each tile. Zero-pad unused output rows and ignore those result lanes.

## Interface

| Signal | Contract |
|---|---|
| clk, rst_n | Rising-edge clock and synchronous active-low reset. Reset discards partial packets and queued results. |
| in_valid, in_ready | An input transfers when both are high. Hold valid and payload stable while stalled. Gaps between accepted beats are legal. |
| activation | One signed two's-complement byte, shared by all lanes. |
| weights | One signed byte per lane. Lane zero occupies bits 7 through 0. |
| bias | One signed 32-bit initial sum per lane, sampled on the first accepted beat. |
| shift, relu | Common right shift from 0 through 31 and an optional negative clamp. Both are captured with bias. |
| in_last | Ends the current vector on an accepted beat. A one-beat packet asserts it immediately. |
| result, out_valid, out_ready | A packed INT8 output tile transfers when both handshake signals are high. Lane zero occupies the low byte. |

## Arithmetic

Each accepted beat registers a lane's signed 8-bit operands. The next edge accumulates their signed 16-bit product in a signed 32-bit sum. Addition wraps modulo 2³². The first term uses the captured bias and the final term enters the quantizer directly.

For an accumulator of −5 and a right shift of 1, the scaled result is −2.5. Rounding ties away from zero produces −3. ReLU changes that to zero when enabled. Positive overflow clamps to 127 and negative overflow clamps to −128. The 33-bit intermediate handles the magnitude of the most negative INT32 value. Quantization uses a symmetric zero point of zero and power-of-two rescaling.

## Timing

With no stalls, a K-element packet accepted on edges 0 through K−1 produces a registered valid result just after edge K. The earliest output handshake occurs on edge K+1. The next packet can begin on edge K. The accumulator consumes the previous input stage while the operand registers capture the next beat.

When a result is blocked, both stages freeze. One beat of the following packet can already be in the input stage. Holding the pipeline preserves that beat and its configuration. No separate start pulse is required.

## Switching reduction

Each lane compares both operands with zero. An inactive lane holds its operand registers and bypasses the stale product using its registered enable. A first beat still loads the bias, and a final beat still generates a result. For a baseline, set `ISOLATE=0` to load both operand registers on every accepted beat. Both variants use the same clock and interface.

The default four-lane configuration can accept four candidate MACs per input cycle. At least one activation byte and four weight bytes must be supplied per accepted beat. There is no on-chip weight store or DMA in this core. The host supplies the columns and schedules successive layers.

## Worked network

The [testbench](../sim/tb.sv) implements a hand-set 2 → 4 → 2 network. It forms the hidden vector `ReLU(x, -x, y, -y)`, then uses two rows of weights to add the first pair and the second pair. The two scores are `|x|` and `|y|`. Comparing them identifies the dominant axis, including ties. With input (−3, 2), the hidden layer returns (0, 3, 2, 0) and the output scores are (3, 2). The test iterates both input coordinates from −4 to 4. This deterministic example checks layer composition without training dependencies.
