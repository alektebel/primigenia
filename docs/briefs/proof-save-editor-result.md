# EV-3 result: the nest editor and save / continue in the model; the owner could not leave the editor

Branch `eval/proof-save-editor`. Brief: `proof-save-editor.md`. Tracker test: EV-3.

## Handoff (kept current; read this first if the machine was turned off)
- **Branch `eval/proof-save-editor` is finished and ready to merge** (it already contains main `6214ec23` and `game/alpha-no-dead-ends` `7a1a72d1`; if that branch is merged first, this merges clean on top; if it is not merged, merge it first: the proof depends on its prologue model).
- Parts 0, 1, 2 done; `make proof` OK (see the table below); the suites are listed under "Suites".
- Needs the owner: (1) play the editor once with Esc, Esc (EV-3 test); (2) decide the two open findings F1 and F6 below; (3) `make proof` now takes about 7 minutes on the 2-core cloud machine (the brief asked for about 3): the prologue model with the herd harmed alone is 1.9M states and about 2.5 minutes; say if you want the old-rule bug runs or need 100 dropped from the default.
- Do not commit `godot/scenarios/creature/after_first_loop.*` from a test run (this branch does not touch it).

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

## Part 1 and 2: the models (rules merged with `game/alpha-no-dead-ends`)

Files: `tools/proof/editor_model.py` (three models: A the editor screen, B the composite prologue x editor, C save / continue), `tests/test_editor_tie.c`, `godot/game/tests/editor_screen_tie.gd`, `godot/game/tests/save_continue_tie.gd` with `tools/proof/save_continue_run.py`, `godot/game/tests/save_fixes_test.gd`. All wired into `make proof` (`tools/proof/proof_run.py`, stages 6 to 10; the editor model runs in a second process beside the prologue model).

| model | states | result |
|---|---|---|
| A, editor screen (Enter, Esc, Done, Cancel, panel rows, edits) | 13 | way out with keys alone and with the mouse from every state: PROVED; no panel offers an action the core refuses: PROVED |
| B, composite prologue x editor (DNA need 60, herd left alone, the editor's own spending) | 836 089 (10.0M edges) | no dead end with the editor in, DNA never negative, a part owned is never lost, a body change is a new generation: PROVED; the editor's confirm is reachable and finishes the body-change task |
| C, save at every state of B | 836 088 | continue returns a state the model already reaches; quest facts, eggs, pack, DNA, owned parts equal; no memory-only fact is read by a task: PROVED |
| bugs, each must FAIL | | `esc-keeps-editing` (6 states), `done-offers-refused-evolve`, `own-follows-body` (63 539 dead states), `flag-in-memory`: all FAIL as required |

Ties: core editor 6144 cases, model agrees on all (2288 accepted, 2128 refused, 960 unknown part, 768 free); real `studio.gd` keys and mouse 48/0; real `Scenario` save, new process, Continue: 11 save points (new game, scout on its way, egg on the scout, in the mound, on the ground, after each of the five quest steps, lineage lost) 11/0 on state hash, quest facts, DNA, pack, owned parts, and the same hash and quest after 600 more ticks.

**Which rules of the model moved with alpha-no-dead-ends:** the prologue model is the merged one (friend replacement, leader succession, dawn walk-in, reeds). The composite takes the herd-left-alone rules; the herd-harmed rules multiplied by the editor would be about 15M states, too many for Python, so **the composite with the herd harmed is not explored** (the prologue model alone is, 1.9M states, proved). The "player spends all the DNA in the shop" move of the prologue model is left out of the composite on purpose: with the herd left alone and the finite DNA pool of the model (`extra` = 9 units, a lower bound) it makes a 375-state dead end that is a model artefact (the real pool is open: kills, carcasses, finds), exactly the reason `proof_run.py` already runs it only with the herd harmed. The editor's own spending (the other part, 10 DNA, before the spines, 8) is in and proved.

## Findings

| # | finding | real-code confirmation | fixed? | test |
|---|---|---|---|---|
| F1 | A body with no mouth and no legs is accepted by the core (`cp_stage_edit`) | `test_editor_tie.c`: 1144 of the 6144 cases are such bodies; accepted, the sim still walks and keeps its diet (0 sim failures) | **No, not a bug in the sim**; the editor (studio.gd) is what A244 relies on. Owner decision: should the core refuse it? | tie asserts the behaviour |
| F2 | Continue failed silently: a missing / half-written save did nothing on the button; a state that could not be restored dropped the player into a fresh world with no word | `save_fixes_test.gd` on the real main menu and the real island | **Fixed**: `main_menu.gd continue_game` and `island.gd _build_stage` say `continue_failed` (English, Spanish); file untouched | 5 checks (menu both languages, half-written JSON, island whisper and `Game.startup_error`) |
| F3 | A queued quest reward was lost on save: the reward payment waits in the order queue until the next tick; the file held the task done and the DNA unpaid | real island: queue a reward, `save_game()`, DNA before / after, hash of the file = hash of the world | **Fixed**: `stage_world.drain_orders()` called by `island.save_game` | drain_orders (queue empty, one tick per order, rewards paid, empty queue steps nothing) and save_game (3 checks); mutation check: removing the call fails 2 checks |
| F4 | Lost-lineage save loop: saving after the third death overwrote the last good save, so "return to the last save" loaded the end card for ever | real island: lineage lost, `save_game()` | **Fixed**: refused with `save_lost`, last save byte-identical | 3 checks (English, Spanish, file untouched); mutation check fails 2 |
| F5 | The saved `paused` flag: a save made in the editor or during the hatch (the sim waits there) made Continue start frozen | real island, paused game, file read back | **Fixed**: `save_game` writes `paused: false` and leaves the running game paused | 2 checks; mutation check fails 1 |
| F6 | `make proof` cost: 7 min on 2 cores (brief: about 3) | `time make proof` | Not fixed, see Handoff | |
| F7 | While the island handles a failed Continue, `scenario_ctx` raises `Nonexistent 'float' constructor` in `devtools/tuning/registry.gd:151` (211 logged errors in the test, with Dev disabled) | seen in `save_fixes_test.gd` | **Not fixed**, outside this task; only seen on the failed-load path | the test does not use the e2e "no errors" check for that reason |

The brief's likeliest suspect, a `_remember` flag kept only in memory (`egg_back`): checked, it is saved in the quest dict (`quest.flags`) and comes back; the model keeps `flag` in the quest dict and `--bug=flag-in-memory` shows what would have happened.

## Suites (this branch, after both merges)

| suite | result |
|---|---|
| `make proof` | OK, about 7 min |
| `make -k test -o launch-test -o senses-test` | all C suites pass except `routes_test` at `tests/test_routes.c:79` (known, accepted in earlier result notes; `Result: 294/294 reached` for the routes it does run) |
| `make godot-test` | rc 0 |
| `make godot-editor-exit-test` | 37 checks 0 failures; owner case 10 checks 0 failures |
| `make godot-nest-edit-test` | 20/0 |
| `make godot-studio-test` | 909 checks 0 failures, validator 36 files 0 failures |
| `make godot-play-test` | 251/0 |
| `make godot-alpha-release-test` | 32/0 |
| `make godot-devtools-test` | 6791/0 |
| `make godot-save-fixes-test` (new) | 26/0 |
| `make eval-dna` | EVAL-DNA OK (weakest 130 DNA, need 60, margin +70) |
| `make godot-first-quest-e2e` | 27/0, replay ends at the same tick and hash |

## What the model does not cover
The herd harmed x editor (too large); the island's props, hosts, the genome reload, the camera on Continue (the real tie builds the world, not the island scene, except `save_fixes_test.gd`); a native file dialog in the editor; the real autosave timing (the game writes only when the player saves or returns to the menu, as far as the code shows); a save from an older version beyond the existing `state_is_old` checks.
