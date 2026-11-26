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
