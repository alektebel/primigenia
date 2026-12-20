# Blob lab merged (stages 1 + 2 + 3): result (branch `lab/blobs`)

Stage 1 (fight styles, moves, kits, brains, marks) with stage 2 (`lab/blobs-modes`: fly, canopy, dig, swim, climb) and stage 3 (`lab/blobs-bonds`: song, mirror, gift, playfight, wild blob, yields) merged. GDScript only; nothing under `core/` (C), the rig, the game's combat or song code, or `tools/loco/eval_protected.txt` was touched. Not merged into main.

## The command for the owner

    cd /home/diego/Desarrollo/cpore-wt/blob-lab && make godot        # once
    godot --path godot -- --blob-lab=melee:biter:fly:ground:song

`--blob-lab=<style>:<kit>:<mode>:<foe_mode>:<bond>`, every part optional (`melee:biter:ground:dig:gift`, `duel::swim:fly:mirror`, `melee:biter:fly::playfight`). The old stage 3 form with the bond in the 4th place (`melee:biter:ground:song`) still works. With no bond given, press `N` in the lab. `?` shows the keys that are true right now.

## Key table

Rule: while a bond attempt runs, the keys its style claims win. Otherwise a movement mode owns the keys its `keys()` lists (the keys its panel line names in some state: fly Space X, climb Space X, canopy Space X Q E, dig X, swim X); the fight style uses only the rest. No key was moved: the clashes are settled by context and no stage 1 key changed.

| Key | What | Context |
|---|---|---|
| WASD, Shift / Ctrl, Alt, mouse, Home | move, sprint, walk, camera | always |
| F1-F4, Tab | fight style | always |
| 1 2 3 4 | attack slots | song running: 1 low note, 2 high note (3 and 4 still attack); mirror running: 1 hop, 2 bow, 3 spin (4 attacks) |
| Q / E | duel dodge | canopy: lean (mode owns them); mirror running: step left / right; gift with food at hand: E picks up / drops (Q unchanged) |
| Space | melee / softlock dash; jump, take off, climb, stick | fly, canopy, climb: the mode's (no dash); ground, dig, swim: dash |
| X | down, dig, dive, let go, step off | modes only |
| T, F | target pick, softlock hold | their styles |
| K, Shift+K, U | your kit, foe kit, custom picker | always |
| O | foe brain | always |
| P, Shift+P / I, Shift+I | foe +/- / friend, foe in next mode | always |
| Z, Shift+Z | foe size, your size | always |
| M, Shift+M | your mode, foes' mode | always |
| C, R | counters, restart | always |
| N, Shift+N | bond style | always |
| J | start / stop bond | refused with a reason in the air, dug in, under water, on a wall or branch |
| L | song guide | song on |
| [ ] / PgUp PgDn, - = / keypad, 0 | pick, change, reset a number | bond style numbers first, then `bond.*`, then mode and style numbers |
| F5, F9 | save, load pick | always |
| G, V, Y | marks good, cannot tell, words | always |
| B (1..6, Enter) | mark off, with reasons | the six bond reasons while a bond style is on, else the fight reasons |
| ? / H, Esc | help; close, quit | always |

The same table is in `godot/lab/blobs/README.md`. The help page and the bottom key lines are built from the current context (`hint_lines()` in `blob_lab.gd`): the bond's own lines while it runs, `Space dash` and `Q / E dodge` replaced by what the mode makes them, `E` named when gift food is at hand.

Behaviour that changed (not which key): Space no longer also dashes in fly, canopy and climb (stage 2 fired both); a running bond turns off the held Q / E lean.

## Conflicts and how each was resolved

- `run_devtools_tests.gd`: both test lines kept, plus the new `test_blob_lab_merged.gd`.
- `core/sim.gd` (`reset_fight`): `bonding.reset()` then `enter_all_modes()`. Other sim edits merged cleanly. Added: `config.n_wild` (extra wild blobs), a wild blob always gets the ground mode, `_give_mode` does not replace a wild brain, `set_foe_mode` / `apply_foe_config` skip the extra wild blob, bonded friends keep ground mode when you change yours, `_check_fight` ignores calm wild blobs (a fight with only wild blobs stays on, as in stage 3).
- `blob_lab.gd`: `tune_keys` takes stage 2's mode numbers and stage 3's bond numbers (bond first). Launch string redone (5 parts). `_apply_foe_mode`, `Shift+I`, `N` all go through `_sync_wild()`: ground foes become wild blobs, foes in another mode stay and one extra wild blob is added.
- `view/hud.gd`: the key-line conflict is gone: the base line is now two lines built by `lab.hint_lines()`; the mode line and the key panel use the same line count.
- `tools/lab/blob_marks.py`: both tables kept; added a bond x mode x foe mode table. Four tables in all.
- `README.md`: merged automatically, then the launch lines, the bond section and the table above were rewritten.
- Auto-merged without conflict but reviewed: `core/blob.gd`, `view/view3d.gd`.

## Interactions (each has a test in `tests/test_blob_lab_merged.gd`)

- Bond from fly mode while landed: song, mirror, gift and playfight all bond with the perfect bots. J in the air, dug in (under or digging), under water, on a wall: nothing starts and one line says why (`cannot bond in the air (6 m up): land first`); taking off during a bond stops it with that reason; the gift's own auto start also waits.
- A foe in fly, canopy, dig, swim or climb mode yields at 25 % health, comes down to the ground (mode becomes ground; an underground foe surfaces), and J bonds it at the head start of 30.
- A friend made by a bond stays in ground mode while you go through all six modes, follows (within 14 m) and fights (hits counted) while you are in fly or dig.
- A mark carries style, kit, mode, foe_mode, bond, bond_outcome and the fight outcome together; `blob_marks.py stats` prints four tables.

## The stage 2 mode line

Cause found: the HUD is an anchored full-screen Control; a scene run from a script (the evidence stills, the tests) has had no layout pass, so its `size` is 0 and everything placed from the bottom (the mode line, the key lines) was drawn above the screen. The game was not affected. `hud.gd` now lays out against `_sz()` (the viewport size when `size` is 0); the stage 3 evidence script no longer sets the size by hand. The mode line shows in the new stills.

## Counts

- `make godot`: ok.
- `make godot-devtools-test`: `devtools tests: 5038 checks, 0 failures` (new file `test_blob_lab_merged.gd`: 116 checks). The first full run needed `godot/lab/blobs/moves/` and `kits/` to exist (git does not keep the empty folders; stage 3 noted it); `build/world_cli` and `build/terrain_cli` were already built.
- `make godot-test`: `M0 tests: 4269 checks, 0 failures`.
- `python3 tools/loco/eval_gate.py --quick`: `GATE PASS: quick (442 cases compared)`, no RULER CHANGED.

## Stills (`docs/evidence/lab/blobs/merged/`, software GL, 1280x720; script `tests/merged_evidence.gd`)

- `still_fly_foe_wild.jpg`: you (blue) fly 5.5 m up above a red foe, a grey-green wild blob beside the pond with the word `calm`, gift style on: the green one-line explanation, the bond status, `cannot bond in the air (6 m up): land first`, the gift panel at the right, the FLY mode line and the key lines (Space is the mode's key, no dash) at the bottom. Nothing overlaps; the bond status text ends a few pixels before the `you` bar.
- `still_song_foe_dug_in.jpg`: ground mode, a song bond running with the wild blob (`calm`, trust 0 bar), a foe dug in (`UNDERGROUND 6 s`, ring), the song panel at the right (`YOUR TURN`, two lanes, a miss marker), the GROUND mode line, and the bond's key lines (1 low note, 2 high note, L, J) at the bottom. The left column stacks status, bond line (wrapped), bond status without overlap.
- `still_help.jpg`: the key page, dimmed screen behind, opaque page; it lists the keys by context and a "Right now" block with the lines that are true now (fly mode, song on: Space is the mode's key, L song guide, 1 and 2 attack until a bond runs).

## What does not work together / limits

- A wild blob is always a ground blob. A foe that is wild and in another mode does not exist; to see a flyer next to a wild blob the lab adds one extra wild blob (`n_wild`).
- Bonded friends stay on the ground; they do not fly, dig, swim or climb with you (the friend brain cannot).
- Song running: 3 and 4 still attack, and an attack on the wild blob makes it hostile (stage 3 rule). Mirror running: 4 attacks.
- A foe that yields in another mode is brought down to the ground, so a yielded flyer or digger is not bondable in the air or underground.
- Fly vs dig bot fight stays a stalemate (stage 2), and `pull_under` (swim) is not built.

## Unverified

- Nobody has played the merged build with a keyboard and a GPU. Key feel (Space in fly with the bond style on, E near gift food in canopy) is tested through key events and the sim, not by hands.
- The `?` page and key lines were checked in stills for fly and ground only, not for every mode / style / bond combination.
- Sound was never heard (dummy audio driver).
- The press stamp of the song on a real display is untested (stage 3 note).
