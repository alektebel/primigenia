# FOS-1 · Fossil finds

The first quest points to three tall neural spines on an articulated backbone. The quill-wounds clue gets an exposed rib cage. Other fossil deposits contain a coiled shell, and old carcasses alternate between a toothed skull with a lower jaw and a three-digit claw. The stage exposes kind, clue and id before inspection. The awarded part is determined in C at inspection time. Each marker keeps its original seeded yaw, and the mesh follows the local ground slope under the upright label.

## Asset checks

1. **Turn it around.** The [comparison sheet](../evidence/look/fossils/comparison.jpg) pairs the old and new geometry for the same five find ids at four azimuths. Each pair uses the same scale, ground plane and 34° elevation. The old markers come from the parent implementation, including its extra quest spikes. The coiled shell has an expanding whorl, the ribs wrap down into the ground, and the skull's open cheek arches separate the crown from the jaw.
2. **Inspect the parts.** Each mesh has two named surfaces, Stone and Bone. Stone carries the fractured bedding and its exposed layers. Bone carries the anatomy. Both use shared, rough, vertex-coloured materials. The three quest spines grow out of the vertebrae.
3. **On the island.** The evidence driver opens Star massif seed 1 through Play and checks each actual marker against its cached mesh. All five ids were present at low, medium and high quality. The five terrain studies use those find positions, visual terrain heights, mesh transforms, the project's meadow textures and a 5 m camera at 30°. Mesa llvmpipe rendered the studies and the comparison sheet. The studies use simplified ground shading. Native framebuffer capture was blocked because Xvfb could not create its local display socket. Grass occlusion, native lighting and the final low/medium/high visual comparison still need a graphical run.
4. **Reopen from files.** A fresh headless Godot process rebuilds the five models from `fossil_models.gd`. Repeated finds resolve to the same ArrayMesh resource. The builder needs no asset imports, textures or random state.
5. **Cost.** Counts below come from the completed Godot meshes. Each uses one mesh instance, two surfaces and zero fossil texture bytes. The two draws are geometry submissions per colour pass. Shadow passes and the pre-existing interaction label have separate costs.

| Form | Seed 1 find | Triangles | Colour-pass draws |
|---|---:|---:|---:|
| [Coiled shell](../evidence/look/fossils/shell-terrain.jpg) | 3002 | 1,326 | 2 |
| [Rib cage](../evidence/look/fossils/ribs-terrain.jpg) | 3001 | 856 | 2 |
| [Quest spine](../evidence/look/fossils/spine-terrain.jpg) | 3000 | 1,184 | 2 |
| [Skull and jaw](../evidence/look/fossils/skull-terrain.jpg) | 3003 | 776 | 2 |
| [Clawed limb](../evidence/look/fossils/claw-terrain.jpg) | 3005 | 612 | 2 |

## Native capture

With the extension built, the evidence driver frames the five finds in daylight and saves the viewport as JPG. The last argument accepts `low`, `medium` or `high`. Use a separate output directory for each tier.

```sh
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 60 godot --headless --audio-driver Dummy \
  --path godot --check-only --script res://game/tests/fossil_evidence.gd
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a godot \
  --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot \
  --script res://game/tests/fossil_evidence.gd -- "$PWD/build/fossil-captures/medium" medium
```

## Verification

- All three new or changed GDScripts passed `--check-only`.
- The focused spined-fossil interaction passed 7/7 checks in Godot with the C world. A viewport E press started inspection of find 3000, the marker was visible on tick 19, and tick 20 hid it and unlocked `espinas_dorsales`. The first-quest E2E has a separate dig-bed step.
- Owner comparison in tracker FOS-1 is pending.

## Verification by Sonnet (2026-12-12)

**Audit of fef45695: within the brief.** Mesh building only; no gameplay change (positions, label height, `_tick` visibility, E handling untouched); model choice is a pure function of clue, kind and id (`form_for`), no random state; meshes cached per form; `part_nodes.gd` change is confined to `_find_marker` plus one preload and the removal of the old quest-spike block in `setup` (the spikes now live in the spine mesh). Budgets met (612 to 1,326 triangles, 2 surfaces). The marker keeps the same `{mesh, label}` record, so hide-on-inspect still works.

**Defect fixed.** In the real island render the bone surface clipped to pure white under full sun (`d4c3a0` vertex colour, not "weathered", no form visible). Bone vertex colour is now scaled by 0.68 (`gain` in `fossil_models.gd`); stone is unchanged. Shapes and geometry untouched.

**Checks.** `--check-only` passed on `fossil_models.gd`, `part_nodes.gd`, `fossil_evidence.gd`. Extension built (`make godot`).
- `make godot-test`: failed, M0 tests 4269 checks, 3 failures. All three are `test_first_loop.gd` "W13 generation + maps <= 10s" (got 16.8 s, 15.0 s, 12.2 s). That is terrain generation time on a loaded machine (other Godot windows and agents open), unrelated to fossil meshes. Not re-run on the parent; the other suites in the target did not report failures.
- `make godot-first-quest-e2e`: failed, task 1 passes, then "task 2 a creature of another species is a friend" never completes (12,061 ticks), so tasks 3 and 4 (dig, fossil bed gives wing_vane) are never reached. **The identical four FAIL lines occur with the parent `part_nodes.gd` restored** (run in this worktree), so this failure is not caused by the fossil change. The fossil-bed step of the e2e is therefore still unverified here; the Codex 7/7 focused spined-fossil interaction check is the only evidence for it.

**Island stills** (software GL, Xvfb, real island, seed 1, 5 m, 30 degrees, noon), in `docs/evidence/look/fossils/`: `island-{spine,ribs,shell,skull,claw}-medium.jpg`, `island-spine-low.jpg`, `island-spine-high.jpg`.
- Spine: reads clearly at that distance; three tall spines over a row of vertebrae on a pale slab. Grass blades pass in front of the lowest vertebrae but do not hide it. Low and high look the same apart from grass density; high adds a few tufts.
- Ribs: reads as a rib cage; it is the one under fog haze and bone is pale grey-white there; grass partly covers the base of the ribs.
- Shell: the whorl reads as a coil on a slab, small but clear; a skull is also in frame behind it.
- Skull: in the capture a large dark green terrain block from the capture camera position covers most of the frame and the skull is half hidden. That is the camera sitting by a terrain chunk edge/LOD wall in this framing, not the fossil; the skull's silhouette with eye socket and snout is visible at the edge. The skull is not judged as well as the others and needs a recapture from another bearing.
- Claw: reads as a three-clawed hand/limb; low grass blades overlap the forearm; readable.
- Overall the slabs are sand-coloured and stand out strongly from the meadow; the bone is still bright, so FOS-1 "muted palette" is the owner's call. Fossils are small (about 1.5 m) and only read well inside about 8 m.

**Unverified.** First-quest e2e past task 2 (pre-existing failure); `godot-test` timing failures on the parent; skull still unobstructed; night lighting; grass occlusion from a walking-height gameplay camera (stills are from the evidence camera); real GPU rendering.
