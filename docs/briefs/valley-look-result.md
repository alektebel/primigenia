# valley-look: result

Branch `art/valley-look`. Brief: `valley-look.md`. Stills: `docs/evidence/valley-look/` (before | after, play camera). Tracker: VAL-4 family; the owner judges.

## Why the cinematic grass looked better, and why the owner's day looked like dusk
The owner's PC draws with Forward+, where the engine lights the world. The cinematics, and every picture an agent takes, are drawn by Compatibility, where the shaders light it. Ranked by how much of the picture changed when each was fixed on the software stand-in (`CPORE_LIT=1`); a judgement on stills, not a measured split. Code references are to `1a940657`.

| # | Cause | Where | Size | Now |
|---|---|---|---|---|
| 1 | Another light: sun 1.0 instead of 4.4, AgX at 0.85 instead of ACES at 0.926, fill from the sky's cube map | `render_tier.gd` apply_world_environment, `look.gd` HQ_*, `day_night.gd` lit_params | painted trees and bushes at 23 % of their light; pale, greyed hills | same sun, fill and tone map on both |
| 2 | Scanned ground textures reach Forward+ decoded and Compatibility as stored | `ground_pbr.gdshaderinc` gp_ah | soil, mud and litter 2 to 5 x darker on the owner's screen than in software pictures | decoded alike; the turf takes the meadow's green |
| 3 | Holes in the grass: near blades filled a 44 m circle in an 88 m square tile | `grass.gd` make_buffer | 21 % of the ground bare; five of the owner's nine shots stand by a hole | filled edge to edge |
| 4 | Dry hollows taken for standing water | `terrain_lit.gdshader` water_level_near | nest hollow drawn as wet mud with a stair-shaped edge | reads the real lakes |
| 5 | Blades without a normal, drawn from both sides | `grass.gd` blade_mesh | lit and unlit blades mixed | one normal for both sides |
| 6 | Forward+ extras (by reading, never seen here): SSAO also on sunlit ground, SDFGI replacing the fill with the sky's cube map, volumetric haze | `render_tier.gd` | haze: 30 % of a surface 160 m away (density 0.0022); the other two not quantified | off in the default look |
| 7 | Contrast 1.06, saturation 1.12 on Forward+ only | `render_tier.gd` | small | removed |
| 8 | Camera, hour, place: cinematics at 0.5 to 1 m, long lens, always 17:00, old valley, grass cleared round the actors | cinema scripts | a low camera hides the ground between blades | play keeps its own camera |

Checked and not a cause: physical light units and auto exposure (off), blade count (252 000 in both), wind, the graphics tier. Not checked further: creature skins (their emission is taken as linear only on Forward+, which would make them brighter, not darker), TAA, soft shadows.

**Three looks for the owner to compare:** `clear` (default: none of the extras), `soft` (contact shadows in the fill only, a little glow), `rich` (SSAO, SDFGI, haze at half its old density, glow). F10, Light, `look3d`; or settings `world_look`; or `CPORE_LOOK=`.

**The owner did not play at night.** The notes tool writes `tick / 500` and forgets the 08:00 start (`devtools/notes/note_meta.gd:182`, `flag_mode.gd:256`). Real hours: 10:05 to 16:53. The label is fixed on `fix/play-notes-1224`.

## What changed
- **Light:** Forward+ now uses the self-lit path's sun, fill, tone map and exposure; ground, grass and water take a third of it (`LIT_K`), which is what the self-lit ground takes. `CPORE_HQ_TONEMAP=agx` brings AgX back for an A/B. This departs from the text of hold A182.2 ("linear exposure 1.0") no more than the game already did: Compatibility has always been ACES.
- **Grass:** four nested tiles filled edge to edge, 0.75 / 1 / 1.8 x blades on light / medium / high; blades shrink away with distance; it lies down round **every** creature near the player (it was only the player); 0.20 to 0.42 m tall.
- **Night:** one night on both renderers, under 40 % of midday, with a grey fill on ground, trees, rocks, nests and eggs.
- **Trees and bushes:** solid crowns show leaves and a ragged outline, and are twice as bright (still darker than the meadow). Shader only; placement untouched. This changes numbers approved in A189, so it needs the owner's eye.
- **Rocks:** relief from their own photo texture, some moss on top, earth at the foot.
- **Hills:** they take the meadow's colour where the blades end. Cliffs: only their light changed.

No new asset was added, so there is no new credit. No sim code was touched.

## Rules and their tests
| Rule | Test |
|---|---|
| Blade beside a creature at most 0.6 of the starter's belly (0.164 m against 0.171 m) | `test_grass.gd` |
| No empty square in any grass tile; thinnest at least 60 % of the mean | `test_grass.gd` |
| Ground at least 0.10 on screen (0 to 1); creature at least 0.18 and 1.25 x the ground; at least 75 % of it visible | `make godot-valley-look-check`: 5 places, 4 hours, both light paths |
| Night under 40 % of midday | `test_night_light.gd` |

Measured on the stand-in for Forward+, 7 places x 4 hours, worst still of each hour. "Before" is `1a940657` with its ground textures decoded as Forward+ does.

| Hour | Ground before / after | Creature visible before / after | Stills breaking a rule before / after |
|---|---|---|---|
| 11:00 | 0.15 / 0.33 | 63 % / 90 % | 5 / 0 of 7 |
| 17:00 | 0.09 / 0.25 | 56 % / 89 % | 2 / 0 of 7 |
| 19:00 | 0.01 / 0.11 | 69 % / 98 % | 6 / 0 of 7 |
| 01:00 | 0.01 / 0.15 | 59 % / 94 % | 7 / 0 of 7 |

The self-lit path: 28 of 28 pass. The two paths differ by at most 18 % in mean ground brightness by day (nest, herd and ridge); at 19:00 Forward+ is about 30 % darker.

## Performance (software OpenGL: only before against after means anything)
Mean of seven views (`soak_render.gd`: the six soak views and the 40 m overlook), self-lit path, no MSAA. Draw calls did not change.

| Tier | Draws | Triangles before -> after | Frame time before -> after |
|---|---|---|---|
| light | 455 | 2.10 M -> 1.91 M | 762 -> 651 ms (-15 %, two runs each) |
| medium | 1042 | 3.86 M -> 3.86 M | 6.7 -> 7.5 s (+11 %, one run each) |
| high | 1487 | 5.92 M -> 6.53 M (+10 %) | 10.9 -> 12.0 s (+10 %, one run each) |

The machine was shared and runs of the same build differed by up to 18 %, so medium and high are only indications. The Forward+ cost was not measured; the default look now leaves out SSAO, SDFGI, haze and glow, which only cost there. Measured before the last shader edits (texture decoding, one soil constant).

## Suites
| Suite | Result |
|---|---|
| Unit tests (`godot-test`, with grass, night, looks) | 5105 checks, 0 failures |
| First quest e2e | tick 4015, `013f320e700c9997`: unchanged |
| First-loop valley check (herd, mound and pass hidden from the nest), first steps, nest edit, trap sweep, water | pass |
| Goals, three times | pass |
| `godot-heights-test` | FAILS on step time only (85.8 us, limit 50). Same on `1a940657` (85.3 us) |
| `godot-flora-climate-test` | FAILS 1 check (woody plants in desert). Same on `1a940657` |
| `terrain-test` | FAILS on the river statistics of seed 31337. Pure C, and this branch changes no C; not re-run on the base |

## Art we already have
- Owner's `~/Descargas` and `~/Downloads`: nothing that looks like nature art, judging by file names only.
- `~/Desarrollo/cpore-refs/`: reference photos, animal scans and videos. Not usable.
- **In the repo's lab branches** (`lab/biome-look-1`, `lab/forest-real-2`; Poly Haven, CC0, rows F5 and F9 of that branch's `docs/RESOURCES.md`): six mossy rocks, shrubs, ferns, a stump, a fallen log, dry branches. Not used: they are realistic and A180/A189 want plants painted. The rocks are the best candidates.

## Shopping list (nothing downloaded)
| Item | Licence | Size | Why |
|---|---|---|---|
| Boulder 01, https://polyhaven.com/a/boulder_01, glTF 1K | CC0 | 6 MB | the mound's big rock |
| Coast Rocks 01, https://polyhaven.com/a/coast_rocks_01, glTF 1K | CC0 | 22 MB (heavy mesh, must be decimated) | stream banks |
| Leaf Set 004, https://ambientcg.com/view?id=LeafSet004, 1K JPG | CC0 | not checked | leaf cards for bushes and crowns |

## Proposals, not done
- **Start at 10:00 instead of 08:00.** A day lasts 24 real minutes (500 ticks an hour at 10 Hz), so light starts to fall (18:00) after 8.3 minutes from 08:00 and after 6.7 from 10:00: a higher sun at the start for a shorter first day.
- Clock speed: unchanged.

## Not verified
- **Nothing was seen on a real GPU.** The stand-in (`CPORE_LIT=1`) has no SSAO, SDFGI, volumetric fog or TAA. It also draws no refraction, so streams look like a brown track in those stills, and the sun's shadows are off, because Compatibility adds a shadowed sun after the tone map and comes out too bright.
- Creature skins on Forward+ now get the 4.4 sun; their look there was only seen on the stand-in.
- `bash build/gpu_look_capture.sh` (owner only): five places, 08:00, 11:00, 14:00, 17:00, the three looks; one sheet per place, `sheet-all.jpg`, brightness and GPU milliseconds. Tried in software on two places; not run on a GPU.
- Software pictures of the engine-lit ground taken before this branch, by any agent, show it too bright (cause 2).
