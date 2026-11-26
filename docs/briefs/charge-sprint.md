# Brief: charge sprints and jump carries the run

Branch `sim/charge-sprint` (worktree `/home/diego/Desarrollo/cpore-wt/charge-sprint`), from main.
Tracker tests advanced: DESIGN A138 (owner: "charge should be in sprint, not just walking") and A151 (jump direction: a jump while running must go forward, not in place).

## Task
1. **Charge sprints.** Find the charge attack's approach in the C stage and combat code and make it run at the creature's run (sprint) speed, with a stamina cost like running, not at walk speed.
   Test: charge approach speed >= 0.95x the run speed for 3 bodies; the hit still lands; stamina drains like running.
2. **Jump carries the run.** `cp_stage_jump` uses facing x speed at the press (stage_world.c ~line 1094) yet the owner sees the jump go in place. Find the real cause (speed at press zeroed, input order, air drag, animation root) and fix it so a jump while running keeps >= 0.9x the run's horizontal velocity in the running direction; a standing jump stays in place. C test plus a Godot check.
3. **Gates.** make test (routes seed 7 "shard-2 -> nest" 293/294 is known and accepted), godot-test, play-test, devtools, actions, e2e seeds 1/7/42 (`make godot-first-quest-e2e E2E_ARGS="seed=N"`, replay must match), combat goldens (if they change, explain exactly why and list them).

## Rules
Software GL only, `--audio-driver Dummy` on every Godot run, `timeout` + `nice -n 10`, `--check-only` for new scripts, kill only recorded pids, no pushes, no installs. Avoid snapshot / event / CP_STAGE_VERSION changes (next free: event 32, snapshot 16, CP_STAGE_VERSION 4).

## Result (2026-11-26)
- Charge: the walk-in to a pressed charge (stage walk branch; engage range for CB_CHARGE is 5.5 m) now runs at `gait_speed(sprint_k)`, drains the run bar 10 a tick like running (needs the 150 threshold to start, then goes on while the body is above walking speed, so no snapshot field). Test: `tests/test_run_fall.c` (3 bodies, >= 0.95 x run, hit lands, bite and empty bar still walk).
- Golden change: `tests/golden/world-1`, `world-42`, `world-987654321`, `world-debug-42` `.hashes` regenerated from their unchanged `.log` files; the first differing tick is 358 (first scripted charge). `world-field-1` and all `combat-*` goldens are unchanged.
- Jump: C and the real Star massif island both carry 1.00 x the run speed (27 jumps, 4 key combinations, GO order, 5 spots; slopes -0.5..0.5 in C); the in-place jump could not be reproduced. `godot/game/tests/jump_carry_test.gd` keeps the measurement.
