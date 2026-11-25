# Dev tools of the creature stage (DT0, C0)

Implements `PLAN-devtools.md` and `PLAN-heights.md`. Code: `godot/devtools/`, C: `core/src/stage_world.c`.

## Interfaces
* **C world:** `cp_stage_snapshot/restore` (raw POD copy, 48-byte header with layout fingerprint), `cp_stage_debug` (teleport, spawn,
  kill, heal, clock, flags god / ai off, param), `CP_STAGE_PARAMS`, `cp_stage_replay_ex`, FIELD terrain (`cp_stage_attach_field`,
  `cp_stage_water_depth`, `cp_stage_bound`). Debug ops, per-world motion and the field hash enter `cp_stage_hash` only when they differ
  from the default, so the committed goldens, `make tourney` and the feel numbers are byte-identical.
* **Logs:** `CPORE_WORLD_LOG 3` = v2 body + optional `snapshot <file>` and `field <seed> <n> <size> <hash>` lines after the header and a
  debug-op section after the inputs. `world_cli --replay` reads v2 and v3 (strict: a rejected op is an error) and regenerates the island
  from the `field` line; `world_cli --field <seed> <n> <out.log>` records one.
* **Godot bridge:** `CporeWorld` snapshot/restore/debug/params/set_field; `StageWorld` debug queue, `debug_now`, `queue_order`, snapshot
  ring, time control, v3 export.

## Keys (InputMap actions, physical keycodes; the legend shows the real label)
F1 legend in all builds: hold = the key sheet (a veil with Alegreya text and outlined key caps, no panel; the menu's "Keys" pins it until Esc). The corner hint is off by default since the diegetic UI (docs/godot/UI-DIEGETIC.md; `legend.corner_visible`, a tap on F1 still toggles it); the onboarding hints replace it in play (D13 is the sheet only). `legend.json` lists `journal` (J) and `family_tree` (T) and the four ring gestures of the `radial` context; the `radial_*` letter actions are gone. Dev builds: console on the key left of 1 or F12; F2 sites picker, Ctrl+B
bookmark; F3 tuning panel, F4 swap A/B; F5 quick save, F6 scenario picker; F8 feedback; F10 option mode; F11 metadata overlay; N note card, Ctrl+N instant note, Shift+N notes browser; owner-question card keys 1-4 / T / Tab / N / L / Esc (only while a card shows); Shift+F8 flag mode; P pause, `.` step, `[` `]` timescale, F9 cycles x1 / x2 / x5 (chip top-right; fixed ticks, more of them per frame, never a bigger dt).
Reserved, not bound: F7 free camera (the F9 scrubber slot went to the speed cycle).

## Formats
Scenario: `<name>.json` (`primigenia.scenario/1`) + `.cpstate` + `.log` recipe; saves are scenarios with `kind: "save"` in
`user://saves/slot1` (pause menu Save game / Load game). Tuning diff: `primigenia.tuning/1` in `godot/tuning/` or `user://tuning/`.
Feedback bundle: `feedback/<stamp>/` (git-ignored) with screenshot, scenario, replay.log + replay.hashes, tuning, meta, log.txt.
Agent socket: `godot/devtools/agent/PROTOCOL.md`; Python client `agent/client.py`.

## Option mode (F10, DT-OPT)
Compare variants live. Code: `godot/devtools/tuning/` (`registry.gd` choice entries, `options_hud.gd` the HUD, `option_defs.gd` the options).
Keys while the HUD is open (everything else but F-keys and the console key is eaten, and `Game.options_open` blocks movement):
`1`-`9` group (Movement, Creature, Look, Light, Camera, World, Overlays, Tuning = all numeric entries, Presets); `Up`/`Down` option;
`Left`/`Right` cycle the value instantly (numeric: one step, Shift x10); `Backspace` reset the option, `Ctrl+Backspace` reset all;
`Ctrl+1`-`4` save the whole set to a preset, `Alt+1`-`4` recall it (in Presets: `Right`/`Enter` recalls the selected slot); `Esc` or `F10` closes.
Closed, the corner line (bottom right) lists the active non-default choices, e.g. `starter a_grazer · light dusk`, so every screenshot says which variant it shows.
Formats: a choice is `values[key] = "name"` in the `primigenia.tuning/1` diff (same file as the numbers, same A/B slots; presets are
`user://tuning/preset_N.json`). The tuning state (`tuning.json` of the F8 bundle, `tuning` of scenarios) carries an `options` dict of the active
choices, and `meta.json` repeats it. Sim choices go through debug ops (logged, replayable); presentation choices never reach C.
Console / agent: `opt list`, `opt <key> <value>`, `opt key=value key=value`, `opt reset [key]`, `opt preset <n>`, `opt save <n>` (short names
work when unique); launch with `-- --opts="light=day skin=v1"`; agent socket `{"cmd":"opt","set":{"light":"day"}}`, `"preset":2`, `"reset":true`, bare = list.
Registered today: `starter` (hatchling, a_grazer, b_runner, c_sprawler, d_knuckle; respawns the player through the evolve path, the old body stays
a cousin), `skin` (v1 / pre-v1: `CreatureMaterials.realism`, applies to creatures built afterwards), `light` (live, dawn 6:48, day 12:30,
dusk 18:12, night 0:00; the clock debug op), `view` (default, close, mid, far, tactical zoom), `quality` (auto, low, medium, high; read when the island is
built, so it applies at the next island start), `path` and `legend` overlays, `gait` (today; `froude` disabled "after the gait port"), plus every numeric entry.
TODO options: gait selection by Froude (needs `loco_gait.gd` port), footfall markers and nav grid overlays (do not exist at run time), skin variants beyond v1/pre-v1,
live quality rebuild, free camera (F7), weather, time scale as a choice, creature scale, flora density.

## Flag mode and in-game notes (Shift+F8, DT-NOTE)
Flag things in the world and leave a note. Code: `godot/devtools/notes/` (`flag_mode.gd` the mode, box and pins, `note_pick.gd` the picker,
`note_store.gd` the files, `note_commands.gd` the console); `tools/feedback/notes.py` for agents.
Shift+F8 (or "Flag something" in the F8 dialog) enters it; Esc leaves. Game input is suspended (`Game.options_open`, shared with the F10 HUD; leaving one keeps
the other's suspension). The label at the cursor says what is under the mouse: `creature: sp #id` (the body is one sphere, so the `part` stays empty until a part
collider exists), `prop` (remains of a dead creature, the nest, finds and stones, meteor shards), `plant` (flora id), `water` or `terrain`.
A click opens the note box: one text line, Tab cycles the tag (none, bug, look, motion, idea, lore), Shift+Tab the severity 1-3, Enter saves, Esc cancels.
Pins (a small coloured dot on a stem: green 1, gold 2, red 3) mark open notes above their target; a creature's pin follows its body, the others stay at the spot.
They show in flag mode or when the F10 Overlays `notes` option is on. Hover a pin for its text; click it to edit; Ctrl+D in the box marks it done.
Storage: `feedback/notes/<stamp>-<id>/` (git-ignored; falls back to `user://feedback/notes/`; `--notes-dir=<path>` overrides) with `note.json`
(`primigenia.note/1`: text, tags, severity, target {kind, id, species, part, name}, pos, tick, hour, camera, options (the active F10 choices), build, status
`open` or `done`, fix), `screenshot.jpg`, `crop.jpg` (384x256 around the target), `scenario.json/.cpstate/.log` (load it to be at that moment) and one line per
note in `feedback/notes/index.jsonl`. The screenshot is taken with the flag UI hidden.
Agents: `python3 tools/feedback/notes.py list [--all]`, `show <id>`, `done <id> "<fix commit>"`, `export-md [--all]` (Markdown table for STATUS and the
tracker); console `notes [all]`, `note show|done|add ...`, `flag [on|off]`; agent socket `{"cmd":"notes","all":false}`, `{"cmd":"note_done","note":..,"fix":..}`,
`{"cmd":"note_add","text":..,"tags":[..],"severity":2}`.

## N notes, metadata overlay and notes browser (DT-NOTE-N)
Make a note on the current state at any moment (island, nest, studio, cell, flight, combat). Code: `devtools/notes/` (`note_card.gd` N and Ctrl+N,
`note_meta.gd` the metadata collector, `meta_overlay.gd` F11, `notes_browser.gd` Shift+N); `tools/feedback/notes.py` for agents. Test: `test_note_card.gd`;
evidence: `docs/evidence/godot/n-notes/` (`devtools/tests/n_notes_evidence.gd`).
* **N** grabs the frame that is on screen (before the card exists), pauses the sim (it is unpaused when the card closes; a sim that was already paused stays paused),
  suspends the game keys and opens a compact card: a text box (Enter saves, Shift+Enter new line, Esc cancels with no file), quick tags `bug movement look ui idea balance`
  (click or Ctrl+1-6) and "Pin to entity" (Ctrl+P, then click a creature, plant, prop or spot; Esc backs out). Default is a state note (`target.kind` `state`). The card
  appears and closes instantly (keyboard action); buttons press at 0.97 and the saved toast fades out in 200 ms ease-out.
* **Ctrl+N** saves a note at once: screenshot and metadata, no text, no card, no pause (rapid capture). It lists as `(no text)`.
* N does nothing while a text field has focus, the console or the F8 dialog is open, an owner-question card is showing (the card's own N still attaches a note), flag mode
  is active or the F10 HUD is open.
* **F11** toggles the live overlay (top left): mode, tick, seed, commit (+dirty), position, heading, speed, gait, style, HP, stamina, creature and DNA, quest step, camera,
  fps and frame-time p95, renderer/GPU, window, the F10 choices, the creatures near you. A line follows the cursor for the entity it points at (species, distance, state,
  temperament, HP). Console: `meta [on|off]`, `meta now`.
* **Shift+N** opens the notes browser: rows with thumbnail, text, tags and time (newest first); click or Up/Down selects; the right side shows the screenshot and the metadata;
  `L` / "Load this moment" reloads that note's scenario into the island, `D` marks it done, `A` also shows done notes, Esc closes (the sim pauses while it is open).
  Console: `nquick`, `nbrowse`.
* **Shift+F8** flag mode is unchanged (its notes now carry `meta` and `origin: flag` too).
Storage is the flag-mode folder (`feedback/notes/<stamp>-<id>/`, isolated under tests): `note.json` stays `primigenia.note/1` with three additive keys: `origin` (`n`, `quick`,
`flag`), `unix_ms` (orders notes saved in the same second) and `meta` (`primigenia.note.meta/1`): `build {commit, dirty, text}`, `time`, `mode`, `scene`, `tick`, `hour`, `seed`,
`paused`, `timescale`, `player {pos, heading_deg, speed, gait, style, hp, hp_max, stamina, stamina_max, running, falling}`, `creature {name, parts[], dna {total, balance}, diet, food, genome}`,
`quest {chain, step, total, finished, task}`, `nearby[<=8] {id, species, dist, state, temperament, hp, hp_max}`, `camera {yaw, pitch, distance, ..., pos, angle_deg, fov}`, `options` (F10 choices),
`perf {fps, frame_ms_avg, frame_ms_p95, samples}` (last 240 frames), `render {renderer, driver, gpu, vendor}`, `window [w, h]`, `scenario` (`scenario.json`, written next to the note;
absent outside the island). Tags added: movement, ui, balance (the Shift+F8 box keeps its five).
`python3 tools/feedback/notes.py show <id>` prints the note and its meta laid out (`--json` for the raw file); `list`, `done`, `export-md` handle quick and state notes.

## Owner questions (DT-Q)
Questions pop up while playing so the owner answers them in place. Code: `godot/devtools/questions/` (`question_store.gd` the files and the timing
rules, `question_card.gd` the card and the pause list, `question_commands.gd` the console); `godot/devtools/scrim.gd` the readability helper;
`tools/feedback/questions.py` for agents.
Keys while a card is on screen (the card eats them; it never suspends the game): `1`-`4` answer with that option, `T` free text (game input is suspended
only while typing; Enter saves, Esc backs out), `Tab` shows the thing it asks about (loads `where`: a `scenario`, F10 `opts`, a `pos` [x, z]; Tab again puts the options back),
`N` attach a note (the Shift+F8 box on the player, pre-filled `[q <id>]`; the answer records the note id), `L` answer later (stays pending), `Esc` dismiss for this session.
Pause menu "Questions (N)" lists the pending ones; `1`-`9` opens one, Esc goes back. Timing: one card at a time, at most one every 3 minutes
(`MIN_GAP_SEC`, a starting value) unless `when` is `now`; `after_minutes:N` counts play time of the session; `on_event:<name>` waits for `Game.loop_event`
(`quest_done:<task id>`, `first_evolve`, `island_ready`; more come with the creature loop).
Files: `feedback/questions/pending.json` (`{"schema": "primigenia.questions/1", "questions": [...]}`, git-ignored, falls back to `user://feedback/questions`, `--questions-dir=` overrides).
A question: `id`, `text`, `context`, `options` (2-4 of `{label, desc|description, recommended}`), `allow_free_text`, optional `where`, optional `when`.
`answers.jsonl`: one line per answer `{id, option (1-based, 0 = free text), label, text, answered, tick, options (active F10 choices), screenshot (shots/<id>.jpg), note}`.
Agents: `python3 tools/feedback/questions.py add|list|export-md|pull-answers|seed-from-tracker <json>`; console `questions [all]`, `ask <id>`; agent socket `{"cmd":"questions"}`, `{"cmd":"ask","id":..}`.
Readability: the F10 HUD, its corner line and the cards sit on an ink scrim (78 %) with a 5 px label outline, so they read on a bright sky.
Evidence: `docs/evidence/godot/owner-questions/` (`devtools/tests/owner_questions_evidence.gd`). Test: `test_questions.gd`.

## Curated scenarios (`godot/scenarios/creature/`)

Regenerate after terrain or engine changes: `godot --headless --path godot --script res://devtools/tools/make_scenarios.gd`.

| Scenario | What to test here |
|---|---|
| `nest_start` | Fresh game at the nest with Garfio at home: baseline movement, nest and first quest beats. |
| `garfio_close` | First meeting 8 m from Garfio: opening attack timings, combat tuning, chase camera. |
| `far_meadow` | Remote slope with no creatures: island scale, heightfield and camera on inclines. |
| `cliff_crossing` | Player below a cliff with an active GO to the rim: `overlay path`, A* detours and waypoint following. |
| `water_edge` | Shore GO to dry ground across shallow water: unreachable snap, `last_error` and `blocked` readouts. |
| `garfio_low_hp` | Garfio near death, player full: finisher moves, kill events and fight teardown. |
| `player_low_hp` | Player nearly dead beside Garfio: flee, death, respawn and panic UI. |
| `dusk_meadow` | Far meadow at 19:30: sun angle, ambient colour and time-of-day on slopes. |
| `crowd` | Several Garfios around the nest: nameplates, icons and camera readability in a cluster. |

## Owner-question defaults (single settings in `dev.gd`)
Dev tools on in every debug build (`--dev` / `--no-dev`); console on the key left of 1 and F12; feedback in repo `feedback/` falling
back to `user://feedback/`; raw snapshots with recipes; fights next to cliffs stop at the edge; island mode stays out of WASM and
Python in C0; caves unwalkable.

## Verified
`make test` (new: golden logs + snapshot round trips, field mode, field fights, debug ops, world-debug-42 and world-field-1 goldens via
world_cli), `make tourney` identical, `make godot-test`, `godot-play-test`, `godot-ui-test`, `godot-feel-test` (numbers unchanged),
`godot-devtools-test`, `godot-heights-test`, `godot-agent-test`. Not verified: WASM build (no emcc here), interactive use of the
dialogs on a real display (only software screenshots), the F5 quick-save write path in an exported build.

## Known limits
GO orders plan around cliffs (A* on the walk grid; 20/20 far targets reached on the island, `docs/godot/NAV.md`); `tp` into water or an obstacle is refused;
thumbnails in the picker are DT1; `tune`/scenario loads of another island regenerate it only through the cache.

## Locomotion zoo (`devtools/zoo/`)

Console: `zoo [mite,trotter,hero,giant,longneck,centipede,hexapod | all] [figure8|zigzag|steps|uturn|ramps|all]`, `zoo exit`
(or Esc). Standalone: `godot --path godot res://devtools/zoo/zoo.tscn -- --zoo=mite,giant --course=uturn`. Each creature has its
own C world on one synthetic field (lanes 24 m wide; ramps of 10, 20, 30, 40 and 50 degrees, a stair pyramid, a slalom, a U-turn
lane, a figure-8) and runs the same scripted orders, so you watch the real steering. HUD per creature: legs, radius, speed, yaw
rate, turn radius, grade, state (run, turn, pivot, climb, descend, stalled, slide). Keys: Space pause, +/- speed, 1-9 follow, 0 all.
Bodies are the Merodeador scaled or re-legged (`zoo_genomes.gd`). Test: `test_zoo.gd`; evidence: `devtools/tests/zoo_evidence.gd`
(`make godot-zoo-evidence`).

## Dev switches: speed cycle and infinite stamina (P3 299e28, 79d9ea)
* **F9** (`time_cycle`, `time_control.gd`): x1 -> x2 -> x5 -> x1; from any other speed it goes to x1. Same `StageWorld.timescale` as `[` `]`, so the chip and the ticks-per-frame cap are shared.
* **Infinite stamina** (`infinite_stamina.gd`, F10 option `infinite stamina`, group movement, or `opt "infinite stamina" off`): C debug flag `CP_STAGE_FLAG_INF_STAMINA` (bit 4 of the FLAGS debug op, next to GOD and AI_OFF). While set, at tick end the player's stamina (and the fight's combat creature) returns to max and `run_stamina` to 1000; hp is never touched; with the bit clear nothing changes (hash, snapshots, goldens). The node keeps the bit equal to the toggle with ONE logged FLAGS op when the toggle changes or a stage binds (god and ai-off bits kept; the console `god` and `ai` commands keep ours), checked between frames so nothing is queued during `replay_recipe` or a scenario load: after a load the toggle is applied as an explicit logged op.
  Default ON in a dev build that a person plays. OFF and inert under any harness (`CPORE_TEST=1`, `--script`, `--test-isolated`: tests, scenarios, soak, e2e, loop bot), with `--agent`, and with `-- --no-infinite-stamina`. Tests: `devtools/tests/test_dev_speed.gd`, C: `tests/test_run_fall.c`, `tests/test_world.c`.
