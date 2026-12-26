# Cinematics for the prologue: result

# Round 4 (2026-12-23): second rough pass, after the critic

With the eyelids: egg theft 7.5 s, the giant 12.7 s, the first evolution 7.0 s. Every frame of the three 30 fps clips was looked at. Proof frames: `docs/evidence/cinematics/critic-{egg,giant,evolve}.jpg`, reading order left to right. One frame every 0.2 s: `rough-*.jpg`.

## Causes found
| Fault | Cause | Fix |
|---|---|---|
| Broken neck at the bite | Only the place of the jaws was solved, not which way the muzzle points; the body stood too near | `cine_puppet.gd` `_bend`: place, heading and roll over every neck joint, with a limit per joint; it stands 0.72 m from the egg |
| Egg swallowed | It was held by its middle | Held by one end, long axis outwards, front teeth of both jaws on the shell, about 29 % of its length behind them |
| Wrong first frame after a cut | Cues due at 0 s started from the pose of the shot before; the first picture was also posed twice in no time | `settle`: 36 hidden frames before the cut, those cues already done. Test: between the first two pictures of a shot no head moves over 10 cm (giant 20 cm) and no body turns over 2.5 degrees |
| Square dust, gameplay rings, black opening | Effects of play drawn on the actors of the scene | Off for actors marked `cine`; soft round dust; the dark holds 0.25 s before play returns |
| Egg track 20 dB under the giant's | The bite and grass files peak at -35 dB | `LEVEL` in `cine_director.gd` brings each file to a common peak |

## The egg's size
0.46 m, the game's own, is held believably by one end. No smaller egg is needed.

## Eyes, for the integrator
Keep the real part of `eb7f03cb` whole (genome, fingerprints, tools). From this branch keep `eye_looks.gd` `STYLE`, `action_rig.gd` and the lid metadata in `creature_parts.gd`: they sink, rim, widen, close and turn whatever eye the starter has. `NATIVE` is only for a starter without an eye part and is not drawn when it has one; it can stay or go. The films here use the native pair, which has the real part's place and size.

## Checks
- Cinematics, seeds 1, 7 and 42, played, skipped and off, plus hook, far and long runs: 0 failures. The bite closes 19 mm from the egg and nothing slips after.
- First quest golden unchanged: tick 8371, hash `70589d78ff8dd7a9`. No C change.
- Green: actions, studio, godot-test, nest-family, parts-nest, play, alpha-release, nest-edit, first-steps (seeds 1, 7, 42), goals.
- Red on the base too: creature (6 checks of `skeleton, joints, contact and reach`), camera (1).
- Found by `first_steps_test` seed 1: the look-only eyes counted in a body's height, which moved the camera and the bot's real click, and that fight ended differently. `rest_aabb` (creature.gd) leaves them out now; the run gives the base's ticks again (4422). A real eye part does count, so with `eb7f03cb` this seed may play out differently.
- `editor_eye_test.gd` changed: it pressed the centre of the eye's box, which fell in a gap of 2 to 4 px between lid and globe once the eye was sunk. The area that picks the eye is about the same size with and without the sinking (probed on a grid), so the test now aims at the globe, up to 6 px beside its centre.

## Weak points
- Nobody has heard the tracks. Peaks: egg -8.0, giant -5.5, evolve -6.0 dB.
- Giant and egg are slightly over the critic's length (12 and 7 s).
- A small dark tear shows above the giant's eye when it has turned; not the shadow map and not the lid's skirt. Cause not found.
- The peek and the look are seen from opposite sides, so they do not share a screen direction.
- The thief's back hides the egg while it runs off.
- The old body lies down with its head round; it is not a real curl.
- Evolution: the new body is a test body with four spikes; how changed it looks depends on what the player bought.
- Software rendering only.

# Round 3 (2026-12-23): fixes, acting, rough pass

Three staged cinematics at rough-pass quality: egg theft 9.5 s, the giant 15.3 s, the first evolution 9.0 s (with the eyelids). Bite, friend and mound are a camera nudge of 0.7 to 1.0 s; their long versions are behind `LONG` in `cine_director.gd`. Page, not committed: `build/parts-review/cinematicas/index.html`. Switches: the table at the end of the brief.

## Causes found
| Fault | Cause | Fix |
|---|---|---|
| No eyes on the starter | A244: its genome has no eye part, by an earlier owner decision | A native pair, look only: `eye_looks.gd` `NATIVE`; genome, sim, budget and editor list unchanged. Garfio and Coloso already had eyes |
| Teeth and nostrils leave the lips when a head turns | The mouth's rigid parts hung from the last spine bone, the skull's skin from the head bone | `creature.gd` `_attach`: never past the head bone. Affects every creature with a skull mouth |
| Giant's jaw | It wore another animal's head | Its own look `coloso` in `craneo.gd`: caribou and moose skull, horse mandible, all CC BY 4.0 |
| Giant gaping in its close shot | An idle fidget (a yawn) of the action layer | No fidgets while the cinematic pose is on |
| Slow or endless cinematic | The slow motion of a kill was still running | `island.pointer_restore()` when one begins |
| White line, dotted bright edges | A sunlit sliver of the hiding rock; the low sun grazing the skin with the shadow bias of play | Rock moved and turned; bias 4.0 while a scene plays. Some lit specks remain on the giant |

## Shared files, for the integration agent
`creature/creature.gd`, `creature/eye_looks.gd`, `creature/craneo.gd`, `actions/action_rig.gd`, `actions/action_body_map.gd`, `game/stage/stage_ui.gd` (the evolve hook), `game/data/coloso.json`, `tools/eval/skull_tables.py`, `tools/eval/looks/skull-base.json`.

## Checks
`godot-cine-test` on the final code, all green: seeds 1, 7, 42, each played, skipped and off; the quest hook (seed 42); the giant from 75 m (seed 1); the long versions (seed 7). Every tick has the same world hash as the run without cinematics. The jaws close 8 to 19 mm from the egg's middle and the egg then slips 0 mm. The evolve hook was run once through the real nest editor (film run).

| Suite | Result |
|---|---|
| first-quest e2e | tick 8371, `70589d78ff8dd7a9` |
| test 4889, play 251, actions 555, goals 41, first-steps 63, studio, nest-edit, nest-family, parts-nest, alpha-release | 0 failures |
| camera | 4, 1 failure: the known red |
| creature | 1646, 6 failures: the same six fail on 822a19c1 |

The suites ran after the shared creature fixes; later edits were inside `game/stage/cine/` and its test. ui, social and verb-target were not run.

## Weak points
- Garfio's near foreleg hides part of the moment the jaws close; the next shot shows the grip clearly.
- Walks: the actors change gait on short paths (small gallop steps), dust is square puffs, some foot sliding was not measured.
- The scout that steals in the cinematic is a double; when play returns, the real one is where the world left it.
- Evolution: the shell is a plain shape; its holes and spikes are stand-ins. The new body used in the clip is a test body with four spikes.
- The giant's weight shift is still faint.
- Nobody has heard the three cue tracks. Nothing was seen on a real GPU.

## To check again on the new valley terrain
The giant's face against the sky (shot 6), the pass behind the last shots of the giant and of the evolution, slopes under the hiding rock (the scene looks for flat ground within 14 m) and around the nest.

# Round 1

Branch `ui/cinematics` on `ui/first-steps` (822a19c1). Front end only: no C, no event id, no snapshot number. Brief: `docs/briefs/cinematics.md`. Frames: `docs/evidence/cinematics/*.jpg`. Clips and owner page (not committed): `build/parts-review/cinematicas/index.html`.

## Built
| | Length | Trigger | Time while it plays |
|---|---|---|---|
| Egg theft | 5.5 s | event 35/1 | paused; shows the past and a copied world's next 2 s |
| First bite | 4.6 s with the hand-back | the player's first mouth bite that hurts, under 2.5 m | paused; the past, then a living still |
| Giant | 8.3 s | `island.cine.play("giant")`; until a quest step calls it, the first clear view within 45 m | paused; living still |
| First friend | about 5 s with the hand-back | event 36/6 | paused; living still |
| Mound breaks | 4.6 s | event 34/1 | paused; the past and a copied world's next 3 s |

Designed only: first death and next egg, the new body, the end (see the brief).

## The giant: what exists and what is missing (A257)
Exists:
- A mark, "Pass guard" (5, -174), about 175 m north of the nest, in `data/islands/greybox.island.json`; a grey 5 m stand-in drawn there by `valley_props.gd`. The base e2e wants its tip inside the opening view.
- A body for the shot: `cine_giant.gd`, the Merodeador at 1.33 (the zoo's "giant"), at the stand-in's place. It breathes, turns its head to a player within 90 m, and roars on cue. Visual only. The stand-in is drawn again when cinematics are not allowed (tests) or in the grey view.
- A developer jump to 12 m from it: `fast_playtest.gd`, beat `pass`.
Missing:
1. The step in `first.json` (after `evolve`) with a goal position, and its done test in `first_quest.gd`: the player is inside the overlook's radius.
2. The overlook mark from the terrain branch, and the "Pass guard" mark moved if the pass moves. The giant follows the mark by itself.
3. The end card now starts from `_end_soon()` when the last step is done. It has to wait: `island.cine.by_sight = false` at setup; at the step's end `if island.cine.play("giant"): await island.cine.finished`, then the card. `play` returns false when it will not play (seen, turned off, menu open): show the card at once.
4. The Coloso itself in the sim (FL6): no entity, no collision, no behaviour. The player can walk through it. Event id 38 is reserved and unused.
5. A body of its own: today it is a big Merodeador.

## Hooks in shared files
`island.gd` (builds the director, saves and loads what was seen), `game.gd` (setting `cinematics`, on), `menu.gd` and `strings.gd` (one row), `scenario.gd` (one key), `Makefile` (`godot-cine-test`).

## Checks
`godot-cine-test`, seeds 1, 7, 42, final code, all green: play 64 checks each, skip 54, off 6, the hook 65, the hook from 75 m 65. The player's inputs are recorded once with cinematics off and replayed with them on: every tick has the same world hash. Each plays once, ends by itself, is skipped by a key after 0.5 s and not before, does not play again after save and load, and leaves camera, HUD, input and health as they were.

| Suite | Result |
|---|---|
| first-quest e2e | 27, 0; tick 8371, `70589d78ff8dd7a9` (run again on the final code) |
| `godot-test` | 4889, 0 |
| `godot-play-test` | 251, 0 |
| `godot-actions-test` | 555, 0 |
| `godot-goals-test` | 0 failures |
| `godot-first-steps-test` | 0 failures |
| `godot-alpha-release-test` | 32, 0 |
| `godot-camera-test` | 4, 1: "no camera snaps" (1961), the known red |
| `godot-devtools-test` | 6791, 0 with a 3000 s limit (541 s); the target's own 600 s limit ran out once on the loaded machine |

Goals, first-steps, actions, camera and play ran while the giant's framing was still being edited; those edits are inside `cine/`, which these suites do not run (cinematics are off in tests).

## Known faults
- Bite in tall grass: blades cross the picture, and the scout's leap carries it out of frame for about half a second (seed 7).
- Friend: grass in front, and a sibling can stand before the friend. The player is not in the close shots; the hand-back shows it.
- Mound: a friend's back covers part of the mound (seed 1). The mound and its dust are plain shapes.
- The dropped egg in play is a faceted lump 0.84 m tall; the carried egg is smooth and 0.46 m. During the bite the dropped one is drawn at 0.46 m and goes back to its size at the hand-back.
- Giant: at 75 m it was filmed with the giant stood on a cliff side in today's valley, not at a real overlook.
- Later occurrences play nothing (the brief allowed a 1 s accent).

## Not verified
Sound (every run used the dummy driver), a real GPU, feel at normal speed, a hitch when the world is copied (up to 145 ms on the loaded machine), the new valley terrain.
