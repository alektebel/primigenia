# QA-1: the real game must show the merged changes

Pillar: the creature is the game (docs/VISION.md). Tracker test QA-1. Branch `fix/game-shows-changes`, from `claude/v0.1-restore` 3919a4b0 (contains batch-2 merge 49e2dd20).

Owner, 2026-12-22, after playing `build/ship/primigenia-linux` of batch-2: "what do you want me to see in the demo? nothing has changed at all".

## Work
1. Fix: a new prologue game starts from the bundled starter (e_first); a studio creature plays only if chosen ("Jugar con esta criatura") or continued. Test `godot/game/tests/stale_creature_test.gd` fails on the old code.
2. Continue with an old save: check it is refused with a clear message, never loads old bodies.
3. Verify the REAL game by eye (project run and the package, isolated user dir, software GL): start creature, each of Rondo/Zanco/Espinodo/Garfio as the sim spawns them, editor spine. Any look missing in the game: find the cause, fix.
4. Page for the owner `build/parts-review/en-el-juego/index.html` (Spanish); stills in `docs/evidence/game-check/` (JPG).
5. Suites: godot-test, godot-play-test, godot-nest-edit-test, godot-alpha-release-test, godot-first-quest-e2e (tick 7398, hash 842cb0e89089d1c4). Build a package with tools/ship/build.sh and run its self-check.

Machine rules: software GL, Dummy audio, no pkill, never the owner's ~/.local/share/primigenia (read-only at most).
