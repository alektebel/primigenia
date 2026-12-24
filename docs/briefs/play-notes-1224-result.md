# Result: the owner's play notes of 2026-12-24

Branch `fix/play-notes-1224`, from 1a940657. No C changed. No text added on screen.

## The stuck (notes 7b8659, 08fd22)
**Cause.** The mouth worked. The two clicks that reached the mound each took one bite (190 -> 176.8 -> 163.6 hp), and nothing showed it: in a fight one click keeps biting, on the mound
one click was one 7 % bite followed by 4 s of refusal; no bite clip, no sound, no shake; the bar had no track, so a mound at 86 % looked full. A click above 1.7 m on a 2.5 m mound walked past it.

**Fix.** One click bites until it breaks. Each bite is seen and heard; the bar drains over a dark track; the whole mound takes the click. While the card asks for it and nobody is biting,
a drawn mouse with its left button lit hangs at the mound. The creator puts back the last head that can bite.

**What a person who misses the scout needs.** The scout does not come back once the egg is inside. They have to find the mound, deal with the guards, then break it: 15 bites, about 56 s alone.
In the play: three deaths to raiders (ticks 620, 1383, 3587), last guards dead at tick 4032, then 41 s at the mound with two bites.

## Notes
| Note | Cause | State | Test |
|--|--|--|--|
| 555b42 "b" | a key pressed by accident | nothing to do | - |
| fa00b5 floating bushes | two plants wear the painted bush, whose base is at a third of its height; big bushes stood upright on slopes | fixed | `godot-props-ground-test` |
| eaa7df "frenzy" | the game's 2.16 speed multiplier went into step rate, not step length | walk fixed; canter and gallop unchanged | `godot-loco-test` |
| c80a60 long limbs, self-collision | the low walk (A42) folds the starter's legs until the knees cross, standing still too | reduced, not gone | `eval_collide` |
| f03021 "fauces" tile blank | the mouth is now grown from the head, so the part maker returns no mesh for the picture (0 meshes; the other eight heads tried have 2 to 11) | not fixed: `godot/studio/**` is another branch's | - |
| 11641f dead back legs | a slope cut the step to 14 cm at 6.6 steps a second: all four legs moved, too little to see | fixed | `godot-loco-test` |
| c08fa1 call Suri | Suri had gone home; no order calls a friend from afar and nothing showed it | card shows it and leads there | `play=suri` |
| 7b8659, 08fd22 the mound | above | fixed | `play=mound`, `mouth`, `owner` |

Note f03021: the creature keeps its mouth (every saved genome has it).

## Movement in numbers (starter, hip 0.47 m, 19.7 kg)
Steps a second of one leg, before -> after:

| speed | flat | 35 % slope | note 11641f's hill |
|--|--|--|--|
| 0.6 m/s | 2.0 -> 1.3 | 3.2 -> 1.4 | 4.9 -> 1.7 |
| 1.2 m/s | 2.7 -> 1.7 | 4.2 -> 1.8 | 6.6 -> 2.3 |
| 3.0 m/s | 4.6 -> 3.6 | 6.0 -> 3.6 | - |
| 4.62 m/s (the note's trot) | 2.5 -> 2.5 | 4.0 -> 2.7 | 4.5 -> 2.9 |

An animal of that mass goes from trot to gallop at 4.48 M^-0.14 = 2.95 strides a second (Heglund, Taylor and McMahon 1974; quoted from memory, the paper was not opened).
At 3 m/s the starter still walks above that. A horse does not raise its stride rate on a 10 % incline (Wickler et al. 2005, as cited in papers that quote it).
On the flat the note's own speed, 4.62 m/s, was already in range, so the "frenzy" there is **not explained by step rate** and may remain.

Self-collision, starter, 84 motions: 482 -> 230 faults; standing still, none. While moving the fore and hind legs still overlap by up to 2.6 cm.

Planted feet stay within reach of their legs before and after (0 cm short), a check of the controller, not of the drawn foot.
Files: `godot/locomotion/loco_controller.gd`, `loco_morphology.gd`, `loco_rig_adapter.gd`. The slope test that asked for a 15 % shorter uphill stride was changed to the new rule.

## Floating things
Seed 1 before: every perlilla (291) and trenza_de_ribera (33) in the air, by up to 2.5 and 6.6 m at the farthest base point; 130 of 489 forest bushes, 39 of 594 scree, 25 of 30 outcrops wrong.
After, seeds 1, 7, 42: none of about 9,500 things each. Tolerance: nearest base point at most 5 cm over the ground, farthest 30 cm, at least half of it showing.
Bushes that a cliff edge cannot hold are not placed (seed 1: 489 -> 396).

## Darkness
**It was never night.** The game starts at 08:00 and runs an hour every 50 s; the nine notes were written between 10:05 and 16:53, in full daylight. The hour in each note was wrong (it counted from tick 0): fixed.
So the dark picture is how the owner's renderer (Forward+) draws the day: in the still of 10:22 the ground has a middle brightness of 33 of 255. Agents may only use software GL, which draws another path,
so the cause was not found and nothing was changed. The holds have no minimum brightness.

Also seen: 32 to 42 ms a frame at the start (24 to 31 fps) and 46 s to enter the island.

## Proposals for the owner (nothing here is done)
1. **The mound falls faster when no guard is left**: 8 bites instead of 15, about 28 s instead of 56 s.
2. **Friends come back to you after you die**, or answer a call. Today a friend goes home beyond 60 m and follows again only within 30 m.
3. **Shorter legs or a longer trunk for the starter.** The gait can keep the legs apart at rest; moving, they are too long for the gap between them.
4. **Run less fast, or accept the look.** Above 4 m/s every speed is 2.16 times the walk rule's (A164). If the trot still feels like a frenzy, the number to lower is that one.
5. **A brighter day on the owner's renderer**, judged on their screen: at 10 in the morning it looks like dusk.
6. **The core should refuse a body that cannot bite.** The creator now does; a loaded or edited file still can. Romo, trompa, pinzas and the spring tongue bite for 0.

## Checks
| Suite | Result |
|--|--|
| first-quest e2e | pass; golden unmoved, tick 4015 hash `013f320e700c9997` |
| `play_notes_test`: mound, mouth, suri (seed 1); owner (seeds 1, 7, 42) | pass |
| `props_ground_test`, seeds 1, 7, 42 | pass; failed before the fix |
| goals (12 runs), first-steps, review-rules, review2, nest-edit, nest-family, studio, trap sweep, proof | pass |
| social-any | failed once on the greybox half: it expected a click on a cooling mound to be refused by C. Such clicks no longer reach C, so that check was rewritten; the greybox half passes, the star half passed before the edit |
| M0 tests, `godot-loco-test` (452 checks) | pass |
| `make test` | not run: no C changed |
| self-collision, old and new gait side by side | b_runner 639 -> 380; a_grazer 389, d_knuckle 328 unchanged; hatchling 287 -> 288, babosa:rodent 1994 -> 1997, zanco:horse 2569 unchanged. The full named set was cut short, `collide-baseline.json` is out of date and was not rewritten |

The owner bot does not repeat the play exactly: it loses the egg, opens the creator early and goes to the mound alone, but it knows where to click.
Not checked: anything on a GPU; how the new walk and the higher stance look in motion (only numbers and stills); the movement scorecard (`godot-loco-score`).
