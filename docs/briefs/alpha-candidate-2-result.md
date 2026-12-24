# Result: alpha candidate 2 (branch integration/alpha-candidate-2, trial only, not merged, not pushed)

**Verdict: healthy enough to play.** `integration/alpha-candidate` (905f9ac3) + `fix/social-any` (119a7fd1) + `ui/goals-obvious` (7cd2e7df). Both merged without conflicts, one commit each.
Running them together showed two faults that neither branch has alone; both are fixed. No suite is red that was not already red. No person has played it.

## Fixed here (GDScript only)
1. **"Tarea cumplida" printed over the answer strip** (both lines at about the same height at 720p; neither readable). The task line now stands above the strip while an answer shows (`godot/ui/words.gd`, `moment_y`).
2. **Contradiction at the leader's call.** The goals branch takes the leader for you when it calls; the social branch's lock then said "Espera a que Rondo llame" while the card said "El líder te llama". The line is now skipped while the herd is calling, as the number keys already did (`stage_ui.gd`, `_say_herd`; the same from the mode ring). `goals_test.gd` checks it.

## Suites
Round 1 on the plain merge; round 2 on e6f7951f (with the fixes) for the suites those two files can reach.

| Suite | Round | Exit | Checks, failures |
|---|---|---:|---|
| `make -k test` | 1 | 0 | all pass |
| `make proof` | 1 | 0 | pass |
| godot-test | 1, 2 | 0 | 4889, 0 |
| devtools | 1, 2 | 0 | 6791, 0 |
| play / actions | 1, 2 | 0 | 251, 0 / 555, 0 |
| studio / nest-edit | 1 | 0 | all 0 / 20 + 16, 0 |
| first-quest e2e | 1, 2 | 0 | 27, 0; **tick 8371, `70589d78ff8dd7a9`** |
| first-loop-valley-check | 1, 2 | 0 | 390, 0 |
| godot-social-any-test | 1, 2 | 0 | 129 + 54, 0 |
| godot-goals-test (7 runs) | 1, 2 | 0 | all reach the end card, 0 |
| alpha-release / stale-creature | 1 | 0 | 32, 0 / 5, 0 |
| creature (`make -i`) | 1 | known red | 1646, 6 leg fingerprints; radial 286, 2; the rest 0 |
| camera | 1 | 2 (known) | 4, 1 (snaps, 1961) |
| godot-social-test | 1, 2 | 2 (known) | 22, 1 |
| godot-verb-target-test | 1, 2 | 2 (known) | 50, 4 |
| first-loop e2e (6 runs) | 1, 2 | 2 (known) | 6 pacing / quiet-approach failures in 4 runs, the same as `ui/goals-obvious` reports for the base |

All scripts load inside the project (848; only the old `sky_lut_probe.gd` fails). `--check-only` alone reports "Identifier not found: Game" on scripts that use that autoload; that is the flag, not the code.
valley-check and first-loop e2e rewrite tracked files (map JPGs, `after_first_loop.*`); restored with `git checkout`. Nothing re-recorded, no threshold changed.

## Stills (`docs/evidence/alpha-candidate-2/`, software GL, real valley; "PAUSED" is the capture's)
`1` task card at the start (no off-screen arrow yet: the goal is to wait at the nest) · `2` refusal + card · `3` refusal + card + "Tarea cumplida" + objective arrow · `4` leader's call · `5` end card · `6`, `7` the package.
Card, answer strip and skill bar do not overlap. The refusal was asked for by the script (befriend a sibling); the goal reminder was not caught in a still.

Faults seen, not fixed:
- The gift button (round icon under the skill bar) sits on the bottom hint line when a creature is picked (stills 2, 4).
- "líder" is masculine on the task card ("El líder te llama… haz clic en él") and feminine in other lines ("La líder llama", "Elige a la líder").
- "Nuevo: tail spike, púa": half English.
- The small label over the calling leader overlaps its own marks and is hard to read.
- "ABIERTO 46" floats over another label at the egg drop. Both friends are called "Rondo" in the pack cards.

## Package (Linux only)
- `build/ship/primigenia-linux/` and `build/ship/primigenia-linux.zip` (143 MB), built from e6f7951f with a private godot-cpp copy, release and debug libraries rebuilt (release from clean core objects). Later commits are docs and stills.
- `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`, twice, exit 0. Same as candidate 1: the check does not exercise the song change, so it does not prove that change is inside.
- Trial start on a virtual screen, isolated user folder: menu, new game, editor; no error lines in its log.
- Built with `build/tmp/ship_linux.sh` (`tools/ship/build.sh` without Windows and `-bocas`; not committed).

## Not verified
A real graphics card or display; a person playing; sound; Windows; the whole loop inside the package; English and sizes other than 1280x720; two singers side by side inside the package; loading a candidate 1 save (stage version unchanged, 10).

`~/.local/share/primigenia/logs` got five logs at 13:41 during the run. They are compile errors of `first_steps.gd` / `first_quest.gd` check-only runs; at that time my suite was `make -k test`, which runs no Godot, and another worktree (`cpore-wt/first-steps`) had Godot running. My runs logged to `build/xdg`.
