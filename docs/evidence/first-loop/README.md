# FL1 implementation report — 2026-11-26

Tracker test **FL1 is pending owner confirmation**, not Passed. Branch `game/first-loop-1`, worktree `first-loop-1`. Read with `docs/briefs/first-loop-1.md` and `docs/plans/first-loop.md`.

Steps 0–7 have implementation and automated coverage, in brief order, tests before implementation. Step 0 is committed as `f82a0066`, with the requested Codex trailer. Subsequent changes, including placement-driven refinements to step 0, remain **uncommitted**: the next `git add` failed with `Unable to create .../index.lock: Read-only file system`. No stash, push, install, C source/header change, snapshot/event/version bump or scenario re-recording.

## Result by step

| Step | Result |
|---|---|
| 0 | 600m-radius grey-box description and packed blob, using existing PLATEAU/CHANNEL/CONE kinds. Home hollow and pond; existing Sweet Straw food flora within 30m; two authored hollows around 75m; knoll and a cone needle 500m north. Loader chooses the desc and cache keys include its hash. `greybox/look` switches terrain, including the needle, to flat grey. Grey-box generation disables erosion, coordinate warp, rivers and caves through existing parameters. |
| 1 | `e_first`: runner body/radius, two mirrored `pata` pairs, eyes, jaws; bite-only known mask checked both through the profile API and a real menu boot. Creator seed and legacy starter selection updated too. |
| 2 | Fresh first-loop reset calls existing `apply_legacy(-1, "fauces")`; jaws owned at level 1 verified in the booted game. |
| 3 | `first_loop=true` for fresh games; `island=auto` resolves to greybox or Star. Existing saves without the new JSON metadata select the old loop/Star; new saves record loop, island id and seed. An older preferences file does not disable the fresh-game default. Legacy test harnesses explicitly select false/Star. |
| 4 | Island-agnostic site search: primary/fallback rings, 16-sample hollow depth, marker ray visibility including bare terrain, shore clearance, gentle dry approach, C walk probe, angular/distance separation, printed fallback flag. All grey-box seeds use the primary ring. Star report: no qualifying site on any seed; FL5 work remains. |
| 5 | Garfio remains entity 1 at 160m; four Rondo with nearest member tagged leader; five Espinodo with 45/45/100/100/160 HP and 0.7/0.7/1/1/1.4 radius factors. Zanco's four members remain at the explicitly requested 110m band. Total wild roster 14, below cap 24. No night/radial fauna or family spawning on the first-loop grey box. |
| 6 | Visual-only 2.5m reed-ring and bone/spine-pile markers composed from the existing flora prop mesher, plus minimap/strategic icons. Initial camera framing shows both marker tops at 1280×720. Actual rendered appearance still needs verification. |
| 7 | `make godot-first-loop-e2e`: real menu boot, click-walk/B/skill/bite verbs, sight at spawn, Rondo bond within 12000 ticks, territorial raider fight, initial-snapshot input replay to identical final hash. No debug operations or teleports. Later briefs' timing bands/raid/nest/evolution rows remain inactive as specified. |

## Measured sites and play

Both distances are 75m from the home nest `(0,0)`; depths and coordinates are metres. These are measured results, not new tuning decisions.

| Seed | Grazer x,z / depth | Raider x,z / depth | Angle / separation | Fallback | Friend tick | Fight tick | Replay hash |
|---|---|---|---|---|---|---|---|
| 1 | 66.14,-35.35 / 3.51 | -57.98,-47.58 / 3.32 | 112.50° / 124.72m | 0 | 954 | 1885 | `140f13d1ce328994` |
| 7 | 72.75,-18.22 / 4.88 | -32.07,-67.80 / 4.30 | 101.25° / 115.95m | 0 | 706 | 1344 | `774f28dc0e5d3135` |
| 42 | 69.29,-28.70 / 5.31 | -55.57,-50.37 / 4.71 | 115.31° / 126.73m | 0 | 888 | 1797 | `5f577799d4618974` |

Final geometry test: home/authored-grazer/authored-raider/needle heights: seed 1 `38.68/32.46/34.67/96.76`; seed 7 `38.77/37.61/35.05/93.33`; seed 42 `38.81/34.91/34.86/79.35`. Generation plus derived maps at n=512 was approximately 0.7–1.1s per seed in the final checks (W13 ≤10s). Star's nest positions were `(0,115)`, `(101.63,42.10)`, `(0,115)`; no first or second qualifying site. Star shaping is not a FL1 gate. Existing Sweet Straw food flora is 10.35/18.22/14.15m from home (seeds 1/7/42); this does not add a harvest/pickup system, which belongs to FL4.

## Validation

- Focused FL1: **147 checks, 0 failures**. Tests first demonstrated missing blob/starter/ownership/setting/site search/roster/markers/creator seed/save metadata before their implementations.
- Full Godot M0: **2621 checks, 0 failures** (plus the final focused roster assertions above). Existing `test_interp.gd:52` emits a string-format engine diagnostic; shutdown also emits existing resource-leak diagnostics. The assertion result is separate from those diagnostics.
- `make godot-play-test`: **247/0**; `make godot-first-loop-e2e`: **18/0 per seed, 54/0 total**, each input replay matching its final hash.
- Legacy first-quest e2e with `first_loop=false`, seeds 1/7/42: **31/0 each, 93/0 total**.
- Devtools suite, including scenarios: **1798/0**.
- `make island-pack-check`: both Star and greybox derived files match.
- `make test`: blocked at senses' 32-bit executable (`Bad system call` under the sandbox); native senses has **973122 checks / 0 failures**, climate **98178/0**. `make -j4 -o senses-test test` completed the remaining checks and exited 2 on the documented seed-7 route failure: **294/294, 293/294, 294/294** reached on seeds 1/7/42 (**881/882 total**); every trajectory replayed identically. Skipping that blocked target does not make the standard gate green.
- `git diff --check` passes; no `core/` diff. All agent Godot runs used software GL settings, headless or attempted Xvfb, Dummy audio, timeout and nice 10. New scripts were check-only attempted first; bare check-only cannot resolve the project's Game-dependent autoload cycle, so runtime suites also checked those dependencies.

## Evidence and remaining work

`fl1-greybox-map-seed{1,7,42}.jpg` and `fl1-star-map-seed1.jpg` are CPU terrain maps, not screenshots: north up; yellow rings 60/90m; white home; green grazer; red raider; blue standing water. The Star map intentionally has no green/red sites. `fl1-metrics.json` contains the numerical results.

**Not done / not accepted:**

1. The requested `fl1-greybox-seed{1,7,42}.jpg` spawn-view captures are missing. Xvfb cannot bind its local/unix display listeners in this sandbox (`Cannot establish any listening sockets`); actual software-GL rendering, visual mound/needle inspection and owner playtest remain. The capture code is present in the e2e (`spawn-only evidence=<directory>`).
2. “Grazers flee only if you run” cannot be implemented under FL1's no-C rule: `core/src/stage_world.c` currently computes timid flight from player distance and home leash, without checking walk/run. Existing behaviour is preserved and the current-skill befriend e2e passes. The C rule needs a separately authorized critical-C follow-up (e.g. FL4).
3. Main advanced after this branch's starting point, including pack-defend. Merging main before review and making the remaining per-step commits are blocked by the read-only Git index. Claude/Sonnet must commit the WIP with the requested trailer, merge current main, resolve any integration conflicts, and rerun the gates before owner acceptance. Branch C snapshot remains 16; main is already 17. FL1 itself adds no ids or snapshot fields.
4. Standard `make test` is not green because of the sandbox's 32-bit execution restriction; the previously documented seed-7 route failure (`shard-2 → nest`) also reproduces in the remaining suite. Final per-seed route counts are in Validation above. Nothing is marked Passed in the tracker.

## Files changed

Relative to the task's starting commit `51ab60fa`:

- Island/build: `Makefile`, `data/islands/greybox.island.json`, `godot/game/data/islands/greybox.isl`, `tools/island/check-greybox.mjs`.
- Loader/look: `godot/game/game.gd`, `godot/game/island/terrain_cache.gd`, `terrain_data.gd`, `terrain_chunks.gd`, `godot/game/shaders/terrain_body.gdshaderinc`.
- Body/setup/markers: `godot/game/data/starters/e_first.json`, `godot/game/stage/stage_setup.gd`, `godot/game/island/island.gd`, `godot/game/island/nest_markers.gd` and uid.
- UI/save compatibility: `godot/game/stage/stage_ui.gd`, `godot/ui/minimap.gd`, `godot/devtools/scenario.gd`, `godot/studio/model.gd`, `godot/studio/ui/studio.gd`.
- Tests: `godot/game/tests/test_first_loop.gd` and uid, `first_loop_e2e.gd` and uid, `first_loop_site_report.gd` and uid, `run_m0_tests.gd`, `test_hatchling.gd`, `play_test.gd`, `first_quest_e2e.gd`.
- Report/handoff: this directory and `docs/STATUS.md`.
