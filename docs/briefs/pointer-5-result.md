# pointer-5 result (branch game/pointer-3, merged combat/pointer-4 6aa549b0; tracker PF-2)

GDScript only; extension rebuilt after the merge (`make godot`). Everything is pointer-mode only; pointer off is today's code (checked by tests).

## Done, in order
**A.** (1) Left press on the kept foe sends `dir = 8|16` (charging); release sends `8|level` (no LOCK); a press on another foe still sends LOCK + bite at release; `pf.cancel()` (pause) releases a held charge as a plain repeating bite. The charge ring is on while the bridge says `charging` (or the press is past a tap). Core test: no player hit in 4 s of hold, exactly one on release, flag cleared. (2) Dash pips are two arcs on a ground ring around the player (flanking the direction to the camera), fill with `charges`, the next grows with `refill`.
**B.** `game/player/pointer_feel.gd` (numbers), `island.pointer_hit`, `chase_camera` trauma, `action_layer.flash_life`, `audio_manager.pointer_cue`. Hit class: heavy = dash hit (move -1), hit on a foe that was open the tick before, bite level >= 3 (`heavy & 7`), or damage >= 18 (lab heavy_dmg, starting value). Hit-stop 60 / 110 / 140 ms (both layers, `hit_pause`, never the core). Trauma 0.2 / 0.45 / 0.35 (player hit), decay 1.5/s, cap 1, shake = trauma^2 x 0.35 m and 2.5 deg roll (lab values, starting). Shake off with setting `camera/shake` = false. Kill slow motion: `Engine.time_scale` 0.35 for 0.25 s real, restored by a counter, `island._exit_tree`, pause (`pointer_restore`); off with `pointer/slowmo` = false. Flash 80 ms (`flash_life`), contact dust for dash hits (melee hits already had it), squash on the victim (ease-out 0.18 s, from full depth), numbers always shown in pointer mode (bigger yellow for heavy, red on the player; pop eases from 1.25x). Knockback: no code needed, tested: no tick moves the foe more than the 2.5 m teleport threshold and the 10 sub-steps per tick stay smooth.
**C.** Wedge per foe in a bite wind-up (reach + 0.5 m player radius, arc from `CporeWorld.moves()`, fills over the wind-up, bright on the last tick = 100 ms, red when `in_wedge`); gold ring per open foe shrinking 1 -> 0.5 over `open_ticks` x 0.1 s; "ABIERTO"/"OPEN" pop + chime on event 42, hover label "<name> · OPEN" while open; event 43 a grey "..." pop; creature bar's lost chunk: pale 0.35 s then linear 0.4 s (pointer mode only); red vignette under 25 % health, eased in 0.2 s (`veil.pointer_hp`, replaces the 30 % ember one in pointer mode); defeat reason (close <= 20 % left, alone >= 3 foes and no friends, hit >= 2x your bite, never dashed and took >= half health, else the old general line), en/es; strength word on hover before a fight.

## Strength word, exact numbers (lab core/standing.gd)
power = health x damage per second. dps = best hurting move among bite/charge/tail strike/spit/flame (profile part level L: damage x (1 + 0.2 (L-1))) / cycle; foe cycle = (windup + max(active, 0.5) + recovery) x 0.1 s + 0.6 s (or cooldown if longer); your bite cycle = 0.8 s (auto-bite every 8 ticks). Your side = you + living pack (their species profile, bite cycle). r = foe hp x foe dps x (1 + 0.4 per other hostile foe within 12 m) / (side hp x side dps). pips = clamp(ceil(r/0.4), 1, 5): r <= 0.8 "even", <= 1.6 "tough", above or r >= 3 "deadly". The lab's "easy" is folded into "even" (three words asked). Moves from the claw/peck/etc. parts (extra[]) are not counted in dps.

## Sound cues (agents cannot hear; please check by ear). One volume: setting `pointer/volume` (default 1, 0..1.5)
| cue | file | volume | pitch | when |
|---|---|---|---|---|
| light hit on a foe | hit.ogg + hurt.ogg | stock (0.5-ish, hurt 0.35) | stock size pitch | unchanged `combat_event` |
| heavy / dash / opening hit | hit.ogg | 0.75 | 0.7 x size curve | `hit_heavy`; + hurt 0.35 |
| player hit | hurt.ogg + hit.ogg | 0.55 | 1.0 | `hurt_player` |
| dash whoosh | dodge.ogg | 0.55 | 0.85 | rising `dashing` |
| foe wind-up tick | click.ogg | 0.3 | 1.5 | foe wind-up starts |
| OPEN chime | generated (A5 then E6 sines, 0.09 s each) | 0.6 | 1.0 | event 42 |
| give-up | click.ogg | 0.25 | 0.6 | event 43 |
| death | death.ogg | stock | stock | unchanged |

## Tests
`pointer_fight_test.gd`: 62 -> 204 checks (hold in the core; hit-stop tier per class; trauma add/decay/cap/off; slow motion restored after kill, scene exit, pause; wedge vertices; open ring life; four defeat fixtures + both languages; strength word fixtures; knockback smoothness against the core; pointer-off inertness; bar drain; vignette ease). godot-test 4517/0 (4375 -> 4517), devtools 4339/0, play 251/0, first-quest-e2e 27/0.
Scripted run `game/tests/pointer_feel_run.gd` (`--arena=pointer:2` equivalent, software GL, sim is frame-bound: about 2.5 ticks/s): 0 script errors, event 42 seen (tick 152), 7 light + 2 heavy hits, dashes out of three wedges, trauma peak 0.24-0.59, time_scale 1.00 at the end.
Stills (`docs/evidence/fight/pointer/`): 5-wedge-mid-windup, 6-open-ring (ring, ABIERTO label, red edge), 7-pips-on-ground-ring, 8-heavy-hit-number.

## Not done / unverified
- No still of a defeat line with a specific reason: three scripted attempts did not end in a loss (the foes died or the sim did not get there in the wall limit). The reasons are tested as text and in numbers; the general line was seen earlier in `3-defeat-line.jpg`.
- Kill slow motion never seen in the real run (the player died in that run; foe kills are covered by the tests only).
- Sounds, feel of shake size, hit-stop, squash, wedge size on a real GPU and mouse; the pip ring distance (0.85 m) at the low camera; whether light shake (0.2 trauma = 1.4 cm) is felt at all.
- A bite that cancels a wedge opening: in the run, bites seemed to prevent 42 until the player dashed without biting; core behaviour (pointer-4), not changed.
- The strength word counts nearby hostile creatures, not the core's recruit rule; the player radius for the wedge is 0.5 m (the bridge reports `radius_cm` 0).
