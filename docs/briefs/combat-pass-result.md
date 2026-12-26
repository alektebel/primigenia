# Combat pass: what was done and measured

Brief: `combat-pass.md` (A265, A266.3, A266.4, A263.1; tracker AL-14). Branch `fix/combat-pass`, with the final `integration/alpha-candidate-5` (`2c7f7d14`) merged in.

**No snapshot field, no event id and no stage version was taken.** Snapshot 28 and event 44 are still free. The golden moved: `4152 d8ed229c5fdfc50f` -> `3431 b9c9a751720b1440`, with its scenario re-made in the same commit.

The bots' reaction and aim are starting values, not measured people. The owner's play of package 8 decides.

## Proof
`combat_pass_test.gd`: the real valley and the real C world, no picture; 60 first-timer runs on each of seeds 1 / 7 / 42.

| Change | Asked | Measured |
|---|---|---|
| 1. The thief completes a bite attempt | 95 % | 60 / 60 / 60 of 60 |
| 1. The first-timer dodges a bite | 70 % | 60 / 52 / 53 of 60 |
| 1. A bite on an open foe | 2.0 times | 2.0 (C test) |
| 1. Length of the fight, median | 6 to 15 s | 6.9 / 6.5 / 6.9 s |
| 1. The player dies | under 2 % | 0 of 180 |
| 2. Mound falls, pack of three, guards alive | 15 to 25 s | 20.3 / 15.8 / 17.1 s |
| 2. Mound falls, alone, guards already beaten | 45 to 70 s | 59.5 / 59.3 / 59.3 s |
| 2. The same with the guards alive | possible | it falls in 7 / 13 / 10 of 60, after 70.1 / 72.4 / 74.8 s: possible, a little over 70 s |
| 2. A guard engages | 90 % | 180 of 180 |
| 2. The first-timer dies | 3 to 15 % | 11 of 180 (6.1 %): 3 / 1 / 7 |
| 2. Click on the mound with a dead guard in front | 0 of 200 eat | 0 of 200; all 200 go to the mound |
| 4. Every species' combat profile before and after | identical | identical: 19 bodies and the species table |
| 4. The biter loses health | every bite | 378 of 378 in play, 20 of 20 in the C test |
| 4. The raider comes | 20 to 40 s | 20.7 to 34.2 s after the new body |
| 4. It bites first | yes | 180 of 180 |
| 4. The fight is over before the end | 95 % | 180 of 180 |
| 4. The end waits | at most 60 s | 13.4 s at most, median 0; gives up at 60 s (C test) |
| 5. Camera turn in a fight | 40 degrees/s | 39.0 at most (3 mound fights and 60 bot fights, seeds 1 / 7 / 42) |
| 5. Player hidden | 0.3 s | 0.12 s at most in the three mound fights, 0.13 s in the 60 bot fights; both fighters in the picture 98.8 % of the frames or more |
| 6. The living pack is back at the nest | 10 s | 180 of 180, 3.3 s at the latest |
| 7. Clicks on the drawn bodies | land | thief 388 of 388, guard 146 of 148, leader 175 of 177 |
| Whole alpha, 102 runs | | 102 of 102 reach the end; 12 with a death (11.8 %: 2 / 4 / 6 of 34), all at the mound; 252 / 250 / 255 s to the end |

The hidden time counts the mound by its wall (1.75 m high, 1.5 m from the middle), a hill and a tree. The mound's thin spines are not counted: one sees between them. It is hollow, so a body inside it counts as seen from above. Looks at a player standing in the middle of a bush are left out (37 frames of 9,207 on seed 7), as the older camera test does.

## After 702b9333: what changed in the game, one line each
1. **A277, the 40 m line:** a raider that defends a living mound gives up once it and the player are both 40 m from it, walks home without biting or shooting, and fights again when the player is back inside (`CP_NEST_CHASE_M`, `core/include/cpore/world.h`).
2. **The dodge is obeyed while the player's own bite is under way** (the bite is cancelled). Before, 1,319 of 5,903 dodge clicks (22 %) did nothing; now 185 of 6,557 (3 %).
3. **The player's bite begins while it is still turning to the foe** (23 degrees off instead of 14; it still hits only within 28.6). Clicks that gave no bite: 28 before, 12 now, of about 5,500.
4. **Clicks on a guard take in its swinging tail, the club and the spikes**, and a calm animal behind a foe no longer takes the click.

No snapshot field, event id or stage version was taken: the 40 m rule uses a second value of `returning`, which the snapshot already holds. Golden: `3431 b9c9a751720b1440` -> `3136 0c7c94d139fb35d9`, twice, scenario re-made in the same commit.

### A277, measured
The rule as decided (`docs/DESIGN.md` A277, 2026-12-25): "the mound's raiders turn back 40 m from their mound". It holds for every raider that defends a mound, the leader included; a raider on its way home neither charges nor shoots, and fights again if the player comes back inside; it does not hold for the thief with the egg (A263.2) nor for the raider that comes after evolving (A265.4). 40 m is a starting value.

`tests/test_combat_pass.c chase_line`: a guard gives up at 40.1 m and the leader at 40.2 m, neither hits anybody on the way, both fight again inside; the thief still brings the egg home. `fight_edge.gd`, 30 runs a player on seeds 1, 7 and 42, real C world, no picture:

| Player | Result |
|---|---|
| Runs home from a fight at the mound | 30 of 30 get away; bites after 40 m: 0; no raider farther than 40.6 m |
| Alone, bites the raiders from outside the line, again and again | the mound never falls in 300 s (0 of 30), 10 die; 4 % of the damage it does is to raiders that had given up, and none of those dies |
| The same with the pack of three | mound broken in 14 of 30, 4 die; 24 of 1,556 damage to raiders that had given up |
| Alone, leads them out and turns back to the mound | 0 of 30, 16 die |

So the line cannot be used to win: they walk home as fast as the player runs and turn round as soon as the player is inside. Raiders that had given up bit nobody in 2,055 crossings. **What still bites beyond 40 m:** a party of raiders on its way to the herd or to the player's nest (272 bites in the 90 runs that stay out there): it is not defending the mound. A defender standing inside the line bit a player just outside it 3 times.

A charge already under way when the raider crosses the line may land in that same tick: "on its way home it neither charges nor shoots" is about starting one (coordinator, 2026-12-25). `fight_edge.gd` does not count that tick, and says so.

**A counting fault, corrected.** On package 8 the test reported 2 bites by raiders that had given up (seed 1, runs 11 to 20 of the player who bites from outside; the same two happen on this branch). One is the charge above (tick 4385). The other (tick 2535) was bitten by raider 8, of a party, 44.4 m out; the test read the biter from the list after the tick, where raider 9 had taken its place. It now reads the list from before. With 60 runs a player: 0 bites in 4,186 crossings, 2 landing in the tick of giving up. A new C test (40 seeds, all five raiders, 466 crossings, 635 hits by raiders) finds none either.

The other fights, same bots as before: pack of three breaks the mound 17.9 to 19.5 s after the first bite, the first-timer dies in 13 of 180 (7.2 %); the thief's fight 6.8 to 7.1 s, no deaths; the spine raider comes in 180 of 180.
The stress test (7 players, 6 fights, 60 runs each) gives the same table with the rule as without it, but for four dodges of one player alone at the mound: within 40 m nothing changed.

Run again on this commit: `make test`, M0 (5,119) and first loop (476), `first_loop_e2e.gd` 6 of 6, `goals_test.gd` 13 runs without a death, `review2`, `play_notes` and `fight_frame` on three seeds, the camera: all pass. `combat_pass_test.gd` as before, its one red part included (alone with the guards alive: 70 to 75 s, 52 of 180 runs, was 30).

### Clicks on a guard, measured
The click shape was the body at rest; the club is a part of its own and swings. `guard_click_test.gd` (from behind, behind left, both sides; six moments each; the club moved 1.10 m sideways and 0.29 m up and down):

| | Before | Now |
|---|---|---|
| Clicks on the club that pick nothing | 129 of 690 | 0 of 690 |
| Clicks on the whole guard that pick nothing | 530 of 19,208 (2.8 %) | 115 of 19,214 (0.6 %) |
| Clicks beside it that go to the guard, 0.3 to 0.4 m from what is drawn | 300 of 1,817 | 50 of 1,817 |
| 0.4 to 0.5 m | not split | 5 of 1,950 |
| 0.5 to 2 m | not split | 0 of 24,603 |

Before, 131 of 26,553 clicks 0.4 m or more away went to the guard. The margin round the body fell from 0.35 to 0.12 m. `thief_look_test.gd`: thief 0 of 388, guard 0 of 133, leader 2 of 171. The dead guard before the mound takes 0 of 200 clicks meant for the mound.

## The levers
1. **The first bite gets off** because the thief has 120 hp instead of 45 **and** the pack holds back while it warns. The health alone was not enough.
2. **Deaths at the mound:** a guard's or the leader's hit on the player is 0.32 of what it was (`CB_PT_GUARD_HIT_K`). At full strength one lunge took half the health and the first-timers died in most runs. With 0.4 it was 34 of 180, with 0.3 it was 9 of 180. Only the player in mouse mode gets this; pack mates and the duel do not.
3. **Mates bite the mound** every 2.4 s each, the clock taken from the tick and the mate's place, so nothing is saved.
4. **The mark** is `"thorns": true` on `pua` in the four copies of `parts.json`, and one bit beside the grip traits. A second part can carry it without code.
5. **The spine raider** is one of the mound's own scouts brought back (120 hp). It uses the clock the broken mound no longer needs. It comes from the way the player is walking: from behind it never caught a player on the move.
6. **Camera:** in a fight it turns at most 32 degrees/s by itself plus 7 for aiming, it rises when something is in the way, and it goes back as far as both fighters need. Before that last part, a dash beside the mound left the picture for about 0.4 s.
7. **The mound's bar** never takes more than **16 % of the picture's width** (205 of 1280 px); its name shrinks with it. From 0.3 m it was 246 %.
8. **Bigger guards needed bigger clicks:** their drawn body is longer than their circle, and 21 of 132 clicks on a guard's tail became a walk. A click no circle takes is now tried on the drawn body.

## Candidate 5's five deaths: the three questions
`mound_blows_test.gd` reads every blow from the core: a pack of three, 40 first-timers on each of the three seeds, the same bot on candidate 5's core and on this one.

| | Candidate 5 | Now |
|---|---|---|
| First-timers that die at the mound | 111 of 120 | 8 of 120 |
| One charge takes, of 100 health | 49 to 86, median 52 | 16 to 28, median 17 |
| One spine volley | 18 to 29 | 6 to 10 |
| Most health lost inside 1 s: median, worst | 52, 100 | 18, 65 |
| Runs that lose over half inside 1 s / 3 s | 113 / 115 of 120 | 4 / 15 of 120 |
| Player at 30 health runs home after the first blow | 9 of 120 die | 0 of 116 |
| The same with two or more guards in the fight | 9 of 118 die | 0 of 114 |

The five seeds that died on candidate 5 (follow 9, 17, 25; ambush 5, 22) all finish now without a death.

1. **Two raiders can charge at once.** The core lets two attack the player together, their warnings at least 0.4 s apart; three never do. Two warnings overlap in 4 % of the warned time. A charge warns for 1.0 s, a volley for 0.5 s, a guard's bite for 0.6 s or more. 10 of 383 blows came without a warning the test could see. **71 of 383 (19 %) were aimed at a friend and hit the player standing in the way**; the body warns, but not toward the player. No change made: two charges are now a third of the health instead of all of it.
2. **A player who runs gets away.** With the mouse the player runs faster than the raiders, and after the first metres nothing hits: the furthest blow is 5 m from the mound (a volley reaches 7 m). The deaths at 57 and 112 m come from the test bot's own way of fleeing: an old order no key or button sends. It runs straight, stops every second, and stands still at the first obstacle; then the leader catches up. **But the raiders never turn back by themselves:** they follow while they are within 24 m, to the nest (71 m) in these runs and to 112 m in candidate 5. A limit ("a guard goes home 40 m from its mound") would be a new rule, so it is **not built; it waits for a yes**.
3. **The friends were fighting.** At the moment of a blow, 58 % of them are fighting a guard, 17 % are at the mound and 25 % are still on their way into the fight: each waits 2.0 to 4.4 s before it joins (an older rule).

## Why each thing on screen is there
- **The mouse with its right button lit**, beside the player: the dodge has no other way to be found out. Only during a warning, and never again after one dodge.
- **The gold ring under an open foe** replaces the word "ABIERTO". A238 took a ring away from the fight; A265.1 asks for a pulse on the target ring, so it is back for the open moment only.
- No sentence was added.

## Found on the way
- **A fault of mine, caught by the profile comparison:** a comment had swallowed the end of a line and bodies lost their number of legs in the grip data. Fixed, and every number in this note was measured after the fix.
- **After evolving, an old body of the player's own line (a "cousin") can pick a fight before the spine raider comes** (seed 1). It is an older rule. The spines hurt it too, and the raider still comes afterwards.
- **One default spike is 3 cm long and cannot be seen in a fight.** The film uses a bigger one. That is for the art of the part.
- The mound-first run is quicker than the test's old window allowed (second friend at 100 to 109 s, new body at 181 to 239 s). The window was moved to match.

## Tests
On the merged branch, with candidate 5 final:

- All C tests (`make test`): pass.
- M0 suite 5,119 checks and first loop 476: 0 failures.
- `first_loop_e2e.gd` 6 of 6; `first_quest_e2e.gd` twice, the same golden both times.
- `goals_test.gd` 13 runs (8 usual ones and the five seeds that died): all reach the end, no death.
- `combat_pass_test.gd`: every part passes but one. **Alone against the mound with its guards alive** takes 70 to 75 s where the note asked for 45 to 70, and works in 30 of 180 runs.
- `review2_test.gd` and `play_notes_test.gd` on the three seeds: pass.

Before that merge (it changed only how later friends join, a test and a note) and not repeated after it: camera in fights, clicks on the drawn bodies, first steps, sound and feel, nest family, play, run-attack, social on both valleys, song load, nest edit (all pass) and the 102 whole-alpha runs.

**Red before and still red, with the same message on candidate 5's own build:** camera (one jump of 0.8 m), verb-target (key 1 sings), ui (the petals of Befriend), social (three clues teach a move). Heights fails its two speed limits, which depend on the load of the machine.

**Tests changed:** the mound-first times in `first_loop_e2e.gd`; the mound may take 16 clicks instead of 12 in `play_notes_test.gd` (14 on seed 7: its guards come out every time now, and each fight ends the bite order); `review2_test.gd` reads the bar's length at its new size.

The egg is back in the nest later than on candidate 5 (14 to 16 s, was 8 s): the first fight now has time for its lesson.

## For the merges
- **`integration/creator`**: it also re-made the scenario and the golden; neither side's is right on the merged tree. Run `first_loop_e2e.gd` seed 1 `friend_first`, then `make godot-first-quest-e2e`, and commit both together. If it changed `parts.json`, keep `"thorns": true` on `pua` in all four copies.
- **`ui/cinematics`**: the closing film must also wait for the spine raider. `first_quest.gd spines_due()` says so; ask it wherever a film of the end starts.

## Not checked
- Nobody but bots has played this.
- Two clicks of 171 on the leader still pick nothing.
- The sound of the open moment was heard by no one: every run is silent.
- With a real graphics card: every picture is from the software renderer.
- **A slip in the machine rules, early on:** two syntax checks and one test ran with the default user folder. They wrote four log files and two empty folders in `~/.local/share/primigenia` (`logs/godot2026-12-25T00.22.30.log`, `.31`, `.33`, `logs/godot.log`; `test-user/133450`, `test-user/133147`). Saves and settings were not touched; some older logs may have been rotated out. I have not deleted anything there.
