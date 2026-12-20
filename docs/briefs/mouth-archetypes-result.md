# PART-2 C: mouth archetypes by warping one real skull

Branch `art/parts-mouth-skull` (main `claude/v0.1-restore` merged in). Not merged anywhere, not pushed. The game still draws the OLD mouth: `Exemplars.NEW_MOUTH := false` (`exemplars.gd`); `creature_parts.gd` and the skin projection in `creature.gd` check it. Proof tools set it.

## Handoff
- Done: warp parameters, nine looks, sheet tool, evidence, budgets, result note. Suites: see "Suites" (filled in when they finished).
- Not done: the seam where the muzzle leaves the head (see "Still wrong"); a second skull; low-tier teeth are few; no sim/rig change (gape is the shared GAPE table).
- Nothing running.

## What it is
`godot/creature/fauces.gd` still lofts the two Papio hamadryas sections (`papio_sections.gd`, normal atlas, hinge at the scan's condyle). Every section, the lip line, tooth row, nose and nostrils are now computed from a parameter dictionary (`godot/creature/mouth_looks.gd`) instead of constants. The part id stays `fauces`, no genome key is added. Teeth are seated on the same section formula as the skin, so they follow every warp.

## Warp parameters (mouth_looks.gd; range in brackets, defaults reproduce the baboon-derived shape)
| name | meaning |
|---|---|
| length [.6-3.4] | muzzle length; only stations ahead of the cheek teeth stretch, hinge and cheek stay |
| width [.45-1.3], taper [-.2-.6], bulb [0-.5] | muzzle width; front narrowing; widening behind the tip |
| depth [.4-1.5], jaw_depth [.4-1.5], corner [-.5-1] | muzzle depth; lower-jaw depth; height of the jaw's back corner |
| cheek [.5-1.6] | cheek width over the back teeth |
| smile [-.1-.12], under [.85-1.08] | tooth-line curve (corners up/down); lower jaw length / upper (undershot > 1) |
| canine, canine_w | canine length [0-.9] (0 none), thickness [.6-1.6] |
| incisor [0-.75], incisors [0-3] | incisor length, pairs per jaw |
| cheek_teeth [0-9], cheek_size [.08-.3], cheek_kind (0 cone, 1 blade, 2 flat block), cheek_from [.3-.8] | cheek row: count, height, shape, start (gap before it = diastema) |
| tusk [0-1] | canines turned outward and up past the lips |
| beak [0-1] | horny rim along both jaws plus a hook, for use with no front teeth |
| lip [0-.95] | lip coverage: how far the lip line drops over the teeth (teeth stay on the bone margin) |
| nose [0-1.2] | nose pad size, with nostrils on it |
| tilt [-.2-.2], scale [.7-1.3] | muzzle pitch; whole mouth against the head (not warps of the skull) |
| gum, tooth_col, nose_col, open | colours; a good open angle for stills |
Cut/budget: `mouth()` rebuilds with fewer skin sides, lining sides, teeth and pieces until it fits 2,500 (800 low).

## Archetypes (source animals; key values)
| look | draws on | length / width / depth | teeth | verdict (starter body, looked at) |
|---|---|---|---|---|
| starter | small canid/lemur muzzle (friendly default, A244) | 1.0 / .8 / .86, lip .8 | 2 incisor pairs, small canines, 3 block cheek teeth | reads as an animal muzzle: yes. Uncanny: no. Plain; at rest only canine tips show |
| wolf | Canis lupus | 2.3 / .5 / .62 | 3 pairs, canine .62, 5 blades | reads as wolf/dog: partly (long slim muzzle yes, head behind is the creature's). Uncanny: no |
| cat | Panthera | .5 / 1.05 / 1.25, cheek 1.4 | canine .62 thick, 2 blades | partly: short deep face and big canines read feline; canines straight, chin small. Uncanny: no |
| croc | Crocodylus niloticus | 3.1 / 1.35 / 1.0 | 28 conical, lip 0 | yes in open and side views; the interlock reads. Slightly gharial-thin from the front. Uncanny: no |
| horse | Equus, Cervus | 2.5 / .75 / 1.5, lip .95 | no canines, flat blocks | partly: deep long box muzzle with closed lips reads horse/deer; nose is a small dark ellipse |
| boar | Sus scrofa | 2.1 / .85 / .8, taper .7, nose 1.6 | tusks curve up and out | partly: tusks read at close range; at game size close to a dog |
| rodent | Rattus, Castor | .85 / .5 / .7, scale .8 | 1 pair orange incisors .5 | yes for the incisors, no for the rest (looks like a small mouth with a spike); the head behind dominates |
| bear | Ursus arctos | 1.3 / 1.15 / 1.3, scale 1.3 | canine .6, 4 blocks | partly: broad deep muzzle, big nose; differs from starter mostly in size |
| beak (extra) | tortoise, parrot | .98 / .6 / 1.05 | none, keratin rim | no: the rim reads as a rope, not a beak. Not on the sheet. Parameter works, archetype not good enough |
Told apart at a glance at game size (`archetypes-bodies.jpg`, thick and thin bodies): croc, wolf, horse, cat, rodent yes; starter, boar, bear are close to each other from the side.

## Counts (`creature/tools/mouth_sheet.gd stats`)
High: starter 2420, wolf 2336, cat 2260, croc 2184, horse 2104, boar 2372, rodent 2236, bear 2340, beak 2172. Low: 784, 776, 780, 736, 728, 800, 764, 784, 786. Draws 13-47 per mouth (every tooth is a mesh, as before). `CreatureFit` now also counts meshes with meta `tooth` (one-line edit in `creature_fit.gd`); teeth_out is not 0: high 6-12 of 16-36 teeth on the long/deep looks, 0 for rodent. That test is an AABB-ellipsoid proxy; I did not tighten it.

## Evidence
- `docs/evidence/parts-valley/C/archetypes-sheet.jpg`: 8 looks x side, three-quarter, front, open, on the starter, rendered by the game (Godot, xvfb, software GL).
- `archetypes-bodies.jpg`: side view on a thick body (top two rows) and a thin long one (bottom two).
- `archetypes.jpg`: the board (both stacked).
- Open pose: jaw rotates on the scan hinge; no tearing seen in the sheet. Self-intersection was not measured numerically.

## Load by name (for the turntable videos)
```gdscript
const Ex := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
Ex.NEW_MOUTH = true
Fauces.look_override = "wolf"   # starter wolf cat croc horse boar rodent bear beak
var animal := Creature.new(); add_child(animal); animal.build(genome)   # genome with a "fauces" part
var jaw: Node3D = animal.parts[0].node.get_meta("jaw")                    # jaw.rotation.x = animal.parts[0].node.get_meta("open")
```
Without the override the look comes from `p.look`, then `biology.mouth`, then `"starter"`. `tools/mouth_sheet.gd` (`-- out_dir mode looks body tier`; modes `stats`, `views`, `side`, `one`; env `MOUTH_ZOOM`, `MOUTH_FIXED`) is a working example.

## Still wrong
- The jagged dark seam where the muzzle leaves the head ball is still there (worse on the cat). I tried pulling rear vertices onto the body tube in `_project_skin`; it detached the muzzle, reverted. A real fix needs the head surface (not a node sphere).
- Second skull: not needed for crocodile (reads), but a real horse/rodent/boar skull would give true tooth rows and the diastema; `scans/skulls/` held only `dog.glb` with no `SOURCES.md`, so its licence is unknown and it was not used. Nothing added to CREDITS.
- Teeth are simple spirals/blocks; the cat canines are straight; the rodent incisor is a flat blade; beak look not good.
- Open angle uses the shared GAPE table; long jaws (croc, horse) swing their tips far at the shared angle.
- Starter, boar and bear are close from the side at game size.

## Round 2 (2026-12-20)
Names and loading call are unchanged: `Exemplars.NEW_MOUTH = true; Fauces.look_override = "<name>"` with names `starter wolf cat croc horse boar rodent bear` (`beak` stays an extra, not good). New: `starter_baboon`, `wolf_baboon`, `bear_baboon` load the same way (the baboon-warped versions, kept for comparison). Old mouth is still the default.

1. **Seam.** Cause found: the body's skin-pattern coordinates (`_body_coords`, nearest ring) jump where the muzzle leaves the head. New `Creature._part_coords` (continuous arc along the spine, angle from normal/position) is used only by meshes with meta `smooth_skin` (collar and skin lofts of the new mouth). Before/after: `docs/evidence/parts-valley/C/seam-before-after.jpg` (bear, thin/starter/thick, side/top/below). **Not fully fixed:** the large stepped crack is gone on top/below, but a thin dark zigzag remains at the cheek in side views (see the sheet). Needs a follow-up (match the head surface itself, not only the pattern).
2. **Teeth.** Thicker (radius ×1.4–1.5), roots 0.05 sunk in the gum, bigger canines. Game-size sheet (valley camera fov 48, 150×100 px crop at 4×): `archetypes-game-distance.jpg`. At that size canines show only as a few white pixels; only croc/horse/wolf read as different heads. Low tier is no better. Not solved for real.
3. **Silhouettes.** `archetypes-silhouettes.jpg` (black, side). Boar now has a shorter, deeper snout and large crossing tusks (too big, X-shaped when seen from the side); wolf/croc/boar are told apart by length and tusks, starter/bear differ by depth (bear is deeper) but are still close.
4. **Dog scan.** `tools/blender-mcp/skull_sections.py` + `landmarks/dog.json` (any skull; auto-detects axes, tip and dorsal side; flags in the JSON if wrong) wrote `assets/parts/dog_sections.gd`. Wolf, bear, starter use the dog upper jaw (`"skull": "dog"`) with the baboon mandible whose width is fitted to the dog's. Comparison `dog-vs-baboon.jpg`. Verdict: dog is better for **wolf** (flatter, broader muzzle like a real canid, no ape bulge) and **starter** (rounder, friendlier); for **bear** it is about the same. The extraction used a crude dental-plane guess and one landmark file; depth values near the tip are noisy.
5. **Babirusa/komodo.** Only measured: the babirusa tusk curvature informed the boar tusk (`tusk` spiral); its mandible mesh was **not** used for the boar lower jaw and the komodo scan was **not** used. Credits added to `tools/ship/CREDITS.txt`.

Counts after round 2: high 2104–2420 tris (≤2500), low 728–786 (≤800).

**Recommendation for the starter's first mouth:** `starter` (dog-based): short, plain, small canines, not uncanny. Fix the cheek seam first.

Suites after round 2: `make godot-test` 4731 checks 0 failures; `godot-studio-test` web validator 45 files 0 failures; `godot-nest-edit-test` 20/0; `godot-first-quest-e2e` 27/0, final tick 7398 hash 842cb0e89089d1c4 (matches main). The game still draws the old mouth by default, so these suites do not exercise the new mouth.
