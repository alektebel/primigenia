# ALPHA-2 result: release clean-up (2026-12-16)

Branch `game/alpha-release`. Tracker tests AL-6 / AL-7 stay open until the owner marks them. Not merged. GDScript, data and `tools/ship` only; no C.

## Per brief item
1. **Free editing off.** `edit_anywhere` defaults to false in `game.gd` and in the fallbacks (`island.gd`, `ui/menu.gd`; the menu fallback was `true` for that key). `Game.apply_release_rules()` (called by `load_settings`) forces it off in a release build, so an old `settings.cfg` cannot keep it on. The Settings row is hidden in release. Debug and editor runs keep a stored value.
2. **Dev keys off in release.** `Dev.compute_enabled` returns false in any non-debug build, even with `--dev`. New `devtools/cli_args.gd`: in release only `--ship-check --menu --classic-menu --pointer --grey` survive; `main.gd` and `Game.player_genome` read flags through it, so `--fast --arena --blob-lab --play --agent --scenario --cell --zoo-case --genome` do nothing. The player note key (N, Ctrl+N) works in every build: `Dev.notes_on` and a NoteCard created when dev tools are off (notes go to `user://feedback/notes`).
3. **Old saves.** `Continue` reads the snapshot header (`Scenario.state_is_old`: engine version or struct layout differs) before entering the island. It shows one line, ES/EN, "This save is from an older version. Start a new game." and leaves the file alone. No engine text.
4. **Feedback.** The pause menu shows "Press N at any moment to leave a note..." and, in builds without dev tools, the old "Questions" slot is the button "Open notes folder" (creates the folder, `OS.shell_open`). `Game.FEEDBACK_URL` is empty: no link is drawn. Set the constant and the URL appears under the note line.
5. **End card.** Before: when the last task of the first chain was done the player got a "task done" moment, the whisper "The first steps are behind you." and the Tasks card read "All the tasks are done". Nothing else. Now, 5 s later (after the whispers), one calm card (`ui/end_card.gd`): thanks, "this is the end of the alpha", how to send notes, buttons Keep playing / Main menu. ES and EN. 200 ms ease-out fade (none with reduced motion), buttons press at 0.97, Esc/Enter keep playing without animation, `Game.modal_open` blocks game input while open. Only the `first` chain triggers it. The world is not paused.
6. **Version.** `Game.VERSION = "0.1.0-alpha"`, bottom right of the main menu (start screen and classic menu). The export preset carries the same text (not generated from the constant).
7. **Package.** See below.

## Dev keys and flags, release state
| Key / flag | What | Release |
|---|---|---|
| ` and F12 | dev console | off |
| F2 sites, Ctrl+B bookmark | site picker | off |
| F3 tuning panel, F4 A/B swap, F10 option HUD | tuning | off |
| F5 / F6 quick save / load | dev quicksave | off |
| F8 feedback bundle, Shift+F8 flag mode | dev feedback | off |
| F11 meta overlay, Shift+N notes browser | dev | off |
| P / time keys, infinite stamina, flight, owner questions | dev | off |
| N, Ctrl+N | player note | stays |
| F1 key sheet | player | stays |
| `--dev` | force dev tools | ignored |
| `--fast --play --agent --scenario --cell --zoo-case --genome --arena --blob-lab --opts` | harness | ignored |
| `--ship-check` | determinism check | stays |
| `--menu --classic-menu --pointer --grey` | menu/mode/look | stays (decision: they are player-visible modes; `--pointer` is the pointer-fight switch, owner may want it off) |
| `--notes-dir=` `--feedback-dir=` | path overrides read directly by the note store | still honoured (harmless, not gated) |

Key legend entries marked `dev` are hidden when `Dev.enabled` is false (existing behaviour).

## Package
`make ship` 60 s warm. Sizes: Linux zip 141.7 MB (folder 189 MB: exe 73.5, pck 123.2, .so 1.3), Windows zip 151.3 MB (folder 224 MB: exe 109.3, pck 123.2, dll 1.5). No test file, doc or owner path in the pck (0 matches for `/home/` and the owner's name in the pck and the extensions; the stock exe templates contain upstream strings only).
- **Linux**, fresh `XDG_DATA_HOME` in a temp folder, private Xvfb, software GL, Dummy audio: menu on screen (with `0.1.0-alpha`) at the 25 s shot; Enter on the focused "Empezar" started a new game, loading screen, island with the task card, pack and nest in the 65 s shot; 0 error/script lines in stdout and the log (only the V-Sync warning). First load: menu within 25 s of launch, island between 45 and 65 s after launch (about 20 to 35 s after pressing Start, terrain generated). Machine was shared, times noisy.
- **Windows under wine 11.x**, own prefix (deleted after), `gl_compatibility`: menu at 50 s, Enter, island by about 70 s, 0 error lines; the wine-only "SDR white level" warning.
- Keys were sent as synthetic X events (`XSendEvent` through ctypes; no xdotool). Nothing else was driven: no walking, no task completed.

## Tests
`make godot-test`, `godot-play-test`, `godot-devtools-test`, `godot-first-quest-e2e`, new `godot-alpha-release-test` (30 checks: items 1, 2, 3, 4, 5, 6). Counts in the final message. `godot-ui-test` has one failure, "Befriend keeps the petals around the target", identical on the unchanged base (027e65b4): not caused by this branch.

### Existing assertions changed
- `devtools/tests/test_legend.gd`: "--dev and --no-dev override" asserted `--dev` forces on in a non-debug build. Now `--dev` does nothing in a release build.
- `tests/ui_test.gd`: "Edit anywhere is on by default" now "off by default".

## Unverified
- The end card was drawn and its buttons pressed in a unit test and stills; it was **not** triggered by finishing the real prologue in a build (needs the e2e to run to completion with the card; the e2e does not wait 5 s after the last task).
- "Open notes folder" calls `OS.shell_open`; not run (no file manager in the sandbox). The path is checked.
- Release behaviour of dev keys is inferred from `OS.is_debug_build()` being false in an export, and checked by the unit test through the `debug_build` parameter and by the package starting; not every key was pressed in the exported build.
- A release export with `--fast` was not launched to see it ignored (inferred from `CliArgs`, unit tested).
- No real Windows, no real GPU, no other distro (as in SHIP-1).
- Stills: `docs/evidence/alpha/` (pause menu drawn with `Dev.enabled=false` to show the release list, end card EN and ES, old-save line).
