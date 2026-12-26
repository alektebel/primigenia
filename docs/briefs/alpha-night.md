# A night of automatic play on the candidate the owner passed

Decisions: none new. Step 3 of the road to publishing in `docs/STATUS.md` (owner 2026-12-26: "can we publish the alpha already? (after testing ofc)"). Tracker test: **AL-28** (a night of automatic play finds nothing that stops a player). Pillars: none is added to; the night guards all of them and breaks none. Written 2026-12-26, before package 8 existed: **not launched until the owner has played and passed a package [ALPHA-PLAY] and the work-in-progress limit allows it.**

Worktree `/home/diego/Desarrollo/cpore-wt/alpha-night`, branch `test/alpha-night`, from the commit the passed package was built from (the coordinator gives the commit and the package's path and sha256 at launch). Work only there. Do not merge and do not push. Model: Sonnet 5.5 (tools and tests, no game code).

## Read first
1. `AGENTS.md`: machine rules.
2. The result note of the package being tested (`docs/briefs/package-8-result.md` or its successor): what its own runs already showed, and the faults it lists as known.
3. `tools/soak/run_soak.py` and `tools/soak/analyze.py` (the driver and its summary; groups `goals`, `goals25`, `meet25`, `firststeps`, `saveload`, `savetie`, `idle`), `tools/save_resume/run.py` (`cases`, `trip`, `hammer`), `godot/game/tests/memory_run.gd` (`minutes=N evolve`), the creator bot behind `make godot-creator-solid-test`, `tools/ship/pack_probe.gd` and the lines of `tools/ship/build.sh` that run it.

## Why
One person has played each package once. A night of bots plays it some hundreds of times, in orders and from seeds no person tried, and leaves a list. The list decides whether the candidate goes to the private page as it is.

## The rule of the night
**The night only reports.** It changes no game file, no test's verdict and no number. A fault found is written down with the way to see it again; fixing it is a later task chosen by the coordinator. The only code written is what the runs need (drivers, counting, the report).

## What runs, in this order of importance
If the night is too short, the list is cut from the bottom, and the report says what was cut. Time the first ten runs of group 1 and size the rest from that; the target is to finish by 08:00.

1. **The whole alpha, played by bots, about 300 runs.** Seeds 1 to 50 at least, both orders (`friend_first`, `nest_first`), the bot that meets the scout (`meet`), and the first-timer bot of `first_steps_test.gd`. Count per run: finished or not, the task it stopped in, game time per task, every distinct error line.
2. **Save, quit and resume.** `run.py trip` in each of the six tasks with several draws; `run.py hammer` (the program killed at a random moment, then started again); `saveload` and `savetie` groups. Count: runs whose resumed world differs from the world that was saved, and runs that cannot continue.
3. **The creator bot.** At least 60 seeds of 300 steps (package 8 ran 20). Count: seeds that broke, with seed and step.
4. **Long sessions.** Three sessions of 60 game minutes with `memory_run.gd -- minutes=60 evolve`, on three seeds. Report memory and the node, object and resource counts per ten minutes, and say whether they level off. `memory_run.gd`'s own limits are the pass line; a number beyond them is reported, not tuned.
5. **Standing still.** The `idle` group on its five seeds: nothing may break while the player does nothing.
6. **The same run twice.** The first-quest run from one seed ten times: every final tick and world hash equal (the golden of the package's commit).

## The package itself, not only the tree
All of the above plays the game from the source tree, as the existing tools do. The package can differ from the tree: package 7 lacked six part meshes that the tree had. So:
- Before anything else, run `tools/ship/check_pack.py` and `pack_probe.gd` on the package the coordinator named, and check its sha256.
- Then find the smallest way to make **at least 20 of the runs of group 1, and one run of group 2, play the packed game** (the editor binary with `--main-pack` and the bots loaded from outside the pack is how `pack_probe.gd` already works; the bots' own files are left out of the pack on purpose, so they have to come from the tree). Do not change the export or the package for it. Spend at most two hours on this; if there is no clean way, say what stood in the way and go on with the tree.
- The released program file itself (not the editor binary) and the Windows package are outside this task: they are the owner's play and step 4 of the road.

## What comes out
`docs/reviews/alpha-night-<date>.md`, written for a reader who was not there:
- First line: how many runs of each group, how many clean.
- A table per group with the counts named above; for group 1 also the median and the slowest game time per task.
- **Every distinct fault once**, most frequent first: what happened in plain words, in how many runs, the task, and the exact command that shows it again (seed, order, tick). Mark each as *stops a player*, *seen by a player* or *only in the log*. For the three most frequent that a picture can show, one JPG each under `docs/evidence/alpha-night/` (software GL).
- Which faults were already known (name the note that lists them) and which are new.
- What was cut, and how long each group took.
- The raw records stay in the worktree's `build/` (not committed); the report says where.

## Machine rules for a night alone
- One Godot at a time. Before each launch look at `free -g` and wait while under 4 GB. Stop under 12 GB of free disk (`run_soak.py` already does).
- Every Godot run: `nice -n 10`, `timeout`, `--audio-driver Dummy`, `--headless` or software GL under `xvfb-run -a` (`LIBGL_ALWAYS_SOFTWARE=1`, `--rendering-driver opengl3`). Never the GPU.
- Every Godot run with its own data, config and cache folders inside the worktree's `build/` (`XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`), also a run with no project. Never write into `~/.local/share/primigenia` or `~/.config/godot`. List those folders before the night and after it and put the comparison in the report.
- Kill only what you started, by the pid you recorded. Never `pkill`, `killall` or `kill $(pgrep …)`.
- Long lists run in the background with a watcher that waits for them; write a line to `build/night/progress.txt` after every run, so that anyone can see where the night is without asking.
- Scratch files in the worktree's `build/`, never `/tmp`.
- Commit the drivers and, at the end, the report and pictures. If you must stop early, commit what there is with `WIP:` and say where the night stopped.

## Done when
The report exists with every group either run or named as cut, each distinct fault has its command, the owner's folders are shown unchanged, and the branch is clean.
