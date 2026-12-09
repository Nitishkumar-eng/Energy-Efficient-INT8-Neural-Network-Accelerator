"""Render the compact Icarus demo trace at rising-edge setup values."""
from pathlib import Path
from itertools import groupby

dest = Path("docs/waveforms")
dest.mkdir(parents=True, exist_ok=True)
names, values, samples = {}, {}, []
for line in Path("build/inference.vcd").read_text().splitlines():
    line = line.strip()
    if line.startswith("$var"):
        _, _, _, code, name, *_ = line.split()
        names[code] = name
    elif line.startswith("#"):
        # Sample the settled signals immediately before a rising edge.
        before = values.copy()
    elif names and line and line[0] in "01xzBb":
        if line[0] in "bB":
            bits, code = line[1:].split()
        else:
            bits, code = line[0], line[1:]
        name = names[code]
        values[name] = None if set(bits) - set("01") else int(bits, 2)
        if name == "clk" and bits == "1" and before.get("clk") == 0:
            samples.append(before)

assert len(samples) == 16
assert samples[0]["features"] == 0x2fd and samples[6]["scores"] == 0x20300
assert all(s["out_valid"] and s["scores"] == 0x203 for s in samples[12:])
assert samples[-1]["out_ready"]

def draw(file, title, rows, note):
    height = 155 + len(rows)*43
    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="{height}" viewBox="0 0 1200 {height}">',
           f'<title>{title}</title><rect width="100%" height="100%" rx="14" fill="#0c192b"/>']

    def label(x, y, value, color="#dbeafe", size=16, anchor="start"):
        svg.append(f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" '
                   f'font-family="DejaVu Sans, sans-serif" text-anchor="{anchor}">{value}</text>')

    label(25, 39, title, size=25)
    label(1170, 38, "PRE-EDGE SAMPLES   /   10 ns", "#93c5fd", 14, "end")
    label(25, 80, "Rising edge", "#9fb3cf")
    for i in range(16):
        x = 182 + 62*i
        color = "#5eead4" if i in (0,6,15) else "#a8bbd5"
        label(x+31, 80, i, color, 16, "middle")
        svg.append(f'<path d="M{x} 90 V{height-58}" stroke="#253953"/>')

    for k, (name, fmt) in enumerate(rows):
        y = 109 + k*43
        label(25, y+6, name)
        data = [s[name] for s in samples]
        if fmt is None:
            points = []
            for i, bit in enumerate(data):
                x = 182+i*62
                level = y+11-22*bit
                points.extend([f"{x},{level}", f"{x+62},{level}"])
            svg.append(f'<polyline points="{" ".join(points)}" fill="none" stroke="#5eead4" stroke-width="3"/>')
            continue
        x = 182
        for value, group in groupby(data):
            width = 62*len(list(group))
            fill = "#174a57" if value else "#20334e"
            svg.append(f'<rect x="{x+2}" y="{y-16}" width="{width-4}" height="32" rx="6" fill="{fill}"/>')
            label(x+width/2, y+5, fmt(value), "#e2f2ff", 14, "middle")
            x += width
    label(25, height-23, note, "#fcd38b", 17)
    (dest / (file+".svg")).write_text("\n".join(svg+["</svg>"])+"\n")


def lanes(word):
    return " ".join(str(v if v < 128 else v-256)
                    for v in word.to_bytes(4, "little"))


state = ("state", ["Idle", "Hidden", "Drain", "Output", "Wait"].__getitem__)
draw("inference", "01   /   Two-layer inference", [
    ("in_valid", None), ("in_ready", None), state, ("vector_reg", lanes),
    ("tile_valid", None), ("scores", lanes), ("out_valid", None), ("out_ready", None)],
    "0 · Accept (−3, 2, 0, 0)    |    6 · Capture hidden vector    |    12–14 · Stall    |    15 · Transfer (3, 2, 0, 0)")
draw("isolation", "02   /   Multiplier input isolation", [
    state, ("column", str), ("activation", lambda a: a if a < 128 else a-256),
    ("enabled", lambda mask: f"{mask:04b}"), ("operands", lanes)],
    "Edges 3–4   Zero activations disable all lanes. At edge 5 the mask is 0000 and the operand registers still hold −3 −3 2 2.")
