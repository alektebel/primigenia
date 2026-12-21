# all-fixes, second integration check (round 3 + Codex weld fix) and the two Linux packages

Branch `integrate/all-fixes`. Not merged, nothing opened on the owner's screen. Machine: software GL / headless only, Dummy audio, `nice -n 10`, other agents' jobs running at the same time (slow wall times below are partly that).

## 1. Is the merge sound
Merge `202946e6` (round 3 `0aba40d9` into Codex's `02e9b5fd`) had no textual conflicts. I read the overlap: round 3 touched `part_proportions.gd`, `creature_parts.gd`, `creature.gd` (proportion reads) and the studio; Codex's fix touched `creature.gd` (weld pick/anchor), `creature_cache.gd` (key adds both mouth switches), `exemplars.gd`, `creature_view_real.gd`. The proportion code works on copies and does not touch the weld arrays, and the weld test (807 checks) passes with the round-3 sizes in both modes. No behavioural conflict found, so **no merge fix was needed**.

Build: the normal `make godot` works with the default shared godot-cpp (`/home/diego/Desarrollo/cpore-wt/_agent/godot-cpp` is writable for this user); the local `build/godot-cpp` copy Codex used is not needed. `make ship` copies godot-cpp itself.

## 2. What I changed (commit `ed277ec0`)
- `godot/creature/exemplars.gd`: `_static_init` also turns `NEW_MOUTH` on when **not in the editor** and a file `new_mouth.txt` sits next to the game executable. The committed constant stays `false`; the `CPORE_NEW_MOUTH=1` debug override is unchanged.
- `tools/ship/build.sh`: after the normal zip step it copies `primigenia-linux` to `primigenia-linux-bocas`, writes `new_mouth.txt` into it, writes its own `VERSION.txt`, zips it. Same binary and pck as (a), only that file differs.
- `godot/game/ship_check.gd`: prints an extra line `SHIP_CHECK_LOOK new_mouth=<bool>` before the unchanged `SHIP_CHECK` line (so a package shows which look it runs; not part of the hashes).
- Godot generated 15 `*.uid` files for earlier test scripts; committed (the repo tracks them).

## 3. Suites (exit code; "checks, failures" line from the log)
Mouth switch OFF = default; ON = `CPORE_NEW_MOUTH=1`. Every run exit 0, no failed assertion, no time limit hit, nothing rerun.

| make target | OFF | ON |
|---|---|---|
| godot-test | rc 0, M0 4848 checks, 0 failures | rc 0, 4880 checks, 0 failures |
| godot-studio-test | rc 0, 944 studio / 300 editor pass / 807 weld / 54000 spine / 43 picking / 425 budget / 58 bar names, 0 failures; 45 web files 0 failures | identical numbers, 0 failures |
| godot-nest-edit-test | rc 0, 20 + 16 (eye), 0 failures | rc 0, 20 + 16, 0 failures |
| godot-editor-exit-test | rc 0, 37 + 10 + 62 skip checks, 0 failures; monkey 60274 inputs / 445 sessions, worst 4 Esc | rc 0, same checks, 0 failures; monkey 60303 inputs / 440 sessions, worst 4 Esc |
| godot-play-test | rc 0, 251 checks, 0 failures | rc 0, 251, 0 failures |
| godot-first-quest-e2e | rc 0, 27 checks, 0 failures, hash `842cb0e89089d1c4` (tick 7398, replay equal) | rc 0, 27, 0 failures, hash `842cb0e89089d1c4` |
| godot-alpha-release-test | rc 0, 32 checks, 0 failures | rc 0, 32, 0 failures |
| godot-actions-test | rc 0, 555 checks, 0 failures | rc 0, 555, 0 failures |

Once (switch off):
- `make -k test`: rc 0 (4595 s wall, `routes_test` alone about 70 min of it under load). Lines: 98178 checks 0 failed; 973122 checks 0 failures (world); faceoff 223595 checks; routes 294/294 reached on seeds 1, 7, 42 (the old seed-7 assert did not fire).
- `make proof`: rc 0, "PROOF OK", 13 stages, editor-states-tie 185 checks 0 failures, skip tests 62 checks 0 failures; the deliberately broken old rules fail as designed.
- `make eval-notes`: rc 0, "EVAL-NOTES OK (4 pass, 0 fail, 0 skipped)". (The alpha-rest notes had 1 fail 2 skip; now 4/4.)

Logs are under the agent scratchpad, not committed. `proof` and `eval-notes` ran on the tree before the commit above; that commit changes nothing in the editor (`not OS.has_feature("editor")` guard) or the sim.

## 4. Packages (`make ship`, exit 0, built from `ed277ec0`)
Folder: `/home/diego/Desarrollo/cpore-wt/all-fixes/build/ship/`

| package | zip | zip SHA-256 |
|---|---|---|
| `primigenia-linux/` (a: old mouth) | `primigenia-linux.zip` 142,522,520 B | `41c2dcc19861a5283ce707897f68c35820383193e5d975fa42222fada8474710` |
| `primigenia-linux-bocas/` (b: new skull mouths ON) | `primigenia-linux-bocas.zip` 142,522,753 B | `f17f4646e73570541908fc4c5f7e1b68a02e6057994671731d2ec6c23485f17e` |
| `primigenia-windows/` (a only) | `primigenia-windows.zip` 152,169,281 B | `79de6991b8b59b539af46357a37cb8abe7244451c792aa56280d273e7f5d52c3` |

(The zips hash differently because the zip holds VERSION.txt and, for b, new_mouth.txt; exe, pck and the extension library are byte-identical between a and b.)

Self-check, run in each folder: `XDG_DATA_HOME=<scratch> LIBGL_ALWAYS_SOFTWARE=1 ./primigenia.x86_64 --headless --audio-driver Dummy -- --ship-check`, 300 ticks, exit 0 for both:
- (a) `SHIP_CHECK_LOOK new_mouth=false`
- (b) `SHIP_CHECK_LOOK new_mouth=true`
- both: `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`, identical to each other and to the alpha-rest and first ship builds.

**How (b) is switched:** the file `primigenia-linux-bocas/new_mouth.txt` (any content) next to `primigenia.x86_64`. Delete it and (b) plays like (a). The check reads `OS.get_executable_path().get_base_dir()`, release or debug game builds only (never the editor). Only the Linux variant was built with it; the Windows package has the old mouth.

## 5. Not verified
- No visual check of the packages: I did not open a window or take a screenshot; (b) is shown to have the switch on only by the `SHIP_CHECK_LOOK` line and the suite runs with the env override, not by looking at a rendered release build of the mouths.
- The release (b) package's real-play path (editor, jaw in bite/eat/sing, picking) is covered only by the ON suite runs on the debug build, not by playing it.
- Windows package not run (no Windows/wine). Linux packages not run on another distro (glibc symbols checked only by the earlier ship notes).
- `make ship` and the suites ran while other agents' jobs loaded the machine; no time-limit failures happened.
- Nothing uploaded or pushed.
