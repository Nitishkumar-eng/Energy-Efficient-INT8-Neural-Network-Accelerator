"""Compare identical corners, clocks and boundary conditions."""
from pathlib import Path
import re
from subprocess import check_output

base = Path('build/ppa')
rows = []
for mode in [0,1]:
    net = (base/f'{mode}.map').read_text()
    sta = (base/f'{mode}.sta').read_text()
    assert 'Error:' not in sta
    area = float(re.search(r'Chip area for module .*: ([.0-9]+)',net)[1])
    slack = float(re.search(r'([-+.0-9]+)\s+slack \(',sta)[1])
    power = next(x for x in sta.splitlines() if x.startswith('Total ')).split()
    internal,switch,leak,total = [float(v)*1000 for v in power[1:5]]
    rows.append([area,10-slack,1000/(10-slack),slack,internal,switch,leak,total,10*total])
names = ['Cell area (µm²)', 'Setup period estimate (ns)', 'Setup frequency estimate (MHz)',
         'Setup slack (ns)', 'Internal (mW)', 'Net switching (mW)', 'Leakage (mW)',
         'Total (mW)', 'Energy per clock (pJ)']
out=['# INT8 compute tile comparison','',
     '| Metric | Baseline | Operand isolation | Change |','|---|---:|---:|---:|']
for name,a,b in zip(names,*rows):
    out.append(f'| {name} | {a:.5f} | {b:.5f} | {(b/a-1):+.2%} |')
out += ['', '## Multiplier input transitions', '',
        '| Zero MAC fraction | Baseline | Operand isolation | Change |','|---|---:|---:|---:|']
for group in range(3):
    sums = [0,0]
    for seed in [17,101,2027]:
        data = Path(f'build/run-{seed}.log').read_text()
        assert 'PASS seed=' in data
        match = re.search(fr'group={group} .*base=(\d+) isolated=(\d+)',data)
        sums = [a+int(b) for a,b in zip(sums,match.groups())]
    a,b=sums
    out.append(f'| {[0,50,75][group]}% | {a} | {b} | {(b/a-1):+.2%} |')
out += ['', '## Conditions', '',
    'Four lanes, ISOLATE=0 versus 1, Nangate45 typical at 1.10 V and 25 °C. '
    'Both use an ideal 100 MHz clock, 200 ps I/O budgets, 50 ps input slew and 5 fF output loads. '
    'The period estimate subtracts worst setup slack from 10 ns for the mapped design. '
    'Power uses propagated vectorless input activity of 0.10 transitions per cycle and 50% duty. '
    'Energy is total power divided by 100 MHz. These pre-layout estimates exclude extracted wires, '
    'clock distribution, SRAM, wrapper and routing. Small changes can vary with synthesis.','',
    'The separate RTL transition counts sum seeds 17, 101 and 2027 over 24,576 candidate MACs per group. '
    'They describe operand activity only. They do not establish workload-specific whole-chip power savings.','',
    'Run `make ppa` with GNU Make, Icarus, Python 3, curl, Yosys/ABC, sha256sum and OpenSTA (sta). '
    'The script checks the downloaded Liberty file by SHA-256. See build/ppa for the mapped netlists, '
    'critical paths and power breakdowns.', '', check_output(['yosys','-V'],text=True).strip()+' · '+sta.splitlines()[0]]
report='\n'.join(out)+'\n'
(base/'results.md').write_text(report)
print(report)
