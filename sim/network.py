"""Pack models and independent expected intermediate and final values."""
from pathlib import Path
import random
from vectors import pack, reference


def encode(layer):
    rows, biases, shift = layer
    return [pack(col, 8) for col in zip(*rows)] + [b & 0xffffffff for b in biases] + [shift]


def models():
    hidden = [[1,0,0,0], [-1,0,0,0], [0,1,0,0], [0,-1,0,0]]
    output = [[1,1,0,0], [0,0,1,1], [0]*4, [0]*4]
    grid = [[x,y,0,0] for x in range(-4,5) for y in range(-4,5)]
    grid.remove([-3,2,0,0])
    yield (hidden, [0]*4, 0), (output, [0]*4, 0), [[-3,2,0,0]] + grid
    rng = random.Random(2027)

    def layer():
        rows = [[rng.randint(-128,127) for _ in range(4)] for _ in range(4)]
        return rows, [rng.randint(-5000,5000) for _ in range(4)], rng.randint(5,10)

    for _ in range(16):
        yield layer(), layer(), [[rng.randint(-128,127) for _ in range(4)] for _ in range(16)]


if __name__ == "__main__":
    with Path("build/network.txt").open("w") as stream:
        for first, second, inputs in models():
            print(len(inputs), file=stream)
            for word in encode(first) + encode(second):
                print(f"{word:08x}", file=stream)
            for x in inputs:
                h = reference(x, *first, True)
                y = reference(h, *second, False)
                print(*(f"{pack(v,8):08x}" for v in (x,h,y)), file=stream)
