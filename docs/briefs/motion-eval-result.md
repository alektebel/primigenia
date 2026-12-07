# movement-eval: result (second pass)

Branch `tools/motion-eval` (worktree `/home/diego/Desarrollo/cpore-wt/motion-eval`), brief `docs/briefs/motion-eval.md`, tracker test **M9.1**. Devtools and tools only: nothing under `core/`, no change to game behaviour. **Not merged, not owner-Passed.**

Owner name: **movement-eval** (the old `godot-motion-eval` targets stay as aliases; internal file names keep `motion_`). The owner's scope (2026-12-07): the last creature movement was already pretty good; the eval exists to unlock the core loop (attacking, befriending), so its first job is a **regression guard** for the creatures the player meets, and a guard for movement during fights and befriending. Every table leads with set (a): the starters + the 15 canon creatures. (b) is the 7 zoo bodies, (c) the random bank.

Run it: `make movement-eval` (fixed + bank, headless, `MEVAL_SHARDS` 6), `make movement-eval-full` (adds fresh bodies and the sheets), `make movement-eval-quick` (13 bodies x every course, for iterating on one fix), `make movement-eval-gate` (the gate, below), `make movement-eval-gate-test` (its proof).

## Results first: set (a), what the player meets

Baseline `docs/evidence/loco/movement-eval/baseline-74f4c3c6/` (code of commit `74f4c3c6`): 84 bodies x 35 courses = 2940 cases (2856 scored + 84 of the legacy `climb`, kept apart).

| set | bodies | cases | cases with a broken check | mean plausibility |
|---|---|---|---|---|
| **(a) starters + 15 canon** | 17 | 578 | **462 (80 %)** | **0.498** |
| (b) the 7 zoo bodies | 7 | 238 | 192 (81 %) | 0.566 |
| (c) random bank | 60 | 2040 | 1839 (90 %) | 0.552 |

How (a) scores on its own, honestly: 80 % of its cases trip at least one broken check, so the eval does not say "pretty good" in absolute terms; it says where a procedural rig sits against starting-value thresholds taken from the literature (Alexander, McGhee and Frank, 3 cm slide). The owner's judgement and these numbers are measured differently: **the baseline is a ratchet, not a verdict**; what the gate guards is that (a) does not get worse. By course family on (a) (cases broken / cases, mean plausibility): walk and run 82/119, 0.47; turns and zigzags 145/170, 0.26 (the weakest: `turn_lean` and `gait_froude`); slopes and climbing 89/119, 0.94; jump, drop, dig 46/51, 0.70; fight and befriend 100/119 (no plausibility scorer for fights). Set (a)'s most frequent checks (cases): accel_spike 275, far_from_core 183, foot_slide 181, foot_float 141, foot_under 94, knee_flip 81, hover 79 (the five legless canon creatures), legs_cross 78, leg_in_body 63.

Set (a)'s worst 5 cases (severity: checks broken over their frames plus 1 - plausibility), all on `fight_dodge`, because a hop across a fight triggers the most checks at once: `canon:lanudo` (face_foe 73 frames, windup_plant 39, leg_in_body 40, ...), `canon:saltarroca`, `canon:vinagron`, `zoo:startB` (legs_cross 82), `canon:hondero`. Replay: `godot --path godot -- --zoo-case=canon-lanudo:fight_dodge` (and the same with the other bodies).

Invalid on purpose: **7 of the 60 bank bodies** cannot stand (centre of mass outside the leg span); they cause **887 of 10313 broken-check hits (8.6 %)** and 92 % of their cases are broken against 90 % for the rest of the bank: they are not what drives the numbers. Kept in everything; their own column is in `summary.md`.

Wall times: `make movement-eval` **621 s** on 6 shards when the machine is quiet (10.4 min: a hair over the 10 minute aim), 863 s with other work running, 2255 s once while the machine was loaded by other jobs. It is over 10 minutes, so `make movement-eval-quick` (13 bodies x every course = 455 cases) takes **about 100 s** and is what to use while fixing one thing; the gate proper uses the full run. The cost is the case count (35 courses x 84 bodies, about 1.3 s of one core each).

Determinism: two full runs of the previous commit (before the climb_side fix) wrote byte-identical `cases.json` (md5 `50eacda05551de375669cd6b2a3e2d2a`, both on 6 shards); after the last two fixes a quick run (a different shard split, 455 cases) matches the baseline's cases **455 of 455 byte for byte** (the full second run of the final commit was not repeated: a second full run costs 10 to 35 minutes).

## Triage: ranked root-cause candidates (hypotheses, not verdicts; `triage.md` has the evidence)

Cases fully cleared if fixed (all the case's broken checks are the candidate's) / cases improved; in set (a) alone in brackets:

1. **H5 legless bodies have no ground model**: 194 / 216 [110 / 122]. `hover` plus root spikes: the rig floats a body with no legs over the ground (shadow gap in the pictures, confirmed in the audit).
2. **H1 six and eight legs**: 147 / 1171 [4 / 34]. `foot_float` and `foot_slide` are 82 to 87 % on those bodies against 32 to 44 % on four legs, firing together: stance and swing scheduling or the contact flag for more than four legs.
3. **H4 start-up from rest**: 69 / 829 [13 / 65]. An `accel_spike` in the first second of a run.
4. **H8 leg geometry inside the body**: 34 / 1322 [0 / 63]. `leg_in_body`.
5. **H2 turning**: 16 / 817 [14 / 117]. `legs_cross`, `foot_slide`, `far_from_core` on the 90 and 180 degree turns and the dodge.
6. **H6 visible body lags C**: 9 / 290 [9 / 183]. `far_from_core` on sprints, climbs and retreats.
7. **H3 slope sole alignment**: 4 / 187 [1 / 41]. `foot_under`.
8. **H7 fight stance**: 3 / 286 [2 / 51]. `face_foe`, `windup_plant`, `fight_slide`.
9. **H9 knee flip at speed**: 0 / 112 [0 / 26].

For set (a) the order by cases improved is far_from_core (H6, 183), the turns (H2, 117), the legless bodies (H5, 122) and the start-up (H4, 65).

## False-alarm audit (30 pictures, seeded; `audit-dev2-2026-12-07/`, run `dev2` = the same checks before two course fixes)

| check | sampled | real | false | unclear | false-alarm rate (decided) |
|---|---|---|---|---|---|
| foot_under, knee_flip, body_in_terrain, hover, dig_no_reach (2 each) | 10 | 10 | 0 | 0 | 0 % |
| leg_in_body | 2 | 1 | 0 | 1 | 0 % (1 decided) |
| face_foe | 2 | 0 | 2 | 0 | 100 % (40.2 degrees against a limit of 40) |
| foot_float | 2 | 0 | 1 | 1 | 100 % of 1 (4 cm on a tall body) |
| legs_cross | 2 | 0 | 1 | 1 | 100 % of 1 (0.08 of the leg length, at the limit) |
| accel_spike, far_from_core, foot_slide, overstretch, dig_still, fight_slide, windup_plant (13 pictures) | 13 | 0 | 0 | 13 | not decidable from one frame |

Of 30, 15 could be decided: 11 real, 4 false (27 %). **All four false ones sit within a few percent of their threshold**, which is dither at a starting-value limit, not a wrong detector; nothing was re-thresholded for them. The checks that are events in time (spikes, slides, lag, wind-up) cannot be judged from one still picture: their false-alarm rate is unknown, and judging them needs a short clip or a replay with `--fault=<check>` (the replay does it). Two real bugs the audit found were in my own staging, not in a detector, and were fixed: the flee courses ran into the edge of the field (`stalled` 82 %: they now start mid-field), and `climb_side` walked straight uphill and was scored against the 12 degree reference (plausibility 0.04; it now walks across the slope and the reference is the course's own grade: roll 22 to 24 degrees, plausibility about 1).


## Courses

| Family | Courses | Status |
|---|---|---|
| Walk, trot, sprint on flat | `flat_walk`, `flat_trot`, `flat_run` (Shift held: sprint), legacy `walk`, `gallop` | covered |
| Start and stop | `stopgo` (own course; the unmerged `anim/body-first-b1` has a `startstop`: unify at merge) | covered |
| Direction changes, each at walk, run and sprint | `turn90_*`, `turn180_*`, `zigzag_*` (heading orders: a right-angle left and right, two about-faces, five 45 degree zigzags) | covered (new) |
| Slopes | `slope_up`, `slope_down` (15 degrees), `cross_slope` (12 degrees), `rough`, legacy `steps` | covered |
| Climbing, down-climbing, side-climbing | `climb_up`, `climb_down`, `climb_side` at 85 % of the body's own climb grade (C's formula in `steer.c`: `climb_base + climb_legs (legs-2)/6`, over `1 + 0.06 (r-0.6)`, never past the grip limit 51.6 degrees) | covered (new); the grade is an estimate of C's per-body limit, which C does not expose |
| Jump, drop | `jump` (jump key through the order queue), `drop` (ledge as high as the leg reach, taken under a heading order) | covered |
| Dig | `dig` (the rig's dig action driven as `dig_probe.gd` does, body standing): the head or a limb must work the ground (`dig_no_reach`), something must move (`dig_still`) | covered (new); the terrain is not changed (no C dig effect in the zoo world) |
| Fight and befriend | `fight_approach` (approach a dummy), `fight_bite` (standing attack on a dummy: wind-up, lunge, recovery), `fight_guard` (guard against a charging Garfio), `fight_dodge` (attack, dodge left, right, back), `fight_retreat` (hurt to 20 % hp, back away), `fight_flee`, `befriend_approach` (the befriend order on a Rondo: C walks up and holds the ring) | covered (new), see below |
| Legless body hovering | check `hover` on every course | covered (new) |
| **Swimming** | reserved name | **not covered**: C has no swim state (water deeper than 0.7 m blocks a body) |
| Shallow wading, shove, death ragdoll, flight, one-sided legs, exact per-body steepest grade, real dig-in-terrain | see Step 0 below | **not covered** |

**Fight and befriend**: the zoo now builds C worlds with a foe (`wild_specs`, kinds of `devtools/ring/ring_foes.gd`: dummy with AI off, charging Garfio, Rondo), grants the body's parts like `ring_session.gd` does, and drives the C verbs the UI sends (approach 4, attack 5 re-sent every tick, guard 8, dodge 9 with dir 2/6/4, befriend 11). The foe is C's own AI. Checks added: `face_foe` (body axis within 40 degrees of the foe while inside 12 m; starting value), `fight_slide` (a planted foot moves more than 3 % of the hip height in a frame within 0.1 s of a C speed change of 1 m/s), `windup_plant` (a foot in swing more than 0.1 s into the player's wind-up phase, read from the C fighter state). What is **not** covered: the foe's circling or strafing as authored behaviour (only what Garfio's own AI does is there; the player's strafe is the dodge), the bite's mouth and head beat (the rig has no bite animation call in this harness: the visual action animation of A60 is not driven, only the locomotion rig under C's orders), the face-off's 0.1 s velocity change as a scripted event (it is detected, not staged), and "holding the ring at about 8 m" is C's rule: `befriend_approach` records the body while C does it (the hero held 10 m, a gap the replay shows).


## Debugging tools

**Live replay of one case from its id** (the id is printed in `summary.md`, `triage.md` and the gate output; a dash may stand for the colon of the body id):

```
godot --path godot -- --zoo-case=bank-20728428:flat_run               window, loops at normal speed
godot --path godot -- --zoo-case=bank-20728428:flat_run --fault=foot_slide   starts paused on that check's first frame
godot --headless --path godot -- --zoo-case=bank-20728428:flat_run   prints the fault timeline and quits (agents)
LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --path godot -- --zoo-case=<id> --fault=<check> --shot=/tmp/f.jpg   one picture, then quits
```

Options after `--`: `--overlay=0`, `--speed=0.25`, `--frame=N` (start paused there), `--noloop`, `--report`. Keys: **Space** pause/play, **. or Right** one frame forward, **, or Left** one frame back (re-simulates from the start: the case is deterministic), **1 2 3 4** speed 1, 1/2, 1/4, 1/10, **N / PgDn** jump to the first frame of the next fault, **B / PgUp** the previous one, **O** overlay on/off, **L** loop on/off, **R** restart, mouse drag to orbit, wheel to zoom, **Esc / Q** quit. The replay runs the same simulation as the eval (`motion_eval_core.open / frame`), so its frame numbers are the eval's. `main.gd` got a 5-line `--zoo-case=` hook (it changes to `motion_replay.tscn`; no game behaviour).

**Overlay** (`motion_overlay.gd`, also drawn on the contact sheets and the gate's sheets): foot cross green = planted, orange = swing; yellow cross = the controller's foot target (IK goal) with a stick from the foot; cyan cross = foot home (on the ground); white ring and arrow = the C root and heading; violet polygon = support polygon (hull of planted feet on the ground) and a dot for the centre of mass projected on the ground, green inside and red outside; a red ring and cross on the limb that tripped a check, with the check's name, the leg (L0.., body) and the value.

**Fault timeline per case**: every check in `cases.json` has `frames`, `broken`, `first` (frame), `worst`, `at` (the frame of the worst), `leg` (L/R and pair, or `body`) and `ranges` (runs of frames, at most 12). `python3 tools/loco/motion_eval.py report <label> <body> <course>` prints it with the replay command; the worst 10 get a `reports/NN_*.md` file.

**triage.md**: per broken check, the traits that predict it (spread of rates over leg count, leg position, leg length over body height, leg length, body length, mass proxy, neck, tail, lopsided, heavy head, invalid, gait), the checks that fire on the same frames, the smallest body that shows it, three replay commands, then the ranked root-cause hypotheses with the cases each would clear (also for set (a)). `python3 tools/loco/eval_triage.py <label>`.

**False-alarm audit** (`tools/loco/eval_audit.py`, `audit-dev2-2026-12-07/`): 30 flagged (case, check) pairs picked at random (seed 20261207) across the checks, the frame of each first fault rendered with the overlay, a verdict per picture, the rate per check in `audit.md`.

**Invalid on purpose** (`motion_bodies.invalid_reasons`): a generated body whose centre of mass (nodes weighted by r cubed) lies more than 10 % of its length outside the span of its leg attachments cannot stand (McGhee and Frank 1968). Only bank and fresh bodies are flagged; a shipped creature is valid by definition (two canon creatures trip the rule, so it is a heuristic). `bodies.json` carries the flag; the summary has a column and a share, and nothing is dropped.

## The gate (`make movement-eval-gate`, `tools/loco/eval_gate.py`)

Runs the eval on the working tree and compares it with the committed baseline named in `docs/evidence/loco/movement-eval/BASELINE`. Exit 0 = PASS or WARN, 1 = FAIL or an error. One verdict line, a table per set, the newly broken cases with their replay commands, and sheets (with the overlay) for at most 5 of them on a FAIL. Rules, printed in its first line: a regression on set (a) or (b) fails, on the random bank (c) only it warns (for now).

- FAIL: a case of set (a) or (b) newly broken on a check it passed; the number of cases broken on any check goes up in (a) or (b); the mean plausibility of any course falls by more than **0.02** in (a) or (b) (starting value).
- WARN: the same on the bank only; with `--with-fresh`, fresh bodies (the baseline's own seeds) worse while the bank is better (tuning to the bank).
- FAIL **RULER CHANGED**: the diff against the base (`claude/v0.1-restore`, committed or not) touches a file in `tools/loco/eval_protected.txt` (the only list: the checks, thresholds, courses, seeds and body generator, the scorer, the gate itself) unless `--eval-change` says the branch changes the eval; then the comparison is information and the baseline must be re-taken.
- Lock: `build/movement-eval.lock` holds the pid; a live pid refuses a second run (nothing killed), a dead pid is reported as stale and taken over.
- `--quick` = 13 bodies x every course (about 455 cases), compared on the cases it has; never acceptable as a baseline.
- The baseline is a ratchet: `eval_gate.py --accept` moves the pointer to the run it just made only when the gate passes; on FAIL it refuses unless `--force "<reason>"`, which is written into the pointer file. No hook, cron or timer: when it runs is the owner's decision.

Proof: `make movement-eval-gate-test` (`tools/loco/test_eval_gate.py`): (a) an unchanged tree passes; (b) a planted rig regression (env `MOTION_EVAL_PLANT=foot_down|0.06|zoo:hero` sinks the first foot of one body after the rig placed it) fails and lists exactly that body with `foot_under` and its replay command; (c) touching a protected file fails with RULER CHANGED; (d) a live lock refuses and a stale lock is reported; (e) a failing gate refuses `--accept`.

## Step 0: what can be staged (taken before building)

Read: `zoo.gd`, `zoo_course.gd`, `zoo_genomes.gd`, `loco_score*.gd`, `core/src/stage_world.c` (water, jump, fall, debug ops), `studio/genome.gd` and `model.gd` (creator rules), `loco_jump.gd`, the canon builds.

| Thing | Verdict | Why |
|---|---|---|
| Walk, trot, run on flat; start-stop | covered | gait flags of the zoo's C world (walk = Alt gait, trot = default run, run = sprint); start-stop is an own course `stopgo` (the unmerged `anim/body-first-b1` branch has a `startstop`: **unify the two at merge**) |
| Slope up, down | covered | a 15 degree ramp, 5 m rise (`slope_up`, `slope_down`); the legacy `climb` has the 10 to 50 degree ramps |
| Cross slope | covered | the whole lane tilted 12 degrees across the heading |
| Rough ground, steps | covered | sine-bump field of 14 cm; legacy `steps` (1.8 m stairs) |
| Jump | covered | the jump key through the order queue (`{"verb":0,"jump":1}`), three jumps per run, the actor gets `falling`/`jumping` exactly as `island.gd` hands them over |
| Fall | covered | a ledge as high as the body's leg reach, taken under a *heading* order (C lets only a hand-steered body fall; a `go` order refuses cliffs) |
| Turns | covered | legacy `turn` (U-turn lane) and `walk`/`gallop` (figure 8) |
| Random bodies | covered | `motion_bodies.gd`, validated by `studio/genome.gd`; canon builds load as they are |
| **Swimming** | **not covered** | the C stage world has no swim state: water deeper than 0.7 m blocks a body, a jump over water above 0.3 m is refused; the rig has no water behaviour to measure |
| **Shallow-water wading** | **not covered** | no wading state in C or in the rig: a course would measure plain walking |
| **Shove** | **not covered** | no impulse operation in C (debug ops: teleport, spawn, kill, heal, clock, flags, param, grant); a teleport tests the teleport |
| **Death ragdoll** | **not covered** | A213 does not exist yet; the course name `death` is reserved and returns `not_covered` (tested) |
| **Flight** | **not covered** | no flying body in the stage world; wings are generated as decoration on walkers |
| **One-sided legs** | **not covered** | the rig builds legs in mirrored pairs and ignores `single` on a leg; "lopsided" bodies are legs at one end, a heavy head on short legs, a mismatched front pair |

Count: 6 things not covered. Per case, 63 of 82 `drop` cases scored no plausibility (the body descended instead of falling, because its leg reach is under the ledge gradient C allows), `steps` and `stopgo` score only at set level, `turn` is scored on 50 of 82 bodies (a legless or one-pair body has no U-turn lean to measure); nine bodies of the 82 are legless and have no leg checks.

## What was built (second pass)

| File | What |
|---|---|
| `godot/devtools/zoo/motion_eval_core.gd` | `open / frame / finish / close` (a case as a session), 18 broken checks with per-hit leg and frame, the plausible checks, the test-only `MOTION_EVAL_PLANT` switch |
| `godot/devtools/zoo/motion_courses.gd` | the courses: flat, stopgo, slopes, cross slope, rough, drop, jump, turn/zigzag, climb up/down/side, dig, fight and befriend (foes via `wild_specs`) |
| `godot/devtools/zoo/motion_bodies.gd` | the sets (`fixed` = 2 starters + 7 zoo + 15 canon = 24, `bank` 60, `fresh`), the generator, `invalid_reasons` |
| `godot/devtools/zoo/motion_replay.gd/.tscn`, `motion_overlay.gd` | the live replay and the overlay |
| `godot/devtools/zoo/motion_sheet.gd`, `motion_eval.gd` | contact sheets (with `overlay=1`), the shard runner |
| `godot/devtools/zoo/zoo.gd` | `course_mod`, steps `jump`, `approach`, `attack`, `dodge`, `guard`, `hurt`, `social`; `wild_specs` (foes), parts granted as `ring_session.gd` does |
| `godot/game/main.gd` | the `--zoo-case=` hook (5 lines, devtools entry only) |
| `tools/loco/motion_eval.py`, `eval_summary.py`, `eval_triage.py`, `eval_audit.py`, `eval_gate.py`, `eval_lock.py`, `eval_sets.py`, `eval_compare.py`, `eval_sample.py`, `eval_protected.txt`, `test_eval_gate.py` | driver (lock, `--quick`, `report`), summary, triage, audit, gate, lock, set split, protected list, gate proof |
| `godot/devtools/tests/test_motion_eval.gd` | bodies, one real case, one planted fault per broken check (18), the timeline fields |

The ruler (the files a fix branch must not touch) is listed in one place, `tools/loco/eval_protected.txt`; touching one gives RULER CHANGED.

## The checks (broken; a case is broken for a check when it shows in at least `MIN_FRAMES` frames)

Unchanged from the first pass: `foot_under` 2 cm, `foot_float` 4 % of the leg (at least 2 cm), `foot_slide` 3 cm in a complete stance, `knee_flip`, `overstretch` 1.02 and 4 cm, `legs_cross` 8 % of the leg, `leg_in_body` 0.6 radii, `body_in_terrain` 2 cm, `accel_spike` (isolated spike over 4 times the local median, floors scaled by hip height), `stalled`, `far_from_core` 0.25 body lengths, `nan`. New (starting values, none tuned to results): `hover` (a legless body whose lowest point is over 8 cm and 15 % of its radius above the ground, or a legged body with no foot down for over 0.45 s while C has it on the ground), `dig_still` (during the dig nothing moves more than 2 % of the hip height, at least 1.5 cm), `dig_no_reach` (the head never comes within 35 % of the hip height of the ground and no foot travels 15 % of the hip height), `face_foe` (40 degrees, inside 12 m, 9 frames), `fight_slide` (a planted foot moves over 3 % of the hip height in a frame within 0.1 s of a C speed change of 1 m/s), `windup_plant` (a foot in swing more than 3 frames into the wind-up). `stalled` is not scored on the stopgo, legacy climb and steps, fight and befriend courses. The plausible checks are as in the first pass plus `cross_tilt` scored against the course's own grade on `climb_side`.

## Not covered (and why) and not verified

- Not covered: swimming (reserved name; C has no swim state), shallow wading, shove (no impulse op), death ragdoll (A213), flight, one-sided legs, the real C per-body climb limit (85 % of C's formula is staged), terrain change by the dig (the zoo world has no dig effect), the bite's mouth and head beat and the foe's authored circling (only Garfio's own C behaviour is there; the harness does not call the action animation), the face-off's 0.1 s velocity change as a scripted event (detected, not staged).
- Not verified: the 15 audit pictures that were undecidable (see the table); thresholds are starting values (the gate's 0.02 plausibility tolerance too); the bank and the invalid-body rule are mine (two shipped creatures would trip the rule); `befriend_approach` records C's own ring (the hero held 10 m, not the 8 m of the brief: not tuned); the fresh set was not re-run on the final commit (the gate's `--with-fresh` needs a baseline taken with `--fresh`; this baseline has none); `eval_sample.py` has only been run with the same build on both sides; one pass on a loaded machine took 2255 s, so wall times vary with the other jobs.
- The legacy `climb` course (ramps no body can climb) is reported apart: 84 cases, 80 broken, plausibility 0.99.
