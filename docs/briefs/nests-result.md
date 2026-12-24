# nests: result

Branch `art/nests`, on `art/alpha-faults` (ccf1d41b). Visual only: no C, no place, radius or HP changed. Brief: `nests.md`. Stills: `docs/evidence/nests/` (left before,
right after; software GL, the real valley, seed 1). Owner page (not committed): `build/parts-review/nidos/index.html`.

## Before, now, and the pick
| Home | Before | Now | Picked, and why |
|---|---|---|---|
| Player | heap of yellow straw in a bare 6 m disc, no eggs | woven bowl on worn earth, one cradle beside it per life, an egg in each | `cunas`: eggs in the bowl (`puesta`) lie where the player hatches and stands. An empty cradle also shows the lost egg |
| Grazers | basket and reeds round the leader | bed of reeds trodden in one turn, low bound rim open towards the player's nest, reeds only behind, two caches of dried fruit | `cama`: the only one that hides nobody and still has a tall mark. `corona` looks the same from afar; `huecos` reads as four small nests |
| Raiders | pink lump with twelve cones | ring wall of earth, branches and stones, their own banded spines on the crest, a gate of two ribs, a pit; the stolen egg lies in it | `muralla`: the scout at the centre stays visible; in `torres` and `maleza` it stands inside solid matter |
| Zanco | nothing | beaten stamping ground, prints, kicked stones, a salt stone (lore: it dances and licks salt) | one design |
| Garfio | nothing | pressed bed, cracked bones, a rib cage (lore: it crushes bone) | one design |

Switch: `HOME`, `HERD`, `MOUND`, `EXTRA_HOMES` at the top of `nest_art.gd`.

**Mound damage:** whole, then 3/4, 1/2 and 1/4 of its HP (cracks, breaches, spines on the ground, one rib down), then flat remains.
**Egg:** one design (`egg.gd`), 0.46 m tall, in the lineage's skin colours. A scout can carry that size, and three fit beside a hatchling's nest. On the ground
it was 0.84 m to stick out of the grass; now it keeps its size and the grass lies flat for 0.55 m round it.

## Two older faults fixed on the way
- The mound's health bar never got shorter on screen: the engine drops a billboard's scale (`billboard_keep_scale`).
- `refit_nest` skipped a nest at (0, 0), which is where the valley has it, so the nest never grew when the body did.

## Cost
| | Triangles near, before | now (high) | light tier | past 45 m | Draw calls in view, high, 11:00 |
|---|---|---|---|---|---|
| Player | 16,990 | 10,671 + 3 eggs of 520 | about 6,200 | same mesh | 2,741, now 2,752 |
| Grazers | 18,920 | 18,232 | 10,660 | 4,608 | 1,434, now 1,446 |
| Raiders | 540 | 11,564 | 9,264 | 3,948 | 2,149, now 2,176 |
| Zanco | 0 | 2,972 | – | 506 | not compared |
| Garfio | 0 | 9,320 | – | 2,460 | not compared |

Plus 1,232 triangles of worn ground each (Zanco 360). The mound went from almost nothing to the size of the other nests. Its damage stages are made when the valley loads, so a bite does not
wait for them. The grass shader has one more loop (up to 6 clearings) per blade; frame time was not measured.

## Checks
First quest: tick 8371, `70589d78ff8dd7a9`, unchanged. All with 0 failures: godot-test (4889), nest-edit, nest-family, studio, play, actions, first-loop-valley-check, water-test,
alpha-release, goals, first-steps. Creature: 8 failures (6 + 2), the known count.
After the last shader change these ran again, 0 failures: first quest (same tick and hash), godot-test, water-test, nest-edit, nest-family, play, first-loop-valley-check.
The others did not run again.
`godot-camera-test`, social, verb-target and ui were not run (known red on this base).

Test changed: `test_flora.gd` divided the vertices of an indexed mesh by 3 and called it triangles (9.4k; the old nest had 17k). It counts triangles now, limits 5,000 to 13,000.

## For the integrator
- **ui/cinematics**: conflicts in `creature.gd` (not touched here; it comes from the base) and `grass.gdshader`: keep both `clear_at` (theirs) and `bare_at` (ours). In `cine_director.gd`:
  `_egg_mesh(h)` should return `egg.gd` `make(h)`; `_eggs` in the nest must go (the nest has its own, they would double);
  `_dropped_egg` must not scale by `EGG_H / 0.84` any more (use 1.0). Node names and `geometry("raider")` / `remains_geometry("raider")` still work;
  `geometry("raider")` now gives the mound as damaged as it stands. The merge itself was not tried.
- **world/valley-terrain**: no text conflict in the files changed here. Everything follows the placements and the ground, but it was not rendered in that valley.
- The egg in a scout's mouth is drawn in play by the cinematics branch. The still here places it by script.

## Dusk and night
The nests went nearly black beside the turf, which has its own light. `nest_night.gdshaderinc` lifts dark straw and earth at dusk and night on the light renderer (Compatibility) and
hardly touches the pale egg; by day it adds nothing. The first dusk stills hid half of this: the game eases its light over a second and they were taken too early.
**The "before" half of the dusk and night pairs still has that flaw**, so its nests may look somewhat different from the old game at that hour. The 11:00 pairs are exact.

## Still weak
- At dusk the grazers' bed reads as grey, not straw.
- The player's nest is about 2 m wide for a hatchling, so from the game camera it is mostly three eggs and a brown patch. At adult size it looks much better (`player_adult_size.jpg`).
- The brown patch round it is round and its edge is too even.
- The shaded side of the mound is dark at 11:00; the ribs and spines carry it.
- In the full sun the carried egg loses its speckles.
- The mound goes from the last stage to the remains in one frame; the fall and the dust are the cinematic's.
- Without the grazers in it, the bed can be read as a big basket seen from above.
- Zanco's prints read as dark specks from the game camera.
- The stolen egg shows in the mound's gate, but it lies end-on among bones and can pass for a skull from the game camera.

## Not verified
A real GPU and the Forward+ tier (night there takes a different path in the shader: nothing is added), frame time, a person clicking the mound,
the new valley, other seeds.

## Questions for the owner
1. Eggs in cradles (`cunas`) or in the bowl (`puesta`)?
2. May the hatchling's nest be drawn bigger? It is tied to the body by an earlier rule with a test.
3. Keep Zanco's ground and Garfio's lair?
