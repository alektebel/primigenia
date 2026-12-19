# ALPHA-4 editor pass: result

## Handoff (kept current)
- Order: 1, 3, 2, 5, 4. Worktree `/home/diego/Desarrollo/cpore-wt/alpha-editor-pass`, branch `game/alpha-editor-pass`.
- Build: `make godot` already run in this worktree (godot/bin, godot/.godot exist, untracked).
- Evidence script: `godot/studio/tests/editor_pass_evidence.gd -- <out> <tag>` (see header for the xvfb command). Checks: `godot/studio/tests/test_editor_pass.gd` (wired into `make godot-studio-test`).
- Item 1 DONE (see below). Items 3, 2, 5, 4: not started.

## 1. Spine as one body line
- `creature_view_real.gd`: `spine_curve()` (Catmull-Rom through every node, node k is sample k*TUBE_STEPS exactly), `spine_tube_mesh()` (one 10-sided tapered tube), cylinders removed; node pips 11 px -> 6 px radius (picking unchanged, it does not use SPHERE_PX).
- Stills (same camera, seed Merodeador): `docs/evidence/alpha/editor/spine-hover-{before,after}.jpg`, `spine-node-hot-{before,after}.jpg`. After is clearly better: one smooth yellow line with small pips instead of big balls joined by straight sticks. The seed's spine is only gently curved, so the curve is subtle on it.
- Checks: 38 in `test_editor_pass.gd` (curve through all nodes, rings centred on nodes, still true after moving a node and rebuilding, pips small).
