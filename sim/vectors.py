"""Generate repeatable packets and integer reference outputs for the RTL bench."""
import random
import sys
from pathlib import Path


def pack(values, width):
    mask = (1 << width) - 1
    return sum((value & mask) << (width * i) for i, value in enumerate(values))


def reference(x, rows, biases, shift, relu):
    outputs = []
    for weights, bias in zip(rows, biases):
        total = bias + sum(a * b for a, b in zip(x, weights))
        signed = ((total + 2**31) % 2**32) - 2**31
        divisor = 2**shift
        magnitude, remainder = divmod(abs(signed), divisor)
        magnitude += 2 * remainder >= divisor
        rounded = -magnitude if signed < 0 else magnitude
        outputs.append(max(0 if relu else -128, min(127, rounded)))
    return outputs


def packets(rng):
    yield [0], [[0]]*4, [-2**31, 2**31-1, -1, 1], 31, False
    yield [0], [[0]]*4, [-255, -1, 1, 255], 1, False
    yield [-128], [[-128], [127], [0], [1]], [2**31-1, -2**31, -9, 0], 0, False
    yield [127, -128], [[127, -128], [-128, 127], [0, 0], [0, 1]], [0]*4, 0, True
    for _ in range(252):
        size = rng.choice([1, 2, 3, 7, 16, 31, 64, 129])
        x = [rng.randint(-128, 127) for _ in range(size)]
        rows = [[rng.randint(-128, 127) for _ in x] for _ in range(4)]
        biases = [rng.randint(-32768, 32767) for _ in rows]
        yield x, rows, biases, rng.randrange(16), rng.choice([True, False])
    # Three matched workload shapes. Use exact sparsity, independent of seed.
    for zero_count in (0, 32, 48):
        for _ in range(32):
            x = [rng.choice([-1, 1])*rng.randint(1, 127) for _ in range(64)]
            for i in rng.sample(range(64), zero_count):
                x[i] = 0
            rows = [[rng.choice([-1, 1])*rng.randint(1, 127) for _ in x] for _ in range(4)]
            yield x, rows, [0]*4, 9, True


def generate(seed, path):
    with path.open("w") as stream:
        for x, rows, biases, shift, relu in packets(random.Random(seed)):
            y = reference(x, rows, biases, shift, relu)
            print(len(x), shift, int(relu), f"{pack(biases,32):032x}", f"{pack(y,8):08x}", file=stream)
            for a, weights in zip(x, zip(*rows)):
                print(f"{a & 255:02x}", f"{pack(weights,8):08x}", file=stream)


if __name__ == "__main__":
    generate(int(sys.argv[1]), Path(sys.argv[2]))
