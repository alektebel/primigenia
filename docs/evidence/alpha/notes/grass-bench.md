# Grass density trial (note 155023, ALPHA-6)

`settings.grass` 252000 (today) against 400000 (the brief's value). Tool: `godot/devtools/tools/alpha_bench.gd` with the new `grass=N` argument (and `shots=DIR` for stills). Software GL (llvmpipe), 640x360, 3 s per spot, `xvfb-run`, `nice 10`. The machine was loaded by other agents (load average 16 in round 1, 27 in round 2), and at about 0.4 fps each spot is only 1 to 2 frames: **the frame times are indicative only, not a measure**. The primitive counts are exact. No RTX number exists (GPU is the owner's).

| spot | 252000: fps (round 1, round 2) | triangles | 400000: fps (round 1, round 2) | triangles |
|---|---|---|---|---|
| nest | 0.21, 0.28 | 2068k | 0.28, 0.04 | 2513k |
| valley-grass | 0.42, 0.36 | 1835k | 0.41, 0.08 | 2281k |
| pass | 0.60, 0.41 | 2069k | 0.55, 0.22 | 2515k |
| ledge | 0.48, 0.21 | 3066k | 0.42, 0.12 | 3510k |
| befriend-nest | 0.48, 0.33 | 2680k | 0.42, 0.20 | 3139k |
| raider-nest | 0.44, 0.06 | 3221k | 0.39, 0.16 | 3532k |

- Cost, exact: +310k to +460k triangles per frame depending on the spot (grass 0.76 M to 1.2 M in total, the rest is culled), which is +10 % to +24 % of the frame's primitives. Draw calls unchanged (one MultiMesh).
- Cost, measured but noisy: round 1 (lower load) mean 0.438 fps against 0.412 fps, about -6 %; round 2 (load 27) is not usable.
- Look (`grass-252k-vs-400k.jpg`, same camera, software GL self-lit tier): no visible difference; both are already a lush carpet. The owner's screenshots (Forward+ lit tier, sparse dark blades) are another look that software GL cannot reproduce, so whether 400000 helps there is not answered.
- Decision: **default left at 252000.** Not a free change (+10 to +24 % triangles for no difference I can show). To try it on the RTX: set `grass=400000` under `[game]` in `~/.local/share/primigenia/settings.cfg`, or cheaper, raise only the near share (`grass.gd` splits 52000 far / 200000 near).
