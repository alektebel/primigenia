# FL5 result — implementation candidate, owner gate NOT passed

Branch `sim/first-loop-5`, in the assigned worktree. All work is uncommitted as requested. `docs/STATUS.md` is unchanged. Current main (`claude/v0.1-restore`) has four documentation commits beyond the supplied base: A206, action-animation planning, and STATUS. It was not merged: that would change STATUS and require a merge commit, conflicting with this task's explicit constraints. A206 was read directly from the main worktree. No push was performed. No event or snapshot IDs were allocated: snapshot remains 22; next free event 40 / snapshot 23 remain available.

## Implemented

- Befriend's four skills use the existing bottom attack-bar geometry and fill drawing. The selected gift is on a second row, with 5 or G to give and the existing H to cycle items. Attack geometry is unchanged. Keyboard skill presses no longer trigger the pointer press animation; pointer presses use 0.97 scale.
- Three/four call-note glyphs with key labels decode event 36/4, reveal in sequence, turn green with C's `call_i` / success, and mark a failed answer red. Raid 35/0 adds a minimap ping alongside the existing text. Existing nest HP and egg-count presentation are retained.
- `first.json` is First loop: egg/scout, one grazer in the pack, two simultaneous grazers, broken raider mound, then a generation change with owned pua and >=100 lifetime DNA (growth-loop §2 starting threshold). Friend/recruit and nest have explicit dependencies and can complete independently. The Tasks card shows both available branches. A202's existing creature-card replacement of Tasks is preserved.
- The old chain is preserved in `second.json` as Further. After the prologue, its hunt/friend entries are skipped without rewards, offering dig/wings/fire. First-loop rewards retain the old 10/10/5/20/25 sequence (70 total). Further uses separate C reward bits 5–9, avoiding duplicate suppression by First loop's bits 0–4.
- The GDExtension exports the existing ancestry count for the quest condition; no C POD, hash, event, or snapshot format changed.
- The loop bot accepts both orders and island selection, recruits two actual pack grazers using real disband/recruit verbs, attempts the nest editor with pua, enforces the timing bands, and checks replay hashes. Replays include the actual nest edit across the editor's input-log reset. A lost lineage exits the evolution phase instead of waiting indefinitely.
- Seed 1 produced `godot/scenarios/creature/after_first_loop.{json,cpstate}`. Further starts from that snapshot. It is a functional continuation fixture, **not evidence of a passing FL5 pace**.

## Decisions and limits

A190–A205 were read. **A206 is absent from this checkout's DESIGN.md** (it ends at A205), but was subsequently found and read in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`: lower bond/recruit DNA somewhat and raise kill/carcass DNA somewhat, with the paths within ±15 %. No numerical DNA rebalance was made in this branch; A206 balance implementation remains open alongside the GL-2 curve.

The quest uses lifetime DNA, so spending cannot delay its threshold condition, and ownership alone cannot complete evolution. However, the existing nest core still implements the pre-A205 edit/evolve behavior: swapping combat parts requires Evolve. Full body stages, free Molt, complexity budgets and resettlement are assigned to GL-2 by `docs/plans/growth-loop.md` §6 and are **not implemented in this FL5 branch**. Consequently this branch cannot certify full A205 gameplay semantics; the quest's generation check is a compatibility bridge, not a body-stage implementation.

The measured gap is between public social events or a live, non-family creature within 30 m. It does not include scenery/food cues. Seeds 7/42 exceed 900 before the first raid under that conservative metric. The C lineage-lost flag may precede a visible dead tick: seed 7 friend-first's final printed `deaths=0` undercounts the fatal loss; the nest-phase report detects one death and `lineage_ended=true`.

Star execution and the default-island switch remain gated on a passing grey-box run / owner confirmation per the brief. The default remains greybox. No Star terrain placement changes were made.

## Verification

All Godot commands used headless or software GL, Dummy audio, nice and timeout. No installs, GPU runs, pushes, or name-based process kills. Two obsolete seed-7 test invocations that stalled after lineage loss were interrupted through their own recorded execution sessions; the bounded rerun includes the lost-lineage guard.

The default shared godot-cpp build attempted to generate headers outside writable roots. Build succeeded using a copy under `/tmp/fl5-godot-cpp`, `GODOT_CPP=/tmp/fl5-godot-cpp`, and isolated XDG data/config directories. Subsequent gates used the built extension (`make -o godot ...`).

Tests were added before implementation. The initial check was blocked by the missing extension. Later the focused stale-cooldown regression was observed red (0.75 inherited vs 0 expected), then fixed.

| Gate | Result |
|---|---|
| `make test` | Senses C/GCC/UBSan tests passed (973122 checks); the 32-bit binary produced no hash, so the cross-build senses target failed in the sandbox. |
| `make -o senses-test -k test` | Exit 2, solely the accepted seed-7 route fixture coordinate assertion (`tests/test_routes.c:79`, shard fixture mismatch). Seeds 1 and 42 each pass 294/294 routes with identical replay trajectories; preceding core suites pass. |
| `make godot-test` headless | **3118 checks, 0 failures**, including the final cooldown regression. Focused quest/bar recheck after call glyph rendering: 385 checks, 0 failures. |
| `godot-actions-test` | 489 checks, 0 failures. |
| `godot-devtools-test` | 3981 checks, 20 failures: existing curated scenarios' terrain/rebuilt hashes disagree with this branch. No curated files were rewritten. |
| `godot-play-test` | 251 checks, 1 failure: enemy wind-up action weight >=0.99 after four frames (54 frames, 46 bad). |
| Headless soak, 5 simulated minutes | 33 checks, 0 failures. This exercises the existing island soak, not renderer performance. |
| `godot-first-quest-e2e`, seed-1 continuation twice | 27 checks, 0 failures each. Both end tick 3688, hash `d367ecbe99c34444`. |
| Six grey-box first-loop runs | All six replay to their own final hashes; all six fail the FL5 acceptance gate (details below). |
| Software GL JPG evidence | Attempted with xvfb-run; sandbox could not open X11/Wayland display. No `fl5-bar.jpg` produced. Check-only passes for `first_loop_bar_evidence.gd`, which is ready to rerun outside that display restriction. |
| `git diff --check` | Pass. |

Godot also reports ObjectDB/resource cleanup leaks at exit in several suites, including passing suites; these are not silently represented as clean shutdowns.

## Six-run timing table

Ticks at 10 Hz; -1 means the beat was not reached. Full per-run summaries/assertions: `docs/evidence/first-loop/fl5-timings.txt`.

| Seed | Order | Raid | Fight | Egg | Friend in pack | Two grazers | Nest | Evolve | Final hash (replay equal) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | friend_first | 837 | 997 | 1064 | 1600 | 1605 | 3260 | 3465 | `97900de13d5be8e5` |
| 1 | nest_first | 837 | 997 | 1064 | 4666 | 4671 | 2554 | 5082 | `259a81260d4f06f6` |
| 7 | friend_first | 949 | 1077 | 1126 | 1712 | 1728 | -1 | -1 | `c6756bf3f891b519` |
| 7 | nest_first | 949 | 1077 | 1126 | 3977 | 3977 | 3081 | 4412 | `96d884e34d4a62df` |
| 42 | friend_first | 940 | 1112 | 1162 | 1639 | 1645 | 3556 | 3764 | `7be663f8f0ae9e19` |
| 42 | nest_first | 940 | 1112 | 1162 | -1 | -1 | 2745 | 4905 | `eccd18a9987169a6` |

Expected bands: fight 600–1200, friend 1800–3600, recruit 3000–4800, nest <=6600, evolution 5400–7200 (first-loop plan §8). The harness does not add idle padding or lower these bands. Friend-first is too fast; nest-first can be late for the friend. All reached evolutions are early. Seed 7 friend-first loses the lineage at the mound; seed 42 nest-first fails the quiet-approach phase, so its edit is not credited by the quest. These are open FL5 failures, not accepted route-test exceptions.

## Remaining before FL5 can pass

Resolve pacing/content and the two failed routes; reconcile GL-2's A205 stage-up/Molt semantics; implement A206's intended balance against the growth curve; rerun the six grey-box routes; get the owner's grey-box confirmation; then validate Star placement/timings and capture the bar in software GL. The owner still owns Passed and merge decisions.
