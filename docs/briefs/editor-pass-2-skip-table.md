# ED-2 item 8 (corrected): "saltar" = skip. Every wait, audited

Shared rule: `godot/ui/skip_gate.gd` (`SkipGate`). Skips on a fresh key press (not auto-repeat), mouse button or gamepad button; Esc always; a key or button already held when the sequence began (remembered by `begin()`) only counts again after its release; releases and echoes never skip. Hint text `skip_hint` / `skip_hint_continue` (`ui/strings.gd`), ES and EN by the language setting. Test: `godot/game/tests/skip_test.gd` (in `make godot-editor-exit-test`).

| Sequence | Skippable before | Input before | From when | Hint shown before | Now |
|---|---|---|---|---|---|
| Hatch from the egg after an editor change (`game/stage/hatch_sequence.gd`, 3.6 s, sim paused) | yes | key press, mouse press; no gamepad; a held key could not be told from a fresh press | first frame | yes, "Pulsa una tecla para saltar" (hard-coded ES/EN switch) | gate: any key, click, gamepad, Esc; held Enter from "Done" does not skip; hint from `SkipGate.hint()` at frame 0. Visual only: the end state is the same (host visible, scale 1, camera and chase restored, `finished` once) |
| Start screen opening (`game/menu/start_screen.gd`, 4.2 s; only first boot, not headless / reduced motion / `skip_opening`) | yes, but only while the buttons were not live (first 3.5 s) | key, click, gamepad | first frame | **no** | gate; a press in the last 0.7 s also ends it; hint label from the first frame, removed at the end; skip blends to the same end state in 0.2 s (planet and text alpha 1) |
| Death fog (`stage_ui.gd`, 2.6 s, signs hidden, sim keeps running) | no | none | | no | `skip_death()`: any key, click, gamepad, Esc ends the fog at once (it is a veil: C respawns on its own ticks, so no sim state changes); toast "Pulsa una tecla para continuar" at its start; W held while dying does not skip |
| End-of-alpha card (`ui/end_card.gd`, modal, 5 s after the last task) | yes | Esc, Enter, the two buttons | after the 0.2 s fade | buttons are the hint | also Space and gamepad A / B. A stray letter does not dismiss it (decision card, **owner decision: kept**) |
| Lineage ended screen (`stage_ui._lineage_ended`) | yes | the one focused button (Enter / Space / click) | at once | the button | unchanged (decision screen, not a wait) |
| Loading screen (`game/loading/entry_veil.gd`, real island build, bar + tips, 0.25 s fade) | no | none | | progress bar | **cannot be skipped: it is the build itself**; it ends when the island is ready, shows progress and tips. Listed as the one exception |
| Egg-raid lines, task-complete lines, trace-of-life moment, tutorial / onboarding prompts | not blocking | n/a | | n/a | toasts and moment lines (`words.whisper`, `show_moment`): they never take input from the player |
| Night / day transition (`game/island/day_night.gd`) | not blocking | n/a | | n/a | continuous light change, full control |
| Main menu to island fade (`main_menu.gd`, 0.20 s) | n/a | | | | under 1 s |
| Editor first-visit explanation | none exists | | | | nothing to skip; the editor's confirm panels close with Esc (EV-3) |
| Song duel (`ui/song_duel.gd`) | yes | Tab, Esc, B | at once | in its own header | unchanged |

## Owner decisions taken with the safe default
- End card: Esc / Enter / Space / gamepad A or B keep playing; other keys do nothing (so walking keys do not dismiss a card that asks a question).
- Opening: skippable in its whole length (not only the first 3.5 s).

## For the never-stuck proof ("no unskippable wait")
States reachable by the editor model: only the hatch after Done (an applied change). Model: `hatch` state entered by "applied change" and left by any input (key, click, gamepad, Esc) or by time (3.6 s); a key held at entry is ignored until released, so "release then any press" is the path. Code to tie: `SkipGate.wants_skip`, `hatch_sequence.gd _input`. The opening, death fog and loading are outside the editor / prologue-task model (the loading screen is the only wait with no input: bounded by the build).
