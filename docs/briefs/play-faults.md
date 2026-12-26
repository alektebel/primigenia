# Known faults in play, and the old red suites

Decisions: none new. These are faults already written down in result notes (each item names its source) and the five suites that have been red since before package 7. Owner, 2026-12-26: "keep going on the work left". Tracker tests: **AL-26** (the known faults do not show in play) and **QA-1** (no red tests). Pillars: 5 ("a world that looks real") for the drawing faults, 3 ("the pack is yours") and 4 (exploration) for the two that stop the player. This task adds no feature.

Worktree `/home/diego/Desarrollo/cpore-wt/play-faults`, branch `fix/play-faults`, from `integration/alpha-candidate-6` at 20668191. Work only there. Do not merge into any other branch and do not push. The package 8 agent is working in `/home/diego/Desarrollo/cpore-wt/alpha-candidate-5` on `integration/alpha-candidate-6`: read only there. It will still add the stage version bump to 12 and the final golden: merge `integration/alpha-candidate-6` into your branch again before you report.

## Read first
1. `AGENTS.md`: machine rules, the on-screen text rule, the rule about gameplay numbers.
2. `docs/briefs/alpha-candidate-4-result.md`, sections "Left" and "Weak"; `docs/briefs/play-notes-1224-result.md`; `docs/briefs/package-8-result.md` (state section); `docs/briefs/combat-pass-result.md` (the reds it lists).
3. `.claude/skills/cpore-motion` before items 8 and 9, `.claude/skills/cpore-media` for the stills.

## Why
Package 8 is closed to changes; the owner will play it and find faults. These are the ones we already know about. Fixed now, they go into the package after 8 together with what the owner finds.

## How to work
- **Reproduce first.** Each item gets a test or a measured run that shows the fault on the base and then shows it gone. If an item does not reproduce on this base, say so with the run you made and go on.
- **One commit per item**, so that any one can be left out at the merge.
- **Say for each item whether the first-quest golden moves.** A drawing change must leave it unmoved: prove it. If a fix in the core moves it, re-make scenario and golden in that item's commit and say what moved it.
- **Find the cause before you change anything.** Where the cause turns out to be a rule somebody decided (search `docs/DESIGN.md`), do not remove the rule: report it with what you found and a proposal.
- No new on-screen text (A256). No new event id or snapshot field without asking (44 and 28 are the next free); the stage version belongs to the package 8 agent. No gameplay number changes except where an item says so; a new number is a starting value with the test that checks it.
- Report after Part A, then do Part B.

## Part A: faults in play, in this order
| # | Fault | Source | Kind | Proof wanted |
|---|---|---|---|---|
| 1 | Beside the giant, from 14 to 24 m, something that cannot be seen holds the player | `alpha-candidate-4-result.md`, "Left" | find out: a stale collider or a hole in the paths is a fault to fix; a keep-out rule is reported, with a proposal for how the world shows it (that note suggests rocks or a tree line) | a bot walks at the giant from eight directions: where it stops and why, before and after; no stall that nothing on screen explains |
| 2 | A click on home from spots at the feet of the crags finds no way (125 to 207 spots a seed); the keys work. The same for clicks into puddles more than 150 m from the nest | same | paths (core or the click's target choice) | a sweep of clicks from sampled places a key-walk can reach, seeds 1, 7, 42: the count with no way, before and after; aim 0 |
| 3 | The raiders' mound vanishes in one frame when it breaks | `combat-pass.md` ("if it costs little") | drawing only | it breaks over at most 0.5 s, eased out; a sheet of frames; golden unmoved |
| 4 | The egg that hatches after evolving is plain white and bigger than the speckled ones beside it | `alpha-candidate-4-result.md`, "Weak" | drawing only | still, before and after, beside the clutch; same speckle and size rule as the clutch's eggs |
| 5 | The thief takes the egg from 3 m away, so the egg jumps from the bowl to its mouth | same | first check whether any theft is still seen in play now that the game opens with the egg gone; if one is, make the drawing reach (the head goes to the egg, or the egg travels in at most 0.25 s); the core's 3 m stays | frames of a theft in play, or the run that shows none is seen |
| 6 | The thief's mouth goes up to 0.235 m into a steep bank by the nest in 6 of 396 ticks | `package-8-result.md` | drawing only | the same run: no tick deeper than 2 cm (starting value) |
| 7 | At the deepest point one can wade (0.7 m) the starter is wholly under water and the player loses sight of it | `alpha-candidate-4-result.md`, "Left" | drawing only: the body rides up so the head stays above the surface. Do not build a swim animation and do not change how deep one can wade | stills for the starter and the two bodies the alpha's player can have, at the deepest wade; head above water in each |
| 8 | The starter's fore and hind legs overlap by up to 2.6 cm while moving (230 faults in 84 motions) | `play-notes-1224-result.md` | movement, drawing only; the riskiest item: if the movement scorecard gets worse on any line, leave it and report | the same 84 motions: no overlap over 1 cm (starting value); the scorecard before and after |
| 9 | Foot sliding was never measured; the trot "may feel frantic"; long limbs' knees may cross | STATUS, tracker AL-10 | **measure only** | walk, run and turn for the starter and the two alpha bodies: slide per step, steps per second at run speed against the reference in the motion skill, knee crossings. Numbers in the note; change nothing |

## Part B: the suites that have been red since before package 7
| Suite | The failing line | Counts |
|---|---|---|
| ui | "Befriend keeps the petals around the target" | 1 of 1,631 |
| camera | one jump of 0.8 m ("snaps") | 1 |
| verb-target | "key 1 sings" | 1 of 50 |
| social | "three clues complete the chain and teach a move" | 1 |
| heights | two speed limits (81 us against 50) | 2 |

For each: find out whether the game is wrong or the test is out of date. A test is out of date only if a decision in `docs/DESIGN.md` changed what it expects: name the decision. Then correct the test, with the decision in its comment. If the game is wrong, fix the game. If you cannot tell, change nothing and report both readings. The heights limits are timings on a busy machine: make the check independent of the machine's load (count work, or compare against a baseline measured in the same run); do not just raise the limit.

Not in this task: `combat_pass_test alone_guards` (the mound alone with its guards alive, 70 to 75 s against 45 to 70). It is left as it is until the owner answers tracker D-64.

Proof: each suite green three times in a row, or the reason it stays red.

## What must not change
The fights' numbers, the song, the opening, the save format, the creator's limits, the films. The golden, except through items 1 or 2 if their fix is in the core.

## Tests to run before you report
All C tests; the first-quest golden; first loop 6 of 6; goals; the play test; the save-and-resume cases; the film tests (`make godot-cine-test`); each item's own test; the five suites of Part B.

## Evidence and note
- Stills as JPG in `docs/evidence/play-faults/`, before beside after.
- `docs/briefs/play-faults-result.md`, with a state section at the top (done, in progress, left, with commits) that you commit every time it changes, and one table: item, cause found, fix, proof numbers, golden moved or not, commit.
- No page for the owner unless an item needs their eye; say which.

## Machine rules (hard)
- Software rendering only: `LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`, or `--headless`. The graphics card is the owner's.
- Every Godot run: `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first for a new script, and its user data inside your `build/` (never `~/.local/share/primigenia`, not even to read a setting).
- One Godot at a time; look at `free -g` before each launch and wait under 4 GB. Another agent is running tests on this machine.
- Kill only what you started, by the pid you recorded. Never `pkill`, `killall` or `kill $(pgrep ...)`. After a reboot every pid file is stale.
- Scratch files in your `build/`, never `/tmp`. No installs, no downloads, no pushes.
- When a long test list runs in the background, wait for it in the foreground with a time limit and a check that it still writes; do not end your turn on a promise.
- Commit as you go and never leave the tree dirty: the owner may stop the machine without warning. Keep shell commands short; no `rm` inside a compound command.
- The worktree was used for another task before: its `build/` holds that task's old logs, and `godot/bin` holds an extension built for older code. Rebuild the extension first.

## Added by message during the work (2026-12-26)
- **Item 10:** the controls picture calls the right click in a fight a dodge (`ctl_dash`: "Dodge in a fight" / "Esquivar en pelea").
- **Item 9 also measures Zanco** against the traits of a real two-legged bird (measure only).
- **Item 11, after Part A's report:** creatures drawn at another size than full slide their feet (Zanco 23 cm a step walking, 40 cm running; the thief 23 cm in real play), because the feet are placed for full size. Place them for the drawn size, as the films already do. One commit, drawing only, bodies drawn smaller and larger; the films not corrected twice (film tests unchanged); golden unmoved; scorecard no line worse. Pass line: slide under 1 cm a step at walk and normal run for Zanco, the thief in play and one large body (starting value; this measurement is its test). Report the new steps a second and one frame sheet of Zanco's walk.
- **One strip of the "peck" hatching** (A116) as it is today with the developer option on, no code change, for tracker decision D-70.
- **Item 1's boulder line** (D-69) is not built until the owner answers.

