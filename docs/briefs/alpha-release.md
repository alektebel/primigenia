# ALPHA-2: release clean-up

Decisions A240, A227. Tracker test AL-6 / AL-7. Branch `game/alpha-release`, from main. GDScript, data and `tools/ship` only; no C. Keep it lean: no redesign. Read `docs/briefs/ship-first-build-result.md` first.

1. **Free editing off:** `edit_anywhere` defaults to false (`godot/game/game.gd:24`, the fallback in `island.gd`), so the creature is edited at the nest. An old settings file must not keep it on in a release build. Tests that need it already set it.
2. **Dev keys off in release:** in an exported release build no dev panel, console, fast mode, scenario or debug key responds, and `--arena`, `--blob-lab`, `--fast` are ignored. Editor and debug runs keep everything. The player feedback note key stays (it is the tester's feedback path). List every key and flag you found and its state. `--ship-check` stays.
3. **Old saves:** loading a save with another snapshot version shows one clear line in Spanish and English ("This save is from an older version. Start a new game.") and leaves the file alone; no "newer or older" engine text (`main_menu.gd`).
4. **Feedback:** the pause menu shows how to leave a note and a button that opens the folder where notes are saved. If a feedback URL constant is empty, show no link (the owner has not given one).
5. **End card:** check what the player sees when the prologue's last task is done. If there is nothing, add one calm card: thanks, "this is the end of the alpha", how to send notes, and two buttons (keep playing, main menu). ES and EN. UI motion rules in AGENTS.md.
6. **Version** on the main menu: `0.1.0-alpha` from one constant.
7. **Package:** `make ship`, then run the Linux package from a fresh user dir (`XDG_DATA_HOME` in a temp dir, software GL): reaches the menu, starts a new game, reaches the island, no script errors. Run the Windows package under wine only the way the earlier note did, with its own prefix. Record sizes and first-load time. No upload, no butler login, no installs.

**Tests:** unit checks for 1, 2, 3 and 5. `make godot-test`, `godot-play-test`, `godot-devtools-test`, `godot-first-quest-e2e`. Stills (JPG) of the end card, old-save line and pause menu in `docs/evidence/alpha/`. Result note `docs/briefs/alpha-release-result.md` with changed assertions and what is unverified.

Another agent works at the same time on `game/alpha-fight` (stage_setup, pointer fight, C). Do not edit fight code; keep changes to `main.gd`, `game.gd` and `island.gd` small.
