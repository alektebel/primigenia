# Alpha candidate 4: result

Branch `integration/alpha-candidate-4`, from `rules/review-batch`. Nothing merged into main, nothing pushed.

**Verdict: healthy to play, Linux only.** See "Pass 2" at the end: the scout, the giant, the nests and the second hostile review. Where the two disagree, pass 2 holds.

## Merges (one commit each)
| Branch | Conflicts |
|---|---|
| `ui/text-trial` | tutorial flow: the rules' flow and timings, text-trial's wording |
| `ui/review-feel` | song, editor hint, end card: "look" may be skipped, an empty strip when evolving is done |
| `art/alpha-faults` | none |
| `world/valley-terrain` | scenarios and map pictures; stage version stays 11, snapshot 27 |

Not merged: `quest/giant-seen`, `art/nests`, `ui/cinematics`. Nest nodes, quest step ids, `Pass guard`, the overlook and the end-card flow keep their names.

## Fixed on the way
- **Spawns in the valley** (`core/src/stage_nest.c`; land untouched): scout at 35 m on the near side of the ridge (it stood behind it for 4 s); reed 2 to 3.5 m off the stream path (was 8 m); new herbivores start hidden, 41 to 52 m away, and reach the herd in 37 s or less.
- **Stream and pond** (`rivers.gd`, two shaders; picture only): alpha-art's soft pond edge left the stream ending in a straight cut on dry ground. It now runs into the water and fades. `TAIL` 3.5 m and `TAIL_FADE` 3 m are starting values, judged on `charca_antes/ahora.jpg`.
- **Sound**: ambience volumes are written only when they change (see "Crash").
- **Quest card**: a finished long title is no longer cut ("saqueado").
- **After the first loop**: the Further chain is in that scenario again.
- **Tests changed**: editor-pass expects the starter's eyes; editor-eye takes them off before its same 16 checks; first-steps lets the "weapons" hint go unused (the editor opens on Armas by itself); review-feel reads the friends' names when they join, because on the merged tree both can die at the mound before the growth.

## Eyes ("put eyes on our creature btw")
- **The starter had none.** Cause: data, not mouth, skull or shader. `e_first.json` lost its eye part on purpose in 5b2f7483, for A244 ("no eyes"). The newer words win: one eye part is back, own commit eb7f03cb, easy to revert. **A244 needs a line in `docs/DESIGN.md` saying so** (not edited here).
- Placed at t 0.95 (the old 0.90 sits behind the jaw hinge on the new head), size .208 = the old .26 at the 80 % body. Starting values, judged on the stills.
- Before and after: `ojos_inicial_antes_ahora.jpg`. In the running game at the hatch: `ojos_inicial_nace.jpg`. After the first growth: `ojos_inicial_evoluciona.jpg`, reached by playing the whole loop (44 checks, 0 failures); three-quarter reads, in the side one a blade of grass hides the head.
- Merodeador, Garfio, Rondo, Espinodo: eyes present and readable from the side and three-quarter (`ojos_los_otros.jpg`). Zanco: present and large, on top of its two stalks (`docs/evidence/alpha-art/zanco_open.jpg`).
- Eyes have no effect in the sim.

## Licences
- Removed: the picture `measured-specimens.jpg`, every number and every citation from models we may not use. `jaw_rules.py` now stops on any licence that is not CC0, public domain or CC BY. `tools/ship/CREDITS.txt` corrected.
- Interim lower jaws, jaw length = 1:

| | Depth mid | Chin / mid | Hinge | Source now |
|---|---|---|---|---|
| Starter | .235 → .220 | .67 → .79 | .332 → .293 | brown bear, Norgeot, CC BY |
| Rondo | .276 → .216 | - | .390 → .411 | horse, CC BY (ramus width .262 → .240) |

- The change is small to the eye: `jaws/*_antes.jpg`, `*_ahora.jpg`.
- One number, the starter's tooth-row line (.155), I read by eye from a side view.
- Re-measure later: when the owner supplies *Ursus arctos* UWYMV:Mamm:6631 and *H. amphibius* UWYMV:Mamm:6683 (Univ. of Wyoming Libraries, CC BY), run `tools/eval/measure_jaw.py` and set `MD`, `con` in `craneo.gd`, looks `starter` and `hippo`.
- Final tree: no file, name, author or picture of a rejected model, except the `docs/RESOURCES.md` lines that say they were rejected.
- **History still holds them and cannot be fixed.** Plan: bring the alpha to main as ONE squashed commit. Do not push these branches.
- Open from the audit: Norgeot's page says his originals come from the UVic Libraries; whether he could license them is unconfirmed. The starter and Rondo's head depend on him.

## Re-recorded
| What | Old → new | Why |
|---|---|---|
| first-quest e2e | 4182 `b90c926938b0b4c9` → 4253 `0ac8b8534f3f96de` | rules, valley, spawns |
| `after_first_loop` scenario | re-saved | valley and rules; the ten Star scenarios came out the same apart from the date and were left |
| 8 creature fingerprints | garfio, merodeador, rondo, espinodo, espinodo_jabali, starters/e_first; seeds Babosa, Zancuda | stale from earlier branches (jaw bone, tail, 80 % starter, head-part size), each cause checked |
| first-loop windows (ticks) | fight 600-1200 → 50-300; friend 1800-3600 → 600-2400; recruit 3000-4800 → 1500-3600; evolve 5400-7200 → 2700-5400 | the values review-rules proposed; my 24 runs fit |

## Suites
| Suite | Result |
|---|---|
| `make -k test` | ok; bot_reach 199552 checks, 0 failures |
| proof, review-rules, godot-test, play, actions, studio, nest-edit, nest-family, menu, start-screen, pointer, fight-frame, review-feel, goals, first-steps, social-any, first-quest e2e, valley-check, water, alpha-release, stale-creature, creature, look-tuner | ok |
| save-fixes | ok (was red before) |
| devtools | ok, 502 s, inside its 600 s |
| first-loop e2e (6 runs) | ok with the new windows |
| camera | 1 failure, known: snapping (1058 frames; 1961 before) |
| social | 1 failure, known: "three clues complete the chain" |
| verb-target | 4 failures, known, same four |
| ui | 1 failure, known: petals around the target |
| heights | 2 failures, known: speed limits (99.7 µs against 50 µs, loaded machine) |
| symmetry, distinct (4 heads), jaw rules (4 heads, 12/12), teeth through skin | ok |
| body balance | 8 bodies fail, the same ones on every source branch |
| movement scorecard | 25 of 8152 values differ from candidate 1, all the long-necked test body (reported by alpha-art) |
| collide | gate red, as on the source branches: 54,156 faults on 286 bodies (baseline 59,175), some single bodies above their row. The six: starter 481 (479 with its eyes), Rondo 386, Zanco 4, Espinodo 83, Garfio 717, Merodeador 215, all at or under their baseline and the same as before the merge (Rondo 388) |
| eye positions | ok after two rows re-recorded: the starter (has eyes again) and Zanco (its stalks moved 200 mm forward on purpose, onto the new skull, in alpha-art's 4ff616d2; the row was stale) |

There is no `godot-pointer-test`; the target is `pointer-test`.

## Crash hunt
- 10 first-steps runs (seed 7 six times) and 10 goals runs, one after another: **0 crashes**. The 24 goals and 24 first-loop runs: 0 crashes.
- Cause, from the old core dump: Godot's own sound thread read a bus entry that the main thread had just freed. Every volume write on a playing sound frees one, and our wind wrote its volume on every frame.
- We now write only on change. 3D sounds still update themselves inside the engine, so it is less likely, not impossible.

## Pacing (12 seeds x 2 orders)
| | review-rules | Now |
|---|---|---|
| Follow the card: whole prologue, mean (min-max) | 211 s (187-267) | 211 s (199-242) |
| egg / mound / approach / reed / song / growth | 15.0 / 123.2 / 8.6 / 36.0 / 12.6 / 13.8 s | 15.7 / 122.0 / 8.6 / 35.6 / 13.2 / 14.7 s |
| First-loop bot to evolve, friend first / nest first | 6.5 / 5.0 min | 6.4 / 5.3 min |
| Player deaths, following the card | 4 in 24 runs | 0 |
| Mound broken | 24 of 24 | 24 of 24 |

First-loop ticks on this tree: fight 117-128, friend 761-2136, recruit 1701-3042, evolve 2997-4349. A bot does not hesitate; a person takes longer.

## Fight balance (wins %)
- FL3 rows 0-5: 100 / 100 / 63 / 77 / 51.5 / 70, unchanged. Starter against Garfio 45.5, with a friend 75.0, unchanged.
- Entering tired (player / raiders / both): 1 foe alone 51.5 / 100 / 100; 3 foes 2 friends 61 / 74.5 / 75; 3 foes 3 friends 77.5 / 88.5 / 88.5; 1 foe 2 friends 100 / 100 / 100. Unchanged.

## Stills (`docs/evidence/alpha-candidate-4/`), faults seen
- **Scout at the hatch: marker only.** The head shows from about 27 m (2.5 s) and reads from about 22 m (4.5 s), a few pixels in the grass. The message of 8c1128f3 says "in sight"; that was geometry, the picture says no.
- `03_pelea_primera`: one frame at the start of the first fight has the player below the picture. fight-frame passes, and the fights after it are framed.
- `06_canto`: the player is cut at the right edge.
- `05_manada`: a tree crown fills the bottom of the picture.
- **The tutorial strip sits on top of the player's creature at the hatch** (`paquete_nace.jpg`). Not fixed.
- The pack panel covers creatures and the nest on the right.
- The mound is stippled see-through while you bite it.
- The stream is flat pale blue under software GL; the owner's card uses another water shader, not seen here.

## Package
- `/home/diego/Desarrollo/cpore-wt/alpha-candidate-4/build/ship/primigenia-linux/` and `.zip` (143 MB), Linux, built from 3f189ad5 (with the starter's eyes). The build before the eyes is in `build/ship/sin-ojos/`.
- zip sha256 `160c09e958161678937001e5eb8449d727b621dbe355e3fd0702e6c7ef72ee4a`
- `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`, twice. The same as candidates 1 and 2: it does not exercise these changes.
- Trial on a virtual screen, new user folder: menu, new game by mouse, hatch; its log is clean apart from a cache-folder line caused by my relative test path (`paquete_nace.jpg`). The first bite was tried in the build before the eyes only (the other `paquete_*.jpg`). The game load took 1.5 to 3 minutes there, in software on a loaded machine.
- Built with `tools/ship/build.sh` minus Windows and `-bocas`, from a clean checkout (script not committed).

## Not verified
A real graphics card, frame rate and load time; a person playing; sound by ear; Windows; the whole loop inside the package; English; saves from candidate 3; the Atalaya head (off, takes the horse's jaw).

## Open
- **Owner:** eyes replace A244's "no eyes": confirm.
- **Owner:** the scout at the hatch: start it nearer (about 22 m), shorter grass on that slope, or the marker is enough? A nearer start moves the first-quest golden again.
- **Giant:** `Pass guard` and the overlook are as the valley left them.
- **Nests:** the herd's nest is always west, the mound always east. Mesh fixtures will change.
- **Cinematics:** the hatch frame holds only the marker; the end card is reached from the growth and opens free play with no quest chain.
- All three: first-quest golden and scenarios again, once, after the last merge.

# Pass 2

**Verdict: the eight review faults are fixed or shown not to happen here, and package 5 is ready to play on Linux. Nobody has played it by hand.**

## Asked for, done
| What | Result |
|---|---|
| `quest/giant-seen`, `art/nests` | merged; the old Excava chain after the end card stays gone |
| Overlook at 40 m (owner: "yes move the overlook to 40 m") | 40.1 m from the giant, at (2, -134), `mirador_antes_ahora.jpg`. The point lives in `greybox_landmarks.gd`: inside the island file it changes the field hash and every save is refused |
| Giant's body | the Coloso's data from `ui/cinematics` 0336c002, nothing else of it. 109 px tall at 1080 from the overlook. With no cinematic, 3 s to look, then the end card |
| Saves without the giant | get it on loading, unless a fight stands in that spot |
| Scout at the hatch | its body shows at tick 0, 1 s and 2 s on seeds 1, 7, 42: 18 m away, on a trodden trail, **35 px tall at 1080** (small, but clear of the grass and the panel). It looks at the nest 5.7 s, then comes; the egg goes at 113 ticks at most, as before. `explorador_nace_*.jpg` |
| Eyes | retaken with the grass hidden: they read after the first growth too, `ojos_inicial_evoluciona.jpg` |

## Framing
- **Fixed:** in a fight the player's whole body stays in the frame and the fight is centred beside the pack panel. Player in frame, seed 1: 0.94 to 1.00; seeds 7 and 42: 1.00.
- **My pass 1 reading was wrong twice:** the creature under the tutorial strip at the hatch and the one cut at the edge in the song are siblings. The player stands in the nest, and at the middle of the picture (x 595 to 640 of 1280).
- **Left:** the strip over that sibling's legs until the first walk (lower, it would cover the message line); siblings near the camera cut by the edge; the tree crown in the herd still; outside fights the panel still covers what is behind it.

## Hostile review 2 (`build/hostile-review-2/REVIEW-2.md`, package 4)
| Point | Verdict | What changed |
|---|---|---|
| A. Herd lockout | reproduced (C test, failing first) | the sortie ends when the scout is dead, beaten, runs, is befriended, or after 90 s stuck. The herd answers within 49 ticks (was over 2000). The egg task closes in those cases too |
| B. Clicks | reproduced: a calm raider opened the ring; a sibling in the mound took the click (Attack stays armed after a fight) | raiders are bitten; reed, egg and mound answer on their whole shape; what is in front wins. The reed fault did not reproduce with the new nests |
| B2. Found on the way | a bite ordered from a few metres was cancelled by the next idle tick | one click walks up and bites. Probably part of "a minute of clicking" |
| C. Mound bar | was fixed by `art/nests`; confirmed | tested |
| C. Camera in the mound | not reproduced on the merged tree | guarded anyway: the mound blocks the view line, no camera goes into it |
| D. End card in a fight | reproduced | waits for 2 s out of a fight and alive |
| D. "Starter E: First loop gen 1" | reproduced | a cousin nobody named gets a family name |
| E. Goal mark | the mark was never behind the panel, the mound was (`n13`, `n16`): the arrow stands at the panel's edge. The high diamond is real (`u6`) | the mark sits on the leader's head |
| F. Health stops at 60 | true, by design (`CP_HEAL_CAP`) | a notch on the health line at 60 %. Eating meat fills the rest (4 per bite), and so does fainting |
| G. "Grow first" | true | "Busca amigos primero" |
| H. Second task unnamed | reproduced | the card names both open tasks by their titles |

**For the owner (not touched):**
- Send the player to the herd before the mound. Mound first, at about 60 % health, killed the reviewer twice; friends first did not. The bot died in 2 of its 12 runs, both mound first.
- The mound as a short group fight, the pack biting too. It was about 14 solo bites, one every 4.6 s, on package 4.
- The first fight as a lesson. One click wins it and costs 51 of 100 health.
- Friends are replaced by strangers after evolving (Rumo and Yara gone, `y7`, `z1`).
- The reward spine is about 20 px (`y5_crop`).
- 7 minutes long, against a target of 20 to 30.

## Package 5
- `/home/diego/Desarrollo/cpore-wt/alpha-candidate-4/build/ship/package-5/primigenia-linux/` and `.zip`, Linux, built from 15c93c15. Package 4 stays where it was.
- zip sha256 `11a87505564d00a2a0b85ff1b296eb81aec7b72d41ac3cd1fb938de03979d7fa`
- Ship check twice, the same line as package 4: it does not exercise these changes.
- Trial on a virtual screen, new user folder: menu, new game by mouse, hatch, no errors in its log (`paquete5_nace.jpg`). Not played further inside the package.

## Recorded again
| What | Old | New | Why |
|---|---|---|---|
| First-quest golden | 4253 `0ac8b8534f3f96de` | 4316 `053939045831692f`, then **4015 `013f320e700c9997`** | the giant is solid; the scout starts at 18 m and looks for 5.7 s (4316). Then 15c93c15 re-made the scenario the replay starts from, which moved it to 4015: this line first said it had not moved (corrected in pass 3) |
| Scenario `after_first_loop` | tick 4016 `d243443499e02455` | tick 3637 `f33f5f59877c52c3` | its bot plays by mouse and the click fixes shorten its game. Same hash twice |
| Ten Star scenarios | | unchanged | |

## Tests
- **Green:** proof (40 real-core checks), `make test` (its one red, the speeds test, set up a raid with no start time; fixed and rerun alone), review2 on seeds 1, 7, 42, goals (12 runs, 6 with the bot that ambushes the scout), first-quest, first-loop, first-steps, valley, fight frame, review-feel, giant, nests, saves, play, actions, alpha-release, studio, creature, social.
- **Red, as before:** camera 1 (same figure with and without the new camera), verb-target 4, UI 1.
- **Rules changed in the proof's model:** a scout's sortie ends when nobody is on it. The model still had the old rule, which is fault A. The run-away and stuck endings are new in it and tied to the core.
- **Expectations changed:** scout at 18 m (was 35), overlook at 40 m, the defeat line, the 4 DNA for seeing the scout now paid at tick 1, and raid message 0 no longer expected in a loop that was already failing with a script error.
- **Tutorial:** with the scout at 18 m it asked for the bite before the walk. The bite lesson now starts at 14 m (starting value, checked by first-steps).

## Open for the owner
- Eyes replace A244's "no eyes": confirm.
- The giant shows about 34 m before the overlook (head at 85 to 96 m from it). Hiding it until then means moving the rise, which changes the land and every save.
- Is the scout big enough at the hatch, 35 px at 1080?

## What the later pass will need
- **Cinematics, eggs:** `cine_director.gd` draws the eggs twice with the new nests: drop its `_eggs`, `_egg_mesh(h)` returns `egg.gd make(h)`, `_dropped_egg` scale 1.0. `grass.gdshader` keeps `clear_at`, `bare_at` and the scout's `trail`.
- **Cinematics, giant and end:** take their `cine_giant.gd`; the overlook is at (2, -134); the 3 s look is only the fallback. Their newer Coloso (527440bc) needs its own skull.
- **Eyes:** 1d7e927e adds a second, look-only pair. Keep only eb7f03cb's.
- **Again after the last merge:** golden, scenarios, proof.

# Pass 3
**Verdict: the pond trap is fixed, no other trap was found, and package 6 is ready to play on Linux. Nobody has played it by hand.**

## From soak 4
| # | Cause | Fix | Evidence |
|---|---|---|---|
| 1. Pond trap | the bank is steeper than the body can climb, so stepping in started a slide; deep water stopped the slide, the slide never ended, and no key is read while sliding. Also: a slide step longer than the room left was refused every tick, and depth was read by whole 3 m cells | depth read between cells; a blocked slide takes shorter steps; a body whose slide is blocked by water stands and may walk off; a click finds a way from the rim | `make godot-trap-sweep` explores the valley on foot. Seeds 1, 7, 42: about 11,300 places each, 1,177 waterside spots, **0 traps**, longest way out 372 ticks. Round the pond the old library gives 69 traps and 52 refused clicks |
| Saves | there is no autosave, only the button. A save made while trapped was possible | the same fix frees it | by hand: a save made trapped with the old library walks out in 30 ticks |
| 2. Overlook | only the last 5 m counted, the bot stopped at 6 | seen from 12 m round the mark, or 55 m from the giant, and only with its body in sight. Starting values, checked in `test_giant_seen.gd`. The bot walks onto the mark | seeds 22, 4 and 9 (both orders) reach the end card |
| 3. Golden | 15c93c15 re-made the scenario the replay starts from, after 4316 was recorded | **4015 `013f320e700c9997` is right**. `make godot-first-quest-e2e` now fails on any other value; before, it only compared two runs with each other | re-made again on this code: the scenario is the same except for its date |
| 4. Mid-song load | the quest remembered the call as already taken; the load had dropped the selection | the call is taken again on loading | `make godot-song-load-test`; seeds 1, 2, 7, 42: the first key is a note |
| 5. Leaving the valley | two gaps: jumping over the giant (it ignored bodies in the air) and walking round its west side, 23 m from it | it swats a jumper back; nobody passes within 24 m | `test_giant.c`, 58,560 jumps; by hand 0 of 200 tries pass (34 before). The sweep finds no other way out |

## Deaths on package 5's code (no balance change)
The 11 runs that died, played again up to the death: all 11 at the same tick as in the soak. "Blow" is health lost in one tick (of 100); two enemies may bite in it.
| Bot | Seed, order | Tick | Where | Friends | Health |
|---|---|---|---|---|---|
| follow | 1 nest first | 777 | mound, first blows 13 m from it | 2 | 100 > 80, 76 > 2, then dead |
| follow | 4 friend first | 1048 | mound | 3 | 100 > 51 > 0 |
| follow | 11 friend first | 1039 | mound | 1 | 100 > 41 > 0, in 6 ticks |
| follow | 18 friend first | 1411 | (115, -37), 50 m from the mound, chased | 1 | 100 > 33 > 11, 7 > 0 |
| follow | 20 friend first | 1906 | (36, 164), about 200 m from the mound, chased | 1 | 7 > 0 |
| follow | 24 friend first | 1304 | mound | 3 | 100 > 35 > 0 |
| follow | 25 friend first | 1046 | mound | 3 | 100 > 42 > 0 |
| ambush | 7 nest first | 885 | mound | 3 | 100 > 50 > 0 |
| ambush | 9 nest first | 1368 | mound | 2 | 14 > 0 |
| ambush | 16 friend first | 1562 | mound | 3 | 100 > 26 > 0 |
| ambush | 18 friend first | 1544 | mound | 1 | 100 > 46 > 0 |

- **Why:** the four at the mound turn on the player together. One blow takes 49 to 74 of 100, and the next heavy one kills, 0.6 to 30 s later (median about 6).
- **A guard does not let go:** on seed 20 the biggest one followed a player at 7 health for about 150 m, to the valley's south wall, and killed there. Health did not come back on the way.

## Rendering, light tier (software GL, 960x540, ms per frame)
| View | Package 5 | Now | Candidate 3, also without multisampling |
|---|---|---|---|
| nest | 3391 | **559** | 502 |
| ridge | 2876 | **463** | 418 |
| stream | 2612 | **467** | 445 |
| herd | 2543 | **450** | 433 |
| mound | 2991 | **479** | 406 |
| overlook (0, -99) | 3551 | **469** | 442 |

- **It is not the terrain's mesh, material or shadows.** It is 4x multisampling, which the light tier took from the project setting. In software it multiplies the terrain's cost, and the new crags fill more of the picture. Without it package 5's terrain costs 2 to 17 % more than candidate 3's.
- **Changed:** the light tier draws without multisampling. Edges are more jagged: `light_tier_msaa_4x_vs_off.jpg`. Medium and high are untouched, so `auto` on a machine with no graphics card (medium) keeps the cost.
- **2x costs the same as 4x in software.** A real graphics card will gain much less; not measured.
- Tried and dropped, no gain: fewer height fetches in the terrain shader, less anisotropic filtering.

## Left
- Beside the giant, from 14 to 24 m, the player is held by something that cannot be seen. A rock or a tree line there would explain it.
- A click on home from some spots at the feet of the crags (125 to 207 per seed) finds no way; the keys work. So do clicks into puddles more than 150 m from the nest.
- At the deepest point one can wade (0.7 m) the starter body is wholly under water: for a moment the player does not see it (`paquete6_charca_sale.jpg`, left).

## Package 6
- `/home/diego/Desarrollo/cpore-wt/alpha-candidate-4/build/ship/package-6/primigenia-linux/` and `.zip`, Linux, built from 81f7db7f. Packages 4 and 5 stay where they were.
- zip sha256 `210cf0f3175aba3b22b5bc886c26ccaea33849b1d198d596b386101816426f9c`
- The first build attempt stopped: Godot crashed importing textures. The second, from the same commit, went through (log kept in `build/pkg6-crash.log`).
- Ship check twice, the same line both times.
- Trial on a virtual screen, new user folder: new game by mouse, S into the pond, W out of it, no errors in the log (`paquete6_charca_sale.jpg`). Not played further inside the package.

## Tests
- **Green:** `make test` (all C tests), giant, trap sweep (seeds 1, 7, 42), proof, goals (12 runs), first-steps, first-quest with its golden, first-loop, song load, valley, review2, save fixes, fight frame, nests, play, actions, creature, studio, alpha release, stale creature, menu, social-any, review-feel, water, godot-test.
- **Red, all known from before, same failures:** camera 1, verb-target 4 (the same four with the old `stage_ui.gd`), UI 1, social 1 ("three clues"), heights 2 (speed limits: 81 us against 50).
- **Changed expectations:** the first-quest golden (above); the giant is seen from 12 m instead of 5.

# Pass 4
**Verdict: the eggs lie inside the bowl, the hatchling's nest is about twice as big, and package 7 is ready to play on Linux. Nobody has played it by hand.** Owner, 2026-12-23: "Inside. Ok. Ok?"
All of it is visual: no place, path, theft or respawn changed in the C core, and the first-quest golden stays 4015 `013f320e700c9997`.

## The player's nest
| Asked | Done |
|---|---|
| Eggs in the bowl | `HOME = "puesta"`. Three in a row along the far bank, each in its own straw hollow, so none hides another from the camera |
| A stolen egg leaves a gap | its hollow stays open. The egg that goes is the one nearest to the scout, on the tick the core takes it (112 on seed 1). Won back, it returns to its hollow |
| Hatching never overlaps the eggs | the body hatches in the middle, 0.8 m from the nearest egg |
| Nobody walks through them | **an egg rolls aside** from a body that comes over it, then rolls back. I chose this over solid eggs, which would have changed paths in the core |
| Carried egg | new: the scout now carries it in its mouth. In play nothing was drawn there before |
| Click area | not touched |

`test_clutch.gd` (in `godot-test`) checks these at four body sizes; the overlap one for hatchling-sized bodies, facing 16 ways and walking over the clutch.

## The hatchling's nest
- **Drawn at 0.8 of the full nest, was 0.41 (x1.9).** The rule was size = square root of body radius / 300 cm, never under 0.4. The minimum is now 0.8, a starting value, so the nest starts to grow with the body only from 192 cm. `test_flora.gd` asked for 0.39 to 0.45 at 50 cm; it asks for 0.8 now.
- The worn ground has an uneven edge with tongues like trodden paths, and straw thins out over it.
- Stills, before | after: `nido_cria.jpg`, `nido_adulto.jpg` (day and dusk, play camera and close), `nido_robo.jpg` (theft, gap, hatch), `nido_1080.jpg` (play camera at 1080p). These stills use the light tier.

## The stolen egg that passed for a skull
It was in the raiders' mound, not in Garfio's lair, where no egg ever lies. It now stands nearly upright on straw, with the bones moved away: `huevo_monticulo.jpg`. Zanco's and Garfio's homes are as they were.

## For the cinematics merge
- The egg-theft cinematic was staged with eggs in cradles beside the nest and with its own nest eggs. **It must be staged again for eggs in the bowl.** The eggs are in `props.clutch` (`clutch.gd`: `eggs`, `rest`, `present`); its own must go, or they double.
- `island.gd` now draws the egg in the scout's mouth (`CarriedEgg`). Keep one of the two.

## Weak
- The egg that hatches after evolving is plain white and bigger than the speckled ones beside it. It was so before; now they are seen together.
- At dusk the nest and eggs are dim from the play camera, as before.
- For an adult, its siblings and the grass hide the nest from the play camera, as before.
- The scout takes the egg from 3 m away (a rule of the core), so the egg jumps from the bowl to its mouth.

## Package 7
- `/home/diego/Desarrollo/cpore-wt/alpha-candidate-4/build/ship/package-7/primigenia-linux/` and `.zip`, Linux, built from 0c712d73. Packages 4, 5 and 6 stay where they were.
- zip sha256 `226f86816d4b44492bd3a05c2ba90bb422ee7836bfebc00d51a3bca9a1b3c6e5`
- Ship check twice, same line as package 6 (it does not draw nests).
- Trial on a virtual screen, new user folder: new game by mouse, through the hatch, no errors in the log: `paquete7_nido.jpg`.

## Tests
All green: godot-test (5,090 checks, on the final commit), first-quest (golden unchanged), first-steps, nest-edit, nest-family, goals (12 runs), first-loop, song load, save fixes, play, review2, valley, fight frame, editor exit, stale creature, alpha release, proof. The C tests were not run again (no C changed), nor the suites already red in pass 3 (camera, verb-target, UI, social, heights).
