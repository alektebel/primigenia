# FL2 results (2026-11-27, branch game/first-loop-2, after merging claude/v0.1-restore)

- `make test`: all pass except the known routes seed 7 shard-2 (293/294; seeds 1 and 42 294/294). tests/test_nest.c passes (7 sections).
- `make godot-test`, `godot-play-test`, `godot-devtools-test`, `godot-first-quest-e2e`: rc 0.
- `make godot-first-loop-e2e` seeds 1/7/42: everything passes (island boots, markers in view, befriend, fight starts, replay hash equal) EXCEPT the new nest step:
  the lone bot dies to the raider pack (5 raiders: 45/45/100/100/160 hp, all join one fight) and the lineage ends after 3 deaths; the mound is never bitten
  more than once (`nest=-1`). Hashes (seeds 1/7/42): f4243b84a7fc001c / 60d29953900df4ae / b1127efa9cf409aa.
- Bot fixes made: Shift/run override stayed held after the walk to the raider ground and kept spending the fight's stamina (two exhausted fighters
  stood 17 m apart for 5000 ticks, bites=0); it is released now. The nest loop stops when the lineage ends (the stage is paused) instead of spinning.
- Not fixed: a lone starter cannot win the first loop's hard fight (brief: 50-75 % only with two siblings, FL7). Options for the owner: (a) wait for FL7
  siblings, (b) run the e2e break step with a lower raider count or a boosted bot through a debug op (the gate forbids debug ops), (c) accept the printed
  row `nest=-1` until FL7.
