# review-feel: the front-end half of the hostile review

**Goal.** Fix, in GDScript only, what the hostile playability review of 2026-12-22 found in the camera, sound, editor, end card and marks. The owner said "Fix em all"; that is the go for the work, not for a merge.
**Pillar.** Clarity: a newcomer sees what is happening and trusts the click.
**Base.** `ui/first-steps` 822a19c1 (alpha candidate 3). Branch `ui/review-feel`.

| Fix | Done when | Test |
|---|---|---|
| F1 first fight | the foe is 18 to 35 % of the screen height, both fighters in frame, your own over it in at most 25 % of the frames; a click 40 px off its middle bites; seeds 1, 7, 42 | `godot-fight-frame-test`, `test_camera.gd` |
| F2 the song sounds | one pitch a key, the call sounds once in step with the glyphs, the answer sounds the same note, a wrong key sounds wrong | `godot-review-feel-test` |
| F3 editor reward | on the grow task it opens on Armas with the spines marked; Done evolves without a second question | `godot-review-feel-test`, `godot-goals-test` |
| F4 end card | no task, mark or ping after it, also after a load; real minutes | `godot-goals-test`, `godot-review-feel-test` |
| F5 friends' names | two friends, two names, the same after a load | `godot-review-feel-test` |
| F6 singing leader | one mark on it | `godot-review-feel-test` |
| F7 pops | two pops at one place never overlap; no label over the egg | `godot-review-feel-test` |

**Must not change.** The sim: first-quest e2e tick 8371, hash `70589d78ff8dd7a9`. Existing strings (text-trial's job), the tutorial step list and the rules (rules/review-batch's job), art, scout wind-up, friends at the ending.
