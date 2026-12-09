# first-loop-5: why the foe bite ×1.55 breaks the raid fights, and which value holds everything

Pillar: the core loop is playable start to end (VISION, alpha A227). Tracker test: M10.1 (prologue to evolution).
Worktree: `/home/diego/Desarrollo/cpore-wt/first-loop-5`, branch `sim/first-loop-5`. Do not touch main. Do not merge.

## State
After merging main b534bf06 (foe wind-up 6 ticks A222, foe bite ×1.55 A223) this branch fails:
- `tests/test_nest.c:651` `fl3_balance`: row 4 (1 raider, player alone) went 50.5 % → 90.5 % player wins; row 5 98.5 %.
- Six grey-box routes: the player dies at the raider mound on seed 7 (both) and seed 42 friend_first; pacing checks fail on the others; seed 1 friend_first evolves at 4438 ticks (floor 5400).
Read `docs/briefs/first-loop-5-update-result.md`, section "SECOND MERGE", first.

A223 (×1.55) is a starting value the owner has not confirmed; it was set for the face-off band on main (cliff at 1.57).

## Questions to answer, in order
1. **Why does a stronger foe bite make the lone player win more in row 4, while the player dies at the mound in the routes?** Find the mechanism (which code path applies `CB_FOE_BITE_DAMAGE`, to whom, in raid fights vs face-off; whether the raider profile, family members or the test's attack bot are affected; why the effect is not monotonic). State it with a trace or counter, not a guess.
2. **One table**, wind-up fixed at 6, foe bite at 1.0, 1.15, 1.3, 1.45, 1.55, using the dev knobs (nothing committed while measuring):
   - face-off bands on main's tests (Espinodo, mirror, Garfio and whatever `faceoff` asserts),
   - pack (alone, with friend),
   - FL3 rows 0–5,
   - multifight asserts,
   - six routes: checks/failures, deaths, evolution tick.
   Mark each cell pass/fail against the existing assertions. **Loosen no assertion.**
3. **Is there a narrower lever** than the global number: for example ×1.55 only in face-off (1v1 started by the player), not for raiders. Say what it would touch (files, snapshot or event ids: none allowed without saying so) and measure it in the same table.
4. **Recommend one option.** If one option passes every suite below with no assertion changed, commit it on this branch in its own commit and name the decision row it changes (A223). If none does, commit nothing but the result note and say what is closest and what it still fails.

## Suites (all with counts in the note)
`make -k test`, `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`, the six routes (`make godot-first-loop-e2e` and its seeds), `python3 tools/loco/eval_gate.py --quick` against `baseline-f05a9d86` (do not accept a baseline, do not change the eval), `python3 tools/decisions/check.py check`.
Known and not yours: `tests/test_routes.c:79`; actions test "Zancuda spit" and "Garfio charge".

## Rules
AGENTS.md applies. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. No installs, no pushes. Commit before stopping; clean tree.

## Deliver
`docs/briefs/first-loop-5-bite-lever-result.md`: the mechanism, the table, the recommendation, exact counts, what was not measured.
