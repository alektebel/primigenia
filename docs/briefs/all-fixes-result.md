# ED-2 and PART-2 integration

Branch `integrate/all-fixes`, starting at `20b4ddef` with main already included. The player should be able to shape the creature and put an eye where they point. The acceptance checks here are a 2 cm maximum eye mount error, identical old head coordinates, matching jaw motion and the unchanged first-quest hash. Owner review remains open.

## What changed

- The skull weld reshapes the end cap and adds muzzle rings beyond the old pole. Projecting the ray hit onto the nearest spine segment lost that extension. In `creature.gd`, the welded cap and extra stations now share the old head-end interval through t = 1. The source of positions and normals is the indexed body geometry that `_weld_mouth` produces. `anchor` interpolates the actual triangle. `creature_view_real.gd` passes the ray's face index to `weld_pick`, which inverts that triangle with barycentric coordinates. The original projection remains for the rest of the body. The skull builds first on the original cap even when an eye precedes the mouth in the genome. Rebuilding clears the weld state.
- The reduced eyes revealed a second problem. A mirrored pair had one screen box. At zoom 4 the two eye boxes were about 78 and 69 pixels wide and their combined centre missed both meshes. At smaller scales the combined width could also disable padding. The view now ranks and pads each copy separately and returns the original part index. The picking test aims at both actual eyes and the nest removal test verifies the press starts an eye drag. The arrow, exact hit, padded hit and vertebra priority in `_pick` stays intact.
- `_close_chain` adjusts spine nodes. The visual proportion rules read local radius and clamp drawing sizes on a copy. Neither overwrites the other's inputs. The studio builds separate nodes. Only the game cache merges rigid surfaces within attachment and animation frames. Its key now includes both mouth switches so tests and tools switching looks cannot reuse stale geometry. The jaw remains an independent hook. No action, spine, proportion, genome or C changes were needed.
- The studio target previously reported 909 checks despite missing `TestIsolation` and `CporeWorld` under the studio subdirectory. That skipped storage and UI checks. The target now builds the extension and uses the full project and correct parts table, yielding 944 checks in that script. Added the weld test to the target and supplied Dummy audio where missing.

## Regression measurements

`godot/studio/tests/test_weld.gd` runs both paths and restores the incoming setting. With the switch off it compares SHA-256 digests of the packed Vector3 bytes from the original implementation at 11 t values from .90 through 1.00 and three angles (0 and ±1.4) per creature. All 132 positions matched.

With the switch on it casts against the built body mesh at the top, both sides and just inside the last ring, adds an eye through the editor model and rebuilds with the new eye first. It checks the signed pick round trip within 1 mm and the exact t = 1 anchor against the last vertex within 0.1 mm. All 16 eye roots were within 2 cm of the hit, including the rig's intentional 15 mm socket inset.

| Body | Worst eye root distance |
|---|---:|
| Starter E | 15.010 mm |
| Espinodo | 14.994 mm |
| Garfio | 15.041 mm |
| Merodeador | 15.002 mm |

The action harness drives the old starter mouth and sends the same pose through `ActionRig.apply_parts` on a cached welded clone. Every jaw rotation matched across 240 frames per action at 60 Hz. Peak openings above rest were 0.585 rad for bite, 0.3825 for eat and 0.40205 for sing. All returned to 0.06 rad after combat or feeding ended and the action settled.

## Runs

Godot 4.7.2, headless, Dummy audio, software GL enforced. The shared godot-cpp tree was read-only, so the build used a local copy under `build/godot-cpp` via `GODOT_CPP`. Logs are local under `build/all/`. `godot/creature/exemplars.gd` keeps `NEW_MOUTH := false`. Only debug builds read `CPORE_NEW_MOUTH=1` in `_static_init`. Use 0 or leave it unset for the default.

| make target | Off | On |
|---|---:|---:|
| godot-test | 4,848 | 4,880 |
| godot-studio-test | 56,577 + 45 web files | 56,577 + 45 web files |
| godot-nest-edit-test | 20 + 16 | 20 + 16 |
| godot-editor-exit-test | 37 + 10 + 62 + 88 exit requests | 37 + 10 + 62 + 83 exit requests |
| godot-play-test | 251 | 251 |
| godot-first-quest-e2e | 27 × 2 | 27 × 2 |
| proof | 13 stages | 13 stages |

All 14 requested runs exited zero with no failed assertions or script errors in the final suite logs. Both first-quest runs and their replays ended at tick 7398 with hash `842cb0e89089d1c4`. The editor stress test sent 60,276 inputs over 450 sessions off and 60,293 over 442 sessions on. The worst exit took four Esc presses in both modes.

I also ran `studio/tests/test_interaction.gd` separately. The off run initially missed the spine fade threshold after 40 frames under concurrent load. It passed 202/202 on an isolated rerun without edits. The on run passed 202/202 first time.

Studio breakdown per run is 944 studio, 300 editor pass, 807 weld, 54,000 spine, 43 picking, 425 budget and 58 bar names. The original Merodeador probe measured 0.017 m worst pick error with the weld on, previously 0.320 m. That older test uses the creature transform, which includes the ground offset. The new test compares in the view's mesh space.

Both proofs reached 4,546 editor states and 33,539 transitions, with 185 editor-state and 62 skip checks. The deliberately broken rules failed as expected. I separately repeated the save/continue stage sequentially because the proof processes share a scratch directory. All 11 save points continued in each mode.

## Limits

No manual play, GPU, screenshots, release build or visual judgement of seams or jaw appearance. The placement probes cover the four named rest meshes and the jaw comparison uses Starter E with scripted actions. The byte comparison covers the sampled coordinates on this Godot build. No exhaustive sweep of edited shapes, animated deformation, alternate looks or detail tiers. Godot logged sandbox socket denials during import, resource warnings on shutdown and existing engine diagnostics in M0 (including out-of-tree actor transforms and the corrupt cache test). No owner gate was marked passed. Changes are uncommitted in this worktree.
