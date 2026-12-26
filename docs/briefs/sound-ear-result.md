# Result: a page to hear the alpha by (A266.2, tracker AL-15)

**Page:** `/home/diego/Desarrollo/cpore-wt/sound-ear/build/parts-review/sonido/index.html` (not committed; open the folder as it is). 31 clips, 25.9 MB: 22 for the 20 moments (the creator is three clips) and 9 for the three rows A/B/C.
Checked in a browser with the network off and no sound device: 31 of 31 clips play, every one has a sound track, 0 outside requests, all between 3 and 8 s.

**Nobody has listened to any of this.** Everything below comes from measuring and from looking at spectrograms. Whether a sound is *good* is the owner's to say.

**Before listening:** the alpha is very quiet at its default volumes (most clips measure −50 to −40 LUFS; a film or a video is about −23 to −14), so the volume must go up. But the song is 20 dB over everything else: **start low for "Un Rondo llama", "Respondes", "Se une un amigo" and the song row.** The clips keep the game's own levels on purpose.

## Silent today
| Moment | What is there now |
|---|---|
| The egg is taken | nothing; the game also opens with the egg already gone, so there is no theft to see (clip: the first seconds, with the thief far away) |
| You hatch | nothing (the only hatch shown is the one after evolving) |
| Your bite misses | nothing; the click and hits in the clip are others fighting |
| The giant's call from far | does not exist |
| The giant's step near you | does not exist (it only roars when it throws you back) |
| The end card | nothing |

Not marked, but half silent: **the mound breaking** has only the ordinary bite and the two-note "task done" chime; **evolving** has only that chime, after the hatch; **a friend joins** has only that chime; **coming back after death** is silent (dying has a cry); **a part you cannot pay** makes the same click as one you can.
**The nest is silent until the player presses a key or clicks**; then the birds fade in.

## Key to A, B, C (never on the page; today's sound is a different letter in each row)
| Row | A | B | C |
|---|---|---|---|
| The bite | meat and weight: deep thump, wet tear, 0.42 s (`bite-c`) | **today** (`hit`, a punch) | teeth and bone: dry crack and crunch, 0.26 s (`bite-b`) |
| The herd's song | **today** (`call_notes.gd`) | lowing of four throats, an octave lower (`note-c-*`) | high breathy whistle, an octave higher (`note-b-*`) |
| The giant's call | one long call, between a whale and a far horn: rises, holds, sinks (`giant-b`) | the herd's three notes, two octaves down and slow (`giant-c`) | **today's roar** (`aggro` at half speed) |

- Files: `godot/audio/sounds/candidates/`, all synthesised by `tools/media/sound_ear/make_candidates.py`; nothing downloaded; `.gdignore` keeps them out of the game and its packages.
- **The bite row is not level**: A and C are about 25 dB louder than today's, which can hardly be heard. Part of what will be liked in A and C is only that.
- The song row is level to within 1.3 dB and the giant row to within 0.2 dB (loudest 400 ms of each clip).
- In the bite and song rows, the bite or the note has a voice of its own so that it is heard whole; in the game footsteps often cut it (fault 2).
- The giant row is **a proposal, not the game**: the call is placed at the giant's post, 172 m from the nest, with a reach the game's sounds do not have. With the game's reach all three would be silent there.

## Loudness
### As it reaches the player
Default volumes, camera 7 m away, through the game's mixer (`cues.gd`, `loudness_mix.py`). Bed = birds + wind + rustle, −43.5 LUFS. **Bold = more than 10 LU from the bed.**

| What sounds | File | Triggered by | Loudest 400 ms LUFS | True peak dBTP | Against the bed |
|---|---|---|---|---|---|
| one step, walking / running / thief | `step-0..2` | each foot of each creature | −64 / −61 / −65 | −45 / −41 / −45 | **−21 / −18 / −21** |
| your light bite: punch + the foe's cry | `hit` + `hurt` | a bite lands | −69 and −70 | −53, −58 | **−26, −27** |
| heavy bite; every bite on the mound | `hit` ×0.7 | same | −63 | −50 | **−20** |
| you are hurt | `hurt` + `hit` | a foe hits you | −61 | −52 | **−18** |
| you dodge / a foe dodges | `dodge` | dodge | −78 / −84 | −56 / −61 | **−34 / −40** |
| block | `block` | a blocked hit | −67 | −52 | **−24** |
| the thief warns | `click` ×1.5 | a foe's wind-up | −70 | −59 | **−26** |
| a foe gives up | `click` ×0.6 | the foe flees | −68 | −59 | **−24** |
| foe open; task done; friend; evolved; giant seen | `open` (synthesised) | five different events | −31 | −21 | **+12** |
| a foe dies; you die | `death` | death | −39 | −21 | +5 |
| a bite of a meal | `spit` | eating | −62 | −41 | **−18** |
| landing from a jump | `step-1` | landing | −47 | −29 | −3 |
| the four notes of the song | `note-0..3` (synthesised) | the herd's call, your answer | −22 | −17 | **+21** |
| the wrong note | `note-wrong` (synthesised) | a wrong answer | −35 | −23 | +9 |
| a button | `click` | menus, and every note you sing | −65 | −55 | **−21** |
| the creator's click | `click` | pick up, place, cannot pay | −56 | −46 | **−13** |
| the giant throws you back, at 12 m | `aggro` ×0.5 | the pass | −44 | −30 | 0 |
| the same roar at 95 m / 172 m | `aggro` ×0.5 | — | −85 / nothing | −71 / — | **−42 / silent** |
| birds | `meadow` | bed | −37 | −28 | bed |
| wind | `wind` | bed | −46 | −38 | bed |
| grass rustle | `grass-rustle` | bed, while you move | −81 | −71 | **−38** |

### The files themselves
| Sound | Length s | Integrated LUFS | Loudest 400 ms LUFS | True peak dBTP | Loop |
|---|---|---|---|---|---|
| `aggro` | 2.40 | −32.0 | −29.2 | −11.0 | no |
| `aggro` ×0.5 (the giant) | 4.80 | −32.9 | −28.5 | −11.0 | no |
| `block` | 0.26 | −50.1 | −47.3 | −33.1 | no |
| `click` | 0.18 | −46.6 | −45.2 | −34.9 | no |
| `death` | 2.80 | −30.1 | −26.5 | −2.2 | no |
| `dodge` | 2.29 | −58.4 | −56.2 | −37.8 | no |
| `grass-rustle` | 0.38 | −46.6 | −45.2 | −34.9 | **seam**: no click, but the same 0.38 s 157 times a minute, a mechanical pulse |
| `hit` | 0.23 | −52.2 | −49.5 | −35.0 | no |
| `hurt` | 0.35 | −45.7 | −44.0 | −34.9 | no |
| `idle` | 0.65 | −37.0 | −35.5 | −17.6 | no; nothing in the game plays it (code search) |
| `meadow` | 83.78 | −31.6 | −21.9 | −13.1 | **seam**: fades 19 dB down, then starts at full level, every 84 s |
| `spit` | 0.56 | −48.7 | −46.1 | −38.0 | no |
| `step-0` / `-1` / `-2` | 0.78 / 0.67 / 0.69 | −25.7 / −24.9 / −25.4 | same | −1.1 | no |
| `wind` | 20.00 | −27.8 | −21.8 | −10.3 | **seam**: fades out and in, a hole every 20 s |
| `note-0..3` | 0.26 | −12.7 to −12.6 | −10.3 to −10.2 | −2.7 to −1.9 | no |
| `note-wrong` | 0.30 | −24.3 | −22.1 | −8.2 | no |
| `open` | 0.18 | −19.7 | −18.0 | −5.0 | no |

**Nothing clips**, in the files or in the clips. Sounds under 0.4 s are padded to 1 s, so for them read the "loudest 400 ms" column. "Audible seam" is read from the levels, not heard.

## Faults, not fixed
Seen in the recordings' logs, or measured:
1. **The balance is upside down.** Bites, wounds, dodges and the thief's warning are 18 to 34 LU *under* the birds; the song is 21 LU *over* them. The fight can hardly be heard and the song will make people jump.
2. **Footsteps use up the voices.** The game asks for 20 steps a second at the nest, 55 to 60 when the pack walks, about 80 in the mound fight, for 16 voices. When none is free the new sound cuts the first voice. By that rule, applied to the log, 20 of the 38 sounds that were not steps in the mound fight lost more than half their length (calculated, `voices_used.py`).
3. **The bite that ends a fight sounds in the wrong place**, 78 to 159 m from the camera, so it is not heard: seen in every recording (three times in each of the two on the page). `_fighter_world` in `stage_ui.gd` returns the raw index once the list of fighters is empty (code read). Its number and flash probably go there too (inferred).
4. **The giant's roar lasts 4.8 s and starts again every 2 s** while you push against it, so it overlaps itself.
5. The same two-note chime means five different things.
6. Footsteps in the valley go on being asked for while the creator is open (41 a second). Not checked whether they can be heard there.
7. Singing plays a button click under each note.

## How it was made, and what was staged
A bot played the real game from "new game" to the end card, through the game's own mixer, and the clips are cut from that. Three clips (hurt, giant's step, death) come from a second run of the same game, because the first reached the bot's 3000 s clock after the end card.
Staged: **"cannot pay"** (one part's price raised to 900 for one click: with today's prices this cannot happen in the prologue) and **hurt and death** (a foe placed next to the player and the player's health lowered). The opening cinematic is not on this branch.
To repeat: `tools/media/sound_ear/` (`record.gd`, `clips.py`, `build_page.py`, `check_page.mjs`).

## Tests
| Test | Result |
|---|---|
| `ui_test.gd` (loads the 15 sounds) | 1595 checks, 1 failure: "Befriend keeps the petals around the target", the known one in earlier result notes |
| `review_feel_test.gd` seed 1 | 77 checks, 0 failures |
| `song_load_test.gd` | 16 checks, 0 failures |
| `run_devtools_tests.gd` (holds `test_song_world.gd`) | whole suite run; the song and sound tests pass; 3 failures, all in `test_feedback.gd`, which calls `world_cli`, a C program not built in this worktree (exit code 127) |

No game file changed: under `godot/` the branch only adds `audio/sounds/candidates/`.

## Could not check
- How anything sounds; whether the giant's call feels very large and not hostile; whether the seams are noticed by ear.
- Real speakers or headphones, and the player's own volume.
- The silent moments with the opening cinematic in place.

## For the 50 s trailer with no outside music
Ready to try: the three notes of the song (the cleanest and strongest sound we have) and the giant's rumble (`giant-b` or `giant-c`: long, low, with an echo). The drum can be cut from `step-0..2`, which are full-level recordings, pitched down.
There is no heartbeat: it would have to be made, and the low thump of `bite-c` is a starting point. Today's bite, wound and dodge are too weak to cut to.
