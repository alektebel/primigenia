# Skull heads: real skull meshes as the heads and mouths of our creatures (TRIAL, 2026-12-21)

Pillar: creatures that look alive and varied. Tracker test: PART-2 (skull mouths). Branch `art/skull-heads`, cut from `integrate/all-fixes`. Not merged.
Owner, 2026-12-21: "but cant we directly use these meshes perhaps simplified to have a great variety of craniums and heads?" This trial proves or disproves it with six examples.

## Source and licence (hard)
`~/Desarrollo/cpore-refs/scans/sketchfab/1-usable-cc-by/skulls/lowpoly_animal_skulls_-_1.glb`: "Lowpoly animal skulls - 1", Loic Norgeot, CC BY 4.0, https://sketchfab.com/3d-models/lowpoly-animal-skulls-1-2938b8237531482d9750ce2717fbe099 (35 skulls, one mesh each, about 2,500 triangles). Only `1-usable-cc-by/` is ever opened by a script. The .glb never enters the repo; only meshes derived from it (cut, decimated, re-shaped, our own bone and skin materials) in the game's own format, a credit line in `tools/ship/CREDITS.txt` and a provenance file next to each derived asset. Scripts live in `tools/skulls/`, take the .glb path as an argument, run `blender -b --python-use-system-env -P ... -- <path>` and `python3 -I`.

## Build
1. Inventory of the 35 (contact sheet with side, front, below and a sagittal half view; lower jaw yes/no, teeth, damage, triangles): `docs/evidence/parts-valley/C/skull-heads/`.
2. Six skulls that differ most in silhouette. For each a "head look" used where the skull mouths are used (behind `Exemplars.NEW_MOUTH`, which stays false in commits): converter `tools/skulls/convert.py` (isolate, orient to the mouth frame, scale to unit head width, split upper skull and mandible, build a jaw when the file has none, close what would show, two tiers: high <= 2,500 and low <= 800 triangles per mouth, normals, compact file read by GDScript), two treatments (BONE: bare skull worn as the head; SKINNED: a skin shell over it with the creature's skin and pattern, teeth and jaw edge exposed). It welds to the head end like `Creature._weld_mouth`, opens about the real condyle on the same jaw hook, is sized by `part_proportions.gd`, and old mouths stay byte-identical with the switch off.
3. Deformation test on two skulls: longer snout, deeper jaw, wider cheeks, by build-time parameters; do they still look real.
4. Owner page `build/parts-review/craneos-reales/index.html` (Spanish): rotating videos with the jaw opening, bone and skinned beside the current generated mouth, stills, game-distance crop, deformation strips, inventory. One honest line per skull and an overall verdict with the costs (package size, triangles, draw calls, loss of look-tuner sliders).

## Checks
Switch off and `CPORE_NEW_MOUTH=1`: `make godot-test godot-studio-test godot-nest-edit-test godot-play-test godot-first-quest-e2e` (hash `842cb0e89089d1c4`, tick 7398); mesh hashes of every creature identical with the switch off; draw calls per creature do not rise. Result note `docs/briefs/skull-heads-result.md` with a Handoff section.
