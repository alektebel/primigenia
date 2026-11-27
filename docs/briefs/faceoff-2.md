# Brief faceoff-2: face-off rules in the C fight (tracker test FO1; plan `docs/plans/faceoff.md` §1-2, §4)

**Critical C: yes** (combat, stage fight). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/faceoff-2`, branch `sim/faceoff`, from main after faceoff-1 is merged.

## Tracker test FO1
- **How:** run `make faceoff-test`. It prints, for scripted player orders against a dummy, a runner and each species (200 seeds), the face-off numbers before and after.
- **Pass if:** facing away ≤ 2 % of fight ticks outside flee, dodge and overshoot. Backward motion ≤ 3 %. Facing change during lunge and recovery = 0 for every attack. 100 % of wind-ups ≥ 3 ticks (engage ≥ 6). 0 edge exits, and every `FLED` has the 24 m gap held for 10 ticks. `combat-*` goldens are byte-identical.

## Step 0: baseline
Before any change, add the measurement to `tests/test_faceoff.c` (new, in `make test` as `make faceoff-test`) and print today's numbers. A scripted player strafes with A/D, backs with S, presses each attack and sprints. Commit the baseline table in the brief's result section.

## Design (all inert unless `fo_on`; the stage sets it for every fighter in `start()`, `pack_recruit` and `cp_combat_add`)
- **New combat creature fields:** `fo_on`, `lock` (target id, -1 none), `fo_mode` (0 free, 1 hold, 2 circle, 3 flee), `circle_gap` (float, the gap a strafe holds), `hurt_t` (ticks since last hit, saturating), `back_t` (ticks S+sprint held), `lunge_x/y`, `lost_t` (ticks the gap was beyond lock range). Hash them only when `fo_on` (as `ctx_on` does), so arena hashes are unchanged.
- **Facing:** at the start of `plan()` for a living, unstunned `fo_on` fighter with a living lock, and outside flee/fear: when idle or moving, call `turn_toward(target)` at the lock rate `0.4 × √(0.6/r)` rad per tick (cos/sin computed once per fighter at reset with `cb_cos`, so no libm trig in the tick). In wind-up the rate is 0.15 rad per tick. In active and recovery, no turn at all. `CB_V_MOVE`'s own `turn_toward(heading)` is skipped under `fo_on`.
- **Movement in a lock** (`CB_V_MOVE` under `fo_on`): with `u` the unit vector to the target and `t` its left perpendicular, split the heading `h` into `f = h·u` and `s = h·t`.
  - `f > 0.3`: walk along `u` at `prof.speed`. Under `ctx_on`, the stage sprint latch gives × 1.5 and drains like faceoff-1.
  - `|s| > 0.3`: circle. Velocity = `sign(s)·t·0.5·prof.speed + u·k·(gap − circle_gap)`, k = 1 per s; `circle_gap` is latched when the strafe starts. Both can mix (spiral in).
  - `f < −0.3` alone: hold (no motion), except (a) `hurt_t ≤ 5`: a hurt retreat of 1 m over 4 ticks along −u, facing kept; (b) the stage sprint held with it for `back_t ≥ 5`: the order becomes `CB_V_FLEE` (back turned, existing code).
- **Attacks:** the existing phases, with a face-off override table `CP_FACEOFF_MOVES[move] = {lunge_m, recovery}` used only under `fo_on`: bite 0.8 m / 3, claw 0.8 / 3, pounce 4.8 / 5, charge 5 / 4, tail 0 / 4, peck as today (starting values; wind-ups unchanged, all ≥ 3, engage ≥ 6; spit, roar and stomp keep theirs). The lunge line `lunge_x/y` = facing at the last wind-up tick. The dash moves along it, and turning is frozen. A bite/claw lunge stops at contact (`CB_CONTACT_GAP`). A72/A74 layered moving attacks apply only when the attack is ordered from the run-in band (gap > 6 m). Overshoot under `fo_on`: `CB_OVER_MISS`/`HIT` → 3 ticks, decelerating, no wide turn afterwards.
- **Bands:** `cp_combat_fo_band(w,id)` → grapple (< 0.5 m), strike (0.5 m to 1.1 × reach of the fighter's basic move), circle (to 6 m), run-in (to the lock range). Exposed to bots and the observation (`band`).
- **Stage (`stage_world.c fight()`):**
  - Lock = `foe` for the wild one, the active wild one for the player, and `pack_foe` for companions.
  - Delete the arena-edge `FLED` rule. New rule: surface gap > **24 m** for 10 ticks → `finish(w, CP_STAGE_FLED)`. The leaver is recorded in the existing event's `by`. If a separate event is unavoidable, take **37**.
  - Re-centre the combat frame: when the fighters' midpoint is more than 5 m from 20,20, shift `arena_x/z` and every combat x/y by the whole-metre offset. Integer metres keep floats exact, so it is deterministic.
  - S + sprint: pass the sprint latch to the combat order (an `in->sprint`/`running==1` bit in the action's `hold` field, which is unused for MOVE). No input-log format change.
- **Pack (A108)** companions get `fo_on` and their lock when they join.

## Ids and formats
Snapshot **19** (new combat creature fields; 18 is FL2's; the second of the two to merge takes the next number above main). **`CP_STAGE_VERSION` 5 → 6.** No new event unless unavoidable (then 37). Observation world-2: `lock`, `band`, `fo_mode` per fighter. Update the Python binding and agentplay (a scripted policy that circles, then strikes).

## Tests first (C)
1. Facing: a strafing fighter's facing stays within 0.05 rad of the target after 3 ticks (dummy target, 4 radii).
2. S alone: displacement 0 ± 1 cm over 20 ticks. S within 5 ticks of a hit: 1.0 ± 0.1 m back, facing unchanged. S + sprint for 5 ticks: flee, back turned.
3. Circle: the gap stays within ± 0.3 m of `circle_gap` over a full circle around a dummy.
4. Commit: facing bitwise identical over every active and recovery tick for each move, 1000 attacks. Wind-up turn ≤ 0.15 rad per tick.
5. Lock lost: runner reaches 24 m, `FLED` after exactly 10 ticks. Frame re-centring keeps a 200 m chase going with identical hashes on replay.
6. The face-off numbers of the tracker test, printed against the baseline.
7. Balance: starter vs each species and the mirror, 200 seeds, scripted greedy player. Win rate within ±10 points of the baseline and time per kill 0.7-1.5×. Pack: one friend within ±10 points of the A108 numbers (77.5 %).
8. `fo_on` = 0: all `combat-*` goldens and the tourney output byte-identical.

## Gates
As faceoff-1, plus `make pack-test`, combat tourney, and agentplay. Goldens: `world-*.hashes` regenerated from unchanged logs ("Golden change" commit, first differing tick = first fight tick), 9 scenarios re-saved. Software GL, `--audio-driver Dummy`, `timeout`, `nice`. Commit WIP before stopping.

## Result (sim/faceoff, Sonnet 5.5)
Built: `make faceoff-test` (tests/test_faceoff.c, also in `make test`), snapshot 19, CP_STAGE_VERSION 6, event 37 unused. `CP_STAGE_FLAG_NO_FACEOFF` starts a fight under the old rules (the baseline column of the table). Old-rules numbers (scripted player, 200 seeds; away% / back% = player's facing-away and backward-motion share of fight ticks, edge = FLED by the arena-edge rule):

```
=== old rules (CP_STAGE_FLAG_NO_FACEOFF) ===
| opponent  |   ticks | away% | back% | w.away | w.back | turn-back% | commit bad/n | short wind/eng | fled | edge | gap<24 |
| runner    |    3800 | 92.86 | 92.86 |  0.00 |  0.00 |      0.00 |     0/0      |     0/0     |  200 | 200 |   0 |
| dummy     |   51400 | 34.55 | 20.74 | 53.23 |  0.00 |      0.00 |     0/6800   |     0/600   |  200 | 200 |   0 |
| Rondo     |   47200 | 26.82 | 15.61 | 43.08 |  0.81 |      0.00 |   800/8000   |     0/200   |  200 | 200 |   0 |
| Zanco     |   44870 | 31.54 | 16.16 | 25.76 |  0.00 |      0.00 |   974/11566  |     0/200   |   58 |  58 |   0 |
| Espinodo  |   25605 | 34.94 | 29.23 |  7.38 |  4.30 |      0.00 |  1600/9407   |     0/0     |    0 |   0 |   0 |
| Garfio    |   20000 | 42.86 | 25.49 |  1.00 |  0.00 |      0.00 |   800/8200   |     0/0     |    0 |   0 |   0 |
| species4  |   19200 | 41.18 | 33.33 |  0.00 |  0.00 |      0.00 |   800/8000   |     0/0     |    0 |   0 |   0 |
| species5  |   34126 | 37.18 | 26.07 | 21.93 |  0.00 |      0.00 |   800/6314   |     0/26    |  174 | 174 |   0 |
| species6  |   22812 | 35.04 | 26.71 |  1.75 |  0.00 |      0.00 |  1000/3677   |     0/0     |    0 |   0 |   0 |
| species7  |   22028 | 34.94 | 15.83 | 55.17 |  0.00 |      0.00 |   800/3346   |     0/73    |    0 |   0 |   0 |
```
Face-off rules (same script):
```
=== face-off rules (this build) ===
| opponent  |   ticks | away% | back% | w.away | w.back | turn-back% | commit bad/n | short wind/eng | fled | edge | gap<24 |
| runner    |   12000 |  0.00 |  0.00 |  0.00 |  0.00 |      0.00 |     0/0      |     0/0     |  200 |   0 |   0 |
| dummy     |  140000 |  0.00 |  0.00 |  0.00 |  0.00 |      0.00 |     0/21400  |     0/0     |    0 |   0 |   0 |
| Rondo     |  127400 |  0.00 |  0.00 | 56.25 |  0.00 |      0.47 |     0/18400  |     0/0     |    0 |   0 |   0 |
| Zanco     |   25896 |  0.00 |  0.00 |  1.68 |  0.00 |      0.00 |     0/12058  |     0/0     |    0 |   0 |   0 |
| Espinodo  |   11200 |  0.00 |  0.00 |  0.00 |  0.00 |      0.00 |     0/5600   |     0/0     |    0 |   0 |   0 |
| Garfio    |   11087 |  0.00 |  0.00 |  0.00 |  0.00 |      0.00 |     0/6394   |     0/0     |    0 |   0 |   0 |
| species4  |   11800 |  0.00 |  0.00 |  0.00 |  0.00 |      0.00 |     0/7200   |     0/0     |    0 |   0 |   0 |
| species5  |   87287 |  0.00 |  0.00 |  4.57 |  0.00 |      0.69 |     0/18796  |     0/0     |    0 |   0 |   0 |
| species6  |   22000 |  0.00 |  0.00 | 13.64 |  0.00 |      0.00 |     0/4200   |     0/0     |    0 |   0 |   0 |
| species7  |   71977 |  0.00 |  0.00 | 20.86 |  0.00 |      0.00 |     0/10377  |     0/0     |    0 |   0 |   0 |
```
FO1 passes for the player: facing away 0 %, backward 0 %, commit 0 over 6 moves x 1000 attacks, wind-ups >= 3 (engage >= 6: peck gather 6, run-in pounce gather 6 under fo_on), 0 edge exits, every FLED has the 24 m gap for exactly 10 ticks. Wild fighters are printed, not asserted (spitters' flee-turn-shoot loop is faceoff-3). "Turn-back" ticks after a whiffed committed attack are counted apart (the lock turn needs up to 8 ticks for 180 degrees).

Decisions taken (starting values): strafe is an arc (no drift), radial correction only inward; a player's flee under fo_on runs until the lock breaks (gap 30), a wild flee stays at 14 m; a standing attack order that finds its target beyond 6 m runs in (far context); under fo_on contexts are only STAND (gap <= 6 m) or FAR, so the close-range moving attacks and their momentum damage are gone; bite/claw lunge is capped at half the gap; A174: CB_LOB_REACH 16 m, a charge engages from 20 m; CP_PACK_JOIN_BASE 32 -> 24.

Garfio (test_pack.c): hp x1.088: alone 47.5 %, one friend 76.5 %, idle + friend 8.5 %, idle alone 0 %. Curve about 13 points per 1 % hp (five bites against six); not softened.

Pounce/layer impact (godot-play-test 6/7 -> all matched): the animation impact of a dash (pounce, peck, charge) was a fixed tick of the active phase while C contact falls on any active tick, depending on distance and closing speed. Fix: for dash moves the layer holds the leap just before its impact tau until C reports the hit, then jumps to it; the impact event is emitted only by the C hit. The fighters' phase lengths now come from C (`ticks` via cp_combat_move_ticks) instead of the table.

Open owner question: balance. Without close-range momentum attacks the starter's bite is about 10 % weaker: the hp at which the starter wins half moved -5.8 % (Espinodo), -4.9 % (Garfio) and -43 % (the starter's own body, scripted bite-spam; printed, not asserted). Win rate within +-10 points is not a meaningful bar on a 13-points-per-1 %-hp curve. Restore some momentum damage, or accept?
