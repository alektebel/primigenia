# ED-2 result: nest editor, second pass

Branch `fix/editor-pass-2` (from main `88378b65`). Brief: `editor-pass-2.md`. Tracker test: ED-2. Not merged.

## Handoff (kept current; read this first if the machine was turned off)
- All eight items are built and committed; see "Status of the runs" at the end for what ran green and what is still pending.
- Needs the owner: (1) play the editor: eyes pick on the spine, parts before vertebrae, the spine as one column, the palette dimming, Esc / Done; (2) decide the open rule "does the game refuse a body without mouth or legs?" (today it does NOT: the core and the loader accept any body; the proof models both settings, the guard rule is written in the model but NOT built); (3) the end card is dismissed only by Esc / Enter / Space / gamepad A or B (my safe default, owner decision recorded in the skip table).
- To run in a fresh worktree: copy `godot/bin/*.so` and `godot/.godot` from another worktree (both ignored by git).
- Files touched that the `parts-all` branch also touches: `godot/studio/creature_view_real.gd` only (not `godot/creature/creature.gd`, which is untouched). In it: `_build_handles` (the disc length of a vertebra, 6 lines, constant `DISC_FILL`) and new functions `pick_part`, `pick_node`, `_screen_box`, `_nodes_distance` placed before `hit_node`. The spine fix itself is in `godot/studio/model.gd`: `chain_spacing`, `chain_violations`, `_close_chain`, `_close_chain_pass`, `_move_node`, `_drag_interior`, `natural_spacing`, `bend_end`, `add_vertebra`, `remove_vertebra`, `begin`.

## Item 1: picking order (parts before the spine)
**Fault reproduced** (`docs/evidence/editor-pass-2/pick-hover-eye-over-vertebra-before.jpg`): with an eye over a vertebra handle, hover highlights the vertebra (`hover part -1, hover node 6`) and a press starts a vertebra drag (`press kind node`). Cause: `studio.gd _stage_press` tested `view.hit_node` before `view.hit_part`, and `hit_node` used a world sphere with a floor of 0.2 units around every vertebra, which on the starter (segments 0.2 long) covers the whole body.
**Now** (`studio.gd _pick`, used by BOTH press and hover so hover shows what a click takes): 1. a spine arrow's own 18 px disc (the glyph is drawn beyond the head, over the mouth, so a part cannot hide it); 2. a part the ray hits, nearest to the camera, smallest first within 5 % of the same depth (`creature_view_real.gd pick_part`); 3. the padded area of a small part (projected box under 48 px, grown to at least 24 px square, at any zoom; two padded areas: nearest centre); 4. a vertebra (`pick_node`: within its handle's reach on screen, 14 to 28 px); else nothing. Part handles (rotation bead, tilt, joints) of the selected part keep priority as before. Hover: the part gets the orange highlight and green ring, a vertebra the yellow enlarged pip (instant, under the 150 ms limit).
After: `pick-hover-eye-over-vertebra-after.jpg` (hover part 8, node -1; press kind part), `pick-hover-vertebra-beside-{before,after}.jpg` (the vertebra beside is still picked).
Test: `godot/studio/tests/test_picking_order.gd` (31 checks): eye over a vertebra on the starter and the Merodeador, beside it, 10 px from the eye's centre at three zooms, two overlapping eyes, the mouth, hover, and removing the eye after picking it.
Not changed on purpose: the arrow disc wins over a part (otherwise the mouth hides the head arrow; `test_interaction.gd` caught it).

## Item 2: spine contiguity
Before (`spine-*-before.jpg`): the model clamped segments to an absolute .3 .. 1.95 and the spacing to .4 .. 1.2, but the starter's segments are .17 .. .22: extending an end produced .4 segments next to .2 ones (twice the body's own spacing), a vertebra drag in the starter was refused silently (`d < .3`), removing vertebrae left a 2.32 segment on the Merodeador (`spine-removed-before.jpg`), adding a vertebra halved a segment (ten adds in one place made segments a fifth of the body's), and the drawn discs had a fixed .13 length unrelated to the segment.
**Invariant** (`Model.chain_violations`, enforced by `_close_chain` at the end of every spine edit, i.e. in the code that builds the chain): with s = the median segment length of the chain, every segment between neighbouring vertebra centres is .5 s .. 1.5 s (and never under .06), and neighbouring segments turn by less than about 110 degrees (no fold-back). A segment outside is brought to the bound by sliding the rest of the chain along it (rigid; parts hang on the spine by `t` and follow). Adding a vertebra adds a segment of the body's own length. The drawn discs are 90 % of the shorter neighbouring segment long, so neighbours touch within 10 %.
Test: `godot/studio/tests/test_spine_chain.gd`: 600 random edit sequences of 30 steps (add, remove, interior and end drag as one open edit with six pointer positions, end bend, extend, thicken, undo, redo) on six bodies from the starter to the Merodeador, fixed seeds 7000..7599: 54,000 invariant checks plus the genome validator after every step, 0 failures. Evidence: `spine-{starter,starter-extend-tail,starter-extend-head,starter-drag-interior,long,thick,bent,removed}-{before,after}.jpg`.

## Item 3: budget
**Before** (measured on the base): nothing refused an add. `_dropped` added the part and then flashed "No cabe"; 30 `fauces` dropped on the starter gave `dna=835 of 320`. Vertebrae added by the arrows or the panel cost DNA (+5 each beyond six) and were never counted against the budget either.
**Now**: one place says what a body costs and what is left (`studio.gd _body_cost`, `dna_available`, `dna_left`, `part_add_cost`, `can_afford`; in the nest the pending cost of the change against the balance, standalone the sum of parts + 5 per vertebra beyond six against 320). The model refuses at the source (`model.gd budget_check`): `add_part`, `add_vertebra`, the vertebrae an end drag generates (dropped from the far end, `end_capped` says "límite"), the end insertion of a vertebra drag. So the drag, the click-then-click, `drop_part_at_t` and every other caller cannot put the body over budget. An add that costs nothing is never refused, even when the pending change already costs more than the balance (found by the never-stuck tie). The palette entry is dimmed with its cost badge in the warning colour, its tooltip says why, a press does not start a drag and shows the line "Fauces cuesta 25 ADN y te quedan 16." (in the warning colour, outlined, clear of the open palette) and the DNA counter shakes as the old over-budget drop did. Mirror and duplicate: the editor has no duplicate command, and a mirrored pair is one part of one cost.
Evidence: `budget-palette-dimmed-{before,after}.jpg`, `budget-refusal-line-{before,after}.jpg`. Test: `godot/studio/tests/test_budget.gd` (425 checks: all seeds fit, the model's cost equals the creature's stats DNA, every add path refused, a 400-step random add / remove run never above budget).
Import of a saved body over budget is unchanged (loading is not an add).

## Item 4: eyes cannot be removed
**A bug, not a rule.** No decision requires eyes (A244: the starter needs a mouth and legs only), the model removes any part, the core accepts a body without eyes (`editor_eye_test.gd`: `nest_apply` and `nest_edit` rc 0), the only trace of eyes is the stats warning "Sin ojos va a ciegas". The note "No puede quitar los ojos" is item 1: an eye that sits over a vertebra could not be picked (the vertebra took the press), and an eye cannot be removed without being picked. After the fix: Delete, the "Quitar pieza" button and dragging it off the body all remove the eye, the 5 DNA come back (standalone 90 -> 85), undo brings it back. In the nest an owned part is free to keep or remove (nothing to refund); a not yet owned one drops out of the pending cost.
Test: `godot/game/tests/editor_eye_test.gd` (15 checks, in `make godot-nest-edit-test`).

## Item 5: bars name themselves on hover
Inventory (editor and game): vitals health, food, stamina, sprint (named since ALPHA-6); **missing and added** (`ui/quiet_signs.gd`, strings in `ui/strings.gd`, ES and EN): calcium line, rock-armour line, the DNA counter with its species rings; pack card health bar (`ui/pack_slots.gd`, tooltip now "Salud 7 / 20"); the editor's DNA card and its bar (`studio.gd dna_tip_text`, with the numbers and in nest mode the pending cost). Already named: the bond trust bar of the song screen (`song_trust` label drawn with it), the stats tile rows (the row label is the tooltip). Not hover-able by nature: the loading bar (blocks input; it shows its own tips), health lines over creatures in the world (`creature_bars.gd`, no pointer target).
Evidence: `docs/evidence/editor-pass-2/hover/hover-{health,hunger,stamina,run,calcium,mineral,dna}-{es,en}.jpg` (the editor's tooltip is Godot's native one and does not render in a script capture: its text is asserted by the test). Test: `godot/game/tests/bar_names_test.gd` (58 checks, in `make godot-studio-test`).

## Item 6: never stuck, formal check in `make proof`
New model `tools/proof/editor_states.py` (stages 11 to 13 of `tools/proof/proof_run.py`; EV-3's `editor_model.py` stays as it was). State = what is in hand (nothing / a palette part being dragged / a clicked palette part waiting for the body / any other drag) x dialog open (none, discard panel, Done panel that offers Evolve, Done panel that explains why not, the OS file dialog, and the guard panel of the proposed rule) x pending change (the five classes of EV-3) x a part selected x which of mouth, legs, eye, other part exist (zero parts, zero eyes, no mouth, no legs all reachable) x budget room / full x "the core refuses this body", plus the hatch after an apply. Every edit is modelled as a superset (any change can follow any other). Inputs carry their modality (K keyboard, M mouse, T time, E Enter/Esc alone).

| property (every reachable state) | result |
|---|---|
| a. a finite input sequence leaves, by keyboard alone / by Enter and Esc alone / by mouse alone | PROVED / PROVED / PROVED |
| b. no state accepts no input (every state has an input that changes it) | PROVED |
| c. no dialog opens on top of another or itself; every dialog has a one-key and a one-click way out | PROVED |
| d. an apply never carries a body the core or the game refuses; a discard restores the opened body | PROVED (game setting "accepts any body") |
| e. no unskippable wait: the hatch after an apply ends by itself, by a key and by a click | PROVED |

States: **4,546** reachable (33,539 transitions) with the game accepting any body; 4,786 with the guard rule. Run time of the model: 0.2 s. The whole `make proof` run on the loaded machine (two forks and the suites running beside it): about 11 minutes (the prologue and composite models of EV-1 / EV-3 dominate; unchanged).
**Open owner decision, both settings modelled.** "Does the game refuse a body without a mouth or legs?" Today NO: the real core and the genome loader accept a body without a mouth, without legs, without eyes and with no parts at all (`editor_states_tie.gd` runs `nest_edit` on each; rc 0). So the proof's default setting is "accepts any body" and holds. With the setting "refuses" and the editor as it is, property d FAILS (240 transitions: Done applies a body without mouth or legs; printed by `make proof`, expected). With the guard rule (Done with such a body opens a panel in words, default "Seguir editando", second row "Descartar y salir", Esc keeps editing) it PROVES (4,786 states). The guard is NOT built: it needs the owner's decision first.
**Tie to the code** (a change in the editor that breaks the property fails the proof): `godot/game/tests/editor_states_tie.gd` runs the real `studio.gd` on the model's table (4 things in hand x 5 pending classes x Enter, Esc, Done, Cancel, release: 185 checks, 0 failures), asserts the core accepts bodies without each part, and checks a fresh editor is idle (there is no first-visit explanation in the editor: `studio.gd` has none, the skip audit found none either). The hatch edge is tied to `skip_test.gd` (62 checks). The tie found one real difference, fixed: Cancel left a clicked palette part armed behind its panel (`request_cancel` now clears it like Done). Seven regressions must FAIL and do: Esc ignored in a drag, a clicked part with no Esc, stacked dialogs, the EV-3 Esc trap, an unskippable hatch, a file dialog with no exit, Done applying a refused body.
Not tied (modelled by assumption): the OS file dialog (`FileDialog.use_native_dialog`, Ctrl+O and the folder menu): the model assumes Esc or its Cancel button closes it; it cannot be driven headless and EV-3 already noted it can sit behind the game window. If that worries the owner, hide import / export in nest mode (small, not done). Edits are modelled as "anything can follow anything", not tied one by one.

## Item 7: tests (all headless, in existing targets)
| test | target | checks |
|---|---|---|
| `studio/tests/test_picking_order.gd` | godot-studio-test | 31 |
| `studio/tests/test_spine_chain.gd` (600 sequences) | godot-studio-test | 54,000 |
| `studio/tests/test_budget.gd` | godot-studio-test | 425 |
| `game/tests/bar_names_test.gd` | godot-studio-test | 58 |
| `game/tests/editor_eye_test.gd` | godot-nest-edit-test | 15 |
| `game/tests/editor_monkey_test.gd` (3 seeds x 20,000 inputs, asked to leave every 100 to 600 inputs, must leave within 4 Esc presses) | godot-editor-exit-test | 60,564 inputs, 438 sessions, 84 leave requests, worst 4 Esc presses, 0 failures |
| `game/tests/editor_states_tie.gd`, `skip_test.gd` | make proof (13), skip_test also in godot-editor-exit-test | 185, 62 |
| `game/tests/where_to_go_test.gd` | run by hand | 4 |
| `editor_exit_owner_test.gd` (the owner's trap) | godot-editor-exit-test | 10, green |

## Item 8: the two notes outside the editor
**"Saltar" = skip** (owner's correction): every wait audited and made skippable; the table is `docs/briefs/editor-pass-2-skip-table.md` (copied here in short): hatch after an editor change (any key, click, gamepad, Esc from frame 0; a key held from "Done" does not skip until released; hint at frame 0 in both languages), start opening (was skippable only in its first 3.5 s, no hint: now whole, with hint), death fog (was not skippable: any key, click, gamepad, Esc; toast), end-of-alpha card (also Space and gamepad A/B; a stray letter does not dismiss it: owner decision, safe default kept), loading screen (**not skippable: it is the island build itself**, with a bar and tips), the rest not blocking. Shared helper `godot/ui/skip_gate.gd`; hint strings `skip_hint`, `skip_hint_continue` (ES/EN). Test `godot/game/tests/skip_test.gd` (62 checks): each skippable sequence skipped at its first frame, mid-way and on its last frame ends in the same state as the full run; a held key does not skip. The first-quest e2e hash is unchanged. "Jump" investigation dropped as instructed.
**"Es lioso a dónde hay que ir"**: `docs/briefs/editor-pass-2-where-to-go.md`. The minimap only pinged the first open task and the last task (evolve) had no marker; fixed (UI only): every open task is pinged and the evolve task pings the home nest (`quest.gd markers()`, `minimap.gd quest_pings`, `first.json`). Three more signs are proposed, not built (brighten the map once when a task is added; a world-space ring on the mound of an open task). Only task 1 has a screenshot (software GL for the others timed out on the loaded machine).

## Monkey run: one real bug found and fixed
The first full monkey run printed a script error: Delete or Undo during a part drag removed the part being dragged and the next pointer move indexed past the end (`model.place_part`, via `studio.gd _stage_motion`). Fixed (a guard in `place_part`, and `_stage_motion` cancels a drag whose part is gone). The first 60,000-input run never asked to leave (Esc and Done ended each session first); the monkey now presses the keys that leave one time in eight so it is stuck somewhere when asked. Final run: 3 seeds (11, 22, 33), 60,564 inputs, 438 sessions, 84 leave requests, every one left within 4 Esc presses, 0 failures, no script errors.

## Status of the runs (this branch, software GL / headless, loaded machine)
| suite | result |
|---|---|
| godot-studio-test (test_studio 909, editor pass 300, spine 54,000, picking 31, budget 425, bar names 58, web cross-check 36 files) | 0 failures |
| godot-studio-ix (test_interaction) | 202 checks, 0 failures (one flaky "spine fades out when the pointer leaves" under load; passes on rerun, also flaky on main) |
| godot-nest-edit-test | 20 + eye test 15, 0 failures |
| godot-editor-exit-test | editor exit 37, owner case 10, skip 62, monkey: 0 failures |
| godot-test (M0) | 4,666 checks, 0 failures |
| godot-play-test | 251 checks, 0 failures |
| godot-alpha-release-test | 32 checks, 0 failures |
| first-quest e2e (two runs) | `tick=7398 hash=842cb0e89089d1c4`, same on main (`../eval-notes`), 27 checks, 0 failures. Run before the where-to-go commit's later suites? No: run after it (head `ff0b5b5f`), the `home` marker did not move it |
| `make proof` | PROOF OK, 663 s; stages 11 to 13 are new (4,546 states, model 0.2 s) |
After the monkey fix I re-ran studio, nest-edit, editor-exit, interaction and the editor-states tie (all green); `make proof` and M0 / play / e2e were not re-run after that two-line guard.

## Not verified
- No real gamepad, held key or windowed run; no screenshots of the hatch / opening hints, the double minimap ping, or the editor's native tooltips.
- The OS file dialog (modelled by assumption), the loading screen (not skippable by design).
- `check-only` of `stage_ui.gd` fails on the `Game` autoload (as before).
- Nothing touches `core/`, no event id, no snapshot number.
