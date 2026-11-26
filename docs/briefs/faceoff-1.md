# Brief faceoff-1: one speed multiplier, run by default (tracker test SP1; plan `docs/plans/faceoff.md` §3)

**Critical C: yes** (stage locomotion, input, goldens). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/faceoff-1`, branch `sim/speeds`, from main **after `sim/charge-sprint` and `dev/fight-ring` are merged**.

> **Update 2026-11-26 (owner's numbers):** M is **2.16**, not 1.87. The real starters (b_runner, e_first; C profile radius 64 cm) measured 1.72 / 5.20 / 7.80 m/s at 1.87; at 2.16 they walk 1.98, run 6.01, sprint 9.01. Starter B of the tests (r 0.85 m) is now 2.29 / 6.92 / 10.38. Big bodies at run speed no longer break the routes: the player's planned-path speed is capped by `cp_steer_path_speed` (core/src/steer.c; pure-pursuit curvature, bends ahead with the body's real brake, walking speed while misaligned), routes 294/293/294.

## Tracker test SP1
- **How:** new game with starter B. Move without keys held, then hold Shift, then hold Alt. Charge a creature. Jump while running. Fight one Rondo and one Garfio.
- **Pass if:** the default is a run of about 6 m/s, Shift sprints at about 9 m/s and drains the bar (about 10 s from full), and Alt walks at about 2 m/s. Bigger and smaller bodies are faster and slower by size. No foot sliding is worse than today. A running jump clearly goes forward (2.4-3.2 m). The charge comes in at sprint. Fights move at the new pace.

## Design
- **M = `motion.jog_k`**, default 1.0 → **1.87** (starting value: starter B walk 2.0 / run 6.0 m/s from Fr 0.24 / 2.2, A39/A54). Keep the field name (the LAY fingerprint stays). Document it in `world.h` as the game multiplier. Every speed passes through it:
  - player walk/run (already),
  - wild (`wild_k * jog_k`, already),
  - pack (already),
  - authored speeds of star/slug/radial (`stage_world.c` ~1809, ~2018: multiply by `jog_k`),
  - the combat profile speed: `start()` sets `s.c[i].prof.speed` = the body's run speed √(sprint_k·g·h) × `jog_k` for by-size species, or authored × `jog_k`, instead of the authored 4-5.2. Only under the stage; the arena is untouched. Q3 of the plan: if the owner keeps the wild damping, multiply the wild one by `wild_k` too.
- **Gaits:** the `running` byte becomes the gait: **0 run (default), 1 sprint, 2 walk**. No layout change. `cp_stage_set_run(w,on)` keeps its meaning for sprint (latched, 150 to start, drops on exhaustion). Add `cp_stage_set_walk(w,on)`. Walk wins over run. Sprint wins over walk. Sprint speed = run × **1.5** (`CP_STAGE_SPRINT_K`, starting value). Sprint drains `run_stamina` 10 per tick (as charge-sprint does). Run and walk are free, and `run_stamina` regenerates while not sprinting at today's rate.
- **The sprint flag** (`in->sprint`) no longer means anything in a fight. Remove the `dist<15.2 → CB_V_FLEE` line (`stage_world.c:1635`); faceoff-2 gives flee its new input. Outside a fight it is an alias of Shift.
- **Charges and the fight closing run at sprint.** The charge walk-in from `sim/charge-sprint` uses the sprint speed (run × 1.5) and its drain. In a fight, `CB_SPRINT_SPEED` becomes 1.5 for stage fighters (a combat-world field set by the stage would change the layout, so use the stage-set `prof.speed` and leave the arena constant alone: flee speed = `prof.speed` × 1.5 only when `ctx_on`).
- **Gallop context** (`cp_combat_canter_speed`, A74) is used only under `ctx_on`. Redefine it as `prof.speed × √(CB_CANTER_FR / 2.2)`, which equals today's physical canter when `prof.speed` is the run gait. No arena change.
- **Steering:** `accel`, `brake` and `grip` defaults × M (7 → 13.1, 7 → 13.1, 11.8 → 22.1). Time to full speed stays about 0.9 s, and turn radius grows only by M. The pure-pursuit lookahead already grows with speed. Slides, falls and gravity are unchanged.
- **Jump:** unchanged (apex 0.8 × hip). Report the measured airtime and the length at walk/run/sprint for starter B and the first-loop starter `e_first`. Q5 decides any change.
- **Godot input** (`godot/game/player/player_input.gd`, `stage_world.gd`, `project.godot`): no key = run. Shift (action `run`) = sprint, with `run_locked` kept on exhaustion. New action `walk` = Alt (physical 4194328), held. The `sprint` action (Ctrl) becomes an alias of Shift. Approach orders (attack, befriend) keep their latch logic (`stage_ui.gd:496-552`): befriend approaches **walk** unless Shift is held (the FL4 slow-approach beat), and attack approaches sprint. HUD: the run bar is labelled and coloured as the sprint bar. `legend.json` and the help overlay get the three keys.
- **Animation** (`godot/locomotion/loco_gait.gd`, `loco_controller.gd`): gait choice uses the physical Froude number `froude(speed / M, hip)`, read from `CporeWorld` motion (expose `jog_k` in `state()` or `motion()`). Stride length and cadence each × √M. Check with the L0 scorecard (`.claude/skills/cpore-motion`): foot slide and cadence for 5 bodies at walk/run/sprint, no worse than main.
- **Wild and loop:** wild flee and chase speeds keep their Froude numbers × M, so the ratios to the player stay what they were. The befriend chase that A54 protected now has the player at run by default: check the befriend task still finishes (walk-up = Alt or the approach order's walk).

## Ids and formats
No new event. No snapshot change (17 on main, 18 reserved for FL2). **`CP_STAGE_VERSION` 4 → 5** (gait meaning and speeds; old snapshots are refused with the existing message). Observation world-2: add `gait` ("walk"|"run"|"sprint") next to `running` (kept, true = sprint), and update the Python binding and `tools/agentplay` scripted policies.

## Tests first (C)
1. Starter B on flat ground: walk/run/sprint steady speed 2.0/6.0/9.0 ± 0.1 m/s. A r 0.6 and a r 3.0 body follow √r × M (± 2 %).
2. Sprint drains 10 per tick, refuses to start under 150, and drops at 0. Run and walk never drain.
3. Time from stand to 95 % run speed is 0.8-1.0 s for starter B (today's value ± 10 %).
4. Charge walk-in ≥ 0.95 × sprint speed (extend `tests/test_run_fall.c`).
5. Running jump length 2.4-3.2 m. Standing jump < 0.1 m.
6. In a fight, starter B's combat `prof.speed` = its run speed. The arena `combat-*` goldens are byte-identical.
7. Same seed and same log → same hash twice. `jog_k = 1` with the old gait byte meaning is not supported (version bump), so say so in the test.

## Gates
make test (known: routes seed 7 "shard-2 → nest" 293/294), `make terrain-test` unaffected, routes 294 on seeds 1/7/42: a faster body may cut corners, so list any new failure with its cause and do not loosen bands. godot-test, play-test, devtools, actions, soak 5 min, e2e seeds 1/7/42 (`make godot-first-quest-e2e E2E_ARGS="seed=N"`, replay must match). Re-derive any e2e time bands that assume walk speed: write old → new with the reason. Goldens: `world-*.hashes` regenerated from unchanged logs in a "Golden change" commit with the first differing tick, and the 9 scenarios re-saved. Evidence: `docs/evidence/speeds/` (JPG): a speed/time plot for 3 bodies, an L0 scorecard table, and a jump length table.

## Rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy` on every Godot run, `timeout` + `nice -n 10`, `--check-only` for new scripts. Kill only pids you recorded; never pkill/killall. No installs, no pushes. Merge main before asking for review. Commit WIP before stopping.
