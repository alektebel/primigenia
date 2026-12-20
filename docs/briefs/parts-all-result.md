# PARTS-all: the twelve redone parts, integrated and audited

Decision A246. Branch `art/parts-all` (worktree `cpore-wt/parts-all`), from main `claude/v0.1-restore` c4cdf7e1. Not merged into main, not pushed.

## Handoff
- Done: merged `origin/art/parts-exemplars` and `origin/art/parts-valley-ab`; integration fixes; `leg_sprinter` redesigned (3 forms); evidence; Blender review file; suites; costs.
- Review file (local, git-ignored): `/home/diego/Desarrollo/cpore-wt/parts-all/build/parts-review/all.blend`. Open it in Blender yourself; I did not open it on a display. Collection "PARTS" is a 12 x 4 grid (old, A, B, C, each labelled, solid vertex-colour shading, camera framed on the grid). Collection "SPECIES" (before and after, 10 bodies, exported from the game's generated meshes, to the right of the grid, outside the camera frame) is in the same file. Rebuild: `tools/blender-mcp/parts_all.py` (header lists the Godot exports it needs).
- Nothing running. Temporary worktree `cpore-wt/parts-all-base` (main tip, used for the "before" shots and baselines) can be removed with `git worktree remove`.

## Merge
Both merges `--no-ff`. Conflicts in `creature.gd` (skin-projection part list) and `creature_parts.gd` (dispatch): kept every part of both branches. `art/parts-valley-ab` had re-enabled the PART-1 mouth for `fauces` (it branched before the audit fix); I restored the guard.
**What the game draws for `fauces`: the OLD mouth.** `Exemplars.NEW_MOUTH := false` (`exemplars.gd`); `creature_parts.gd` calls `Exemplars.mouth` only `if type == "fauces" and level > 0 and Exemplars.NEW_MOUTH`, and the skin projection of `fauces` in `creature.gd` has the same guard. Only the proof tools set the flag (so the sheets can still show the rejected mouth). Confirmed in the renders: Espinodo, Garfio, Merodeador keep the old jaw.

## Fixes (look only; no sim number, part id, cost, anchor rule or genome format touched)
| Fault from the audits | Fix | Result |
|---|---|---|
| Rondo's eye nearly hidden; thin heads got pea-sized eyes | `Exemplars.eye`: radius = clamp(.61 x mount radius x size^.72, min(.75 x old eye, .8 x head), 1.25 x old eye). Old eye was .2 x size | Every species' eye is a clear coloured eye in the close-ups. At game distance (11.8 m, 1920 px crops) Espinodo, Garfio, Acechalunas show their eye colour, Rondo's reads as a dark dot |
| Horn only reads from the side | sweep plane rolled by `HORN_SPLAY` .55 rad about the horn axis, so the tip leans outward | Espinodo's horns form a V from ahead, Garfio's curl outward (front views) |
| `romo` a small cap (size from head width) | boss size = geometric mean of the mount-radius size and the old muzzle footprint (.46 x size), capped at 1.5 x the mount size; shield tinted toward the animal's skin and dark horn instead of ivory | Rondo head 0.32 m -> about 0.45 m (old 0.66). Still a big boss; see verdicts |
| `tail_hammer` wider than the hips on thin bodies | plates squeezed sideways so half-width <= .8 x the body's widest radius | thin body: narrower than the leg stance from behind |
| New parts cost too much on animals with many copies (Espinodo 8 spines x 2 sides) | `Creature._crowd`: when a creature has more than 3 instances of one part type, each is built at the low-detail level (radial bodies count every fold copy) | see Costs |
| `leg_sprinter` unchanged from the old part | redesigned, below | |

### `leg_sprinter` redesign (`godot/creature/leg_sprinter.gd`)
Recipe of `parts-exemplars.md`: raised hock with a heel spur, long slim bowed cannon bone sloping to a low knuckle, small toe set, pale tendons (extensor along the cannon, Achilles to the spur), calf relief kept, soles clamped to y = 0, seeded wear. Three forms by biology seed: **A ostrich** (Struthio camelus: two toes, blunt nail on the long one), **B pronghorn** (Antilocapra americana: two dark hooves, dewclaws), **C cheetah** (Acinonyx jubatus: four toes, short blunt claws, raised dewclaw). Whole leg 2,132 / 2,184 / 2,386 triangles high, 736 / 790 / 782 low (budget 2,500 / 800), sole minimum 0.0 in every form. `tools/sprinter_cost.gd` measures it. No species carries this leg.

## Verdict per part
| Part | Verdict | Why |
|---|---|---|
| `ojo` eye | ship as is | clear improvement; socket and lids read; now visible at all sizes. Merodeador's eye is still under the hump; pattern jump around the socket on thick bodies remains |
| `pata` grip claw | ship as is | best of the set; spread toes, ringed claws, pads. At game distance the claws are not resolved |
| `cuerno` horn | ship as is | splay fixed the head-on read; small on the tiny starter |
| `fauces` mouth | **rejected, not drawn.** needs redo (skull lot) | reads as a cartoon smile |
| `pua` spine | ship as is, one note | banded quills are high contrast: Espinodo and the radials look busy at game distance; the follicle collar is good |
| `tail_spike` | ship as is | knob is a flat terracotta ball that ignores body colour |
| `placa` plate | ship as is | no valley species carries it |
| `cresta` crest | ship as is | web faint on the starter |
| `romo` boss | **needs shape work** | now a proper boss, but reads as a smooth nut/helmet on the head; pale-to-skin colour break and the zigzag pattern seam at the head cap (shared pipeline, `_body_coords` freezes at the pole) remain |
| `jaw_nipper` | **needs shape work** | skin dome dominates, teeth not visible, dark labrum bar reads as sunglasses head-on; Acechalunas' mouth is smaller than before |
| `tail_hammer` | ship as a base, polish later | width fixed; surface is pale and lumpy, black scute clump, hard step plate/core |
| `leg_sprinter` | ship as is (new) | three clearly different feet; the cannon and heel read only in close-ups; no species uses it |

## Species table (which new parts each valley species wears)
| Species | New parts on it | Verdict at close range | At game distance |
|---|---|---|---|
| Rondo | romo, ojo, cresta, 2 pata | boss + eye + feet all changed, eye visible | boss reads, eye a dark dot |
| Zanco | none (pico, stalk eye, zanca) | unchanged | unchanged |
| Espinodo | ojo, cuerno, 8 pua, 2 pata, tail_hammer, old fauces | clearly richer; horns V from ahead | striped spines dominate; eye orange visible |
| Garfio | ojo, cresta, cuerno, tail_spike, 2 pata, old fauces | good | eye visible, horn small |
| Acechalunas | jaw_nipper, ojo, 2 cresta, tail_spike, 2 pata | eye strong; nipper is weaker than the old mouth (needs shape work) | eye visible |
| Babosa | cresta, 2 pata (rest old parts) | feet changed | not distinguishable |
| Brujula | romo (its underside mouth, not visible from above), 3 pua x fold | spines busy | tiny |
| Corona | romo (underside), 1 pua x fold | as above | tiny |
| Hatchling (starter) | ojo, 2 pata, old pico | eye and feet changed | small |
| Merodeador (player) | ojo, cuerno, 3 pua, 2 pata, old fauces | eye hidden under hump (unchanged); horn/púas changed | |
Coloso still has no body. The white blobs under Acechalunas and Babosa are the existing lure lights, present on main.

## Costs (triangles / mesh draws per animal, before shadows; `tools/species_cost.gd`; csv in `docs/evidence/parts-all/cost/`)
Main has no low tier for these parts (its low tier equals its high tier), so the low "before" column equals the high one.
| species | high tris before → after | high draws | low tris before → after | low draws |
|---|---|---|---|---|
| rondo | 25,998 → 23,362 | 62 → 90 | 25,998 → 10,996 | 62 → 90 |
| zanco | 20,570 → 20,570 | 56 → 56 | 20,570 → 20,570 | 56 → 56 |
| espinodo | 30,468 → 35,306 | 102 → 182 | 30,468 → 21,574 | 102 → 182 |
| garfio | 35,314 → 36,393 | 101 → 132 | 35,314 → 21,453 | 101 → 132 |
| acechalunas | 31,258 → 29,268 | 77 → 107 | 31,258 → 13,986 | 77 → 107 |
| babosa | 34,382 → 33,512 | 76 → 97 | 34,382 → 26,336 | 76 → 97 |
| brujula | 15,250 → 21,433 | 30 → 61 | 15,250 → 19,849 | 30 → 61 |
| corona | 15,924 → 19,302 | 11 → 36 | 15,924 → 17,718 | 11 → 36 |
| hatchling | 20,088 → 16,176 | 49 → 73 | 20,088 → 7,420 | 49 → 73 |
| merodeador | 25,622 → 31,698 | 84 → 124 | 25,622 → 13,805 | 84 → 124 |
| **eight valley species** | **209,164 → 219,146 (+5 %)** | **515 → 761 (+48 %)** | **209,164 → 152,482 (-27 %)** | **515 → 761** |

**A frame with all eight species got heavier at the high tier** by 5 % in triangles (before the crowd rule it was +31 %) and by **48 % in draw calls**, because the new parts are built from several materials (a spine is 5 draws, was 1). At the low tier it is 27 % lighter in triangles but has the same extra draws. Draw calls are the open cost; merging a part's pieces by material would be the next step. Per-part budgets all hold (2,500 / 800); the sprinter figures are above.

## Suites (software GL, this branch, run after the last code change except as noted)
- `make godot-test`: 4,805 checks, 0 failures.
- `make godot-studio-test`: 909 / 0; editor pass 300 / 0; web validator 36 files, 0 failures (standalone `test_studio.gd` still cannot compile `test_isolation.gd` / `CporeWorld`, as on main).
- `make godot-nest-edit-test`: 20 / 0. `make godot-editor-exit-test`: 37 / 0 and 10 / 0. `make godot-play-test`: 251 / 0. `make godot-alpha-release-test`: 32 / 0.
- `make godot-first-quest-e2e`: 27 / 0, replay equal, **tick 7398, hash 842cb0e89089d1c4, identical to main's tip** (measured on main first).
- `make godot-actions-test`: 555 checks, 2 failures (Zancuda spit 25.2 rad/s < 25; Garfio charge chain joint -0.043 under the ground), **the same two fail on main's tip**, so not caused by this branch.
- Because the machine runs `make -o godot` here (the shared godot-cpp generation breaks when two builds run at once), I copied main's built extension (`core/` and `godot/extension` are identical to main: `git diff` empty).
- No existing assertion was changed.

## Evidence (`docs/evidence/parts-all/`, all software GL, JPG)
- `lineup/lineup(_side)-before-after.jpg`: the eight valley species plus hatchling and Merodeador, two rows, same camera and light. **Plainly: at this distance the differences are small; the new spines, horns and Rondo's boss show, the eyes and claws do not.**
- `species/before-after-1.jpg`, `-2.jpg`: head, head side and feet per species, before and after. `species/front-views-after.jpg`: head-on views (horns, eyes).
- `parts/<part>-sheet.jpg` (old + A, B, C on the starter body), `parts/all-parts-1/2.jpg`, `parts/<part>-bodies.jpg` (old/new on starter, thick, thin), `parts/blender-board.jpg` (CPU render of the review file).
- `nest/nest-editor-palette-and-body.jpg` (+ single shots): the creator (same Control as the nest editor) with the new parts in the palette thumbnails and on the body. It is the studio UI, not the in-game nest scene (the full game under software GL timed out at 10 min).
- `valley/valley-game-distance-before-after.jpg`, `valley/eyes-at-game-distance-crops.jpg`, full 1920 shots. A preview stage at the game's distance (11.8 m); `game-window-valley.jpg` is the real game window (old build of the eye, shows the camera only).

## What I did not verify
Colour, gloss, wetness and feel (software GL); animation (blink, nipper bite, claws, hammer swing, bending quills); seams under bone deformation; the full in-game nest scene and wild-group shots with the final code; the Blender file on a display (I reopened it headless: 70 collections, 2,034 objects, no external files); low-tier looks beyond the part sheets; Merodeador's eye; whether Rondo's boss pleases the owner.

## How to rebuild
Godot tools in `godot/creature/tools/`: `parts_all_shots.gd` (lineup, front, valley), `species_audit.gd`, `part_proof.gd` / `valley_b_proof.gd` (sheets, `blender` pass), `studio_shot.gd`, `species_cost.gd`, `species_export.gd`, `sprinter_cost.gd`, `part_sizes.gd`. Blender: `tools/blender-mcp/parts_all.py`.
