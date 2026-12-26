# Lower jaw from measurements of real mandibles (result)
Branch `art/mouth-teeth`, not merged. Look only (sim reads nothing). `Exemplars.NEW_MOUTH` stays false; `MOUTH_OLDJAW=1` renders the round-4 jaw (the page's "antes").
Owner page: `build/parts-review/mandibula/index.html` (Spanish). Stills (JPG): `docs/evidence/parts-valley/C/jaw/`.

## Specimens
Licence note: numbers from models whose licence is not CC0, public domain or CC BY were removed on 2026-12-23 (owner's rule). The figures below are what is left; the current ranges are in `tools/eval/looks/jaw.json`.
Measured with `tools/eval/measure_jaw.py` (Blender headless; same code measures our generated jaw): numbers in `tools/eval/looks/jaw-measured.json`, how each was extracted in `tools/eval/looks/jaw-specimens.json`. Landmarks were checked on the contact sheet (base line, tooth-row line, coronoid, condyle, ramus slice).
| specimen | licence | use |
|---|---|---|
| Horse skeleton (Diego Luján García) | CC BY 4.0 | shape numbers derived, credit in CREDITS.txt |
| Tyrannosaurus rex skull and jaw (ramon.gonzalez.cabrera) | CC BY 4.0 | same |
| Brown hyena skull (Univ. of Dundee Museum Collections), mandible = second component | CC BY 4.0 | same |
Rejected (reasons also in jaw-specimens.json): lowpoly animal skulls (35 crania, no mandible: checked from below), lion (jaw fused in one mesh; the random-walker split did not separate it), smilodon (broken fragments), elephant (outlier, frame did not resolve), neanderthal (hominin), permanent dentition (teeth only). **No rodent and no felid mandible was usable**: the rodent look is judged against the herbivore range and the cat against the carnivore range.
Weak spots of the measuring: horse mandible mesh is only 2191 vertices (point-sampled silhouette); hyena plan view is a little lopsided (scan pose); the symphysis measure ("rami close together") is a closeness measure and is not used in the rules; teeth are not removed (spikes narrower than 8 % of the length are opened away from the top profile; carnassial-size crowns stay in).

## Jaw rules (tools/eval/looks/jaw.json, generated mechanically by tools/eval/jaw_rules.py: limit = measured min/max of the type widened 15 %, 25 % with one specimen; fixed before the new jaw was measured)
`make eval-jaw` (also run by `make eval-teeth`, there with --allow-fail). 12 rules x 8 looks x 4 configs (natural, thick, thin head high tier; natural low tier) = 384 checks.
Before (MOUTH_OLDJAW=1): 11 rules failing, 255 of 384 checks. Now: 10 rules failing, 137 of 384 checks. Passing now for all looks: J2 chin taper, J8 condyle behind the row. Still failing (not loosened): J3 ramus height (wolf, horse, boar, bear), J4 ramus width, J5 ramus angle (horse 88 deg, ours about 70), J6 coronoid height (capped so the plate stays inside the head: `MAND_CAP_COR`/scale), J10 span between the rami and J11 V angle (long muzzles stay parallel), J9 (cat, croc), J1 (cat), J12 lower teeth rooted (low tier of wolf, croc, boar, bear).
Table measure x animal type x ours: `build/eval-looks/` + tools/eval/jaw_table.py; headline: body depth/length wolf .14 -> .30 (hyena .29); chin/mid taper .94 -> .62 (hyena .62); coronoid above row/length .04 -> .25 (hyena .41); condyle above row .05 -> .24 (hyena .23).

## What changed
`fauces.gd`: new lower-jaw profile in `ring_t` (body depth at mid-length, chin taper, coronoid plate, notch, condyle, level lower border, angle drop), five extra rear rings, lateral "horns" (`vert`), hinge raised above the tooth row (`mand_hinge_y`); `mouth_looks.gd`: PARAMS `mand_depth mand_chin mand_cor mand_con mand_vee mand_back` with the specimen cited per number. Caps keep the ramus inside the head (they shrink with the look's `scale`: the bear first poked through the head). Horse: bigger incisors, lips less covering, nostril a big comma with a dark opening (was a dot). Old mouth: mesh hashes total 1480494132, identical.

## Owner feedback of 2026-12-21 (teeth page)
- P1 (every look): `tools/eval/eval_pierce.py` + `godot/creature/tools/pierce_dump.gd` + reusable `tools/eval/tri_intersect.py` (`intersect(tris_a, tris_b) -> (count, worst_depth)`, numpy, world-space triangles; for the body self-collision checker). 12 jaw openings closed to 0.85 of the jaw parameter; upper teeth vs lower skin, lower teeth vs upper skin; the opposite lip tube is reported separately.
  Result: ALL looks fail (193 of 216 look/tier/opening checks; worst penetration per look in the last table of `build/eval-looks/pierce-now.json`: cat .088 high / .197 low, boar .053, bear .033, wolf .019, horse .016, omnivore .008, rodent .009, starter .008, croc .013 head units). Before = after: nothing was fixed. **Merodeador's canines still go through skin.** An attempt (upper fang moved outside the lower jaw's half-width) changed the count by under 5 % and was reverted. The cause is general: when the jaw closes the lower teeth enter the upper jaw's skin tube (and the upper teeth the lower one); fixing it needs either shorter teeth or a socket groove in the opposite skin, per look. Not done.
- Template: Rondo's broad low blunt cheek-tooth row (cheek_kind 2) used by horse (6 teeth, size .24, lip .6), boar (4, .2), bear (unchanged), the new omnivore look and rodent; carnivores (cat, wolf, starter's own look, croc) keep their own.
- New look `omnivore` in mouth_looks.gd (not in ORDER, BY_NAME untouched, starter genome untouched): measured references were NOT measured numerically (the bear/badger/skunk crania have no mandible, see above); proportions follow Rondo's template plus modest canines (.24) and small incisors. Say so to the owner.
- Rodent cranium untouched.

## Garfio: tres cráneos (owner 2026-12-21)
New looks `hyena`, `hyena_heavy`, `hyena_sabre` in mouth_looks.gd (not in ORDER; BY_NAME untouched), shown on the humped body (`godot/creature/tools/fixtures/garfio_hump.json`, render fixture only; ids starting `res://` are accepted by criaturas.gd and look_probe.gd). Cranium numbers of the brown hyena (Univ. of Dundee, CC BY 4.0, credit already in CREDITS.txt) measured with `tools/eval/measure_cranium.py` -> `tools/eval/looks/cranium-hyena.json`: zygomatic width .64 of cranium length, muzzle width .34 and depth .43 of it at canine level, height .45, widest at u=.59. Wolf and cougar of the low-poly pack were NOT measured. Not modelled: sagittal crest and domed braincase (they belong to the head part). P1 on the three: fails 72/72 (worst .03-.06 head units). Jaw rules J1-J12 were not run for the hyena looks (eval_jaw.py's look list has not been extended).

## Suites (final code, `make -o godot`, exit 0 each; "checks, failures")
| suite | switch off | CPORE_NEW_MOUTH=1 |
|---|---|---|
| godot-test | 0; 4848 checks, 0 failures | 0; 4872, 0 |
| godot-studio-test | 0; 45 files, 0 failures | 0; 45, 0 |
| godot-nest-edit-test | 0; 16, 0 | 0; 16, 0 |
| godot-play-test | 0; 251, 0 | 0; 251, 0 |
| godot-first-quest-e2e | 0; 27, 0; tick 7398 hash 842cb0e89089d1c4 | 0; 27, 0; same hash |
Old mouth mesh_hash total 1480494132 (unchanged). Triangle limits were not re-measured after the hyena/omnivore looks (probe measured earlier looks within limits).
**`make eval-teeth` FAILS now: teeth validator 27 rules, 3 failing, 32 of 1120 checks** (was 0 failures before this branch's jaw/horse/boar work): A6 roots below the lip line (7 of 8 looks, 3-4 of 6 configs), A7 teeth meet when closed (horse, rodent, 2/6), A8 lips meet (croc, 6/6). I did not find out whether the jaw redesign or the horse/boar tooth tweaks cause it (a MOUTH_OLDJAW=1 comparison run did not finish under machine load). Open item.

## Not verified
Whole-body self collision; motion beyond the jaw parameter (bite/eat/sing drive the same parameter, sampled 12 times); head-skin (collar) intersections of the ramus; the omnivore against real omnivore mandibles; video frame by frame.

## Handoff
Run `make eval-jaw`, `python3 tools/eval/eval_pierce.py`, `python3 tools/media/mandibula.py page`. Open: fix P1 per look; jaw rules J3-J6, J10-J11 need a bigger head or a wider/longer-ramus design; suites.
