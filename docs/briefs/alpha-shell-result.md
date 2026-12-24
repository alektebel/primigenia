# Alpha shell: result (A266.5, A266.7, A266.6)

Branch `ui/alpha-shell`, from `integration/alpha-candidate-5` at 4b379ce4. Brief: `alpha-shell.md`. Pictures: `docs/evidence/alpha-shell/`; owner page `build/parts-review/pausa-icono/index.html`.
No C change, no event id, no snapshot change.

## 1. Pause screen
Esc: Continue, Controls, (speaker) volume, English / Español, Quit. Why each word stays: `alpha-shell.md`. No title, no hint, no graphics row (a tier needs the island built again, so one control could not tell the truth; dev builds keep F10).
- The island node is off while it is open: tick, hash, clock, camera, wheel and every body stand still (`pause_test.gd`). The wind in the grass goes on behind the veil: it is a shader clock.
- Order of Esc, first match: hidden HUD (cinematic, hatch, end of the lineage) > creator > death fog > controls picture > end card > journal, tree, loadout > pause screen (closes) > armed verb, ring, selection > opens the pause screen. In the pointer fight a locked foe no longer eats the first Esc.
- Controls picture: every key and button is read from the InputMap when it is drawn; a rebound key moves in the picture. A glyph per action; its word only for the key pointed at or pressed. Also on the start screen. An action a player has must be in the picture or in `LEFT_OUT` with a reason, or the test fails.
- Save hook: `Game.save_before_quit()` in `game/game.gd`. Until `fix/save-resume` is merged it writes the existing save slot; with it, it leaves the work to its `autosave`. **Merge note:** both branches edit `game.gd`, `strings.gd`, `stage_ui.gd`.
- The old 12-row menu (tutorial replay, renderer, reduced motion, sign size...) is only behind the dev console command `menu`: testers cannot reach those settings.

## 2. Name and icon
- Window "Primigenia" (no "(DEBUG)"), no engine splash, plain `#05080B`. Linux and Windows exports made here: the .exe carries icon, product, company "Primigenia", description and version 0.1.0.0 (Godot 4.7 writes them itself, no rcedit). The Windows test used a stand-in for `libcpore.dll`: it was not run.
- Icons: egg, hatchling, egg in the nest. Pick: **egg**, the only one still clear at 16 px. Swap: `tools/ship/icon.sh cria` or `nido`.
- `tools/ship/package.sh` puts LEEME.txt, README.txt, credits (Linux: icon, `.desktop`, `add-to-menu.sh`; Windows: `bench.bat`) beside the executable. **Pending for the owner:** the address for feedback, marked `>>> PENDIENTE <<<` / `>>> TO DO <<<` in `tools/ship/package/`; the ship script warns while it is there.
- `tools/ship/CREDITS.txt` (not mine) carries the owner's full name in the licence line.

## 3. Ordinary laptops
### Which tier
`game/quality.gd` decides, once, for everybody (terrain, props, creature parts, start screen, renderer).
| Machine | Before | Now |
|---|---|---|
| Intel, Radeon integrated (known names) | medium, props light | light |
| Vega 8, GT 710, MX150, nouveau, Basic Render, unknown, empty name | **high** | light |
| GTX 9xx, 1050, RX 4xx-5xx, RX 6400 | high, Forward+ | medium, Compatibility |
| GTX 1060 and up, RTX, RX 5600 and up, Arc A5/A7/B, Apple M | high | high |
Software GL inside a test or a tool stays medium, so that other branches' pictures remain comparable.

### Going down by itself (`game/frame_guard.gd`), all STARTING VALUES
Two windows of 5 s in a row with a median frame over 36 ms (under 28 fps), not in the 10 s after an entry, a pause or a step. Steps: no sun shadows and no MSAA; 77 % of the pixels a side; 60 %. Never up while playing. After two launches where it had to act, the next one starts one tier lower (or, on light, with the scale it needed). Only on "auto". Driven with made-up frame series in `quality_test.gd`; **never seen acting on a slow real machine**.

### What a view costs: draw calls / millions of triangles, main pass
Counted without drawing (`view_counts.gd`), so the load of this machine does not enter. A drawn frame of the nest agrees: 977 / 2.64 before, 754 / 2.16 after (it adds sky, clouds, signs).
| View | light before | light now | medium | high |
|---|---|---|---|---|
| nest | 941 / 2.55 | 720 / 2.06 | 966 / 3.23 | 991 / 4.07 |
| ridge | 373 / 1.78 | 368 / 1.38 | 393 / 2.21 | 413 / 3.12 |
| stream | 368 / 1.65 | 363 / 1.24 | 387 / 2.22 | 399 / 2.93 |
| herd | 362 / 1.59 | 357 / 1.22 | 390 / 2.17 | 408 / 3.06 |
| mound | 536 / 1.86 | 510 / 1.48 | 560 / 2.36 | 568 / 3.23 |
| overlook | 256 / 1.96 | 255 / 1.37 | 263 / 2.34 | 276 / 3.08 |
| overlook 40 m, the giant | 180 / 1.57 | 179 / 1.05 | 197 / 1.92 | 205 / 2.60 |
| fight, whole pack | 594 / 1.84 | 582 / 1.46 | 625 / 2.45 | 625 / 3.19 |
Not in the table: sun shadow passes 0 / 2 / 4 cascades, MSAA none / 4x / 4x. Light: 52 MB of textures, 59 MB of buffers (was 65), 6 particles at the nest. The older drawn averages (`valley-look-result.md`, software GL): medium cost 10 times light, high 16 times; shadows and MSAA, not triangles.

### The three biggest costs of the light tier, and what was cut
| Cost (nest view) | Cut | Before > now |
|---|---|---|
| ground, 0.87 M triangles: 1 m cells up to 130 m on every tier | light uses each LOD at half its distance | 0.87 > 0.62 M |
| grass, 0.57 M triangles, each vertex reads several maps | light: a third fewer blades, 1.4 times as wide | 0.57 > 0.38 M |
| creatures, 635 of 941 draw calls: 13 of 18 bodies are beyond 80 m, 23 to 71 meshes each | light: a detail under about 2.6 pixels is not drawn, never nearer than 25 m | 635 > 414 |
All views: 24 % fewer triangles; draw calls 23 % fewer at the nest, under 5 % elsewhere. Before and after: `*-antes.jpg`, `*-despues.jpg`. Tried and dropped: cutting the grass in pieces that the camera can cull; at the valley's 85 degrees it saved 14 % of the grass and added 97 draw calls.
Left alone: trees (0.81 M triangles at the nest, now the largest), because fewer or simpler trees do change the look.

### Load and memory
- Start to control: **no honest number from here**. This machine was at a load of 45 to 130 on 16 threads; the same entry took from 18 to 93 s without drawing, and the exported build with software GL 193 s from the program's start to control. Shares of the least disturbed entry (10.9 s of work): creatures 32 %, plants and props 29 %, water 15 %, stage setup 12 %. The bench report gives the real number on each machine.
- Memory, new game left 15 minutes with the pause opened every minute (`memory_run.gd`, headless): engine memory 206 MB at minute 1, 214 MB at minute 15; nodes, objects and resources flat. The exported build with its textures in RAM (software GL): 1.7 GB resident. The leak per evolve is fixed on `integration/creator`, not on this base: not measured here.

### Bench
`./primigenia.x86_64 --bench` (Windows: `bench.bat`). Eight views, 60 s plus the load, then `bench-<date>.txt` beside the saves: graphics card, renderer, tier, processor, average and 1 % low per view, draws, triangles, memory. No name, no path. `--bench-light`, `--bench-medium`, `--bench-high` force a tier. Run here from the exported Linux build (software GL).

### To try on a real integrated-graphics laptop
1. `--bench`, then `--bench-medium`: send both files. Light should give 30 fps or more in every view; if medium does too, the tier for that name can go up.
2. First launch: seconds from the icon to control; does the first minute stutter (shaders compile then)?
3. Play ten minutes: does the picture get softer by itself, and when? The log says `frame guard: slow for 10 s`.
4. Battery and mains; 1080p and the native size of the panel.
5. The start screen: does the planet turn smoothly?
6. Windows: icon in the taskbar and in the file properties; the SmartScreen warning; an old Intel (HD 4000) for OpenGL 3.3.
7. Alt-Tab during play and closing the lid: on return the game must not drop the picture.

## Tests
New: `make godot-pause-test` (120 checks: order of Esc, world stopped, picture against the input map, language, volume on disk, save hook, nothing clipped in both languages at 1280x720, 1920x1080 and three more sizes, signs at 100 and 150 %), `make godot-quality-test` (86: tier by name, guard, bench numbers).

| Suite | Result |
|---|---|
| pause, quality, start screen, skip, goals (14 of 14), review-feel, alpha-release, menu | pass |
| first-quest e2e | pass, golden unmoved: tick 4015, `013f320e700c9997` |
| play | 251 checks, 0 failures; an earlier run failed when the island took over 90 s to build under load |
| editor-exit | the exit test (37) and the owner case (10) pass; the long monkey test was **stopped, not finished** |
| ui | 1 failure of 1631, the same on the base: "Befriend keeps the petals around the target" |
| verb-target | 1 failure of 50, "key 1 sings"; the same line fails in the log of the older base (`alpha-candidate-5/build/st-base`) |
| first-steps | 4 failures ("the task goes on to the mound", three "step bite"), the same lines as in candidate-5's own log |
| unit tests | 2 failures (FL5 card and scout step), the same on 4b379ce4; the 10 s terrain limit failed once under load and passed after |

Not run: the first-loop e2e and camera suites, the shipped Windows build, any real GPU.
