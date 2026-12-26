# review-feel: result

Branch `ui/review-feel` on `ui/first-steps` (822a19c1). Front end only: no C, no event or snapshot number. Not merged. Stills: `docs/evidence/review-feel/` ("antes" is the review's own run on alpha candidate 2, or `docs/evidence/alpha-candidate/`; "ahora" is this branch, software GL).

| Fix | Before | Now |
|---|---|---|
| F1 size of the first foe (seeds 1, 7, 42) | 54 px of 720 (7.5 %) | 177 to 180 px (25 %) |
| F1 your own animals over the foe | 48, 23, 56 % of the frames | 5, 17, 6 % |
| F1 clicks 40 px off the foe's middle that bite | 78 of 432, 109 of 432, 76 of 400 | all |
| F2 song | silent | leader's notes, your notes (341, 427, 512, 683 Hz), a sour note for a wrong key |
| F3 editor on the grow task | Bocas, then a second question | Armas, spines marked amber; the button reads "Evolucionar · 8 ADN" and does it |
| F4 after the end card | a second task chain | no card, mark or ping, also after a load; the time is real play time |
| F5 friends | Rondo, Rondo | Rumo, Yara (seed 1), the same after a load |
| F6 marks on the singing leader | 7 arrows, name, relation, hint, health bar, beat fan | one arrow and the selection ring |
| F7 egg drop | "ABIERTO", a label and "46" on one spot | the label is gone; two pops at one place take two lines |

## The review was wrong, or half right
- **Left drag never orbits.** The real fault: a press that slipped more than 6 px in its first 150 ms was dropped whole. Now a slip under 24 px is a click, and a press still down at 150 ms steers. A longer quick swipe is still ignored.
- **Most missed clicks had one cause:** the click hit a sibling standing in front of the foe.
- **The siblings really stand inside the foe** (0.0 to 0.2 m apart in the sim). `island.gd _stand_beside` draws them one body away; the sim position is unchanged. Letting the core keep them apart would be the true fix.

## How F1 behaves
In a fight the camera eases in, narrows the valley's automatic 85 degree lens to 60 and looks from 24 degrees up. A zoom or lens the player chose is kept in proportion. Outside a fight the camera is bit-identical (baseline md5). The ease into the locked view changed for every fight, on every island and in the arena.

## Starting values
Foe share 0.22, lens 60, elevation 0.42 rad, pick radius 44 units, slip 24 px, note 260 ms every 0.32 s (it was 0.22 for the glyphs), tonic at 10 kg. Each is marked in the code with its test.

## Suites (one at a time, isolated user data)
| Suite | Result |
|---|---|
| godot-first-quest-e2e | tick 8371, hash 70589d78ff8dd7a9, twice: unchanged. The first run failed on an F4 rule of mine (old "second" saves became free play); the rule was removed |
| godot-test | 4892, 0 failures |
| godot-fight-frame-test (new) | seeds 1, 7, 42: 9 checks each, 0 failures |
| godot-review-feel-test (new) | 67, 0 failures |
| godot-goals-test (7 runs), godot-first-steps-test (6 runs), godot-social-any-test | 0 failures |
| godot-play, devtools, actions, studio, nest-edit, editor-exit, alpha-release, pointer-test | pass |
| editor screen and state ties (tools/proof) | 44 and 185, 0 failures; both models still hold |
| godot-camera-test | 1 known failure: snaps, 1961, the same number as before |
| godot-ui-test | 1 known failure: "Befriend keeps the petals around the target" |

play, devtools, actions, studio, nest-edit and ui ran before the last small edits to `first_quest.gd` and `first_steps.gd`; the e2e, goals, first-steps and godot-test runs came after them.
Not run: creature suite, first-loop e2e, godot-social-test, verb-target (known red on the base).

Tests changed on purpose: `test_camera` (the slip and the hold), `goals_test` (no second question, free play after the card), `first_steps_test` (the "open Armas" step ends by itself), and the two editor models.

## Not verified
- Nobody has heard the notes. Pitch, level and the number of times they play are measured; whether they sound good is not. The page has players for them.
- The fight framing in motion was measured, not watched as a video.
- Friends' names come from a new list of 16 in `pack_slots.gd`: the game had only the eight sibling names, and a friend would have shared one after a hatch. Two friends whose ids differ by a multiple of 16 would share a name.

## Seen in the stills, not fixed
- The dropped egg is a plain grey dome and hides part of the foe.
- The herd's nest is a dithered veil over the leader during the song.
- The moment line crosses the player's animal in the closer fight view.
- The task card says "termina con «Hecho»", but the button now says "Evolucionar" (text-trial's string).
- Mouse resting on another animal during the song shows that animal's name.

## Merging (dry run with `git merge-tree`, 2026-12-23)
- `ui/text-trial` d5527c8f: one conflict, `first_steps.gd` "done". Keep text-trial's empty text for the open panel, and for `_done_evolves()` use an empty text too.
- `rules/review-batch` 8be83cce: `stage_ui.gd` event 36 move 4: keep `pass` (no text). `petals.gd`: keep their colours and `lit := call_clock >= j * CallNotes.STEP_S or (their condition)`. `first_steps_test.gd`: keep their "look" lines and this branch's "weapons" rule.
- After a merge with the rules branch the e2e golden is theirs (tick 4182), and `godot-review-feel-test` and `godot-fight-frame-test` must run again: the scout's timing and the retry on a wrong note change what they play through.
