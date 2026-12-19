# EV-3 result: the nest editor and save / continue in the model; the owner could not leave the editor

Branch `eval/proof-save-editor`. Brief: `proof-save-editor.md`. Tracker test: EV-3.

## Handoff (kept current; read this first if the machine was turned off)
- Part 0 DONE and committed (below). WIP committed for Parts 1 and 2; not finished, not merged, not pushed.
- Part 1 built: `tools/proof/editor_model.py` (screen automaton, composite prologue x editor 836k states at need 60, 588k at need 100, all properties PROVED; the four `--bug=` modes FAIL as required), `tests/test_editor_tie.c` (6144 cases, model agrees on all, `make build/editor_tie`), `godot/game/tests/editor_screen_tie.gd` (48/0, table from `editor_model.py --screen-table`).
- Part 2 built: model section C (save/continue projection: PROVED; `--bug=flag-in-memory` FAILS), `godot/game/tests/save_continue_tie.gd` + `tools/proof/save_continue_run.py` (two processes). The first full run was IN PROGRESS when this was written: the save phase wrote 11 save points; load phase result unknown. Next step: `python3 tools/proof/save_continue_run.py`, read failures.
- Small fixes applied, NOT yet tested: island.save_game (refuse lost lineage, drain queued orders, never save paused), stage_world.drain_orders, continue notices (main_menu.gd, island.gd), strings. Needs a test each and the suites.
- Still to do: wire stages into tools/proof/proof_run.py and `make proof` (editor model, bug modes, editor_tie check, screen tie, save tie), run suites, merge main (alpha-no-dead-ends changes prologue rules), finish result note (findings: body without mouth/legs accepted by core; silent continue failures; queued reward lost on save; lost-lineage save loop; saved paused flag).
- Scratch worktree `/home/diego/Desarrollo/cpore-wt/_ev3-pkg-dbc582f1` can be removed.

## Part 0: the owner could not leave the editor

### Verdict
**Reproduced** (as a keyboard-only trap), on the package the owner played (`dbc582f1`) and, in a smaller form, on main. **Cause:** with changes pending, Esc and Enter never leave the nest editor.
- Esc with changes opens "¿Descartar los cambios?"; **Esc on that panel meant "keep editing"** (`studio.gd _unhandled_key_input`, `_confirm != null`). Esc, Esc, Esc... loops forever.
- Enter = Done. On a priced edit Done opened "Evolucionar por X ADN" whose default row was **Evolucionar**; **Enter on the panel pressed it**; the core refused (first growth needed 100 lifetime DNA on that package, the owner had 63: `-24`), the panel closed, a toast said `Edición rechazada (-24).` (this is exactly the text in the owner's screenshot `…154752…/screenshot.jpg`) and the player was back in the editor. Enter, Enter, Enter... loops forever.
- The mouse way out always existed (Cancelar → Descartar y salir; both buttons are in the screenshot), but a keyboard player has no visible way: nothing says "Tab to Discard", and Esc, the key everyone presses, is the one that loops. The note itself shows both refusal notes (`evolcion rechazada?`, `edicion rechazada?`) written while in this loop.
- Why `make godot-editor-exit-test` (37/0) missed it: it presses Esc once (checks "keeps editing"), Enter once, and never asks "is there any key sequence that leaves?", nor does it use a refused Evolve.

ALPHA-4 / A242.11 did not fix the trap by accident, they only moved the trigger: need 60 instead of 100 (the owner's 63 would now evolve), the Done panel no longer offers an Evolve that cannot succeed when the lifetime-DNA gap is open (default is "Seguir editando"), and refusals have words. A player with 59 DNA on main still loops on Esc and Enter (found by the new test before the fix).

### What I ran
`godot/game/tests/editor_exit_owner_test.gd` (new; wired into `make godot-editor-exit-test`): the real `studio.gd` editor on a real `CporeWorld` family nest, the owner's state (starter body, a priced level-up pending, lifetime DNA just below the first-growth need: 63 of 100 on the package, 59 of 60 on main), then **every input sequence** over an alphabet, fresh editor per sequence, "leaves" = `exit_requested` emitted.

| run | keys Enter/Esc, up to 6 | Esc only, 6 | mouse (Done, Cancel, panel default, panel secondary), up to 3 | free repaint, keys |
|---|---|---|---|---|
| package `dbc582f1`, before | 126 sequences, **none leaves** | **none** | 20 sequences, leaves (Cancel, Discard) | leaves (Enter) |
| main, before | 510 sequences (depth 8), **none leaves** | **none** | leaves (Done, Discard) | leaves |
| main with the fix | leaves with Esc, Esc | Esc, Esc | leaves | leaves |

The package's Done panel offered `Evolucionar · 40 ADN` as default; main's offers `Seguir editando`.

### Every way out and every refusal (code read; each row is covered by a test unless marked)
| way | what happens | visible? |
|---|---|---|
| "Hecho · volver al nido" (button, Enter), no changes | leaves at once | yes |
| same, free change (paint, rearrange) | `_nest_apply` rc 0, applied, leaves, body reloads and hatches | yes |
| same, priced change, enough DNA and growth allowed | panel "Evolucionar por X ADN": Evolucionar / Seguir editando / Descartar y salir | yes |
| same, priced, lifetime DNA below the need (gap) | panel with the reason in words and numbers ("hacen falta 60 ADN en total y llevas 59"), rows Seguir editando / Descartar y salir | yes |
| same, priced, cost > balance | panel "Evolucionar cuesta X ADN y tienes Y", rows Seguir / Descartar | yes |
| same, other refusal from `nest_apply` (invalid body, part not discovered) | toast with the reason in words, stays in the editor; Cancel works | yes |
| Evolucionar pressed and the core refuses | toast with the words, back in the editor (Cancel works) | yes |
| "Cancelar" button, back arrow "Menú" (both call `request_cancel`), no changes | leaves at once | yes |
| same, with changes | panel "¿Descartar los cambios?" Seguir / Descartar y salir | yes |
| **Esc** in the editor, nothing in hand | = Cancel | tooltip on Cancelar says Esc |
| **Esc on the cancel panel** | was: keep editing (the trap); now: discards and leaves | the panel now says "Esc otra vez descarta y sale." |
| Esc while dragging a part or with a part picked from the palette | only drops it (first Esc), the next Esc cancels | n/a, by design |
| Esc on the Done panel | keep editing (the Esc, Esc route still leaves) | |
| wheel (scroll-resize) open | `request_*` call `_cancel_drag` which closes the wheel transaction | not tested separately |
| song screen, quest tasks, tutorial step | **no code path found that blocks the editor**: the editor is an overlay on layer 30 that sets `island.editor_open`; the quest never calls it; Esc is consumed by the editor (`set_input_as_handled`) so the game menu does not open behind it | not reproduced, see below |

"Cancel returns the body as it was at no cost": the cancel route emits `exit_requested`; `stage_ui.open_nest_editor` then restores from the world's own snapshot and frees the layer. The new test checks the world snapshot hash is unchanged and nothing was applied (mouse route; the Esc, Esc route uses the same function).

### Other candidates (not the cause, kept for the record, most to least likely)
1. The panel focus: Enter on the Done panel pressing Evolve (the part of this cause that made the loop look like "the game refuses me").
2. A native file dialog (folder icon) opened by mistake: `use_native_dialog`, it can sit behind the game window. Not seen in the notes; not tested.
3. Wheel open / drag in hand eating the first Esc (needs a second Esc).

### Fix (in this branch)
- `studio.gd`: `_show_confirm(..., on_esc)`. The cancel panel passes `_discard_and_leave`, so Esc, Esc leaves; the panel text adds "Esc otra vez descarta y sale." / "Esc again discards and leaves." Done panels keep Esc = keep editing.
- Tests: `editor_exit_test.gd` updated (Esc on the cancel panel leaves; the old assertion encoded the trap); new `editor_exit_owner_test.gd` (the table above); evidence script `editor_exit_evidence.gd` presses the Keep-editing row instead of Esc.
- Rule now held by the test: from the owner's state **some sequence of Enter / Esc presses leaves**, and so does the mouse.

### Not done in Part 0
- Enter alone still does not leave when the change cannot be paid (it would otherwise spend DNA; each press explains why). Esc, Esc is the way.
- Not tried in the real island scene (needs the GPU-free render path and the full island); the editor is tested standalone on a real core world and the host's exit handler (`stage_ui.gd` `exit_requested`) was only read.
