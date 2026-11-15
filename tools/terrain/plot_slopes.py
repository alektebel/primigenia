#!/usr/bin/env python3
"""Plot seed 42's measured v2/v3 slope distributions (requires matplotlib)."""
import json
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

root = Path('docs/evidence/terrain/v3')
before = json.loads((root / 'metrics-v2-seed42.json').read_text())[0]
after = next(row for row in json.loads((root / 'metrics.json').read_text())
             if row['seed'] == 42 and row['kind'] == 'eroded')
fig, ax = plt.subplots(figsize=(10, 5), constrained_layout=True)
for row, label, colour, offset in [(before, 'v2', '#9d5943', -.95), (after, 'v3', '#3c725b', .95)]:
    hist = row['slope_histogram_5deg']
    total = sum(hist)
    ax.bar([2.5+5*i+offset for i in range(18)], [100*v/total for v in hist],
           width=1.9, label=label, color=colour)
ax.axvline(45, color='#555555', linestyle='--', linewidth=1)
ax.set(xlabel='Slope (degrees, central differences)', ylabel='Share of all land (%)',
       title='Seed 42 · N=1024 · same 3.6 km square', xlim=(0, 90))
ax.set_xticks(range(0, 91, 10))
ax.grid(axis='y', alpha=.2)
ax.set_axisbelow(True)
ax.legend(frameon=False)
fig.savefig(root.parent / 'slopes-v3.png', dpi=180)
print(root.parent / 'slopes-v3.png')
