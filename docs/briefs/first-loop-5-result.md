# FL5 result — resumed round 2, owner gate NOT passed

Tracker test: FL5, first-loop plan §8. Branch `sim/first-loop-5`, assigned worktree. Resumed from `93fd1f25` on 2026-12-02/03 and verified the interrupted changes. Changes remain uncommitted as requested; `docs/STATUS.md` is unchanged. No push, install, new event ID or snapshot layout/version change. Main's only newer commit is `b5e5e213` (STATUS handoff); it was not merged because this task explicitly forbids editing STATUS.

## Implementation carried forward and verified

- Befriend uses the attack bar geometry, four skills and a gift row (5/G, H to cycle). Pointer press scale is 0.97; keyboard presses do not animate. Three/four call glyphs follow event 36 and show success/failure; raid event 35 adds the minimap cue.
- First loop tracks egg/scout, one grazer in pack, two simultaneous grazers, broken raider mound, then generation change with owned pua and at least 100 lifetime DNA. Friend/recruit and nest work in either order. Further continues from the actual seed-1 nest-edit snapshot. Its reward bits are separate from First loop's.
- GL-0/A206 starting values are taken from `git show plan/gl0-curve:docs/briefs/gl0-result.md`: S2 threshold **100 lifetime DNA**, kill/carcass **12/6 × tier**, bond/recruit **6/12 × tier**. The authored opening classifies grazer/scout as easy, guard as fair and chief as hard [S], for GL-B3 validation. Opening recruitment pays once per creature even after disband/re-recruit. The old ally-resolution award is suppressed there to avoid paying twice. Non-opening fixtures retain the existing economy; S3–S6 thresholds 273/518/767/1058 remain GL-2's implementation scope.
- Opening content [S], checked against the unchanged §8 bands: the first raid deadline is bounded to 700–900 ticks; the herd accepts its quiet approach after the opening sortie resolves; two separate reed journeys welcome the first friend and the third reed earns the second friend's call. Opening reeds prefer valid dry ground at 30 m, within the plan's 15–30 m band. The leader holds position and faces the player during quiet approach instead of walking away. A scatter after the first bond restores a reed if needed, preventing a consumed-content dead end. The mound has **190 HP [S]**, checked by `test_first_loop` and the six routes.
- The bot frees the weakest/retreating sibling's slot, uses visible charge tells to dodge, draws enemies toward its pack while companions react, explicitly cancels standing flee/attack when resting, and finishes a safely one-bite foe. It uses the HOME corridor between hollows, collects a visible reed on that approach when its detour is at most 10% (bot route selection, not a timing gate), re-approaches the live leader after scatter, earns a fresh second call and eats available raider carcasses for provisions before returning HOME. These are actual input verbs; no debug operations or idle padding. Replay crosses the real nest edit/input-log reset.
- Play-test now follows fighter world ID 1, the actor whose action layer it measures, and resolves the contextual/held action through `ActionClock.variant_id`. Previously it compared an arbitrary non-player fighter against another actor's layer and used a fixed action name. The >=0.99/four-frame acceptance rule is unchanged.
- This resume also fixed the existing `test_interp.gd` diagnostic's unsupported `%.2g` formatting. The continuity assertion is unchanged; its focused recheck passes 8 checks.

## Scenario audit — no blanket re-save

The 20 curated-scenario failures were two checks per existing Star scenario: direct snapshot loading against the wrong terrain and the recipe rebuilding to a different hash. On a cold cache the test generated `CporeTerrain.defaults()` (the procedural ring), while the scenarios record the authored Star massif. The WIP fixes the fallback to `TerrainCache.game_params(1)` and selects the recorded island/seed per scenario. The continued First loop snapshot is explicitly checked as a snapshot continuation with generation change and owned spines; it has no reset recipe after a real nest edit.

All ten existing scenarios now load directly and their recipes rebuild the recorded hash. **None was re-saved.** Each affected scenario is listed here:

| Scenario under `creature/` | Recorded hash, verified unchanged | Re-saved |
|---|---|---|
| `cliff_crossing` | `21d96998bb6dbc24` | No |
| `crowd` | `c888e79a5c2d62f2` | No |
| `dusk_meadow` | `d5c348bbfe2069bd` | No |
| `far_meadow` | `be9b76a432ee6450` | No |
| `flight_cliff` | `58627c27a36f907c` | No |
| `garfio_close` | `dd0aee5c0671ea65` | No |
| `garfio_low_hp` | `91d4b05540179244` | No |
| `nest_start` | `2f241f53f6993892` | No |
| `player_low_hp` | `fd49a912baedc004` | No |
| `water_edge` | `afded57afd0eb8e2` | No |

The only intentional save is **`creature/after_first_loop`**, produced by seed 1 friend-first: evolution tick 5655, saved snapshot tick 5735, hash `04be7baa534446aa`. It was re-saved after the final 190-HP authored setup change. Its JSON and cpstate are the only scenario files changed from `93fd1f25`.

## Verification

All agent Godot invocations used headless software GL, `--rendering-driver opengl3`, `--audio-driver Dummy`, `nice -n 10` and `timeout`. Changed script check-only passed. No process-name kills. The extension was rebuilt with an isolated `/tmp/fl5-godot-cpp` copy because the shared dependency is outside the writable roots; no dependency was installed. Gates then used `make -o godot` with `GODOT='godot --audio-driver Dummy --rendering-driver opengl3'`, `LIBGL_ALWAYS_SOFTWARE=1`, isolated XDG directories and `CPORE_TEST=1`.

| Gate | Final result |
|---|---|
| `make -o senses-test -k test` | **Exit 2, solely the previously accepted seed-7 Star shard-coordinate assertion at `tests/test_routes.c:79`.** Seeds 1 and 42 each pass **294/294 routes**, with identical replay trajectories; all preceding C suites pass. Senses is skipped as requested by `-o senses-test`. |
| `godot-test` | **3121 checks, 0 failures**, final rerun after the diagnostic and authored-HP edits. Focused first-loop check: 388/0; interpolation check: 8/0. |
| `godot-devtools-test` | **3987 checks, 0 failures**, including all curated scenarios and the final continuation fixture. |
| `godot-play-test` | **251 checks, 0 failures**; wind-up action weight: **78 frames seen, 0 bad**, unchanged >=0.99 after four frames rule. |
| `godot-actions-test` | **489 checks, 0 failures**. |
| Previously recorded headless soak, 5 simulated minutes | **33 checks, 0 failures**; existing island integration soak, not renderer performance. |
| `godot-first-quest-e2e` | **27 checks, 0 failures twice**; both final tick **6027**, hash **`b15f8d1bbe7c1d52`**. Make's final-line comparison passes. |
| Six grey-box routes | **423 checks, 0 failures**, all §8 bands and replay hashes pass; see table below. |
| Script check-only / `git diff --check` | Pass. |

Godot still reports existing ObjectDB/resource/RID/PagedAllocator cleanup leaks at exit in several otherwise passing suites. M0 also prints Variant decode/encode diagnostics in the invalid-cache tests and off-tree transform diagnostics in `test_actors`; no script errors or failed assertions remain in that suite. These runs do not establish renderer performance or clean resource shutdown. The previous software-GL bar capture remains unavailable; this headless resume did not produce `fl5-bar.jpg`.

## Six-run timing table

Ticks at 10 Hz. Bands unchanged from first-loop plan §8: fight 600–1200, friend 1800–3600, second grazer 3000–4800, nest <=6600, evolution 5400–7200, deaths <=1, stimulus gap <=900. The stimulus metric is a public social event or a live non-family creature within 30 m; it excludes scenery/food cues. Route milestones, pacing assertions and replay results: `docs/evidence/first-loop/fl5-timings.txt`.

| Seed | Order | Raid | Fight | Egg | Friend in pack | Two grazers | Nest | Evolve | Deaths | Gap | Final hash (replay equal) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | friend_first | 880 | 1048 | 1096 | 2074 | 4519 | 3546 | 5655 | 0 | 880 | `04be7baa534446aa` |
| 1 | nest_first | 880 | 1048 | 1096 | 3593 | 4369 | 2289 | 5492 | 0 | 880 | `efa67c05f89d6372` |
| 7 | friend_first | 883 | 1053 | 1101 | 2074 | 4545 | 3660 | 5625 | 0 | 875 | `50a103b16564afcb` |
| 7 | nest_first | 883 | 1053 | 1101 | 3569 | 4366 | 2652 | 5481 | 0 | 875 | `652760ced76ab4d0` |
| 42 | friend_first | 759 | 917 | 1008 | 1965 | 4759 | 3260 | 5860 | 0 | 759 | `9625651b29c89788` |
| 42 | nest_first | 759 | 917 | 1008 | 3542 | 4302 | 2532 | 6332 | 0 | 759 | `18060001ebd8dcaf` |

**6/6 routes, 423 checks, 0 failures; 6/6 equal replay hashes.** All runs have zero player deaths. Seed 7 friend-first retains its lineage. Seed 42 nest-first completes quiet approach and both friendship beats. Each route completes all five First loop quest steps, including the accepted nest edit.

## Scope and owner gate

These checks validate the opening's existing generation-change bridge and GL-0's S2 lifetime threshold. Full A205 body stages, free Molt, complexity budgets and resettlement remain GL-2; this branch does not certify those semantics or the full growth curve. Encounter tier labels and all FL5 pacing values above remain starting values [S] for owner/GL-B validation.

The owner still owns Passed and merge decisions. Star placement/timings and the default-island switch remain gated on the owner's grey-box confirmation; default remains greybox. No Star terrain placement change was made.
