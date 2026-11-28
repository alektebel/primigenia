# Brief LL-2: fight matrix on the fight arena (tracker test LL2; plan `docs/plans/loop-lab.md` §12)

**Pillars:** 2 (fights you read), 1 (both paths fun), 3 (the pack). **Critical C: no rule changes.** You add bots in test/app code and a headless runner app; the stand-ins use existing moves and profile numbers only. If a rule is missing (for example, a second wild fighter cannot join), mark the scenario `needs C` and go on; do not edit `core/src`. Builder: one Sonnet 5.5 agent. Worktree `/home/diego/Desarrollo/cpore-wt/loop-lab-2`, branch `lab/loop-lab-2`, **from `lab/loop-lab-1` after LL1 is Passed** (or from main once LL-1 is merged). Read AGENTS.md, the plan §12 and `docs/briefs/faceoff-4.md`.

## Tracker test LL2
- **How:** on the RTX, open the fight arena in matrix mode. Play or watch about 20 scenarios (Tab next, Shift+Tab previous). Press N to note a moment. Rate each on the result card (looks 1-3, feels 1-3, felt easy/fair/hard/hopeless, a note). Run 3 A/B pairs.
- **Pass if:**
  - the pre-pass report lists every scenario with its numbers, its intended tier and any tier mismatch;
  - no broken scenario reaches the owner;
  - stand-ins are marked;
  - every rating lands in `docs/evidence/fight-matrix/labels.json`;
  - the intended vs felt table prints;
  - the owner finds at least 10 scenarios worth keeping.

## Design (plan §12, do not widen)
- **Scenario format** (`data/fight-matrix/scenarios.json`): id (`si_` prefix if any stand-in is in it), the axes (teams, situation, size, role, attack set), the intended tier, the cast (player loadout, siblings and friends, foes with kind, profile overrides, scale, start x/z, the hidden flag for an ambush, player hp share for an escape), seed list, notes. Stand-in profiles live in `data/fight-matrix/standins.json`, each with a `standin_for` field (plan §12.2 table).
- **Cover** (`tools/fightmatrix/cover.py`, Python, stdlib only): a greedy pairwise covering set from a fixed seed, with the rules of §12.4. The owner's must-have scenarios are always added: the prologue table of §12.3 and "big v small chase-down". The tier comes from a rule plus hand edits. Target 40-50 scenarios.
- **Bots** (`apps/fight_bots.c/.h`, reusing the `script()` shape of `tests/test_faceoff.c`): masher (policy 2), decent, skilled and escape (policy 1), as in plan §12.3. Watch mode in Godot uses the decent bot for the player side.
- **Pre-pass** (`apps/fight_matrix.c`, target `make fight-matrix`): each scenario × 4 bots × 40 seeds on the C world, through the same setup and debug ops as the ring presets.
  - Drops: no contact in 20 s, under 3 s, over 90 s, stuck.
  - Records: duration, win % per bot, skill gap, hits per side, mean and minimum distance, tell visibility (wind-up ticks and whether the target faced it), escape share.
  - Writes `docs/evidence/fight-matrix/prepass.json` and a short `prepass.md` table with the tier flags.
- **Matrix mode** (`-- --arena=fight --matrix`, on LL-1's fight arena):
  - **Tab** next and **Shift+Tab** previous scenario. This replaces the ring's Tab target pick in matrix mode; click to target instead.
  - **N** writes a note through the existing in-game note path (`godot/devtools/notes/note_store.gd` and `note_meta.gd`, format `primigenia.note/1`, read by `tools/feedback/notes.py`). Add `scenario`, `tier`, `seed`, `tick` and `tuning` to the meta; the bundle already writes `scenario.json` (the snapshot) and `screenshot.jpg`. Do not invent a second note format.
  - P pause; `.` frame step (N is the note key here); W play/watch on the card.
  - The song arena keeps Tab as song mode. Matrix mode exists only in the fight arena, and each arena has its own key map, so they never clash.
  - The result card (looks, feels, felt, Enter note). The intended tier shows after rating.
  - A/B: the same scenario and seed with tuning A then B, through the existing tuning A/B swap; keys A / B / =.
  - Labels append to `docs/evidence/fight-matrix/labels.json` with id, seed, tuning, mode, looks, feels, felt, ab, note, date and build sha. When not run from a source checkout, they go to `user://` with a warning.
- **Promotion:** `tools/fightmatrix/promote.py` copies the scenarios with looks ≥ 2, feels ≥ 2 and felt = intended into `tests/fight_scenarios/<id>.json`, with their bands. `make fight-matrix-test` fails when a promoted scenario leaves its band (win % ±10 points, duration ±20 %, skill gap ≥ 40 for hard/techy). Start with none promoted: the owner's labels decide.

## Ids
None: no event, no snapshot, no input kind, `CP_STAGE_VERSION` unchanged. Hashes of every existing golden are unchanged.

## Tests first
- **MT1** cover: every pair covered, rules obeyed, same seed gives the same file.
- **MT2** pre-pass: deterministic (identical JSON twice), under 5 min on the CPU.
- **MT3** each drop filter fires on a built bad case: dummy out of reach, one-hit kill, two guarders, foe pinned on a wall.
- **MT4** tier check on the prologue scenarios: raider scout with 2 siblings Easy (decent 85-95 %), Garfio alone Hard/techy (gap ≥ 40), Garfio with one friend Fair (55-75 %), giant stand-in straight fight Must flee (decent ≤ 10 %, escape ≥ 70 %). **A mismatch is reported, not tuned.**
- **MT5** every `si_` scenario shows STAND-IN on the card and in the JSON.
- **MT6** matrix mode: Tab/Shift+Tab order; N writes one note whose meta carries scenario, tier, seed and tick, and `notes.py show` lists it; card keys and A/B write exactly one row each; ratings survive a restart.
- **MT7** the intended vs felt table prints from `labels.json`.
- **MT8** a promoted fixture pushed out of its band fails `fight-matrix-test`.
- Replays: a matrix session replays to the same hash in play and watch modes.

## Steps
1. Scenario and stand-in formats, `cover.py`, MT1.
2. Bots and `fight_matrix.c`, MT2-MT4. Commit the first `prepass.json` and `prepass.md`.
3. Matrix mode in the fight arena, the result card, A/B, labels. MT5-MT7.
4. `promote.py` and `fight-matrix-test`, MT8.
5. Merge the base branch again, run the gates, write the Result section below.

## Gates
- `make test` (known routes failure only), `fight-matrix`, `fight-matrix-test`.
- godot-test, devtools, play-test.
- Rules for every run: software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only recorded pids. No installs, no pushes.
- Commit WIP before stopping.

## Evidence (`docs/evidence/fight-matrix/`)
- `prepass.json`, `prepass.md`
- `card.jpg`: the result card
- `ab.jpg`: the A/B prompt
- `matrix_sheet.jpg`: 8 scenarios, one frame each, STAND-IN marks visible

## Owner try (RTX)
```
cd /home/diego/Desarrollo/cpore-wt/loop-lab-2 && __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan -- --arena=fight --matrix
```
1. Play about 20 scenarios: Tab for next, Shift+Tab for previous, W to watch instead of play. Press N to write a note on any moment that looks wrong.
2. Rate each on the card.
3. Run 3 A/B pairs.

Labels save to `docs/evidence/fight-matrix/labels.json`. Claude copies the verdicts to the tracker and DESIGN.md.

## Result
Built on `lab/loop-lab-2` (from main 5947d2d8). Owner's note of 2026-11-28 added the **social axis**: the matrix covers befriending as well as fights.

- **Scenarios** (`data/fight-matrix/scenarios.json`, made by `tools/fightmatrix/cover.py`, seed 20261128): 45 fight (6 owner picks + a pairwise set; 26 run on the C core, 19 `needs C` because the C fight takes one wild fighter; 40 carry a STAND-IN) and 20 social (species x approach walk/run/bite x echo/gift x slots free/full x recruit kin/bonded non-kin/send home; 5 hand picks; pass condition = bonded, joined, or refused with a reason). Stand-ins: `data/fight-matrix/standins.json`.
- **Pre-pass** (`make fight-matrix`, `apps/fight_matrix.c`, on the C stage world, same orders as the arenas, ~1 min): report in `docs/evidence/fight-matrix/prepass.md` and `.json`. Drops: no contact, under 3 s, over 90 s, stuck; each fires on a built bad case (`build/fight_matrix --selftest`).
- **The owner's bug** ("attack pushes the foe away instead of hitting"): an attack order that ends with the gap grown 1 m or more and no damage. The report counts it per scenario, split by cause, and leaves out orders where the foe was fleeing on its own order.
- **Matrix mode**: F10 > World > Loop lab > Matrix, or `-- --arena=matrix`. Tab / Shift+Tab, Enter card (looks, feels, felt, note; S saves), W watch (decent bot), Y A/B through the tuning registry swap, `[ ]` seed, M song mode, `.` step, N note (meta carries scenario, tier, seed, tick, tuning). Labels append to `docs/evidence/fight-matrix/labels.json`. `tools/fightmatrix/felt_table.py` prints the intended vs felt table.
- **Not done**: `promote.py` and the promoted-fixture band check (MT8), because no labels exist yet; the kiter/thrower keep-distance behaviour (Godot-side puppet, not in the C pre-pass); gift has no key in the arena (C only), so gift scenarios are in the pre-pass but not in the Tab cycle; a friend ally is a sibling in C (marked STAND-IN).
- **Tiers**: bots are mine (masher, decent, skilled, escape) and mismatches are reported, not tuned: most rule-derived tiers do not match yet (see the report).
- Tests: `make fight-matrix-test` (cover MT1, drop filters MT3, determinism MT2, felt table MT7), `godot/devtools/arena/tests/test_matrix.gd` (MT5, MT6 incl. N note, labels, A/B, restart).
