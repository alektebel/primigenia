# Stress test of the fight: result

Brief: `fight-stress.md` (A270.6, tracker AL-23). Branch `fix/combat-pass`.

## Where this stands (2026-12-26, night)
**Done**
- Seven players against six fights, 60 runs each, before and after the fixes: `godot/game/tests/fight_stress.gd`, `fight_stress_table.py`.
- Fix 1, the dodge is obeyed during the player's own bite: `fde5bc31`. In package 8.
- Fix 2, the bite begins while the player still turns to the foe: `ac842ef1`. In package 8.
- A277, the 40 m line: `adc43ab8`, `4e5071e2`; its own test `fight_edge.gd`, corrected in `f71d5b4c`. In package 8.
- Clicks on the guard's swinging club: `87839c4c`. In package 8.
- Warnings in the picture, real camera, seeds 1, 7, 42: 164 of 184 are visible from their first frame to their last (89 %).
- Tried and put back: the opening not spent by the first bite (no change in any time); spines three times as strong (they take 30 % for the clicker, 11 % for the normal player; nobody keeps more health for it but the clicker, 71 % against 65 %); raiders' blows aimed at a friend do not hurt the player (unwarned bites in the pack's mound fight fall from 137 to 23, health left rises 8 to 11 points).
- Also tried and put back: the open moment worth 3 times instead of 2 (the expert wins the scout's fight in 2.6 s instead of 4.6, the thief's in 6.8 instead of 8.3; the clicker stays at 3.1 and 6.3); mound bites twice as often at half strength (dead time falls under 20 % for all four players tried; the mound alone takes 6 to 8 s longer).
- The five fights exist and open with a picture. They first opened at the bot's 8 and 16 times speed; they are made again at normal speed.

**Running:** nothing.

**Left:** the owner's answers, and their play of the five fights. Nothing in the game is planned to change until then. Package 8 is closed to gameplay changes: a later fix stays here, one commit each, for the package after it.

## The owner's five fights
Made with `make_fights.gd` from one game (seed 1); files in `godot/scenarios/creature/`. No new text on the screen.

| Fight | Command |
|---|---|
| 1 The thief with the egg | `godot --path godot -- --scenario=creature/fight_1_thief` |
| 2 One scout, alone | `godot --path godot -- --scenario=creature/fight_2_scout` |
| 3 The mound with a pack of three | `godot --path godot -- --scenario=creature/fight_3_mound` |
| 4 The mound alone | `godot --path godot -- --scenario=creature/fight_4_mound_alone` |
| 5 The raider that meets the spines | `godot --path godot -- --scenario=creature/fight_5_spines` |

Each was started with its command and seen on screen: normal speed, the foe or the mound in view. In fight 3 and 4 the player stands 13 m from the mound and begins with a click on it; in fight 5 the raider is 16 m away and comes by itself. If the stage version is raised (package 8), run `make_fights.gd` again there.

**Under 10 s from launch: not proved.** Without a picture they load in 6.5 to 11.6 s on this machine while other agents were working. With the software picture they are far slower. The owner's graphics card decides.

## Outcome
Dodging pays in health in every fight, and the pack makes the mound more than twice as fast. But skill does not save time, one bite in four or five at the mound comes from a blow meant for a friend, and the mound alone is half waiting. The spines are not felt. Two small faults were fixed; the rest needs a new rule or touches what the combat pass fixed, so it is for the owner.

Every number in the table is from the real C core driven through Godot without a picture: there, every warning counts as seen. The bots' reaction and aim are starting values, not measured people.

## The three worst faults
**1. Waiting for the open moment does not win sooner.** In two of three fights it is slower than only clicking, in the third 11 % faster. Thief: 8.3 s against 6.3. Scout: 4.6 against 3.1. Spine raider: 5.0 against 5.6. The brief asked for 20 % sooner. Health does pay: the expert loses 1, 0 and 0 %, the clicker 40, 17 and 35 %.
- Proposal: a bite on an open foe worth 3 times instead of 2. Tried on three fights: thief 6.8 against 6.3 s, scout 2.6 against 3.1, spine raider 4.9 against 5.2. Better, still short of 20 %.
- Shown fixed by: the "skill, time" lines of the table.
- Letting the open moment survive the first bite was tried too and changes no time: there is one bite in it either way.

**2. In the mound fight with the pack, 17 to 32 % of the bites on the player have no warning for them.** Clicker 40 of 197, first-timer 35 of 208, normal 30 of 119, expert 32 of 99. They are blows a raider aims at a friend that also hit the player beside it. Over all fights it is 4.3 %, inside the limit of 5.
- Proposal: a raider's blow hurts only the one it is aimed at. Tried: the four players' unwarned bites fall from 137 to 23, health left rises 8 to 11 points, times hardly change.
- Shown fixed by: the "Unwarned" column of the mound rows.

**3. Alone at the mound, half of the fight is waiting.** 49 to 55 % of the time nobody warns, bites or dodges for over 3 s, because the player may bite the mound once every 4 s. The clicker dies in 60 of 60, the runner has no end within 120 s in 33 of 60, the loner needs 90 s (the brief asked for 45 to 70).
- Proposal: bite the mound every 2 s for half the damage. Tried: waiting falls to 7 to 9 %. That is partly the measure itself, since a bite every 2 s leaves no gap of 3. The fight takes 6 to 8 s longer and the clicker still dies every time, so it mends the waiting, not the difficulty.
- Shown fixed by: the "Dead time" column.

## Other answers to the brief
| Question | Answer |
|---|---|
| Spines take 15 to 35 % of the raider's health and shorten the fight | **No.** 4 to 9 % for those who play, 13 % for the idle one. Same time and same health left without them. At three times the strength: 30 % for the clicker, 11 % for the normal player, 0 for the expert, who is never bitten |
| Idle wins under 20 % of fights 1 and 3 | Fight 1: **20 of 60**, its pack wins for it and loses 2.7 of 3. Fight 3: 0 of 60 |
| The loner wins fight 2, and 4 in 45 to 70 s | Fight 2: 60 of 60. Fight 4: 45 of 60, in 90 s |
| Pack at least twice as fast as alone | Yes: 33 s against 91, 35 against 90, 43 against 97 |
| Slowest tenth within twice the median | Yes, but for the expert at the mound with the pack (43 s, slowest tenth 92) |
| No fight fails to end | **No:** the runner, 33 of 60 alone at the mound and 5 of 60 with the pack |
| Nobody falls from over half to nothing in 3 s | **No:** alone at the mound, clicker 12 of 60 deaths, first-timer 3 of 41, idle 60 of 60; scout, idle 20 of 60; loner at the first mound 1 of 23 |
| Runner never better than the expert on both counts | Alone at the mound it is by a hair, in the runs it finishes (56 against 54 % health, 95.3 against 96.7 s) |
| Health reset or lost foe at most 5 % | Yes, no cell over |
| Clicks lost: 0 | 12 of 8,740, all at the mound; 8 are the clicker alone |
| More than two warned blows at once | 11 times in all |

## Seen with the real camera
`fight_camera_test.gd`, real game and camera, nothing drawn, seeds 1, 7, 42: the attacker is in the picture from the first to the last frame of its warning in **164 of 184** warnings (89 %). A body behind a tree counts as hidden. This was measured in separate fights, so the table above does not subtract it: a real player misses about one warning in nine that the bots saw.

## What was fixed, before and after
| Fix | Commit | Cell | Before | After |
|---|---|---|---|---|
| The dodge works during the player's own bite | `fde5bc31` | dodge clicks that did nothing, all cells | 1,319 of 5,903 | 199 of 6,392 |
| | | spine raider, expert: health left | 82 % | 100 % |
| | | mound alone, first-timer: wins | 3 of 60 | 15 of 60 |
| The bite begins 23 degrees off, not 14 | `ac842ef1` | clicks without a bite, all cells | 45 (28 before both fixes) | 12 |
| | | mound alone, first-timer: wins | 15 of 60 | 19 of 60 |

The dodge is still refused while the player is staggered or already dodging; how the last 3 % divide between the two was not counted. The clicks without a bite vary between runs (28, 45, 12), so the second fix rests on few cases; its cause was seen in the trace, beside a raider that circles at contact.

Combat-pass proofs that moved: the first-timer's deaths at the mound with the pack are 13 of 180; alone with the guards alive the mound falls in 52 of 180 runs, was 30. The golden moved to `3136 0c7c94d139fb35d9`. The other proofs hold (`combat-pass-result.md`).

## For the owner
1. Should a bite on an open foe hit three times as hard instead of twice?
2. Should a raider's blow hurt only the one it is aimed at?
3. Should the mound be bitten twice as often at half the damage?
4. Should the spines hurt about three times as much, so that they are felt?
5. Play the five fights and mark each one fun or boring.

## Table (after both fixes and A277)
| Fight | Player | Runs | Won / died / apart / no end | Median s (won) | p90 s | Health left | Dodges that worked / tried / refused | Bitten | On an open foe | Player / pack / spines | Dead time | Unwarned | Pile-ups | Lost clicks | Sudden deaths | Pack lost | Foes at once | Mound bites: player / pack |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| thief | clicker | 60 | 60 / 0 / 0 / 0 | 6.3 (6.3) | 7.0 | 60 % | 0 / 0 / 0 | 2.3 | 0 % | 79 / 21 / 0 % | 0 % | 0 of 140 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| thief | first_timer | 60 | 60 / 0 / 0 / 0 | 7.5 (7.5) | 8.8 | 86 % | 93 / 109 / 0 | 0.8 | 37 % | 90 / 10 / 0 % | 0 % | 0 of 51 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| thief | normal | 60 | 60 / 0 / 0 / 0 | 7.1 (7.1) | 8.4 | 87 % | 118 / 130 / 0 | 0.8 | 39 % | 93 / 7 / 0 % | 0 % | 0 of 47 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| thief | expert | 60 | 60 / 0 / 0 / 0 | 8.3 (8.3) | 9.8 | 99 % | 232 / 248 / 0 | 0.1 | 65 % | 78 / 22 / 0 % | 0 % | 0 of 3 | 0 | 0 of 295 | 0 | 0.0 of 3 | 1.0 | - |
| thief | runner | 60 | 60 / 0 / 0 / 0 | 7.5 (7.5) | 9.1 | 87 % | 132 / 140 / 0 | 0.8 | 38 % | 89 / 11 / 0 % | 0 % | 0 of 45 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| thief | loner | 60 | 60 / 0 / 0 / 0 | 8.2 (8.2) | 10.8 | 86 % | 137 / 145 / 0 | 0.8 | 38 % | 100 / 0 / 0 % | 0 % | 0 of 50 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| thief | idle | 60 | 20 / 40 / 0 / 0 | 22.3 (22.3) | 33.6 | 8 % | 0 / 0 / 0 | 5.7 | 0 % | 0 / 100 / 0 % | 5 % | 0 of 340 | 0 | 0 of 0 | 0 | 2.7 of 3 | 4.0 | - |
| scout | clicker | 60 | 60 / 0 / 0 / 0 | 3.1 (3.1) | 3.3 | 83 % | 0 / 0 / 0 | 1.0 | 0 % | 100 / 0 / 0 % | 0 % | 0 of 60 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| scout | first_timer | 60 | 60 / 0 / 0 / 0 | 3.3 (3.3) | 4.2 | 90 % | 32 / 35 / 0 | 0.6 | 13 % | 100 / 0 / 0 % | 0 % | 0 of 33 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| scout | normal | 60 | 60 / 0 / 0 / 0 | 3.1 (3.1) | 5.7 | 92 % | 48 / 51 / 0 | 0.5 | 16 % | 100 / 0 / 0 % | 0 % | 0 of 28 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| scout | expert | 60 | 60 / 0 / 0 / 0 | 4.6 (4.6) | 6.4 | 100 % | 129 / 132 / 0 | 0.0 | 49 % | 100 / 0 / 0 % | 1 % | 0 of 0 | 0 | 0 of 189 | 0 | 0.0 of 0 | 1.0 | - |
| scout | runner | 60 | 60 / 0 / 0 / 0 | 3.3 (3.3) | 4.6 | 92 % | 47 / 50 / 0 | 0.5 | 18 % | 100 / 0 / 0 % | 0 % | 0 of 29 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| scout | loner | 60 | 60 / 0 / 0 / 0 | 3.3 (3.3) | 4.6 | 93 % | 51 / 55 / 0 | 0.4 | 21 % | 100 / 0 / 0 % | 0 % | 0 of 23 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| scout | idle | 60 | 0 / 60 / 0 / 0 | 8.9 (-) | 9.3 | 0 % | 0 / 0 / 0 | 5.3 | 0 % | 0 / 0 / 0 % | 0 % | 0 of 320 | 0 | 0 of 0 | 20 | 0.0 of 0 | 4.0 | - |
| mound | clicker | 60 | 55 / 5 / 0 / 0 | 29.2 (29.2) | 39.6 | 41 % | 0 / 0 / 0 | 3.3 | 2 % | 74 / 26 / 0 % | 12 % | 40 of 197 | 0 | 0 of 342 | 0 | 0.4 of 3 | 4.0 | 4 / 11 |
| mound | first_timer | 60 | 54 / 6 / 0 / 0 | 32.7 (32.7) | 52.5 | 45 % | 73 / 106 / 10 | 3.5 | 2 % | 78 / 22 / 0 % | 13 % | 35 of 208 | 0 | 2 of 391 | 0 | 0.8 of 3 | 4.0 | 5 / 11 |
| mound | normal | 60 | 60 / 0 / 0 / 0 | 34.7 (34.7) | 55.2 | 67 % | 168 / 228 / 1 | 2.0 | 3 % | 80 / 20 / 0 % | 13 % | 30 of 119 | 0 | 1 of 377 | 0 | 0.8 of 3 | 4.0 | 5 / 11 |
| mound | expert | 60 | 60 / 0 / 0 / 0 | 43.4 (43.4) | 92.4 | 72 % | 391 / 543 / 5 | 1.6 | 6 % | 78 / 22 / 0 % | 19 % | 32 of 99 | 0 | 0 of 887 | 0 | 1.1 of 3 | 4.0 | 6 / 10 |
| mound | runner | 60 | 55 / 0 / 0 / 5 | 37.4 (37.4) | 74.0 | 65 % | 193 / 243 / 3 | 2.2 | 4 % | 74 / 26 / 0 % | 31 % | 35 of 132 | 0 | 0 of 421 | 0 | 0.9 of 3 | 4.0 | 5 / 10 |
| mound | loner | 60 | 37 / 23 / 0 / 0 | 87.6 (89.9) | 94.7 | 30 % | 507 / 538 / 34 | 4.4 | 6 % | 100 / 0 / 0 % | 56 % | 7 of 263 | 5 | 0 of 480 | 1 | 0.0 of 0 | 4.0 | 10 / 0 |
| mound | idle | 60 | 0 / 60 / 0 / 0 | 19.4 (-) | 22.1 | 0 % | 0 / 0 / 0 | 5.7 | 0 % | 0 / 100 / 0 % | 0 % | 0 of 340 | 0 | 0 of 0 | 0 | 2.0 of 3 | 4.0 | 0 / 0 |
| mound_alone | clicker | 60 | 0 / 60 / 0 / 0 | 24.1 (-) | 35.7 | 0 % | 0 / 0 / 0 | 5.0 | 2 % | 100 / 0 / 0 % | 32 % | 4 of 299 | 0 | 8 of 260 | 12 | 0.0 of 0 | 3.4 | 2 / 0 |
| mound_alone | first_timer | 60 | 19 / 41 / 0 / 0 | 47.1 (91.0) | 92.6 | 9 % | 231 / 252 / 25 | 5.8 | 5 % | 100 / 0 / 0 % | 50 % | 8 of 350 | 1 | 0 of 411 | 3 | 0.0 of 0 | 3.6 | 7 / 0 |
| mound_alone | normal | 60 | 38 / 22 / 0 / 0 | 85.8 (89.5) | 94.1 | 29 % | 451 / 504 / 23 | 4.9 | 6 % | 100 / 0 / 0 % | 56 % | 14 of 296 | 1 | 0 of 524 | 0 | 0.0 of 0 | 3.5 | 11 / 0 |
| mound_alone | expert | 60 | 58 / 2 / 0 / 0 | 96.7 (96.7) | 105.9 | 54 % | 879 / 1095 / 32 | 3.4 | 11 % | 100 / 0 / 0 % | 55 % | 20 of 206 | 3 | 0 of 1603 | 0 | 0.0 of 0 | 3.5 | 15 / 0 |
| mound_alone | runner | 60 | 27 / 0 / 0 / 33 | 95.3 (95.3) | 118.4 | 56 % | 436 / 480 / 18 | 3.7 | 8 % | 100 / 0 / 0 % | 75 % | 5 of 221 | 0 | 0 of 448 | 0 | 0.0 of 0 | 3.5 | 12 / 0 |
| mound_alone | loner | 60 | 45 / 15 / 0 / 0 | 88.1 (89.9) | 96.8 | 33 % | 495 / 549 / 34 | 4.7 | 5 % | 100 / 0 / 0 % | 55 % | 10 of 281 | 1 | 1 of 531 | 0 | 0.0 of 0 | 3.4 | 12 / 0 |
| mound_alone | idle | 60 | 0 / 60 / 0 / 0 | 8.4 (-) | 11.3 | 0 % | 0 / 0 / 0 | 4.3 | 0 % | 0 / 0 / 0 % | 0 % | 0 of 260 | 0 | 0 of 0 | 60 | 0.0 of 0 | 4.0 | 0 / 0 |
| spines | clicker | 60 | 60 / 0 / 0 / 0 | 5.6 (5.6) | 6.6 | 65 % | 0 / 0 / 0 | 2.0 | 0 % | 59 / 32 / 9 % | 0 % | 0 of 120 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| spines | first_timer | 60 | 60 / 0 / 0 / 0 | 5.3 (5.3) | 6.0 | 78 % | 43 / 49 / 0 | 1.3 | 12 % | 59 / 35 / 6 % | 0 % | 0 of 76 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| spines | normal | 60 | 60 / 0 / 0 / 0 | 5.2 (5.2) | 5.9 | 88 % | 78 / 80 / 0 | 0.7 | 25 % | 50 / 46 / 4 % | 0 % | 0 of 41 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| spines | expert | 60 | 60 / 0 / 0 / 0 | 5.0 (5.0) | 6.8 | 100 % | 134 / 138 / 0 | 0.0 | 61 % | 38 / 62 / 0 % | 0 % | 0 of 0 | 0 | 0 of 194 | 0 | 0.0 of 3 | 1.0 | - |
| spines | runner | 60 | 60 / 0 / 0 / 0 | 5.2 (5.2) | 6.6 | 85 % | 69 / 69 / 0 | 0.9 | 17 % | 50 / 46 / 4 % | 0 % | 0 of 52 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| spines | loner | 60 | 60 / 0 / 0 / 0 | 8.7 (8.7) | 10.2 | 76 % | 129 / 131 / 0 | 1.4 | 32 % | 94 / 0 / 6 % | 0 % | 0 of 81 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| spines | idle | 60 | 60 / 0 / 0 / 0 | 10.6 (10.6) | 12.9 | 43 % | 0 / 0 / 0 | 3.3 | 0 % | 0 / 87 / 13 % | 0 % | 0 of 200 | 0 | 0 of 0 | 0 | 0.0 of 3 | 1.0 | - |
| no_spines | clicker | 60 | 60 / 0 / 0 / 0 | 6.2 (6.2) | 6.8 | 66 % | 0 / 0 / 0 | 2.0 | 0 % | 76 / 24 / 0 % | 0 % | 0 of 120 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| no_spines | first_timer | 60 | 60 / 0 / 0 / 0 | 5.5 (5.5) | 6.8 | 77 % | 38 / 48 / 0 | 1.4 | 8 % | 67 / 33 / 0 % | 0 % | 0 of 83 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| no_spines | normal | 60 | 60 / 0 / 0 / 0 | 5.2 (5.2) | 6.2 | 86 % | 71 / 72 / 0 | 0.8 | 18 % | 59 / 41 / 0 % | 0 % | 0 of 49 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| no_spines | expert | 60 | 60 / 0 / 0 / 0 | 4.9 (4.9) | 6.4 | 100 % | 127 / 131 / 0 | 0.0 | 64 % | 39 / 61 / 0 % | 0 % | 0 of 0 | 0 | 0 of 187 | 0 | 0.0 of 3 | 1.0 | - |
| no_spines | runner | 60 | 60 / 0 / 0 / 0 | 5.3 (5.3) | 6.8 | 85 % | 72 / 75 / 0 | 0.9 | 18 % | 60 / 40 / 0 % | 0 % | 0 of 52 | 0 | 0 of 60 | 0 | 0.0 of 3 | 1.0 | - |
| no_spines | loner | 60 | 60 / 0 / 0 / 0 | 7.9 (7.9) | 9.6 | 76 % | 115 / 125 / 0 | 1.4 | 25 % | 100 / 0 / 0 % | 0 % | 0 of 82 | 0 | 0 of 60 | 0 | 0.0 of 0 | 1.0 | - |
| no_spines | idle | 60 | 60 / 0 / 0 / 0 | 9.8 (9.8) | 12.5 | 43 % | 0 / 0 / 0 | 3.3 | 0 % | 0 / 99 / 1 % | 0 % | 0 of 200 | 0 | 0 of 0 | 0 | 0.0 of 3 | 1.0 | - |
