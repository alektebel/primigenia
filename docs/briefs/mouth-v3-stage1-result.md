# Result: mouth v3, stage 1 (cat finished, omnivore starter, hyena proposal)

Branch `art/mouth-teeth`. Nothing merged or pushed. Page: `build/parts-review/boca-v3/index.html` (not committed; `build/`). Stills: `docs/evidence/parts-valley/C/v3/stage1-*.jpg`.

**Short version.** The cat mouth on Merodeador now reads as a mouth: fuller muzzle, a cheek web at the corner, a real cavity (palate ridges, tongue, gums, throat going back into the dark) and stout canines. All rules pass with margin, in both tiers. The starter has an omnivore mouth (blunt broad muzzle, wide nose, lips hide every tooth, flat molars) and Garfio has a hyena proposal; both pass every rule. The grazer (Pastor) was **not** done: Pastor's mouth is a `romo` part (romo.gd), and v3 only takes over `fauces` (see Handoff).

The biggest single fix of this stage was a bug, not a shape: the lining mesh carried the meta `geo`, and a generic pass that rebuilds every mesh tagged `geo` rebuilt it **without bone weights**. In renders the mouth lining stayed shut while the jaw opened, so the open mouth looked see-through, like "a flap". The rules never saw it because the tools skin with craneo's own weights. Renamed to `v3_geo`. After that, the open mouth reads as a cavity from every angle. Kill criterion: not hit.

## Rules per creature (switches on: `CPORE_NEW_MOUTH=1 MOUTH_V3=1`)
Tools: P1 `tools/eval/eval_pierce3.py --mode v3`, J `tools/eval/eval_jaw.py --v3`, S1/L1/draws/tris/growth `godot/creature/tools/v3_metrics.gd`. All take `V3_ID=<genome>` (and `V3_LOOK=`). The runner is `build/s1/rules.sh TAG [id]`.

| | Merodeador (cat) | Starter `starters/e_first` (omnivore) | Garfio (hyena, proposal) |
|---|---|---|---|
| P1 extended, 12 openings x 2 tiers | 0/24, 0 pairs | 0/24, 0 pairs | 0/24, 0 pairs |
| S1 open edges (head) | 0 | 0 | 0 |
| S1 non-manifold edges | 6 high / 2 low: the closed lip line at the fused corner, where upper skin, lower skin and both lining sheets meet (expected topology) | same | same |
| L1 teeth outside closed lips | 0 (canine window: 30 high / 12 low vertices, declared) | 0, no window: every tooth hidden | 0 (canine window 30 / 12) |
| J1 depth mid / J2 chin over mid | .253 / .66 | .254 / .67 | .267 / .67 |
| J3 ramus h / J4 ramus w | .492 / .318 | .486 / .322 | .491 / .322 |
| J5 ramus angle | 66 deg (range 58.65-82.8) | 66 | 66 |
| J6 coronoid / J7 condyle / J8 condyle u | .435 / .296 / .86 | .44 / .30 / .86 | .439 / .30 / .86 |
| J9 body / J10 span / J11 V | .64 / .52 / 27 deg | .62 / .52 / 28 deg | .62 / .52 / 28 deg |
| J12 lower teeth rooted | 1.0 | 1.0 | 1.0 |
| J range used | carnivore (hyena) | carnivore (bear is carnivore in `jaw.json`) | carnivore |
| Triangles high (part + lining + head-skin delta) | 1,120 + 576 + 290 = 1,986 | 1,140 + 576 + 290 = 2,006 | 1,240 + 576 + 290 = 2,106 |
| Triangles low | 376 + 272 + 26 = 674 | 376 + 272 + 26 = 674 | 376 + 272 + 26 = 674 |
| Draw calls (v3 / main) | 102 / 124 | 63 / 85 | 109 / 131 |
| Head growth, width / height / length (body skin vs main body skin) | +6.4 % / +2.7 % / +5.2 % | +5.9 % / +2.7 % / 0 % | +17.0 % / +6.1 % / +18.3 % |

Budgets: 2,500 high / 800 low. Growth limit (owner A251.1): about +20 % per axis. Garfio uses most of it: the cheekbones (`zyg`) and the longer muzzle. Main's growth figures are against main's *body skin*. Main's old mouth is a separate part that sticks out further, so on screen the v3 heads are not bigger than main's.

J5 was fixed on the bone, not by changing the rounding: the posterior border of the ramus now slopes from the condyle down to the angular process (`fall` .5), as in real carnivore mandibles. Stage 0 measured 83 deg; now 66 deg, mid-range. The J-rule limits were not widened. `jaw.json` gained two `look_type` names, `omnivore` and `hyena`, both mapped to the existing carnivore range.

Felid mandible: **not measured**. A Sonnet subagent tried the library (smilodon: damaged scan; lion: ramus cut off; cougar 09: low-poly strut). It got only indicative numbers (ramus angle 71-73 deg) and found nothing trustworthy, so the cat keeps the hyena range. Its scripts and plots are in `build/felid/`.

## Suites
Runner: `build/v3/suites.sh TAG [env]`; logs in `build/v3/log_s1off_*`, `build/v3/log_s1on_*`, `build/s1/*_on.txt`.

| Suite | Switches off | Both switches on |
|---|---|---|
| mesh hash total | **1480494132 (unchanged)** | 2420423291 (expected to differ: the heads change) |
| `godot-test` | 0 | 0 |
| `godot-studio-test` | 0 (rerun after the picker change: 0) | 0. The first run exited 2 on a new failure, `test_picking_order` "pointer on the mouth picks the mouth": the v3 snout is body skin, so the click picked a vertebra. Fixed in `creature_view_real.gd` (`_part_hit`: a hit on the appended snout skin or the lining counts for the mouth part). Rerun: 0 |
| `godot-nest-edit-test` | 0 | 0 |
| `godot-play-test` | 0 | 0 |
| `godot-actions-test` | 0 | 0. The first run exited 2: Garfio's bite opened the lips 23 % of the head length (test floor 25 %, starting value). Hyena gape .7 -> .8 gives 26 %; Merodeador 37 % |
| first-quest e2e | **0, tick 7398, hash 842cb0e89089d1c4 (unchanged)** | 0, tick 7398, same hash (the sim does not see the mouth) |

`test_editor_pass` (now 300 checks, 0 failures, both switches on): worst head pick error 0.017 m on Merodeador (stage 0: 0.209 m), 0.004 m on the hatchling. `test_weld` (822 checks, 0 failures): the v3 branch checks that the ray hits the snout, that the pick lands on the mount surface within the allowed head growth, a stable re-pick, and that eyes mount within 0.02 m (worst 0.015 m).

## What changed (files)
- `godot/creature/craneo.gd`: look tables (`cat`, `omnivore`, `hyena`) and `_tune` env overrides. Head growth: jowl, depth, cheekbones `zyg`, sagittal `crest`. Fused corner with a cheek web, rolled lip, throat tube, whisker pads, flews, philtrum, chin. Merged teeth per jaw (`Tooth_up`, `Tooth_lo`, per-tooth ids in meta `teeth`), new tooth shapes (canine, incisor, premolar, carnassial, molar), bear nose. Lining shader with palate ridges. Lining meta `v3_geo` (the bug above). The mandible's posterior border slopes (J5). `applies()` now requires the look to exist in `LOOKS`.
- `godot/creature/creature.gd`: `prepare()` grows the head before the hinge is planned. `_clear` drops `v3_grown`. `weld_pick` → `_v3_pick` maps a click on the v3 snout to the nearest point of the mount surface.
- `godot/studio/tests/test_weld.gd`: v3 branch `_drops_v3`, used only when the welded creature has a jaw bone. Old checks untouched.
- `godot/actions/test/run_tests.gd`: "jaw.open = 1" expects the look's `gape_max` when the jaw names one (cause: `ActionRig.apply_parts` uses per-look gape since 55c7b9a0; the test still assumed the classic .51). The same failure happens with v2.
- Tools: `v3_metrics.gd` (L1 thresholds scale with the head, only cat and hyena have a canine window, the S1 cut ring scales), `jaw_dump3.gd`, `pierce_dump3.gd` (merged teeth), `v3_long.gd` (stretched triangles, flipped faces, weight sums), `v3_probe_st.gd`, `v3_shots.gd` (look override, target offsets, hide meshes). `tools/eval/eval_jaw.py` lists `omnivore`, `hyena`.

## Handoff
- **Ready to become the default?** For Merodeador (cat) and the starter (omnivore): yes, after the owner looks at the page. Every rule passes in both tiers, and the suites pass with both switches on (see Suites). Garfio's hyena is a proposal: the owner has not answered the hyena-skull recommendation (A250). If they say no, map `wolf` back to nothing in `V3_OF`, and Garfio keeps v2.
- **The switch.** `Craneo.enabled()` (`MOUTH_V3`) plus `CPORE_NEW_MOUTH`. To make v3 the default for these looks, turn `enabled()` on by default for looks in `LOOKS`. Then re-baseline the mesh hashes, the first-quest hash (the starter's head changes) and `test_weld`'s head-position baseline.
- **Grazer (Pastor) not done.** `starters/a_grazer` has a `romo` mouth (romo.gd; the owner likes it). v3 welds only a `fauces` at t >= .95 (`Creature._weldable_mouth`, `CreatureParts._make_classic`). A horse look needs: `_weldable_mouth` to accept `romo` when `Craneo.v3_look(bio) == "horse"`, a `horse` entry in `LOOKS` (incisors, diastema, grinding molars, deep jaw angle), and a **herbivore** mandible. In the herbivore range the bone must change: ramus taller (J3 .51-.70), narrower (J4 .17-.28) and steeper (J5 75-107 deg), and chin over mid .31-.63 (J2), all outside what the carnivore bone gives now (.49, .32, 66 deg, .67). Tune `cor`, `con`, `ext`, `flr`, `fall` with `V3_<KEY>` env sweeps. The plan's warning stands: the horse's low tier may not hold its depth in 800 triangles.
- **Other mouths not started:** boar (tusk windows), croc (row visible), rodent, beak; pincers, beaks and Rondo's boss stay as they are (owner).
- **Known look defects** (frank): Merodeador: the closed lip line is still a thin dark line, and the face reads wide from the front. Starter: the open mouth is a large dark-red cavity, and the gape (.6) may be too wide for a small cute creature. Garfio: reads as "powerful carnivore", not clearly "hyena"; its own `cresta` part hides the skin crest; closed and seen from the front, the big upper canines stand out over the lower lip as white wedges (the declared canine window, L1 = 0). Hyena gape is .8 so the bite test's lip gap reaches 26 % (floor 25 %): little margin.
- **Low tier** drops premolars and the smallest incisors for every look (budget). For the hyena, the premolars are the identity; keeping one premolar per side costs about 40 triangles. Low hyena is at 674/800.
- **Non-manifold edges** at the fused corner (6 high, 2 low) are where four sheets meet on the closed lip line. They render fine; if a later rule wants zero, close the lining's margin chain onto the skin margins instead of duplicating them.
- Debug env (not for shipping): `V3_DEBUG_COL=1` colours the lining blue, `V3_DBG_TRIS=new|old` keeps only the new or the old head triangles, `V3_HIDE=<prefix>|parts` in `v3_shots.gd`.
