# The body handles stop where the creature stops working: result

Branch `fix/creator-shape-limits`, worktree `cpore-wt/creator-limits`, from `integration/creator` 7beaa8bb. Brief: `creator-shape-limits.md`. Decision A261, tracker AL-21. Not merged anywhere.
Owner page (local, not committed): `build/parts-review/creador-forma/index.html`. Evidence: `docs/evidence/creator-limits/`.

**The handles stop, and the shape changes nothing but the looks.** No gesture tried by the test gets a body past the limits. One number of the brief is **not met**: of 80 random bodies never seen before, all inside the final limits, 7 miss a threshold, 5 of them by more than 3 %. By the coordinator's stopping rule these are listed here and did not become new limits.

## What works
- Head, tail, back, thickness, the added vertebra and the legs' length stop by themselves, measured from the first body of the line, so visits and evolutions do not add up. No text, sound or colour.
- The wheel over a leg makes all legs longer, 0 to +0.20 m, and does nothing else. Knees and feet follow.
- Parts stay on their spot of the skin when the body changes.
- Radius, safe fall, grip and speeds stay those of the first body. No change to the snapshot layout, the stage version or the event ids.
- A save is never clamped when it loads.

## The brief's numbers
| What | Asked | Measured |
|---|---|---|
| Nothing leaves the box | 0 of 2,000 gestures | **0 of 2,000**, with 400 nest visits (`creator_limits_test.gd`, 7,350 checks, 0 failures) |
| Short survey | 19 bodies, 0 failures | **0 wrong** |
| Fresh random bodies | misses listed; over 3 % means tighten and repeat | **7 of 80 miss, 5 by more than 3 %** (seeds 17 and 18, below). Not repeated: stopping rule |
| Looks only | C profile identical for 20 shapes | **identical** through edit, apply and evolve (`test_shape_looks.c`, 433 checks; also in the GDScript test) |
| Parts stay | < 0.5 cm; pairs < 0.1 cm | **0.00 mm; pairs 0.000 mm** |
| Old saves | load, extreme shape unchanged | **yes**, with a real save made on 7beaa8bb (`creator_solid_test.gd`, 441 checks, 0 failures) |
| Golden | tick 4015 `23e7fafb30158c3a` | **unchanged**: tick 4015, `23e7fafb30158c3a`, and the replay is equal |
| Creator bot | 30 seeds x 300 steps, 0 broken | **0 of 30 seeds broken**, 9,000 steps, 82 evolutions, 749 reshaping moves; the shape was checked against the limits 9,410 times and never left them |
| Text | no new string | **none**: no text table changed |

Other suites on the final code: hand 220 + 47 + 112 checks, family 36, nest edit 20 + 16, studio tests, all 0 failures. Creator score: 64/64, gates as before the work (studio and first quest pass, ui fails)

First-steps (6 runs) and goals (12 runs) on the final code: 0 failures, the same counts as before the work. `make proof` ran after the C change; the C code has not changed since.

## The seven misses on unseen bodies
| Body | What | Over the line | What the player would see |
|---|---|---|---|
| 17032 | fore shin 2.6 cm into the ground in a bite; the dig moves the body 0.9 cm (1.5 needed) | 31 %; 40 % short | bite: nothing found in the stills. Dig: the feet scratch and the body hardly moves |
| 17026 | hind foot 2.4 cm into the fore shin in a bite | 19 % | nothing found in the stills; the starter's own shins already overlap by 2.3 cm |
| 17035 | the dig moves the body 1.3 cm (1.5 needed) | 13 % short | a stiller dig |
| 17038 | the drawn body trails its real place in a running U-turn | 8 % | a little more lag for about half a second |
| 17013 | hind shin 2.2 cm into the ground in a bite | 7 % | nothing found in the stills |
| 18010 | the mouth stays 78.5 cm over the food (limit 76.7) | 2 % | eats from slightly higher; the starter itself stays 57 cm over |
| 18034 | same U-turn | 1 % | as 17038 |

None walks badly, fails to eat or passes through itself in a way we could see, so the exception to the stopping rule was not used. Bites were looked at (`misses_bite.jpg`: the starter, then 17013, 17026, 17032). The digs and the U-turns were not looked at, only measured.

The earlier unseen sweeps gave 2, 2, 1 and 4 misses of 40 (seeds 13 to 16) with fewer limits, so the last limits did not visibly lower the rate: expect somewhere near one odd body in ten to twenty. The U-turn measure is steady for changes of half a millimetre and then jumps (0 to 0.37 of a body length) when a step falls differently, which is why simple limits do not catch it all.

## The ten combined limits, and what they cost
On top of each handle's own range, sums of handles are limited (`shape_limits.gd` RULES; starting values). There were fourteen; I had reported thirteen, a miscount. Four were dropped because every bad body they stopped was stopped by another one. **On the unseen bodies that was not quite true:** 17032 lies past one of the four (a short tail held high, `tail_up - tail <= .3`). The other three would have stopped none of the seven. Putting that one back is one line; it is left to the coordinator.

How much of the survey's range each handle still reaches, moved alone from four bodies (computed from the rules):

| Body | Head in/out | Tail in/out | Head up/down | Tail up/down | Back | Thickness | Legs |
|---|---|---|---|---|---|---|---|
| Starter | 100 % | 100 % | 100 % | 100 % | 100 % | 100 % | 100 % |
| Long tail, thick | 100 % | 100 % | 100 % | 100 % | 100 % | 100 % | 100 % |
| Legs +15 cm, tail +10 cm | 70 % | 90 % | 100 % | 100 % | 42 % | 100 % | 100 % |
| Back +8 cm, tail -5 cm | 85 % | 100 % | 80 % | 63 % | 100 % | 100 % | 35 % |

| Bodies measured before the final sweep | Outside now | Bad among them | Good ones thrown out | Bad still inside |
|---|---|---|---|---|
| 239 (seeds 7 to 12) | 75 | 12 | 63 | 1 |
| 399 (seeds 7 to 16) | 100 | 19 | 81 | 3 |

So about four good bodies are lost for each bad one stopped. These bodies are also the ones the limits were fitted to, so the share of bad ones caught looks better here than on new bodies.

## What the hand feels
The handle simply stops, with no message. About three drags in four end at the handle's own range (computed, not played). The combined stops met most:
1. **Legs, back and a short body.** With long legs the back stops early, and the other way round. The player cannot tell why.
2. **A short tail behind a raised back** stops partway up. Making the tail longer frees it; nothing says so.
3. **Long legs** stop the head from being pulled in. The player cannot tell why.

## Choices the owner should know
- **Legs cannot be added or removed in the alpha's nest, so the "Patas" shelf is hidden** (`legs.jpg`: the list on the left has no Patas). A leg dragged off the body stays on. This is A261.1; the five removals of D-51 are not applied.
- The head keeps its size. Knees and feet have no handles.
- An added vertebra always goes in the middle of the trunk. Inner vertebrae only move the back up and down.
- Legs may still slide along the body. The survey did not measure that and nothing limits it.
- The camera steps back by itself for a taller body. The grip label shows the first body's grip.
- An old save without the first body uses its current body as the reference, so its limits start from there.
- The kept safe fall lives in a field of the living form that was unused (`home_x`), to avoid a new one.
- Old tests about legs, and one about the camera, now run with the limits off.

## Step 0, on 7beaa8bb before any change
`make proof` OK. Studio tests, first-steps (6 runs) and goals (12 runs): 0 failures. Creator score 64/64; gates studio and first quest pass, **gate ui fails**. Creator bot seeds 28 and 29 OK, **seed 30 breaks at step 174** ("the accepted body is not the one in the world", 17 parts against 16). Both reds are older than this work and were not fixed. Seed 30 passes now, but only because the new reshaping moves change what the bot does in it: the old fault may still be there. The ui gate fails on one check, "Befriend keeps the petals around the target", the same before and after.

## Not checked
- Nobody has played it: no person has dragged these handles.
- Other species' bodies (out of scope), and legs slid along the body.
- The branch merged with candidate 5: only a dry run.

## Merge into `integration/alpha-candidate-5`
- One conflict, in `Makefile`: keep both sides. `island.gd`, `stage_ui.gd`, `stage_world.c` and `world.h` merge by themselves.
- Rebuild the C extension, then run the golden, `make shape-looks-test`, `make godot-creator-limits-test`, the creator suites and one creator-bot run.
