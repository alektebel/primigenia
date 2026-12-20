# Integration: QA-1 (fix/red-tests) and ALPHA-6 (game/alpha-notes-rest) on main c4cdf7e1

## Handoff (kept current)
- Branch `integrate/alpha-rest` (worktree `/home/diego/Desarrollo/cpore-wt/alpha-rest`), from main `claude/v0.1-restore` at c4cdf7e1. Both merges done, no conflicts, committed. NOT merged into main, nothing pushed, nothing uploaded.
- Everything is green or equal to main, except what is listed under "Open" below. Package built; headless self check matches.
- To finish: the planner reads this, merges `integrate/alpha-rest` into main (main has moved one docs commit, 99040d01 A247), then the owner decides the items under Open.
- Machine was heavily loaded by other jobs (load 25 to 35 on 16 cores), so timings are long. Logs are in the session scratchpad, not in the repo.

## 1. Merges (`git merge --no-ff`, one at a time)
| Merge | Commit | Conflicts | What was kept |
|---|---|---|---|
| `origin/fix/red-tests` (QA-1) | 6f63725b | none (git auto-merged `first_loop_e2e.gd`) | both sides; nothing to choose. 8 files: `action_layer.gd` coil 20 % to 10 %, `first_loop_e2e.gd` replay fix, `nest_family_test.gd`, `stats_probe.gd`, `test_stats_tile.gd`, `tests/routes/star-seed7.{json,txt}`, result note |
| `origin/game/alpha-notes-rest` (ALPHA-6) | 2c3e39ef | none (`stage_ui.gd`, `strings.gd`, `run_m0_tests.gd`, quest files all merged by git) | both sides. No `core/` change in either merge |

## 2. Suites against main (software GL, `--audio-driver Dummy`, `nice -n 10`)
| Suite | This branch | Main / note | Same? |
|---|---|---|---|
| `make -k test` | exit 0 (43 min; includes launch-test, senses-test, routes seeds 1/7/42; not the first-loop e2e) | main: `tests/test_routes.c:79` red (seed 7), fixed by QA-1 | better than main (QA-1 fix); clang not installed here so the clang legs were skipped |
| `make godot-test` | 4666 checks, 0 failures | main 4623 (A5 note), ALPHA-6 note 4666 | +43 = `test_alpha_notes.gd`, as the ALPHA-6 note says |
| `make godot-play-test` | 251/0 | 251/0 | same |
| `make godot-first-quest-e2e` | 27/0, hash 842cb0e89089d1c4 | main c4cdf7e1 run here: 27/0, hash 842cb0e89089d1c4 (STATUS's a57d2965db48b3a6 predates ALPHA-5) | same as main |
| `make godot-alpha-release-test` | 32/0 | 32/0 | same |
| `make godot-devtools-test` | 6791/0 | 6791/0 (ALPHA-5 note; STATUS's 4339 is stale) | same. The Makefile's `timeout 600` was hit twice under load (exit 124, in the beat checks after `test_rules.gd`); run alone with the same command and `timeout 2400`: pass |
| `make godot-studio-test` | 909/0 + editor pass 300/0 + web validator 36 files/0 | 909 + 300/0 | same |
| `make godot-nest-edit-test` | 20/0 | 20/0 | same |
| `make godot-editor-exit-test` | 37/0 + owner case 10/0 | 37/0 | same |
| `make godot-actions-test` | 555/0 | main 553/555 (2 red), QA-1: 555/0 | better than main (QA-1 fix) |
| `make godot-save-fixes-test` | 26/0 | 26/0 | same |
| `make proof` | PROOF OK, save-continue 11 points 0 failures (21 min under load) | pass | same |
| `make eval-notes NOTES=~/.local/share/primigenia/feedback/notes` | FAILED: 1 pass, 1 fail, 2 skip | identical result on main c4cdf7e1 run here (throwaway worktree, removed) | same as main, but not 4/4 as STATUS says: see Open 1 |
| `make eval-dna` | pass (weakest 130 DNA, need 60, margin +70) | pass | same |
| `python3 tools/decisions/check.py check` | OK: 246 decisions, 860 rules, 0 stale citations | same | same |

`godot-save-fixes-test` and `proof` print "Lambda capture ... was freed" / leak lines at exit; they are in main's runs too and do not fail the suites.

## 3. Compiler check (launch hash)
- Installed here: gcc 16.2.1. **clang is not installed**, so `launch-test` ran with gcc only: `-O0` and `-O2` both 839990135bd3ecbe, equal to the cloud's gcc hash. I could not run clang.
- **The cause is not `launch.c`.** `core/src/launch.c` is integer-only and has no RNG; I found no order dependence in it. The unspecified evaluation order is in the test: `tests/test_launch.c:277`, `cp_launch_fly(rr(0, 65535), rr(-10, 100), rr(0, 6000), rr(-5, 25000), hx, hz, &q);` (four `rr()` PRNG draws as arguments; gcc evaluates right to left, clang left to right). Check: I compiled a scratch copy of the test with those four draws made left to right (`a1..a4` in order) and gcc then prints **5c500e11b70750bc at both -O0 and -O2**, exactly clang 18's hash. So the product code is fine; the fix is one line in the test (draw into locals in a fixed order; keep the gcc order z/h/el/v if the golden hash must stay 839990135bd3ecbe, else take the left-to-right one and update the hash everywhere it is pinned). Not applied here.
- `git diff claude/v0.1-restore...origin/ci/actions -- core/`: touches `aqua.c` (6 places), `land.c` (7 places), `world.c` (`kill_cell`, 1 place), 50 insertions / 32 deletions. Every change replaces an argument list with several `cp_rng_range` draws by one draw per statement, in the order gcc used (right to left: z then y then x; in `kill_cell` y then x; in `beast_think` z then x), then builds the vector from the locals. I read all of them: the draw order matches gcc's right-to-left order, so gcc's behaviour and every existing hash stay the same; clang would now agree. It does **not** touch `launch.c` or `tests/test_launch.c`, so it does not fix the launch-hash difference (different cause, above). I also applied it on a throwaway worktree and ran `cpore_test`, `world_test` and `check-core` (world_cli replay of the five world goldens): all pass with gcc. I did not run the full suite with it, and had no clang to confirm the other side. Not merged.

## 4. Package (`make ship`, built after steps 1 and 2)
Step 1 and 2 are clean relative to main (the only reds, eval-notes 1 fail and 2 skip, are the same on main). `make ship` exit 0:
- `build/ship/primigenia-linux/` 190 MB (`primigenia.x86_64` 73.5 MB, `primigenia.pck` 123.9 MB, `libcpore.linux.template_release.x86_64.so` 1.3 MB, CREDITS.txt, VERSION.txt) and `build/ship/primigenia-linux.zip` **136 MB** (142,252,679 bytes).
- `build/ship/primigenia-windows/` 224 MB and `build/ship/primigenia-windows.zip` **145 MB** (151,899,297 bytes). Built with llvm-mingw; not run (no Windows, no wine run here).
- Self check, headless, software GL, not on the display: `cd build/ship/primigenia-linux && LIBGL_ALWAYS_SOFTWARE=1 timeout 300 nice -n 10 ./primigenia.x86_64 --headless --audio-driver Dummy -- --ship-check` printed `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`, **identical to the hashes of the first ship build** (`ship-first-build-result.md`). Leak warnings at exit only.
- Nothing uploaded, build outputs not committed.

## Open (for the planner / owner)
1. **eval-notes is not 4/4 on main either.** The notes 154955 and 154752 saved snapshots from before ALPHA-5's snapshot 26 and now SKIP ("snapshot format is newer or older"), and 155726 (`recruit-closes-song`) FAILS ("the scenario has a bonded creature that is not in the pack") on main c4cdf7e1 too. Snapshots have no migration, so those saves cannot load; the rule 155726 needs its scenario re-recorded or the rule retired. Not caused by these merges.
2. **`first_loop_e2e` pacing windows** (QA-1's open item) are still red on six routes; QA-1 only fixed the replay harness bug. I did not run `godot-first-loop-e2e` (it is not in `make test`, and was not in the brief's list), so its red state is as QA-1 reported. Owner/first-loop decision: re-fit windows or change the loop.
3. **The launch hash test** needs the one-line fix at `tests/test_launch.c:277` (section 3). `ci/actions` does not cover it.
4. `godot-devtools-test` needs more than 600 s on a loaded machine; consider a longer timeout in the Makefile.

## What I did not verify
- clang at any level (not installed); `senses-test` under `-m32` ran here and passed inside `make -k test`.
- Nothing rendered on a GPU or Forward+; the new ALPHA-6 lines ("Down", raid lines, bar tips, mound label) were checked by unit tests only, as the ALPHA-6 note says.
- Windows package not run; Linux package run headless only, never on the display.
- `ci/actions` with the whole suite; only core tests and the world goldens.
