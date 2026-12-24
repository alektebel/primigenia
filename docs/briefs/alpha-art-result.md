# alpha-art: result

Branch `art/alpha-faults`. Visual only: no C, no sim. Not merged. Stills: `docs/evidence/alpha-art/` (before | after, software GL).

| Id | Before | Now |
|---|---|---|
| A1 Garfio's tooth | the teeth followed the neck, the lips followed the head: 48 of 72 poses with teeth through skin, worst 2.7 cm | teeth ride the head bone: 0 of 72 (also starter, Rondo, Merodeador) |
| A2 starter in the sun | 18.7 % of the skin near white, teeth barely visible | 8.9 %, upper canine and lower row visible; shade median 148 -> 142 of 255 |
| A3 Zanco's head | pitch walking -74 deg, running -70; head and beak 0.31 m, 13 % of the body | -16 and -5; 0.90 m, 39 % |
| A4 pond | milky straight ring, grass in the water, marsh like sand | irregular soft edge, no grass in it, marsh reads as water at 16 and 40 m; 369 draw calls before and after |
| A5 Rondo's nest | flat green dome | woven, with reeds |
| A6 mouth details | pale nostril ring, lip line pale to dark | rim in the skin's colour, one dark line |

## How
- **A1** `creature.gd` attaches a v3 mouth's teeth to the head bone. The check (`pierce_dump3.gd`, `eval_pierce3.py`) now also poses the head (rest, aim down, aim side) x 12 openings x 2 tiers. On the old attachment it fails.
- **A2** Longer teeth, and `sun_shoulder` in `skin_common.gdshaderinc`: it bends bright skin under the sun and gives the ambient share back, so shade keeps its brightness.
  `SHADE_BACK` 1.8 and `SKIN_AMBIENT_K` 0.8 are **fitted** on the starter in shade, not derived. It applies to every creature's skin.
- **A3** An upright neck turns about the creature's up axis (`_turn_upright`). Beak A is one word in `beak.gd` `WEARS`: `"garza"`; `"ancho"` is B and `"casco"` is C. The eye stalks now stand on the skull.
  The turn fades out in a strike: about the up axis a strike made long necks whip (27-32 rad/s, limit 25). In actions the neck curls down 35 % as far (`LONG_BEAK_CURL`)
  and strikes swing 60 % as far sideways (`LONG_BEAK_SWING`), or the beak stabs its own chest. Proportions measured on a CC BY heron scan, credited in `tools/ship/CREDITS.txt`; no scan file is in the repo.
- **A4** `pond_edge.gdshaderinc`, shared by both waters; the grass reads the lake level and stops at the water.

## Checker change (read this one)
`collide_check.gd` no longer counts a stalk's base sitting in a beaked skull, within 1.6 base radii of its mount. Other parts' bases in the body already had this. Without it Zanco has 168 more faults (two stalks, 84 motions), all at the root.
The neck sleeve and the beak in the chest were fixed in the geometry and the pose, not in the checker.

## Checks
| Check | Result |
|---|---|
| Teeth through skin, 72 poses each | starter, Rondo, Garfio, Merodeador: 0; stray teeth 0; jaw rules 0 failing |
| `distinct`, 10 pairs | ok; closest hyena/omnivore D2 0.083; Zanco's beak at least 0.381 from the rest |
| Collisions (candidate -> now) | starter 482 -> 481, Rondo 390 -> 388, Zanco 5 -> 4, Espinodo 83 -> 83, Garfio 745 -> 717, Merodeador 232 -> 215 |
| Balance, symmetry | ok; 0 asymmetric parts |
| Movement scorecard | 609 equal, 4 better, 5 worse, all on the long-necked test body: head 1-2 deg lower; walking, its head turns up to 75 deg from the body (was 43) |
| First quest | tick 8371, hash 70589d78ff8dd7a9, unchanged |
| Green suites | godot-test, water, alpha-release, studio, look-tuner, play, actions, loco, nest-family, stale-creature, first-loop-valley-check |
| Creature suite | 8 failures, all known on this base (6 leg fingerprints, Babosa and Zancuda hashes) |

## Fixtures
Re-recorded, own commit: `bilateral_mesh_hashes.json`, entry `species:zanco` only.

## Still wrong
- The starter is still pale in full sun, and its belly still burns out in the low sun of dusk.
- The pit around the pond has a polygonal rock lip (terrain).
- Zanco has a small notch under the chin; the beak hides at the game's high camera angle.

## Not seen
- Forward+ on a real GPU: skin constants and water D were only checked in software (`CPORE_WATER=d`).
- Cave light on the new skin term. (Night and dusk were looked at: night is unchanged.)
