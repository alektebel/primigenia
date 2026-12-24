# Alpha shell: pause screen, name and icon, ordinary laptops (A266.5, A266.7, A266.6)

Branch `ui/alpha-shell`, from `integration/alpha-candidate-5` at 4b379ce4. Tracker test: ALPHA-PLAY.
Pillar 5 ("a world that looks real", which names a frame rate) for the laptop part; the pause screen and the name serve no pillar by themselves:
they are what an invited tester meets before any of them, and A266 asks for them.

## Facts before this branch
| Question | Today | Where |
|---|---|---|
| Esc in play | drops the armed verb and the lock, then closes the ring, then the selection, then opens a 12-row menu with two pages of settings (17 and 14 rows) | `ui/game_ui.gd` `_unhandled_input`, `ui/menu.gd` |
| P in play | dev builds: pauses time. Release: nothing | `project.godot` `time_pause` |
| What pause stops | the C world only (`stage.process_mode`). Bodies, camera, song and wheel go on | `stage_ui.gd` `_on_pause` |
| Esc behind other screens | the end card, the journal and the creator take it; during the death fog it skips the fog AND opens the menu; at the end of the lineage it opens a menu nobody sees | `stage_ui.gd` `_input` |
| F10 | dev builds only: tier (`quality`), `look3d`, 60 more | `devtools/tuning/option_defs.gd` |
| Tier, "auto" | Intel, `Radeon Graphics`, `Radeon 7xxM/8xxM`, software: medium. **Everything else, an unknown or empty name included: high** (Vega 8, GT 710, MX150, nouveau, Microsoft Basic Render) | `terrain_chunks.gd` `resolve_tier` |
| Renderer | Forward+ on a discrete GPU by name, else Compatibility | `render_choice.gd` |
| Measured cost of medium against light (software GL) | 10 x | `valley-look-result.md` |
| Icon | none (`project.godot` has no `config/icon`); no logo in the repo or on the site | |
| Window | "Primigenia (DEBUG)" in debug builds, engine splash | |

## 1. Pause screen (`ui/pause_screen.gd`)
Order of Esc (first match wins): cinematic, hatch, end of the lineage (the HUD is hidden: whoever hid it owns Esc) > creator > death fog (skips it, no more) > controls picture > end card > journal, tree, loadout > pause screen (closes it) > song > armed verb or lock > ring > selection > **opens the pause screen**.
While it is open the whole island node is disabled, not only the C world: tick, clock, bodies, camera, song, particles.

| Word | Why it stays |
|---|---|
| Continue | the default action, and the way out for the mouse |
| Controls | opens the picture; no icon for "controls" is read by everybody |
| (speaker), slider | no word: the glyph is the label and the mute button |
| English / Español | each language in its own name, so that the one who cannot read the other finds it. No row title |
| Quit | the one act that closes the program; an icon would make people afraid to press it |

Not on it: title, "Paused", key hints, version, a line about saving. Graphics: the tier is chosen at build time of the island, so a control here would need a restart notice: it stays out, and the game lowers it by itself (3).
Controls picture (`ui/controls_picture.gd`): a mouse and key caps, each with a glyph; every key read from the InputMap at the moment of drawing. A glyph shows a word on hover or focus only if a test player cannot tell it: on the stills several cannot be told (song, give, dash), so the word stays, for one key at a time.
Saving on quit: one hook, `Game.save_before_quit()`; `fix/save-resume` owns what it does.
The 12-row menu stays in dev builds only, behind the console command `menu`.

## 2. Name and icon
Window title, application name, export names, `.ico`, `.desktop`, LEEME/README, plain dark boot screen. Three icon candidates; the pick is one file, `godot/icon.svg` or `.png`, and `tools/ship/icon.sh` makes the rest from it.

## 3. Ordinary laptops
`game/quality.gd` is the one place that decides the tier. Known discrete GPU of a real class: high. Integrated, old, software, unknown, empty: light.
STARTING VALUES (test `quality_test.gd`): the game steps down when the median frame of two 5 s windows in a row is above 36 ms (under 28 fps; 33 ms would have caught a machine locked at 30), measured only in play, not in the 10 s after an entry, a pause or a step; never up. After two launches with a step the next one starts lower.
`--bench`: fixed views, 60 s, a text report beside the saves.

## Proof
`pause_test.gd`, `quality_test.gd`, stills in `docs/evidence/alpha-shell/`. Suites: ui, first-steps, goals, first-quest e2e (golden 4015 / to be read on this base), editor-exit, review-feel. No C change, no event id, no snapshot change.
