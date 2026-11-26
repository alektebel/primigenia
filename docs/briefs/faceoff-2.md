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
