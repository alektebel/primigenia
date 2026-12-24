# Result: the giant is seen

Branch `quest/giant-seen`, from `rules/review-batch` b4676f2a. The alpha now ends at the pass: evolve, walk to the overlook, see the giant, end card.

## Built
- **In the sim:** the giant is an obstacle (type 38) at the "Pass guard" mark (5, -174), 2.5 m radius. Whoever comes within 7 m in front is thrown back, about every 2 s. No damage, no fight, no way past it, always free to walk home. In a fight it throws nobody, but the player still cannot get past.
- **The task:** "Go to the pass", sixth step of `first.json`. Done within 10 m of the overlook (0, -103) or 45 m of the giant. `giant_seen` fires once. No DNA reward: the reward index would collide with the "second" chain.
- **Then:** `island.cine.play("giant")` when the cinematics are there, else 3 s; then the end card.
- **Places:** all in `godot/game/stage/pass_places.gd`.

## Pacing (goals bot, 6 runs, 10 ticks/s)
The step adds 25 to 31 s, mean 28 s. Whole prologue: 223 to 259 s, mean 237 s (209 s up to evolving). The cinematic's own length is not in these numbers.

## Versions
Stage version 11, snapshot 27, next event 44: unchanged. First-quest golden unchanged: tick 4182, `b90c926938b0b4c9`. Saves made before this branch load, but have no giant in the sim: it is drawn and the task works, yet in those saves it can be walked past.

## Suites
Exit 0: test, proof, review-rules, godot-test, goals, first-steps, first-quest e2e, first-loop-valley-check, play, actions, nest-edit, social-any, studio, alpha-release, devtools (455 s of its 600). `godot-test` prints one script error, `test_alpha_notes.gd:62`, which the base prints too. The suites known red on the base were not run.

Expectations changed: `test_first_loop` (6 steps), `where_to_go_test` (last task points at the overlook), `goals_test` (6 tasks, `giant_seen` once, save and load before the giant), `prologue_eval` and `eval_clumsy` (task list). In `first_loop_e2e` the scenario writer skips the new step.

## Joined with ui/cinematics (0336c002, throwaway tree)
`giant_seen`, the cinematic to its end, then the end card, in that order. Goals bot passes on seed 7 friend_first and seed 42 nest_first.

## For whoever merges
- `cine/cine_giant.gd` conflicts: take the one of `ui/cinematics`. Here it is a copy of an older version (Merodeador at 1.33).
- `rules/text-trial`: conflicts in first_quest, first_steps, goals_test, end_card, strings. Its `_end_soon()` in `_complete` must become `_meet_giant()`.
- `review-feel`: stage_ui, first_steps_test, petals, the same three as without this branch. It also replaces the "second" chain that still follows the end card here.
- `valley-terrain`: world.h, plus the scenarios and maps it re-saves. Run `test_giant_seen` again on the new terrain.

## Faults seen in the stills
- From the overlook the giant is about 25 px tall and the task mark sits on it. Only the cinematic makes it a giant there.
- The end card shows through to the "task done" line behind it.

## Not verified
GPU look, the roar by ear, the throw as seen by a player, a human playing it, and the giant on the new terrain.
