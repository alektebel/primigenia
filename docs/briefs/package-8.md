# Package 8: bring the finished branches together as candidate 6

Decisions: A264 (the alpha reaches main as one squashed commit, later, by Claude), A265 and A266 (what the branches hold), A271 (the giant's head). Tracker test: **ALPHA-PLAY** (the owner plays package 8), and through it the test of each branch below. Pillar: all of them; this task adds nothing of its own.

Worktree `/home/diego/Desarrollo/cpore-wt/alpha-candidate-5`. **Changed 2026-12-25: the merges go into a new branch, `integration/alpha-candidate-6`, made there from `integration/alpha-candidate-5` at 2c7f7d14** (`git switch -c integration/alpha-candidate-6`). Candidate 5 stays as it is: it is the version reported ready to play, and the branch every other task was built on. Work only there. Never push; never touch main; never commit in another branch's worktree. A branch whose agent is still running is not merged until Claude says it has reported.

## Why
Seven pieces of the alpha are finished or close, each on its own branch, and the owner can judge none of them until they are in one package. This task merges them in a fixed order, proves the merged game, and builds package 8 for the owner to play.

## Order (one merge commit each; build and run that branch's own tests before the next)
| # | Branch | State | Read first | Known traps |
|---|---|---|---|---|
| 1 | `fix/creator-shape-limits` (holds `integration/creator`) | limits still running (one bot run left at 16:45 on 2026-12-25); **do not wait for it: start with rows 2, 3 and 4, and take this row when Claude says it has reported.** The limits themselves wait on the owner trying them by hand (they block about four good bodies for each bad one): merge them so that they can be switched off, and say how | `creator-int-result.md`, `creator-shape-limits.md` and its result on that branch | `mouth_guard.gd` from `fix/play-notes-1224` leaks 0.217 MB per opening of the creator once the two meet: capture `weakref(model)` in its lambda. Do **not** apply the five small removals that wait on the owner (tracker D-51). Suites the creator agent could not rerun (`make proof`, first-steps, studio, creator score, goals, bot seeds 28 to 30, full `eval-collide`): check that the limits agent's result covers them, else run them. |
| 2 | `fix/save-resume` | finished at 95b6816e (2026-12-25) | `save-resume-result.md` | Adds `CporeWorld.sync_file` to the extension: the release extension must be rebuilt (`tools/ship/build.sh`) or saving fails in the package. A continued game waits for the first press (`godot/game/stage/hold.gd`, A275.2) and on Esc calls `stage_ui.ui.set_paused(true)`: after `ui/alpha-shell` merges, check that Continue then Esc opens the new pause screen and the world stays still until it closes. After the combat pass and cinematics are in: `python3 tools/save_resume/run.py cases` (18 cases) again |
| 3 | `ui/alpha-shell` | finished at 02a08901 | `alpha-shell-result.md` | conflicts with save-resume in `game.gd`, `strings.gd`, `stage_ui.gd`. Quit on the pause screen must call `Game.save_before_quit()`; prove it with a quit and a resume. |
| 4 | `art/start-galaxy` | finished at 707ef222 | `start-galaxy-result.md` | the start screen stays as it is today (`CPORE_GALAXY` unset) until the owner picks (tracker D-50). |
| 5 | `fix/combat-pass` | running (it must first merge candidate 5 at 2c7f7d14 again) | `combat-pass-result.md` when it exists | merge it at the commit where its seven changes are reported; its stress test continues afterwards and is not part of package 8. It may have taken snapshot 28 and event id 44. |
| 6 | `ui/cinematics` | the owner works with that agent directly; merge **last**, only when Claude says it is idle and clean | `cinematics.md` on that branch (its merge section), the merge notes in `alpha-candidate-5-result.md` | see the next section |

`audio/sound-ear` is not merged: it changes nothing the game plays, and its candidate sounds wait for the owner's picks (tracker AL-15).

## The cinematics merge
- **Licence first.** The branch's tree still holds the old jaw picture and tables that we may not use (list: `~/Desarrollo/cpore-refs/audit-2026-12-24/delete-git.md`). They must not be in the merged tree: after the merge, check that no file of that list exists and that no blob of the merged tree equals one of them.
- Conflicts expected in `craneo.gd`, `creature.gd`, `coloso.json`, `grass.gdshader`, `cine_giant.gd`, `strings.gd` and three map pictures.
- **The giant's head (A271).** Keep candidate 5's jaws in `craneo.gd` and add the branch's `"coloso"` entry and `mouth_dark`, with the branch's `coloso.json`. Keeping only candidate 5's side of the file loses the head the owner approved. Proof: a still of the giant in play beside `docs/evidence/cinematics/giant-head.jpg` of that branch, in the result note.
- Keep `tusk_grip.gd`. The opening film is started from `island.gd` right after `stage.paused = _stage_was_paused` with `cine.play("opening")`; `cine.play("beyond")` (the closing image) has never been tested in play: test it.
- Watch a walking Espinodo in play after the merge: the film branch changed a rule that keeps heads off the ground.
- Add the credit lines the head needs to `tools/ship/CREDITS.txt`: the caribou and moose skulls and the horse jaw, CC BY 4.0, with the authors and sources named in that branch's brief.
- If the films' final clips are not finished, the merge still goes ahead: the game plays its films live.

## After the last merge, once
1. Raise `CP_STAGE_VERSION` from 11 to 12. This is the one bump for everything in this package.
2. Record the first-quest golden **once**, on the merged tree, and re-make every stored scenario in the same commit. Say the tick and hash in the result note. (Candidate 4: `4015 013f320e700c9997`; candidate 5 before the merges: `4152 d8ed229c5fdfc50f`.)
3. Run every suite of candidate 5's own queue, the creator suites, the pause, quality, start-screen and save suites, and the tests of the combat pass. Old reds on record: camera 1, verb-target 4, ui 1, social 1, heights 2. Any other red is a fault of the merge until shown otherwise: rerun once (load), then find the cause.
4. 100 bot runs of the whole alpha on the merged tree, the creator bot, and one save, quit and resume in each of the six tasks.
5. Memory: one 15-minute session with an evolve in it; say the growth in MB.

## Package 8
Build the Linux package the way package 7 was built (`tools/ship/`, `alpha-candidate-4-result.md`), into `build/ship/package-8/`, with its sha256. The feedback address in `LEEME.txt` and `README.txt` stays the marked placeholder (tracker D-52). Do not upload it anywhere and do not open it on the owner's screen.

## What must not change
- No new feature, no tuning, no new on-screen text. A conflict is resolved to keep both sides' intent; where that is impossible, stop on that merge and report, do not choose for the owner.
- Open owner choices stay open: D-50 (galaxy), D-51 (creator removals), D-52 (icon, address, credits name), D-53 (fighting upgrade).

## Machine rules (hard)
One Godot at a time, behind a lock; a timeout or a silent death is load before it is a bug. Software GL only or `--headless`; every Godot run with `--audio-driver Dummy`, `timeout`, `nice -n 10`, isolated user data inside this worktree's `build/`. Kill only by the pid you recorded; never `pkill`, `killall` or `kill $(pgrep …)`. No installs, no pushes. Commit after each merge; never leave a dirty tree. Give costs as counts, not timings.

## When you finish
`docs/briefs/package-8-result.md`: each merge with its commit and what was resolved by hand; the golden; every suite with pass or red and the cause of each red; the bot and memory numbers; the path and sha256 of the package; for each branch, the tracker test it makes ready for the owner (from that branch's brief); what was not checked. Then a final report in plain words for a reader who does not program, the outcome first.
