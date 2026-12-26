# nests: every home in the valley says who lives there

Owner, 2026-12-23: "redesign the nests btw, so that they look good." Pillar 5 (a world that looks real), and pillar 2 for the mound (a fight you read). Visual only: no C,
no position, radius or HP changes. Base `art/alpha-faults` (ccf1d41b).

## What was there
| Home | Before | Fault |
|---|---|---|
| Player | a small heap of yellow straw in a flat dark-green disc 6 m wide | no eggs in play; the bare disc is bigger than the nest |
| Grazers | basket with reeds all round | the leader stands behind reeds and straw, and flora.gdshader thins them into a dotted veil |
| Raiders | pink faceted lump with twelve cones | one colour, no entrance, same look from 190 HP to 1 HP |
| Zanco, Garfio | nothing drawn | |
| Egg | grey faceted lump 0.84 m on the ground, smooth 0.46 m when carried (cinematics) | two eggs that do not look alike |

## Facts from the core that shape the drawings
- The grazers' leader stands at the centre of its nest and three more on a 3 m ring. So the nest is a floor, not a basket.
- A scout stands at the centre of the mound, the others on a 3 m ring. The player bites with its body about 2 m from the centre. So the mound is a wall
  with its outer face at 1.5 to 2 m and an open pit inside.
- A click within 3 m of the centre bites. Wall and rubble stay inside that.
- The raiders are drawn with the Espinodo body: banded spines. The mound is built with their shed spines.
- Eggs left (`parts.eggs`) are the lives: 3 at the start, never more. `eggs_held` is what the mound holds.

## Options (stills: `docs/evidence/nests/options_*.jpg`). One word each at the top of `nest_art.gd` switches them
| Nest | A | B | C |
|---|---|---|---|
| Player `HOME` | `cunas`: woven bowl, one cradle per egg beside it | `puesta`: eggs in the bowl | `hoyo`: bare scrape, thin straw |
| Grazers `HERD` | `cama`: bed of reeds trodden in one turn, low bound rim open to the front, reeds standing behind | `corona`: higher woven crown, no reeds | `huecos`: four pressed beds |
| Raiders `MOUND` | `muralla`: ring wall of earth and branches, spines on the crest, a gate of two ribs, a pit | `torres`: three earth towers | `maleza`: stacked poles and spines |

Picks and reasons are in `nests-result.md`.

## Shared
- One mesh, one material (`nest.gdshader`) per nest, a lighter mesh past 45 m, worn earth under it in a second draw. No see-through dither.
- Gates and open sides look at the player's nest, so they follow the placements in any valley.
- Grass lies flat round each home and round an egg on the ground (`grass.gdshader` `bare_at`).
- One egg (`egg.gd`), 0.46 m, in the lineage's own colours.
- Mound: four looks while it stands (3/4, 1/2 and 1/4 of its HP), then the remains.
