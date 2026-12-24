# The creator in one branch: result

Branch `integration/creator`, worktree `cpore-wt/creator-int`, from `fix/creator-solid`. Brief: `creator-int.md`. Not merged anywhere.
Owner page (local, not committed): `build/parts-review/creador/index.html`. Evidence: `docs/evidence/creator-int/`.

**It holds together.** The four packages work as one creator, from E at the nest to the hatched body, and nothing a player can do in it was found to break it, lose the body or charge wrong. Two things need a word from the owner first: whether a spike on the crest is one or two (oddity 1) and the list "For the owner".

## Merges
| Branch | Tip | Textual conflicts |
|---|---|---|
| `fix/creator-solid` | 51a7c453, then bc9d5d56, then 38f224f1 (tests and docs) | one, in a test: how many openings the memory check does (40) |
| `ui/creator-live-drag` | c34a50cc | none |
| `ui/creator-hand-camera` | 3acc750d | none |
| `ui/creator-fade-reward` | 7187669e | none |

What did not fit together was in the tests and in four places of the code (below).

## Fixed in the merged tree, a test each
| Problem | Cause | Test |
|---|---|---|
| "Fauces" tile blank | both explanations given are the same one: while `welded` is on, the mouth is grown from the head and the part maker returns no mesh. The baker now asks for the loose kind, which is the one the hand carries. (`play-notes-1224-result.md` lists it as not fixed: it is, here) | `test_thumbs`: every tile of the alpha has a picture (failed on fauces before) |
| Ring of actuators on the hip of the five legs without joints | it took the foot from the joint handles, which those legs lost | `creator_solid_test` ring_on_leg; seen on screen on all six kinds |
| DNA card moved on release, not when the part leaves the body | a part held off the body still counted | `test_hand` balance: card, green button and tile price, off and back on |
| An eye yielded to a vertebra when a leg root lay under the skin there | two rules met: "the vertebra you see wins" and "eyes first" | `test_picking_order` at 13 m |
| The nest's drawer offered whole other bodies, "Al azar", "Copiar genoma" and files; Ctrl+S and Ctrl+O worked there | never hidden. Now behind the game's dev flag (`devtools/dev.gd`: off in a release export and with `--no-dev`). The creator of the start screen keeps the player's own New, Save and Load | `creator_solid_test` no_dev_tools, both ways |
| A spike on the tail was a speck, 8 to 12 px | the size was fitted to the thin place and the spike's builder multiplies by the thickness again. On a thin place a part is now drawn at least half of what the thickest place gives (`THIN_LEAST` .5, starting value): 32 to 35 px. New parts only | `test_hand` tail_seen (30 px); `cola.jpg` |
| Red balls while the pictures load | placeholders. Now the sign of the part's kind, faint | no_balls; `abriendo.jpg` |
| "Grip" in Spanish; the file name "Starter E: First loop" as the creature's name; "8.0 ADN" | "Agarre"; the name field is empty and says "Ponle nombre"; the decimal was in a tooltip that A260.8 had already removed, now guarded by a test over every text of the creator. This tree's end card and start screen do not show the file name. The name inside the data stays: looks are looked up by it | words |
| Memory grew with every evolve or load | bodies that left were never freed: `actor_driver.gd` and its own controller held each other, and so did the legs of a creature. 30 reloads with six bodies: 6.83 MB each before (224 -> 442 MB), 0.00 now (232 MB, flat). What stays is the cache of up to 32 bodies, on purpose | reloads (30) |
| An engine error while drawing the arc when a chosen part falls beside a close camera (found by the bot, seed 20) | its place on the screen was millions of pixels away; now no arc there, as the spine's arrows already did | `test_hand` arc_far |
| After pulling a part off, the white spine and its arrows came back with the pointer far away | the hover of before the press was kept (found by hand) | `test_hand` shiver |

## Tests changed, one commit each
| Test | Now says | Decision |
|---|---|---|
| `test_budget` | a part too dear: red price and shake, no sentence, no tooltip | A260.8, .16 |
| `editor_exit_test`, `editor_exit_owner_test`, `make proof` | leaving without evolving asks nothing and the world is the same to the byte; the model has a new planted bug, `cancel-asks`, and catches it. The studio outside the nest still asks | A260.7 |
| `editor_fuzz` (the bot), `creator_solid_test` badge, delete in hand | tabs are clicked, the one arc turns a part. The badge check had been passing on nothing since hover stopped opening tabs | A260.13, .9 |
| `creator_solid_test` bead | the green ball is gone: no ball or ring is drawn, the arc runs outside the part | A260.9 |
| `creator_solid_test` fitted_balls, joint_balls | were listed as failing; normal cases now | package 1 |
| `creator_solid_test` open_close | 40 openings instead of 12, same limit (.1 MB each). Over 80 it is .026 MB and no node left | - |
| `test_picking_order` at 45 m | measures the nearer copy of a mirrored part; it measured the gap between copies | plan row 14 |
| Creator score, last height | equal to our own at the start, and the camera's distance must hold; the reference backs off, ours no longer does. 62/63 -> 64/64 | A260.11 |

New `make godot-creator-hand-test` (hand, camera, fade); `godot-studio-test` also runs `test_live_drag` and `test_thumbs`.

## First-quest golden
4015 `013f320e700c9997` -> 4015 `23e7fafb30158c3a`. With weapons back at 1.0 the merged tree gives the old hash. Same tasks at the same ticks (dig 3745, wings 3910, fire 4007), same position, health and DNA; the state is identical at all 143 observed ticks. The snapshots are identical to the byte at dig and wings; after the evolution (3919) only the `size` of the fire gland differs, .274 -> .548, and the hash fields with it.

## Runs on the merged tree
Load: from about 19:35 the machine was overloaded (load 20 to 138 on 16 cores). Taken under it: the last `test_hand` run and the bot's seeds 20 to 27. No failure there was a matter of time.
On the final code unless marked.
| Run | Result |
|---|---|
| `creator_solid_test` | 385 checks, 0 failures |
| `test_hand` 227, `test_camera_keep`, `test_editor_fade`, `test_live_drag` | 0 failures |
| `test_studio` 944, `test_interaction` 202, `test_budget`, `test_thumbs`, `test_picking_order`, `test_editor_pass`, `test_weld`, `test_spine_chain`, `test_vertebrae` | 0 failures |
| nest edit, nest family, exit | 0 failures |
| editor eye, exit (owner's case) | 0 failures, before A263.6 |
| First-quest e2e | pass, 4015 `23e7fafb30158c3a` (the later fixes do not move it) |
| `make godot-creator-score` | 64 / 64; gates studio and first quest pass; the interface gate fails on one line, "Befriend keeps the petals around the target", which also fails before us |
| review-feel, review-rules | pass |
| `make proof`, creator score, first-steps, `test_hand` and the studio tests | pass, before A263.6, which touches only the siblings and one line of the save. `proof` was started again after it and stopped unfinished (machine overloaded); it models the core, which did not change |
| goals x7, `test_spine_v`, skip | pass, before the last round of fixes; not run again |

### Bigger weapons on the six valley bodies
The numbers below come from commit 6676a9dc. Since then nothing in `core/`, `locomotion/`, `actions/` or the bodies has changed; `creature.gd` only frees itself. `play-notes-1224` moves the walk, so compare against a baseline taken after it.
Their own bodies do not change (their sizes are in their data). Faults, now / baseline: starter 479 / 497, Rondo 386 / 542, Zanco 4 / 5, Espinodo 83 / 107, Garfio 717 / 4068, Merodeador 215 / 1712: the same numbers as `alpha-candidate-4`.
With a spike added by the creator's own sizing, on the back and on the flank, reduced motion set, faults at size x1 -> x2:

| Body | Back | Flank |
|---|---|---|
| Starter | 63 -> 63 | 62 -> 64 |
| Rondo | 65 -> 34 | 33 -> 35 |
| Zanco | 2 -> 2 | 0 -> 0 |
| Espinodo | 15 -> 15 | 14 -> 16 |
| Garfio | 113 -> 110 | 102 -> 100 |
| Merodeador | 42 -> 43 | 37 -> 38 |

Together 548 -> 520, never more than 2 worse. Symmetry: all bodies pass, and all 24 with the spike.

## The bot
300 steps a seed, `noshrink`. 27 of the 30 seeds ran; 28 to 30 did not, the machine was overloaded (a seed went from 2 to over 20 minutes). 25 clean, two breaks, both understood:
| Seed | What it showed | Shrunk | Cause |
|---|---|---|---|
| 20, step 118 | "triangulation failed" drawing the arc | choose a part, then bring the camera level with it, close (by hand; the case is `arc_far`) | game: fixed. The 119 steps replayed and the whole seed run again are clean |
| 25, step 177 | the body in the valley is not the one accepted: a second "Fauces" went from level 1 to 2 | a mouth of level 2, put a second one on, Evolve | the bot's rule: a level belongs to the kind of part in the core, and the price was right. Rule corrected; the two bodies it printed are equal under it (the replay itself was not finished) |

Seeds 1 to 18 ran before the siblings' change, 19 before the arc's, 20 to 27 on the final game code.

## By hand
At the nest, "Crece con las púas", 247 DNA, real pointer and keys, 1280x720 and 1920x1080 (`creator_int_hand.gd`). Open, carry, place, move, turn, size, undo twice, redo twice, take off, put back, leave without evolving (same body, 247 DNA), open again, evolve, reward shot, back in the valley with the task ticked. Nothing broke. Oddities:
1. **One spike or two is luck.** The same gesture on the top of the back gave one centred spike one time and an overlapping pair the next: a part centres only within 8° of the middle line (`MID_MIN_SIN` .14, `model.gd`), and from the opening camera the crest answers at 14 to 22°. A260.15 wants it centred. I suggest .4 (24°), checked with the bot.
2. **The white spine covers a small part while the wheel sizes it** (`13_grande.jpg`): the pointer is on the body too. I suggest hiding it while the pointer is inside the arc of the chosen part.
3. The tile of a part already on the body shows the price "0".
4. In the reward shot the shell hides the front legs. `ui/cinematics` replaces that shot.
5. "PAUSED · tick" in the hatch frames is the developers' chip, not in a player's build.
6. At the alpha's real moment everything on offer can be paid (8 and 16 of 247 DNA): the shake of a part too dear is never seen there. Its picture comes from a test start with 8 DNA.

Moments nobody had tried, one scripted check each (`creator_solid_test`), all pass:
| Moment | What happens |
|---|---|
| In a fight at the nest | E is the dodge; no road opens the creator |
| Dead | nothing opens; once back, the creator opens as always |
| The scout walking off with the egg | opens; not one tick passes; on leaving the scout is where it was, with the egg |
| First steps on, before the task | opens, answers, leaves; no strip yet. At its own task: `tira_*.jpg` |
| Esc, P or the window losing the focus with a part in the hand | still in the creator, no menu, empty hand; Esc and lost focus put the part back |

## For the owner (nothing changed)
| What | Picture | Recommendation |
|---|---|---|
| The creature turns by itself after 6 s | `giro_0s.jpg`, `giro_12s.jpg` | remove: it moves the place the player was aiming at, and A260.11 keeps the camera still |
| Ring of a limb: "Necesita exoesqueleto: añade placas", written twice (by the button and at the bottom) | `anillo_pata.jpg` | remove both; the dimmed button says it. If one stays, the one by the button. For the alpha, better no ring at all: nothing in it is earned there |
| "Aún no tienes ninguna. 2 por descubrir: peleas, amigos, huesos y fósiles." | `vacia_arms.jpg` | remove; the tab is already dim and the drawer empty |
| Tooltip of the DNA card | `adn.jpg` | remove; it repeats the number beside it and the price on the button |
| First-steps strip inside the creator: "Arrástralas a tu cuerpo", "Haz clic en las púas y luego en tu cuerpo", "Ahora, tu cuerpo" | `tira_1.jpg` | keep the frame round the tile and the button, drop the sentences (A260.8 says no instructions in the creator) |

## A261, reshaping the body: where its limits go
`godot/studio/model.gd`. Seven functions change the shape and every one ends in `_touch(); end()`: `bend_end` (ends of the spine), `pull` (inner vertebrae), `set_node_radius` (thickness), `add_vertebra`, `remove_vertebra`, `scale_part` for a leg, `set_leg_joint`. A limit goes just before `_touch()`, measured from the body the creature hatched with; a comment at `MAX_NODES_EDIT` says so. `studio.gd` needs no change: a handle that stops simply stops following. The body handles are as before; nothing of A261 is built.
Until then a body can be stretched until it is absurd (hips 7 m up) and it is accepted; the bot warns of it about once in 60 long seeds.

The shape survey (`test/creator-shape` 1c826c74) names the same seven. On this tip they are at `model.gd`: `set_leg_joint` 410, `scale_part` 444, `pull` 642, `bend_end` 703, `set_node_radius` 780, `add_vertebra` 793, `remove_vertebra` 825 (its lines are about 20 lower: weapon sizes were added above).

## A263.6, the siblings' shape: done here
"Hecho" with another shape used to reshape the siblings on screen while the core kept their size. Now the island keeps the body of the last evolution for them (`_family_genome`, `island.gd`) and they change with the next one. Their paint still follows the player's at once. A save says it in its `.json` (`family_genome`); an older save has the player's body, as before. Nothing in the core. Test: `creator_solid_test` siblings_shape. `fix/play-notes-1224` also edits `island.gd`, no conflict.

## The later merge into `integration/alpha-candidate-4`
Dry run with `git merge-tree`, no tree touched.
- `integration/alpha-candidate-4` 1a940657: fast, no conflict.
- `fix/play-notes-1224` e03b73e2: no textual conflict. We meet in `godot/game/stage/stage_ui.gd` (`open_nest_editor`: its `mouth_guard.gd` line and our fade and return, both stay) and the `Makefile`. I built the two together in `build/` and tried its rule with our hand: pulling the only mouth off, or Del on it, puts it back at once, same body, nothing pending; its `play=mouth` passes, and so do our `creator_solid_test` and `test_hand` on the two together, but for one thing to fix at the merge:
  **its `mouth_guard.gd` leaks the creator's document at every opening** (.217 MB each, caught by open_close): the lambda connected to `model.changed` keeps the model alive. With a `weakref(model)` taken before the lambda and used inside it, .026 MB, as ours. Tried in a scratch copy; I did not touch their branch.
  It undoes the loss of the last mouth on the spot, so to change mouths the new one goes on first. Its proposal that the core also refuse a body that cannot bite is not done.
  It changes the walk, so its `eval-collide` baseline will move.
- `art/valley-look` 25159a1d: no textual conflict; only the `Makefile` in common.
- `ui/cinematics` 8e196df0 has an older base: nine files conflict with candidate-4 even without us (three map pictures, `craneo.gd`, `creature.gd`, `coloso.json`, `grass.gdshader`, `cine_giant.gd`, `strings.gd`). We add `stage_ui.gd` in `reload`, and we also touch `creature.gd` (`_notification`, before `solve_legs`) and `actor_driver.gd` (`_on_footfall`); keep both, they are the memory fix. In `reload`: keep `hand_over_new_body(old, evolved_now)` and put first inside it `if evolved_now and island.cine != null and island.cine.evolve(old): return`. Its evolution shot must then pass `test_editor_fade`'s reward rule: the new part at least 40 px for at least 1 s.
- Golden: all of them still pin `013f320e700c9997`. Keep ours, run `make godot-first-quest-e2e`, and re-record once at the end only if a branch moves the simulation.
- After merging run `godot-creator-hand-test`, `godot-creator-solid-test`, `godot-studio-test`, `proof` and about ten seeds of the bot.

## Left open, not checked
- Full `make eval-collide` (286 bodies): not run, the machine had no room. It is also red before us (for example `bank:20261207`); `alpha-candidate-4` had 54,156 faults, baseline 59,175. Only the six valley bodies and the 24 with a spike were measured.
- The random-input monkey (60,000 inputs) was started twice and never reached its end. The bot covers the same ground with rules.
- A release export was not built: the hidden tools were checked with the dev flag off, which is what a release sets.
- The owner's graphics card, a real mouse, the sounds by ear: everything ran with software drawing and no sound.
- `make proof`, first-steps and goals after A263.6 (see Runs); the save with the siblings' body is checked by siblings_shape: written, read back, loaded.
- Loading a saved game in the middle of an edit.
- `test_hand` spike sizes on the tail were measured on the starter only.
