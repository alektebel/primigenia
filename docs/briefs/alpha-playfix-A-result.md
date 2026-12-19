# ALPHA-3 part A: result so far (stopped early: the owner turned the PC off)

## Handoff

### Done and tested
- **Item 1, cause (verified by loading note 154955's scenario):** the raider mound was alive with `eggs_held=1`, `raid_kind=3`, no raiders, and the scout (entity 6) was dead. The scout died on its way back with the egg and no hit dropped it, so the egg stayed in the mound and nothing could return it.
  - Other path (inferred from the code): if the scout reaches the mound with the egg, or the mound is broken first, the egg goes back with no event and the `egg_back` flag never sets.
- **Fixes:**
  - `core/src/stage_nest.c` (`raid_step`): a scout that dies or is bonded while carrying the egg drops it where it stands (egg on the ground, event 35/2).
  - `godot/game/stage/quest.gd` (`_remember`): a broken raider mound sets `egg_back`.
  - New `godot/game/stage/egg_task.gd`: the phase (wait, coming, scout, dropped, mound) and the marks.
  - `interact.gd`: the "!" over the scout that carries the egg, and over the dropped egg (E picks it up).
  - `stage_ui.gd`: those marks are shown from any distance.
  - `ui/interact_mark.gd`: "edge" marks sit on the screen edge when off screen and are never dimmed.
  - `first_quest.gd` plus `ui/strings.gd`: the task card says what to do now (EN and ES, `egg_hint_*`).
- **Tests:**
  - `tests/test_nest.c`: new scout-dies-with-egg block. Verified to fail without the fix and pass with it (`make nest-test`).
  - `godot/game/tests/test_alpha_quest.gd`, registered in `run_m0_tests.gd`: 24 checks, 0 failures, run alone with `only=test_alpha_quest`.
- No existing assertion was changed.

### Half done / not done
- Suites not run: the full `make godot-test`, `make godot-first-quest-e2e`, `make godot-play-test`, `make godot-alpha-release-test`, and the C `make test`. The C change alters the world hash only when a carrier dies, so a golden hash may need a look.
- Item 2 (recruit stuck): not fixed. Cause so far is inferred, not verified. In `stage_ui.gd`, `provide()` returns `V_WAIT` while `duel.want` is true, before it consumes `_oneshot`. So the recruit order that U sends via `_send` is dropped while the song screen is open. Also, `song_duel.handle_key` ignores U in song mode, so U only arms the verb. A probe of note 155726's scenario with keys U,U was started but killed before it printed; it is not verified.
- Items 3 (pointer click on a friend), 4 (death mark) and 5 (report) not started.
- Item 5, partly known: "Espinodo: dominated" is the `dominated` string (`ui/strings.gd`), shown by `stage_ui.gd` ~line 1603. It fires on the species-resolved event with value 0 (`stage_social.c resolve_species`, CP_RES_DOMINATE, +20 DNA). That is what the owner's kills of a species triggered. Note 153713 ("how can I inspect this") is not examined.

### Exact next step
1. Run the probe `/tmp/claude-1000/s/510672587245/scratchpad/probe2.gd` (copy it into the repo test folder if wanted). Use `LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script <probe> -- scenario=<note>/scenario.json keys=u,u`. Confirm that `pack` does not change after U while `duel.want` is true.
2. Fix in `arm_verb` (`stage_ui.gd`): for RECRUIT while `duel.want`, take `duel.target` (bonded) as `locked_id`, call `duel.leave()`, then `_engage()`. Add a check in `test_alpha_quest.gd`.
3. Do items 3 and 4 (see the brief), then run the four suites and commit.
