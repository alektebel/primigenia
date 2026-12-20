# QA-2 result: eval-notes red on main, launch test and the compiler

Branch `fix/eval-notes`. Pillar: none (health of the build). Not merged.

## Verdict on item 1 (note 155726, "it gets stuck in the befriending ui, i cant ask it to join me")
**Only the eval regressed; the game did not.** The rule's saved scenario is a snapshot from before snapshot 26. Replaying it prints
`scenario scenario.json: snapshot format is newer or older than this build reads`, the stage is then built fresh (pack of three siblings, no bonded creature), and
`recruit_song_test.gd` reports "the scenario has a bonded creature that is not in the pack": a load failure read as a game failure. `recruit_song_test.gd` did not
catch a regression because there was none; it did not catch the load failure because it only checked the world it ended up with.
Proof at the current version: `recruit_song_test.gd` now needs no file. It authors the situation itself (a bot sings a species-1 creature to a bond; a song bond waits
outside the pack for U; one sibling is disbanded so the pack has room), opens the song screen on it, presses U: the creature joins the pack and the screen closes
(7 checks, 0 failures). With a full pack (three siblings) U does not recruit: the core answers PACK_FULL ("pack full (disband a companion first)"), by design (A137).
Not verified: the owner's exact save was not run at the old build.

## Item 2: the skipped notes 154955 and 154752
Options weighed: (a) a pinned old build for replay: a second build of Godot plus core to keep alive, and it would test code that no longer ships; (b) a migration: forbidden;
(c) re-create each situation as an authored scenario at the current version. Done (c), cheapest and it runs on a machine with no owner files.
- `egg-task-finishable`: `prologue_notes.gd` `_egg_authored`: the lab world runs until the first raid takes the egg (mound in RETURN, scout entity 6 carrying it); case A kills
  the scout (the note's dead end), case B leaves it; a competent bot must finish "Get your egg back" within 3000 ticks. Both pass (12 and 61 ticks).
- `refusal-in-words`: falls back to the first-loop starter creature (the rule is the static check of `studio.gd` plus the core's answer; the note's own creature was
  not needed). Passes (core answers -24, no refusal line prints a code).
- Skips are no longer passes: `tools/eval/eval_notes.py` exits 2 and prints `EVAL-NOTES INCOMPLETE: n rule(s) SKIPPED` on any skip (`--allow-skip` to opt out), and 1 on a fail.
  Rules marked `authored` in `notes_rules.json` run with or without the owner's notes folder.

## Item 3: compiler evaluation order
Taken from `origin/ci/actions`: only `core/src/aqua.c`, `land.c`, `world.c` and `tests/test_launch.c` (exactly the one-draw-per-statement changes; no workflow files, no route files).
Further search (`rng`/`rr`/`rnd` calls twice or more inside one argument list or initialiser, scripted over `core/src` and `tests`): only `tests/test_pack.c` (fuzz loop, four sites).
Fixed one draw per statement in gcc's order. gcc evaluates function arguments right to left but braced initialisers left to right; each site was checked, not assumed.
Proof no hash moved: the old and new `test_pack` were built with gcc, every command and debug op the fuzz issues was traced (7800 lines), and the traces are identical
apart from the timing line. Declarator lists (`int a=rnd(),b=rnd()`) are sequenced by the language and were left alone.

## Suites (gcc, software GL/headless, this branch)
- `make -k test`: exit 0, 282 PASS lines; `launch hash 839990135bd3ecbe` at gcc -O0 and -O2 (unchanged); clang is not installed on this machine: **the clang hash was not checked**.
- `make godot-test`: 4666 checks, 0 failures. `make godot-first-quest-e2e`: 27 checks, 0 failures, hash 842cb0e89089d1c4. `make godot-play-test`: 251 checks, 0 failures.
- `make proof`: PROOF OK. `make eval-dna`: EVAL-DNA OK (weakest 130 DNA, need 60).
- `make eval-notes`: 4 pass, 0 fail, 0 skipped, both with the owner's notes folder and with `NOTES=/nonexistent` (exit 0 both times).

## Not verified
- clang (not installed): that the launch hash is now 839990135bd3ecbe under clang is expected from the one-draw-per-statement rewrite, not run.
- The owner's exact save of note 155726 at the old build; the skip exit code 2 path (no rule can skip now that all four are authored; the code is a few lines, not exercised).
- That the authored egg rule would fail on the pre-fix core (not tried; the fix is ALPHA-playfix-A's).
- `eval-dna` ran on whatever `build/eval_clumsy.txt.raw` it found or produced; `eval-clumsy` was not rerun.

## Handoff
- Done and committed on `fix/eval-notes`: items 1 to 3. Nothing in flight; no processes left running. Not merged.
