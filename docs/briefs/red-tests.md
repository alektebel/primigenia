# QA-1: the tests that are red on main

Pillar: none (health of the build). Decision A241.4 (proof and evals back the alpha). Tracker test: QA-1 (every suite named here is green on main, or its failure is explained and accepted by the owner). Branch `fix/red-tests`, worktree `/home/diego/Desarrollo/cpore-wt/red-tests`, from main.

Known red on main since before the alpha fixes, never diagnosed:
- `make -k test`: `tests/test_routes.c:79`.
- `nest_family_test`: 6 of 36 checks fail.
- `test_stats_tile`: 3 checks fail.
- `make godot-actions-test`: 2 of 555 ("Zancuda spit" bone speed, "Garfio charge" chain joint).
- `first_loop_e2e` (six routes: three seeds by friend_first / nest_first): seed 1 friend_first has 4 pacing or quest failures; seed 42 nest_first has 11, including "replay same final hash" (it never reaches the nest edit); the other four runs were not run. Branch `game/alpha-no-dead-ends` (another agent, do not touch its worktree) changes health and grazer rules: run the six routes on main AND on that branch's latest commit (in your own worktree, by checking out a detached copy or a second worktree you create and remove), and report both.

For each failure: reproduce it alone, find when it went red (`git bisect` or log reading), and say which it is: (a) the game is wrong, (b) the test is stale after an accepted decision (cite the decision in `docs/DESIGN.md`), (c) flaky or time-limited under load. Fix (a) when the fix is small and inside one system; fix (b) by updating the test with the decision cited; for anything larger, or anything in `core/` that changes a sim hash, stop and write the options instead. A replay that does not reproduce its own hash is a determinism bug: treat it as the first priority and do not paper over it.

Rules: AGENTS.md (headless or software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill only your own pids, never pkill). List every assertion changed and why. Report `docs/briefs/red-tests-result.md` with a table (test, cause, class a/b/c, fixed or options) and a Handoff section kept current. Commit as you go. Do not merge into main.
