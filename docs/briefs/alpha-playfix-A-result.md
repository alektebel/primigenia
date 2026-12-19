## Final results

### Item 1 (egg task): done and tested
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

### Item 2 (recruit stuck): fixed, cause verified
- **Cause (verified by loading note 155726's scenario):** Zanco (entity 13) is bonded but not in the pack (pack = [16]) and the song screen stays open on it. While `duel.want` is true, `StageUI.provide()` returns only WAIT, so the recruit order U sends was never delivered; `song_duel.handle_key` has no U either. The prompt "U: ask it to join you" was shown on a screen where U could not work.
- **Fix:** `stage_ui.gd arm_verb`: U while the song screen is open takes the singer, closes the screen and sends the order (pack becomes [13, 16]). U with nobody picked takes the nearest bonded creature within 16 m. Note 154234 ("does not stop well"): `song_duel.gd` now closes the song screen `BOND_CLOSE_MS` = 3500 ms after the bond (starting value) and whispers the "U: ask it to join you" line as it closes.
- **Check:** `godot/game/tests/recruit_song_test.gd` (needs the note's scenario.json as argument, since feedback/ is never committed; without it, it prints a skip). Without the fix: 2 failures (pack stays [16], screen stays open). With it: 4 checks, 0 failures. Not part of any make suite.

### Item 3 (click on a friend): fixed
- `stage_ui.gd is_foe` now refuses anyone in `state.pack` (bonded and family were already refused). Cause is inferred: the bonded/family flags can be missing on a pack member (or it can be a fight roster member), and `hostile` or the fight roster made it a foe. I did not reproduce the owner's exact click.
- Checks in `test_alpha_quest.gd` (a pack member flagged hostile in a fight is not a foe fails without the fix; bonded and family cases pass either way).

### Item 4 (death): changed, cause inferred
- Note 154825 has no scenario of the death itself. What a kill did: the victim still got the hit flash and the squash rebound, and the heavy-hit branch played a "hurt" cry. All read as a living body. Now `PointerFeel.body_reacts(kill)` is false on a killing blow: no flash, no squash, no hurt cry. Hit-stop and slow motion are kept.
- I found no code that spawns a mark on a dead body, so "a new trace of life" may mean something else (not verified visually; software GL).

### Item 5 (report only)
- "Espinodo: dominated" (note 154929): the `dominated` string (`ui/strings.gd`), shown by `stage_ui.gd` (~line 1603) on the species-resolved event with value 0 (`stage_social.c resolve_species`, CP_RES_DOMINATE, +20 DNA): all of a species was beaten (killed), as opposed to befriended. The text does not say that.
- Note 153713 ("how can I inspect this"): the screenshot shows a pile of bones with the "!" mark of A238. It is inspected with E when standing in reach (`interact.gd`, REACH); the "!" shows from NOTICE range, but nothing on screen tells the player to walk closer and press E.

### Suites
Main (`claude/v0.1-restore`) merged into the branch.
- `make godot-test`: 4593 checks. First run: 2 failures in `test_first_loop.gd` FL5 (my change: a broken mound now gives the egg back, so the "nest and friends wait for the scout step" case, which used a broken mound, completed egg_back). I changed that test's setup (mound "alive" for that case, "broken" again afterwards), not its expectations. Second full run: only 3 `W13 generation + maps <= 10s` timing failures (14.9, 14.4, 12.8 s, machine load ~15 with other agents); `only=test_first_loop` alone: 388 checks, 0 failures.
- `make godot-first-quest-e2e`: 27 checks, 0 failures. `make godot-play-test`: 251/0. `make godot-alpha-release-test`: 30/0.
- `make -k test`: 98178 checks, 0 failed; `routes_test` fails at `tests/test_routes.c:79` (accepted). The last `routes_test` loop was also cut by a SIGTERM ("Terminado") that was not mine; I did not rerun it.
- Not run: the new `recruit_song_test.gd` is outside the suites (needs the scenario file).
