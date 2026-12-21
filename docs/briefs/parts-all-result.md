# PARTS-all: the twelve redone parts, integrated and audited

Decision A246. Branch `art/parts-all` (worktree `cpore-wt/parts-all`), from main `claude/v0.1-restore` c4cdf7e1. Not merged into main, not pushed.

## Handoff
- Done: merged `origin/art/parts-exemplars` and `origin/art/parts-valley-ab`; integration fixes; `leg_sprinter` redesigned (3 forms); evidence; Blender review file; suites; costs.
- Review file (local, git-ignored): `/home/diego/Desarrollo/cpore-wt/parts-all/build/parts-review/all.blend`. Open it in Blender yourself; I did not open it on a display. Collection "PARTS" is a 12 x 4 grid (old, A, B, C, each labelled, solid vertex-colour shading, camera framed on the grid). Collection "SPECIES" (before and after, 10 bodies, exported from the game's generated meshes, to the right of the grid, outside the camera frame) is in the same file. Rebuild: `tools/blender-mcp/parts_all.py` (header lists the Godot exports it needs).
- Round 3 (below, last section) done: review page `build/parts-review/criaturas/index.html`; nothing running.
- Round 2 (below) done; nothing running. Temporary worktrees to remove with `git worktree remove --force`: `cpore-wt/parts-all-base`, `cpore-wt/turn-base` (main tip 7a6be86b, "before" shots, baselines, each has a copy of godot/bin and godot/.godot) and `cpore-wt/prop-base` (this branch before the proportion heuristic). The turntable page `build/parts-review/turntables/index.html` has the new sections "Especies con la boca nueva" and "Proporciones".
- `Exemplars.NEW_MOUTH` is still `false`: the game draws the old mouth. Flip that ONE constant (`godot/creature/exemplars.gd` line 6) for the planner's test build; see Round 2 for what to expect (one editor-test failure).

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

# Round 2 (2026-12-20)

## What merged
`claude/v0.1-restore` (2c5fa7c2) and `art/parts-mouth-skull` (0fc3fb6c) into `art/parts-all`, both pipelines kept (the skull mouth with its eight looks lives in `fauces.gd`; `Exemplars.NEW_MOUTH` is the one switch and stays `false`, `exemplars.gd` line 6). Conflicts: `creature.gd` (skin-projection part list: the welded mouth is in it only under `NEW_MOUTH`) and `creature_parts.gd` (dispatch). The duplicate `NEW_MOUTH` was removed. Checked: with the switch off the old `fauces` is drawn on Espinodo, Garfio, Merodeador and the starter; with `NEW_MOUTH = true; Fauces.look_override = "<name>"` each of the 8 looks (starter wolf cat croc horse boar rodent bear) builds (`creature/tools/mouth_sheet.gd stats`, and the mouth videos from the skull branch).

## Draw calls (`creature/tools/species_cost.gd`; csv in `docs/evidence/parts-all/cost/`, final run `build/cost-final-*.csv` logs)
Merging is done in `CreatureCache` only (`creature/draw_merge.gd`): the studio, tests and tools still get one node per part (hide/scale/hit test need it). Surfaces with the same material, shadow and layer setting are appended into one mesh per animated frame (body, each bone attachment, each foot, each animated hook); transparent, animated and skinned-through-children meshes are left alone; triangles do not change; both detail tiers.

| 8 valley species (rondo, zanco, espinodo, garfio, acechalunas, babosa, merodeador, hatchling) | triangles | mesh draws |
|---|---|---|
| main (7a6be86b) | 209,164 | 515 |
| this branch before the merge | 219,650 (incl. brujula, corona) | 763 |
| this branch after (high tier) | 219,134 | **381** |
| this branch after (low tier) | 152,758 | **381** |

Per species draws, main -> before -> after (high): rondo 62 -> 90 -> 50, zanco 56 -> 56 -> 39, espinodo 102 -> 182 -> 80, garfio 101 -> 134 -> 55, acechalunas 77 -> 107 -> 60, babosa 76 -> 97 -> 50, brujula 30 -> 61 -> 33, corona 11 -> 36 -> 14, hatchling 49 -> 73 -> 39, merodeador 84 -> 124 -> 57. Triangles per species main -> after (high): rondo 25,998 -> 23,500; zanco 20,570 -> 20,570; espinodo 30,468 -> 35,306; garfio 35,314 -> 36,105; acechalunas 31,258 -> 29,406; babosa 34,382 -> 33,512; hatchling 20,088 -> 16,176; merodeador 25,622 -> 31,698 (brujula 15,250 -> 21,433, corona 15,924 -> 19,302). Each species ends below main's draws except brujula (33 vs 30) and corona (14 vs 11); the 8-species frame is -26 % against main.
"Nothing may look different", measured: the same creature rendered unmerged and then merged in place (shader `breathe` frozen, software GL, 960x540, quarter / side / head views, both tiers): control (same creature twice) = 0 difference.

| creature | largest per-channel difference | pixels that differ (of 518,400) |
|---|---|---|
| starter | 111 (94 at the high tier) | 126-161 |
| Espinodo | 17 | 535-972 |

The differing pixels are the silhouette pixels of claw and tooth tips (float rounding of the premultiplied transforms), see the x8 difference images next to the renders: `docs/evidence/parts-all/draw-merge/`.

## Head-end seams (romo, jaw_nipper)
Cause: the skin domes were separate ellipsoids sitting over the head's end cap; the body's skin projection freezes at the pole, the dome used its own projection, so a crack and a colour break showed. Fix: a collar loft (`Exemplars.head_dome`) whose ring 0 IS the head's last ring (same positions, same normals), a slope-matched extrusion into the dome shape, the old cap collapsed behind it (`Creature._hide_head_cap`), the dome shaded with the body's `smooth_skin` part projection so the pattern is continuous. Only built where the part is at the centred head end with joints on and no welded mouth (`HEAD_JOIN`). Proof: `docs/evidence/parts-all/seams/{romo,jaw_nipper}-{A,B,C}-{skin-flat,normals}.jpg`: each shows old beside new on a thin, the starter and a thick body (skin shaded, flat grey, normals). I looked at romo A/B/C and jaw_nipper A/B/C: the romo crack is gone on all three bodies, the jaw_nipper dome no longer has the ring seam and variant C's cap carries the same pattern as the head. What remains: on the thickest body the normals sheet shows a soft gradient at the join (the head's analytic normals and the dome's geometric normals differ by about 8 degrees at ring 0), not an edge. Creatures that carry neither part render identically (mesh hashes, `creature/tools/mesh_hash.gd`: only Rondo and Acechalunas changed; zanco, espinodo, garfio, babosa, brujula, corona, hatchling, merodeador identical, both tiers).

## The four species (look and scale only; no part added or removed, no sim number; `Exemplars.SPECIES_LOOK` keyed by genome name, so players' creatures are not affected)
Before (main) / current / fixed: `build/species-{main,cur,t}` and the re-rendered turntables `build/parts-review/turntables/species/{rondo,garfio,acechalunas,merodeador}.mp4`, sheets in `docs/evidence/parts-all/turntables/`. Looked at them:
- **Rondo**: the romo is now a horny boss on the brow / nose bridge (smaller, set up on the dome, tinted from the skin); the muzzle, nose and mouth are visible again. Verdict: reads right.
- **Acechalunas**: nipper x2.1 of before, pincers read from the side and the front; eye x1.3 inside the heuristic (it is a night animal). Verdict: reads as a head with jaws; the pincers are still light against the big ears.
- **Garfio**: crest x2.1, dark and straight spikes, no web (the web was what made it look soft). Verdict: height and menace back.
- **Merodeador**: the eye moved up and out of the hump's shadow (x1.15 size, lifted .45 r). Verdict: visible from the side and the quarter view; from straight ahead the horn still covers part of it.

## Mouth look per species (look only; `MouthLooks.BY_NAME` in `creature/mouth_looks.gd`, carried in `bio.mouth`; used only when `NEW_MOUTH` is true)
| creature | carries | look | why |
|---|---|---|---|
| starter e_first (the only starter with `fauces`) and any creature built in the nest | fauces | `starter` | the recommended all-round mouth |
| Espinodo | fauces | `boar` | heavy tusked snout |
| Garfio | fauces | `wolf` | long narrow muzzle for the long thin body |
| Merodeador | fauces | `cat` | short wide jaw for the stalking hunter |
| hatchling, starters a-d, Zanco, Rondo, Acechalunas, Babosa | pico / romo / jaw_nipper / nothing | none | no `fauces` to draw |
`look_name`: part `look` -> `bio.mouth` -> `starter`. The genome part-key whitelist has no `look` key, so the choice is code-side by name (the genome format is untouched).
Head-end conflict rule: when a welded mouth and another head-end part (romo, jaw_nipper) share the head tip, the welded mouth wins and the other part keeps its old unjoined collar (`_weld_part < 0` check). A fauces that is not at the head end (t < .95 or off the midline) gets the new mouth's own collar piece, not the old mouth. The jaw hook is the same node (`meta "jaw"`) driven by the same `ActionRig.apply_parts` (rest .06, bite/eat/sing open it up to .6): rendered closed and open for every fauces creature (`creature/tools/mouth_on_check.gd`, sheets in `docs/evidence/parts-all/proportions/`). Videos: page section "Especies con la boca nueva" (`build/parts-review/turntables/mouthsp/`).

## Proportion heuristic (owner 2026-12-20: eyes too big, skulls too small) - `godot/creature/part_proportions.gd`
Measured first (`creature/tools/proportions.gd`, csv in `docs/evidence/parts-all/proportions/`; the columns are the drawn part's extent over the head diameter at its attach point = 2 x the local ring radius). Cause: eyes were `clamp(radius*.61*size^.72, [.75, 1.25] x (.2*size))`, i.e. the ceiling and floor were an ABSOLUTE eye, so on small heads the clamp (the "75 % of the old size" floor) won: eyes were 54-73 % of the head diameter on the starters and hatchling (bug eyes) and 108 % on Acechalunas, 43 % on Espinodo. The skull was `.55*size` with a soft cap, independent of the head: muzzle width 61-73 % of the head on Espinodo / Merodeador / Garfio (a small snout on a big head).

Rules (all named constants, every one marked as a starting value in the file; the sim never reads them):
- Eye globe diameter = `EYE_FRAC` .30 of the head diameter at head diameter .40, falling as head_d^-.25 (eye size grows slower than body size: allometry, eye axis about mass^.2-.25; hatchlings and thin heads keep a bigger share), the gene size moves it +-10-20 % (`EYE_SIZE_CLAMP` .9-1.2), final share clamped .17-.34, species multiplier on top (`SPECIES_LOOK`).
- Mouth: muzzle width = `MOUTH_WIDTH_FRAC` .90 of the head diameter at the join, the gene size moving it inside .75-.92; its length per width stays the look's own (croc long, cat short). The welded head end follows, so a thin head end widens toward the skull.
- Horns, crests, bosses, nippers, beaks: the gene size is clamped (`SIZE_CLAMP`): cuerno/asta .2-1, cresta .1-.7, romo .3-.9, jaw_nipper .35-.6, pico .15-.7. Everything else was already scaled from the local ring radius (feet from the leg's own thickness).
- Replaced / removed: the eye's `clamp(..., minf(.75*old, .8*radius), 1.25*old)` and its `old := .2*size` (exemplars.gd `eye`), the skull's `r = .55*size` with the `r > radius` soft cap (fauces.gd `build`), nothing else. The old (switch-off) `fauces` mouth is NOT touched: it is the mouth being replaced.

Ratio table (drawn extent / head diameter; width w, height h, length l; before -> after; switch off, from `ratios-before.csv` / `ratios-after.csv`):
| creature | part | w before -> after | h | l |
|---|---|---|---|---|
| Rondo | eye | .54 -> .39 | .51 -> .37 | .44 -> .32 |
| Espinodo | eye | .43 -> .34 | .40 -> .33 | .35 -> .28 |
| Garfio | eye | .59 -> .39 | .56 -> .37 | .49 -> .32 |
| Acechalunas | eye | 1.08 -> .46 (then x1.3 look) | 1.02 -> .44 | .89 -> .38 |
| Merodeador | eye | .71 -> .43 | .68 -> .41 | .59 -> .36 |
| hatchling | eye | .49 -> .41 | .46 -> .38 | .40 -> .33 |
| starters a, b, c, d | eye | .66 / .63 / .73 / .62 -> .44 / .45 / .46 / .43 | .62 / .60 / .69 / .58 -> .42 / .43 / .44 / .41 | |
The eye extents include lids and socket (about 1.5 x the globe diameter, so the globe is about .27-.30 of the head). Mouth ON (`ratios-*-mouth-on.csv`): (final constants) Espinodo fauces .61 -> .77 wide, Garfio .69 -> .79, Merodeador .73 -> .94, starter e_first .74 -> .78; length per head width: Espinodo 1.58 -> 2.00, Garfio 2.07 -> 2.36, Merodeador 1.02 -> 1.32, starter 1.38 -> 1.45. The "before" eye columns of the mouth-on csv were taken after the eye change, use the switch-off ones.
Judged by eye (`docs/evidence/parts-all/proportions/heads-*.jpg`, rows = creature, columns = old mouth before, new mouth before, old mouth after, new mouth after with the jaw open): no bug eyes left except none intended; no tiny skull: the welded skulls now fill the head end on the starter, Espinodo, Garfio and Merodeador; hatchling and starters keep proportionally larger eyes and still read young, not grotesque. Slightly too small to my eye: the starter c_sprawler eye at game distance (could take `EYE_MIN` .19).

## Suites (software GL, headless, this branch after the last code change; logs `build/suites-off`, `build/suites-on`)
| suite | switch OFF (`NEW_MOUTH=false`, as committed) | switch ON |
|---|---|---|
| `godot-test` | 4848 checks, 0 failures | 4880 checks, 0 failures |
| `godot-studio-test` | 909 + 300 (editor pass), 0 failures | 909 + 300, **1 failure** |
| `godot-nest-edit-test` | 20 checks, 0 failures | 20, 0 |
| `godot-editor-exit-test` | 37 + 10, 0 failures | 37 + 10, 0 |
| `godot-play-test` | 251, 0 failures | 251, 0 |
| `godot-first-quest-e2e` | tick 7398, hash 842cb0e89089d1c4 (second run identical) | same, hash did not move |
| `godot-actions-test` | 555, 0 failures (the two earlier failures, Zanco spit 25.2 and Garfio charge chain, did not recur) | 555, 0 |
| `godot-alpha-release-test` | 32, 0 failures | 32, 0 |
Main's first-quest value re-measured on main's tip in `cpore-wt/turn-base`: tick 7398, hash 842cb0e89089d1c4. Equal.
**The one ON failure** (`studio/tests/test_editor_pass.gd`, "Merodeador: the pick maps back to the clicked head point, worst 0.320 m"): with the new mouth welded, a ray from above the head at t .97-1.0 hits the welded muzzle, up to .32-.38 m above where `anchor(t, ang)` puts the surface (the anchor still follows the old head rings). In the nest editor this means an eye dropped on the top of the head end with the new mouth lands under the skin of the muzzle. I reproduced it on a clean copy of this branch BEFORE the proportion heuristic, so it is not caused by it (the skull branch's own tests did not cover it). The pick of the starter and hatchling heads passes. Not fixed here (it needs `anchor` to follow the welded head end, which touches the editor's anchor rule); flag for the planner before the test build goes to the owner. Note: a sibling worktree whose `.godot` cache was copied from an older import showed this test passing; trust the clean copy.

## What I did not verify
- Nothing was played in the real game window or on a GPU: all captures are software GL stills and turntable videos.
- The new-mouth jaw was checked by rendering the jaw hook closed and open (and by reading `ActionRig.apply_parts`, same hook, same sign), not by watching a bite / eat / sing animation play.
- Nest editor with the new mouth: palette and body show it through the same part pipeline and the studio tests pass (except the pick above); I did not drag the mouth along the body by hand. A fauces dragged off the head end falls back to the new mouth's own collar piece (`smooth_skin`), not to the old mouth; not rendered.
- A weld between the new mouth and romo / jaw_nipper at the same head tip: rule written and coded (welded mouth wins), no creature in the roster has both, not rendered.
- The `jaw_nipper` seam on the thickest body keeps a soft shading gradient at the join (see above).
- Proportion heuristic: starting values judged by eye on 13 creatures at one camera; no player-edited bodies other than the five starter bodies, no extreme sizes.
- Starters a-d have no `fauces`, so their mouth look is untouched; the old (switch-off) mouth was not rescaled.


## Round 3 (owner 2026-12-21: "show me each creature separated... new craniums... size heuristics to each body part")
### Part 1: size heuristic for every other family (`part_proportions.gd`, look only)
Method as round 2: measured first (`creature/tools/proportions_all.gd`, csv `docs/evidence/parts-all/proportions/ratios-r3-before.csv` / `-after.csv`; the "before" is the same build with `PartProportions.ROUND3 = false`). Columns: the part's extent in its own frame (x, y across; z out of the skin or along the tail) over D (2 x ring radius at the attach point) and over B (body's widest diameter); legs: width over torso diameter, foot length and width over leg width; spiny parts: distance to the nearest part of the same type over the part's width.
Rules (all named constants marked as starting values with the animal they come from, in the file):
- `FIT` table: oreja (length .5-2.4 D: fennec / rabbit ear about 2 head widths), tallo and eye_stalk (length .6-2.5 D, eye_stalk width .2-.55 D: snail optic tentacle), antena, aleta (tail fan up to 1.0 B: tuna), cresta (up to .85 B), pua / placa / espinas_dorsales (height .1-.7 B and the width limited to 1.25 x the spacing to the nearest of its type: `PACK`), tail_spike (length 1-3 D, width .8-2.4 D), tail_hammer (length 2-4 D, width 1.5-3.2 D: ankylosaur club about 3 x the tail beside it), tail_paddle, arms, lure, glands, wings and sails (span over body length .5-2.6), a catch-all of nothing else. A part outside its range is scaled uniformly (spines: only across, the height stays) about its mount point; `Exemplars.SPECIES_LOOK` multipliers act inside, so the final size is always inside the range. Applied in `Creature._build_parts` after the part is built (measured on its meshes), only at joints level > 0 and not for radial bodies (their spines were already inside the range).
- Legs: width clamped to .12-.30 of the torso diameter at the hip (`LEG_W_OVER_TORSO`); foot scale = (S / (6 w))^.3 clamped .9-1.25, S = cube root of the body volume per leg (`foot_scale`), applied to the foot's children. Foot length over leg width went from a constant 4.1 (pata) to 3.7-4.6.
- Stalk eyes (Zanco `tallo`): ball radius from the head like any eye x 2.4 (`STALK_EYE_MULT`), stalk thinner than the ball. Before: ball diameter 1.56 x the head's.
- The sim reads none of it: first-quest hash unchanged.
What changed (side +1 only, before -> after; the full csv has every row):
| creature | part | what | before | after |
|---|---|---|---|---|
| rondo | pata t0.30 | foot length / leg width | 4.59 | 4.51 |
| rondo | pata t0.68 | foot length / leg width | 4.59 | 4.62 |
| zanco | tallo t0.93 | across x / ring diameter | 1.56 | 0.76 |
| zanco | tallo t0.93 | across y / ring diameter | 2.16 | 1.39 |
| zanco | tallo t0.93 | height-length / ring diameter | 3.33 | 2.50 |
| zanco | tallo t0.93 | height-length / body diameter | 1.11 | 0.83 |
| zanco | oreja t0.88 | across x / ring diameter | 0.39 | 0.35 |
| zanco | oreja t0.88 | across y / ring diameter | 1.46 | 1.32 |
| zanco | oreja t0.88 | height-length / ring diameter | 2.64 | 2.40 |
| zanco | oreja t0.88 | height-length / body diameter | 0.82 | 0.74 |
| zanco | zanca t0.30 | foot length / leg width | 5.20 | 5.51 |
| zanco | zanca t0.62 | foot length / leg width | 5.20 | 5.62 |
| espinodo | pua t0.35 | across x / ring diameter | 0.44 | 0.33 |
| espinodo | pua t0.35 | across y / ring diameter | 0.60 | 0.45 |
| espinodo | pua t0.35 | spacing / base width | 0.60 | 0.80 |
| espinodo | pua t0.50 | across x / ring diameter | 0.44 | 0.30 |
| espinodo | pua t0.50 | across y / ring diameter | 0.55 | 0.37 |
| espinodo | pua t0.50 | spacing / base width | 0.54 | 0.80 |
| espinodo | pua t0.65 | across x / ring diameter | 0.44 | 0.33 |
| espinodo | pua t0.65 | across y / ring diameter | 0.56 | 0.41 |
| espinodo | pua t0.65 | spacing / base width | 0.59 | 0.80 |
| espinodo | pua t0.42 | across x / ring diameter | 0.49 | 0.39 |
| espinodo | pua t0.42 | across y / ring diameter | 0.58 | 0.46 |
| espinodo | pua t0.42 | spacing / base width | 0.64 | 0.80 |
| espinodo | pua t0.72 | across x / ring diameter | 0.44 | 0.40 |
| espinodo | pua t0.72 | across y / ring diameter | 0.55 | 0.50 |
| espinodo | pua t0.72 | spacing / base width | 0.73 | 0.80 |
| espinodo | tail_hammer t0.05 | across x / ring diameter | 3.86 | 3.20 |
| espinodo | tail_hammer t0.05 | across y / ring diameter | 2.39 | 1.99 |
| espinodo | tail_hammer t0.05 | height-length / ring diameter | 4.70 | 3.90 |
| espinodo | tail_hammer t0.05 | height-length / body diameter | 0.94 | 0.78 |
| espinodo | pua t0.30 | across x / ring diameter | 0.40 | 0.38 |
| espinodo | pua t0.30 | across y / ring diameter | 0.55 | 0.53 |
| espinodo | pua t0.30 | spacing / base width | 0.77 | 0.80 |
| espinodo | pua t0.58 | across x / ring diameter | 0.38 | 0.32 |
| espinodo | pua t0.58 | across y / ring diameter | 0.45 | 0.37 |
| espinodo | pua t0.58 | spacing / base width | 0.67 | 0.80 |
| espinodo | pata t0.30 | foot length / leg width | 4.12 | 4.09 |
| espinodo | pata t0.70 | foot length / leg width | 4.12 | 4.19 |
| garfio | cresta t0.86 | across x / ring diameter | 0.61 | 0.50 |
| garfio | cresta t0.86 | across y / ring diameter | 2.11 | 1.71 |
| garfio | cresta t0.86 | height-length / ring diameter | 2.27 | 1.84 |
| garfio | cresta t0.86 | height-length / body diameter | 1.05 | 0.85 |
| garfio | pata t0.42 | foot length / leg width | 4.34 | 4.11 |
| garfio | pata t0.24 | foot length / leg width | 4.34 | 4.23 |
| acechalunas | oreja t0.80 | across x / ring diameter | 0.47 | 0.35 |
| acechalunas | oreja t0.80 | across y / ring diameter | 1.75 | 1.32 |
| acechalunas | oreja t0.80 | height-length / ring diameter | 3.18 | 2.40 |
| acechalunas | oreja t0.80 | height-length / body diameter | 1.72 | 1.30 |
| acechalunas | cresta t0.48 | across x / ring diameter | 0.22 | 0.21 |
| acechalunas | cresta t0.48 | across y / ring diameter | 0.79 | 0.75 |
| acechalunas | cresta t0.48 | height-length / ring diameter | 0.89 | 0.84 |
| acechalunas | cresta t0.48 | height-length / body diameter | 0.89 | 0.85 |
| acechalunas | cresta t0.48 | spacing / base width | 1.33 | 1.39 |
| acechalunas | lure_lantern t0.50 | across x / ring diameter | 0.33 | 0.32 |
| acechalunas | lure_lantern t0.50 | across y / ring diameter | 0.75 | 0.73 |
| acechalunas | lure_lantern t0.50 | height-length / ring diameter | 0.92 | 0.90 |
| acechalunas | lure_lantern t0.50 | height-length / body diameter | 0.92 | 0.90 |
| acechalunas | tail_spike t0.04 | across x / ring diameter | 3.15 | 2.40 |
| acechalunas | tail_spike t0.04 | across y / ring diameter | 1.62 | 1.23 |
| acechalunas | tail_spike t0.04 | height-length / ring diameter | 3.13 | 2.38 |
| acechalunas | tail_spike t0.04 | height-length / body diameter | 0.73 | 0.56 |
| acechalunas | pata t0.30 | foot length / leg width | 4.14 | 4.21 |
| acechalunas | pata t0.68 | foot length / leg width | 4.14 | 4.29 |
| flyer | pata t0.44 | leg width / torso diameter | 0.44 | 0.30 |
| flyer | pata t0.44 | foot length / leg width | 4.12 | 3.71 |
| flyer | pata t0.70 | leg width / torso diameter | 0.48 | 0.30 |
| flyer | pata t0.70 | foot length / leg width | 4.12 | 3.90 |
| babosa | eye_stalk t0.92 | across x / ring diameter | 0.80 | 0.43 |
| babosa | eye_stalk t0.92 | across y / ring diameter | 1.02 | 0.55 |
| babosa | eye_stalk t0.92 | height-length / ring diameter | 1.91 | 1.03 |
| babosa | eye_stalk t0.92 | height-length / body diameter | 1.00 | 0.54 |
| babosa | pata t0.30 | foot length / leg width | 4.11 | 3.90 |
| merodeador | pua t0.58 | across y / ring diameter | 0.44 | 0.43 |
| merodeador | pua t0.58 | spacing / base width | 0.79 | 0.80 |
| merodeador | pata t0.44 | foot length / leg width | 4.36 | 4.45 |
| merodeador | pata t0.70 | foot length / leg width | 4.36 | 4.64 |
| hatchling | pata t0.44 | foot length / leg width | 4.13 | 3.93 |
| starter_a_grazer | pezuna t0.36 | leg width / torso diameter | 0.34 | 0.30 |
| starter_a_grazer | pezuna t0.36 | foot length / leg width | 2.10 | 1.89 |
| starter_a_grazer | pezuna t0.68 | leg width / torso diameter | 0.32 | 0.30 |
| starter_b_runner | zanca t0.36 | foot length / leg width | 5.20 | 4.95 |
| starter_c_sprawler | pata t0.38 | foot length / leg width | 4.58 | 4.18 |
| starter_c_sprawler | pata t0.70 | foot length / leg width | 4.58 | 4.20 |
| starter_d_knuckle | pata t0.30 | leg width / torso diameter | 0.33 | 0.30 |
| starter_d_knuckle | pata t0.30 | foot length / leg width | 4.12 | 3.79 |
| starter_d_knuckle | pata t0.66 | foot length / leg width | 4.12 | 3.71 |
| starter_e_first | pata t0.36 | foot length / leg width | 4.11 | 3.92 |

No change (inside the ranges already): Rondo and Garfio spines/plates/arms, Merodeador, hatchling, every starter except the two leg widths and the feet, Brújula, Corona.

### Part 2: the creature review page
`build/parts-review/criaturas/index.html` (git-ignored with the videos; open the file yourself, I opened nothing on a screen). Rendered with `python3 tools/media/criaturas.py run` (resumable; `page` rebuilds only the page), by `godot/devtools/tools/criaturas.gd` on the game's preview stage, software GL, `Exemplars.NEW_MOUTH = true` set by the tool (the committed constant stays false). Per creature: one video 1920x1080, H.264 yuv420p, 30 fps, no audio, 6.7-9.1 MB: giro completo 8 s, caminando 4 s (loco controller at Froude .22, side view, camera follows, ground stripes), cabeza 6 s (3 s closed, 3 s open, one turn each), and for the nine two-version creatures all three for each version plus a 5 s "como está | con cráneo" head pass. Contact sheet per creature (front, side, three-quarter, top, head closed and open; copies in `docs/evidence/parts-all/criaturas/`).
"Con cráneo" is a preview override in the tool only: the creature's mouth part (pico / romo / jaw_nipper) is replaced by a `fauces` with the named look; Babosa has no mouth part at all, so one is added at the head end. No genome or data file is touched.
| creature | own mouth | "con cráneo" | why |
|---|---|---|---|
| Rondo | romo | bear | horse was tried and is too long (anteater); bear is broad and blunt |
| Zanco | pico | horse | long thin head on a long neck |
| Acechalunas | jaw_nipper | croc | ambusher; long flat jaws |
| Babosa | none | rodent | small soft animal; barely visible, mouth under the body |
| Cría | pico | rodent | small round head |
| Inicial A | romo | horse | hoofed grazer |
| Inicial B | pico | wolf | long-legged runner |
| Inicial C | romo | croc | sprawler |
| Inicial D | romo | bear | knuckle-walker |
Carry `fauces` (one version, its game look): Espinodo boar, Garfio wolf, Merodeador cat, Inicial E starter. Brújula and Corona: radial, no head, one version; the "head" pass is a close-up of the centre disc and the walk is a slide (no steps).
I looked at every contact sheet and at 12 frames of every video. One honest line each:
- **1 Rondo**: Lee bien: cabeza ancha, ojos proporcionados, bulto de la nariz claro. Con cráneo de oso el hocico es romo y le queda; el de caballo le salía largo como un oso hormiguero. En la cabeza girando el borde derecho se corta un poco en el medio giro.
- **2 Zanco**: Lee bien: patas finas y largas, ojos de tallo ahora pequeños (antes eran del tamaño de la cabeza; quizá demasiado pequeños ahora). Con cráneo de caballo la cabeza fina le sienta bien. Su pico original es un cono grande y oscuro.
- **3 Espinodo**: Lee bien: púas más delgadas y sin cruzarse, maza de cola más estrecha. Las púas siguen muy apretadas desde arriba. Cráneo de jabalí con colmillos: encaja. En el giro de cabeza el hocico a veces sale por el borde del encuadre.
- **4 Garfio**: Lee bien: cresta más baja (ya no pasa el grosor del cuerpo), hocico de lobo largo y con dientes. De frente el cuello y la cabeza quedan muy altos y finos. Al abrir la boca se ve el cráneo entero.
- **5 Acechalunas**: Las orejas siguen siendo enormes (bajan a 1,3 veces el grosor del cuerpo, es su rasgo). Cráneo de cocodrilo: largo y plano, le va a un emboscador pero queda más largo que la cabeza. La linterna es un disco blanco plano, sin brillo suave.
- **6 Babosa**: Ojos de tallo más pequeños y con sentido. Las antenas acaban en dos bolas blancas planas y grandes (material de brillo sin halo), no tocadas. Con cráneo de roedor casi no se ve: la boca queda bajo el cuerpo, tapada por las antenas; no le sienta.
- **7 Brújula**: Cuerpo radial sin cabeza: el cráneo nuevo no le llega y no hay marcha, solo se desliza. Lee bien: brazos, púas separadas por pares. Las púas del centro se amontonan un poco.
- **8 Corona**: Cuerpo radial sin cabeza, una sola versión. Se ve bien desde arriba; de lado es plano y oscuro, las púas casi no se leen. No camina, se desliza.
- **9 Merodeador**: Lee bien: hocico de gato corto y ancho con colmillos, cuernos grandes. El ojo queda algo tapado por el cuerno desde delante. Es el más grande (6,7 m) y en el vídeo de caminar se ve pequeño.
- **10 Cría**: Su pico es un cono grande, casi del largo de la cabeza (cabeza redonda de cría): se lee como zanahoria. Con cráneo de roedor la cara se ve mejor pero los dientes naranjas quedan pequeños.
- **11 Inicial A**: Pezuñas y patas finas, orejas y cuernecitos pequeños. Con cráneo de caballo el hocico es largo y la boca abre muy grande, un poco tapir. Al caminar el cuerpo se ve muy bajo y estirado (la marcha del bucle), no tocado.
- **12 Inicial B**: Patas largas y cuello fino de ave: se lee ágil. Con cráneo de lobo la cara es más creíble que con el pico cónico, que es enorme frente a la cabeza.
- **13 Inicial C**: Cuerpo segmentado con bandas fuertes, patas abiertas. Con cráneo de cocodrilo el hocico es larguísimo, más de un tercio del cuerpo; reptil sí, pero exagerado.
- **14 Inicial D**: Brazos largos de nudillos, andar de gorila, bulto de nariz claro. Con cráneo de oso la cabeza se ensancha mucho (parece mandíbula de rana ancha); sirve pero grande.
- **15 Inicial E**: El único inicial con boca de cráneo propia (inicial): hocico de perro suave, proporcionado a la cabeza. Sin partes extra: se lee simple y limpio.
Fixed on the way: the head close-up framing (it used the head ring, which cut skulls), the head view of radial bodies, stalk eyes and eye_stalk size, the side-by-side head frame (wider). Not fixed (listed above): flat white glow bulbs (Babosa, Acechalunas), the pico of the hatchling and Inicial B, the loco walk of Inicial A, long croc / horse skulls on small heads.

### Suites (round 3, software GL, headless, after the last code change; logs `build/suites-r3`)
| suite | switch OFF (committed) |
|---|---|
| `godot-test` | 4848 checks, 0 failures |
| `godot-studio-test` | 909 + 300 (editor pass), 0 failures (its first project, `godot/studio`, prints a parse error about `devtools/test_isolation.gd` and still reports 909 / 0, as before) |
| `godot-nest-edit-test` | 20, 0 failures |
| `godot-play-test` | 251, 0 failures |
| `godot-first-quest-e2e` | tick 7398, hash 842cb0e89089d1c4, second run identical; equal to main's |
No time-limit failure. `NEW_MOUTH` is false in the commit.

### What I did not verify (round 3)
- No GPU, no real game window; everything is software GL.
- The new heuristic with the skull mouths ON was not run through the suites (they ran with the switch off, as asked).
- Winged or sail parts (wing_*, frill_fan, tail_paddle, arm_smasher, fire_gland): rules written, no creature in the roster carries them (the flyer was measured, only its legs changed).
- Ranges are starting values judged on 15 bodies; player-built bodies and extreme sizes were not tried. Spine spacing was judged by eye from the sheets, not by a mesh intersection test.
- Walk videos: Inicial A's low posture comes from the loco controller, not from this change.

### Handoff (round 3)
- Done: heuristic for every family, 15 creature videos and sheets, page, notes, suites. Commit on `art/parts-all`, not merged, not pushed.
- Page: `build/parts-review/criaturas/index.html`. Resume or redo: `python3 tools/media/criaturas.py run` (skips finished frames and videos; delete a creature's folder under `_frames/` to redo it), tools: `godot/devtools/tools/criaturas.gd`, `tools/media/criaturas.py`, `tools/media/ratio_table.py`.
- Ratio tables: `godot --headless --path godot --script res://creature/tools/proportions_all.gd -- <csv> - [off]`.
- Owner's next step: say "N: ..." per creature; likely edits: skull choice per creature (one line in the ROSTER of `criaturas.py`), range values in `part_proportions.gd`.

## Handoff: creatures in Blender
- `make parts-blend` exports the 15 creatures (24 GLB: "como está" and "con cráneo") headless (`godot/devtools/tools/criaturas_glb.gd`, `tools/blender-mcp/criaturas_export.py`) and builds `build/parts-review/blender/criaturas.blend` (`tools/blender-mcp/criaturas_blend.py`); check renders: `blender -b criaturas.blend --python tools/blender-mcp/criaturas_blend.py -- <dir> check`.
- Carries over: final meshes (heuristic, skull mouths ON, high tier, rest pose) and flat base colours. Does not: skin pattern, eye shine/iris shader, wobble/animation (static rest pose).
- Row along X in roster order, pairs along Y (front con cráneo, back como está); one collection per creature (`01 Rondo` ...); labels are `Etiqueta NN Name`.
