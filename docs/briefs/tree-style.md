# Brief: tree style A/B/C in the forest lab (owner 2026-11-27, A179)

**Tracker test (new, WL-T1):** "Tree style pick (RTX)". The owner liked the trees, leaves and grass of a painted-style indie game (reference frames: `ref-trees.jpg`, `ref-meadow.jpg` in the worktree root, not to be committed; the video is in `~/Desarrollo/cpore-refs/videos/painted-world-2026-11-27/`). Show the same forest in three tree styles, switchable live, so the owner picks: **A** today's round-2 trees (realistic), **B** painted trees like the reference, **C** middle: B's crown shapes and soft shading with realistic colours and bark.
Pillar 5 (VISION.md). Lab only: `godot/labs/forest_real/`, new files `ts_*.gd`, `shaders/ts_*.gdshader*`. No `godot/game/`, no `core/`.

## What makes the reference trees (build B from these)
1. **Clumped crowns:** each crown is 4-12 blobs (spheres/ellipsoids by species), each blob covered with alpha-cut leaf cards; the outline reads as scalloped clumps, not noise.
2. **Soft crown normals (the key trick):** card normals replaced by the normal of the blob (point - blob centre), blended 70-90 % with the whole-crown normal, so the crown shades like soft balls.
3. **Banded shading:** 2-3 soft bands (wrap diffuse into a ramp): sun side bright yellow-green, shadow side blue-teal, a thin warm rim/translucency at the silhouette against the sun; per-tree hue jitter. Works in both renderers (custom `light()`).
4. **Painted leaf cards:** cluster textures with a crisp painted edge (broadleaf: rounded scallops; pine: needle fans), drawn procedurally into textures at load (no downloads needed).
5. **Species:** tall pines (stacked needle-fan layers on a straight red-brown trunk), broadleaf (clumps on 2-4 big branches), bushes (low blob clusters with bubbly outline).
6. **Trunks:** red-brown, painted bark (vertical stripes, a lit band, dark crevices), few visible branches; no scanned bark in B.
7. **Distance:** strong blue aerial perspective; distant forest dense and small with the same banded colours.
8. **Grass (light touch, already good):** optional B-grass: denser, more saturated, dark root to bright tip gradient, wind waves; toggle only.

## Steps (one commit each when committed by the Sonnet reviewer)
1. Species generator for B (procedural meshes in GDScript, seeded), soft-normal transfer, leaf-card textures.
2. Banded foliage and trunk shader (`ts_foliage.gdshader`, `ts_bark.gdshader`), Forward+ and Compatibility.
3. Style switch: keys T (A/B/C cycle) and G (grass A/B), on-screen label; same tree positions in all styles.
4. Presets: the lab's 1-8 plus two matching the reference framing (eye 0.8 m under pines; aerial over the valley forest).
5. Stills of every preset x style (software GL, JPG, `docs/evidence/tree-style/`), side by side with the reference frames (reference crops only in local evidence, not committed), and draw calls / triangles per style (B must not cost more than A).

## Rules
AGENTS.md machine rules: software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a ... --rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first, kill only pids you recorded, no installs, no pushes, nothing from `cpore-refs` into git. End with the owner's RTX command.
