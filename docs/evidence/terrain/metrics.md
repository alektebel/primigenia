# Terrain version 3: evidence and unresolved acceptance

Measured 2026-11-15 at N=1024, with a 3.6 km square and the six prescribed seeds.
**This candidate is incomplete. `make terrain-test` fails the strict drainage gate.**
W12, the slope-distribution checks, paired shape improvements and native/WASM parity pass.
No owner approval or visual W15 acceptance is claimed.

Pictures: [v2/v3 shape sheet](shape-v3.png), [before/after slope histogram](slopes-v3.png).
Raw data: [six-seed measurements](v3/metrics.json), [v2 seed 42](v3/metrics-v2-seed42.json),
[parity](v3/parity.json), [browser](v3/browser.json), [verification](v3/verification.json).

## Measurement definitions

The drainage measurements retain the v2 definitions and the **8,000 m²** channel threshold.
Only land above sea level is a channel. Directions are the generator’s routed receivers.

- **Rb:** Horton regression of log Strahler segment counts against stream order; target 3–5.
- **Hack h:** OLS of log longest divide-to-outlet length against log basin area at independent outlets; target .5–.6. No nested junction samples enter the acceptance fit.
- **Valley depth:** channel height subtracted from mean ground on a 75 m circle, averaged over channel cells.
- **Divide sharpness:** mean symmetric fall 10 m to both sides of drainage divides, choosing the strongest of four axes; non-crests contribute zero. Same channel-segment labeling and distances as v2.
- **Low-belt median:** central-difference slope in degrees for land strictly between 42 and 192 m (reference valley floor plus 0–150 m); required 12–30°.
- **Cliff share:** fraction of all land with slope above 45°; required 8–25%.
- **High cliffs:** fraction of those cliffs above 192 m; required at least 60%.
- The histogram uses 5° bins over all land, normalized by land-cell count.

Analytic-plane tests cover slope units and normalization. Synthetic acceptance tests reject
out-of-range Rb/Hack and slope results. The loose v2 tolerances (Rb ±.5, h ±.05)
have been removed. Failures still write the complete raw JSON for diagnosis.

## Six-seed results

| Seed | Rb | Hack h | Valley depth, base → eroded (m) | Divide sharpness, base → eroded |
|---|---:|---:|---:|---:|
| 1 | 6.2583 | 0.4745 | 8.35 → 13.78 | 0.1504 → 0.2931 |
| 7 | 3.9969 | 0.4713 | 8.62 → 13.46 | 0.0966 → 0.3045 |
| 42 | 6.2075 | 0.4571 | 7.63 → 12.51 | 0.1195 → 0.2630 |
| 99 | 6.4299 | 0.4614 | 9.21 → 12.16 | 0.1127 → 0.2721 |
| 1234 | 3.9991 | 0.4725 | 9.67 → 13.93 | 0.1486 → 0.3036 |
| 31337 | 6.2481 | 0.4683 | 8.18 → 13.62 | 0.1310 → 0.2721 |

Both shape measures improve on every seed, with positive margins. Their absolute values
are lower than v2’s because slopes are gentler. Drainage is a regression: **all six Hack
fits miss .5, and seeds 1, 42, 99 and 31337 miss Rb 5.** The first failing gate is seed 1,
Rb 6.2583. The test remains red; the version bump does not signify acceptance.

| Seed | Low median ° | Land >45° | Cliffs above 192 m | Flat start cells | Peak m |
|---|---:|---:|---:|---:|---:|
| 1 | 27.14 | 17.39% | 67.04% | 97.76% | 576.15 |
| 7 | 27.28 | 18.37% | 68.91% | 97.23% | 611.04 |
| 42 | 26.00 | 14.69% | 65.95% | 97.18% | 581.48 |
| 99 | 27.04 | 17.76% | 65.33% | 98.01% | 507.47 |
| 1234 | 27.71 | 17.63% | 70.65% | 96.79% | 560.04 |
| 31337 | 25.97 | 16.50% | 68.48% | 96.01% | 571.23 |

All six pass the slope gate and the connected W12 guarantees: ≥90% of cells within
90 m of the centre below 10°; lake bottom below 30 m and a held depth of at least 10 m;
a connected start-to-sea path below start+5 m; with that gap blocked, no escape below
100 m but an escape below 300 m; and peaks above the strengthened 440 m test bound.
The weakest peak is 507.47 m, 107.47 m above W12’s original 400 m requirement.

## Before and after

For seed 42, v2’s low-belt median is **47.72°**, its cliff share **49.91%** and its high-cliff
fraction **29.92%**. V3 changes those to **26.00°**, **14.69%** and **65.95%**. The before
metrics use the original v2 dump, not the v3 base. The accompanying histogram uses the
same resolution, slope operator and land mask definition.

The shape sheet has four rows: v2 seed 42, then v3 seeds 42, 1 and 7. Columns are the
fixed oblique view, eye height 2.2 m above the valley floor, and top hillshade with drainage.
All rows use the current lab’s same cameras and shading; v2 is rebuilt into a separate
ignored WASM directory. [Browser metadata](v3/browser.json) records versions, hashes,
errors and timing. Four page loads produced 12 terrain views plus two lab smoke images.
The prescribed Chromium executable reports SwiftShader; the browser closed successfully.

## What remains visibly weak

- Lower approaches are gentler and mountain axes form longer ridges, but steep upper faces still read as smooth or fluted from the valley. Rock-strength bands are present in the model; they do not yet make consistently clear ledges.
- Cirque and trough geometry is a proxy, and several bowls remain too subtle or too low to read as high glacial headwalls.
- Mouth cones and the low moraine/stream relief exist, but fans are modest and the floor remains visually sparse. Distinct small boulder bumps were not added.
- Seeded massif counts and axes remove fixed seven-slot repetition, but the central valley and connecting envelope still impose a visible radial framework.
- Snow depends on slope and aspect; very steep faces retain little snow. Neither snow rendering nor the views establish full alpine-style acceptance.

## Tuning lessons

Further trials were rejected; [their measured summaries](v3/rejected-trials.json)
are separate from the committed candidate’s evidence. Restricting the broad
apron to the inner range recovered Hack .519–.534 on seeds 1/42/99, but their
low-belt medians returned to about 42–43° and cliffs covered about 48–49% of
land. A final height compression reduced those slopes, but attempts to retain
the cols and peaks either left too many low cliffs or made eroded divide
sharpness worse than base. Stronger fine incision alone did not recover Hack.
These trials were reverted; their temporary parameters are not the defaults.
The main unresolved issue is organizing drainage on the final gentle landform,
without remapping away the coarse erosion or steepening the coastal hills.

## Engineering checks and timing

`make test` and `make wasm-test` pass. `build/terrain_test --heavy` independently passes
all six W12 and slope checks. `make terrain-test` exits 2 because its metrics prerequisite
fails; its final heavy-test recipe therefore does not run in that invocation.

Native/WASM parity covers all six seeds at N=256, seeds 1 and 42 at N=1024, and all three
N=32 golden fixtures. The latest recorded N=1024 WASM times are 4.77 and 4.74 s, below
the 10 s bound. Browser observations are 4.66–5.05 s for the three v3 maps. These are
single observations under normal load, not a benchmark distribution.

Native smoke coverage is **98.90% of 819 terrain lines**, **98.85% of branches executed**,
and **91.19% taken at least once** ([gcov output](v3/coverage.txt)). Full six-seed ASan/UBSan
results are recorded in [verification.json](v3/verification.json). No old v2 coverage or
performance result is represented as a new run.

## Reproduce

```sh
nice -n 10 make test
nice -n 10 build/terrain_test --heavy
source ~/emsdk/emsdk_env.sh
nice -n 10 make terrain-test   # expected failure: strict Rb/Hack acceptance
nice -n 10 make wasm-test
# After starting the repository-root HTTP server on port 8031:
NODE_PATH=/home/diego/Desarrollo/cpore-wt/_agent/node_modules \
  nice -n 10 node tools/terrain/capture.cjs --no-base
nice -n 10 python3 tools/terrain/sheet.py
# Copy the generated metrics/parity JSON into v3/ before plotting:
UV_PYTHON_DOWNLOADS=never nice -n 10 uv run --no-project --python /usr/bin/python3 \
  --with matplotlib python tools/terrain/plot_slopes.py
```

The earlier [v2 raw measurements](metrics.json), [pooled sensitivity fit](metrics-pooled.json),
[phase-A measurements](metrics-phase-a.json) and [v2 sheet](shape-v2.png) remain unchanged.
Game/world integration, cache, loading story, islets, caves and other biomes are outside this work.
