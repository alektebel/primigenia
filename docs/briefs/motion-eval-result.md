# movement-eval: result (second pass)

Branch `tools/motion-eval` (worktree `/home/diego/Desarrollo/cpore-wt/motion-eval`), brief `docs/briefs/motion-eval.md`, tracker test **M9.1**. Devtools and tools only: nothing under `core/`, no change to game behaviour. **Not merged, not owner-Passed.**

Owner name: **movement-eval** (the old `godot-motion-eval` targets stay as aliases; internal file names keep `motion_`). The owner's scope (2026-12-07): the last creature movement was already pretty good; the eval exists to unlock the core loop (attacking, befriending), so its first job is a **regression guard** for the creatures the player meets, and a guard for movement during fights and befriending. Every table leads with set (a): the starters + the 15 canon creatures. (b) is the 7 zoo bodies, (c) the random bank.

Run it: `make movement-eval` (fixed + bank, headless, `MEVAL_SHARDS` 6), `make movement-eval-full` (adds fresh bodies and the sheets), `make movement-eval-quick` (13 bodies x every course, for iterating on one fix), `make movement-eval-gate` (the gate, below), `make movement-eval-gate-test` (its proof).

@@NUMBERS@@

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

## What was built

| File | What |
|---|---|
| `godot/devtools/zoo/motion_bodies.gd` | the three sets (`fixed` 7 zoo + 15 canon = 22, `bank` 60 from `BANK_SEED0 + 7919 k`, `fresh` from a seed), the seeded generator (leg pairs 0-4, leg length, body length, neck, tail, heavy head, arms, wings, lopsided), `validate()` = the creator's validator |
| `godot/devtools/zoo/motion_courses.gd` | the terrain courses (flat, stopgo, slopes, cross slope, rough, drop, jump); pure functions of x, z |
| `godot/devtools/zoo/motion_eval_core.gd` | one body x one course: the L0 metrics (same sampler as `loco_score_core.gd`) + 12 broken checks + the plausible checks; `evaluate()` is a pure function of the samples |
| `godot/devtools/zoo/motion_eval.gd` | a shard runner (one JSON line per case) |
| `godot/devtools/zoo/motion_sheet.gd` | contact sheets (software GL, same drive loop as the eval) |
| `tools/loco/motion_eval.py` | driver: shards (pids recorded), merge, summary, sheets; `case <body> <course>` replays one case |
| `tools/loco/eval_summary.py`, `eval_compare.py`, `eval_sample.py` | summary.md; compare two runs; owner blind sample |
| `godot/devtools/tests/test_motion_eval.gd` | in the devtools suite: bodies, a real case, one planted fault per broken check |
| `zoo.gd`, `zoo_genomes.gd` | small devtools edits: `course_mod` (swap the course module), a `jump` step, `INFO` as a static var so generated bodies can be registered |

Make targets: `make godot-motion-eval` (fixed + bank, headless), `make godot-motion-eval-full` (adds `MEVAL_FRESH=<seed>:<n>` and the sheets). Not part of `make test`. The label defaults to the short hash; the baseline is `baseline-1b20465e`.

## The checks

**Broken (target 0; a case is broken for a check when it shows in at least `MIN_FRAMES` frames).** Thresholds are starting values unless a source is named; none was changed after seeing which bodies fail.

| Check | Rule |
|---|---|
| `foot_under` | sole or knee more than 2 cm under the ground |
| `foot_float` | stance foot more than 4 % of its leg length (at least 2 cm) over the ground |
| `foot_slide` | a complete stance whose foot wanders more than 3 cm from its mid-stance spot (brief; MOTION.md section 5 has p95 < 3 cm) |
| `knee_flip` | the L0 knee-bend test in stance |
| `overstretch` | hip to ankle over 1.02 of the leg length and more than 4 cm longer (4 cm = `REACH_MARGIN` of `loco_rig_adapter.gd`, the slack of the rig's own geometry) |
| `legs_cross` | a foot more than 8 % of the leg length across the midline |
| `leg_in_body` | a foot or knee within 0.6 of the local body radius of the spine (radii by arc length) |
| `body_in_terrain` | a spine centre more than 2 cm under the ground |
| `accel_spike` | an isolated spike of the second difference of the visual root, or of a swing foot: over a floor scaled by hip height (body 6 % of hip height per frame squared, floor 3 g; foot 12 %, floor 100 m/s2) and over 4 times the median of the 25 frames around it |
| `stalled` | the L0 stuck fraction over 25 %, or a movement course where the body moves in fewer than 25 % of the frames (an order C refuses counts); `stopgo`, `climb`, `steps` may idle |
| `far_from_core` | the visual root more than 0.25 body lengths from the core position (A215.3) |
| `nan` | any non-finite sample |

**Plausible (0 to 1, each with its source in `cases.json`).** `gait_froude` (duty factor against Fr; Alexander 2003: walk to run at Fr 0.5, duty 0.5), `stride_scaling` (stride / hip height = 2.3 Fr^0.3; Alexander and Jayes 1983), `flight_gallop` (airborne over 0.05 above Fr 2.5 for 2 to 4 legs, none in a walk; MOTION.md section 5), `com_support` (volume-weighted spine centre inside the stance polygon in a walk of 4 or more legs; McGhee and Frank 1968), `bob_roll` (bands around the gorilla reference of `loco-reference.json`; starting values), `turn_lean` (tan(theta) = v w / g; the sign convention is validated: no body leans outward), `slope_tilt` and `cross_tilt` (body follows the ground; starting bands), `jump_beats` (crouch, arc, landing deeper than the stride's own dip; starting bars, `loco_jump.gd` constants as the intent). **Set level** (in `summary.md`): start and stop time grow with hip height (rank correlation), no extra crouch on a slope (leg extension within 0.05 of flat). Taste is not scored.

## Baseline (`docs/evidence/loco/movement-eval/baseline-1b20465e/`)

82 bodies (22 fixed + 60 bank) x 15 courses = **1230 cases**, run on the code of commit `1b20465e` (devtools only: the game is main's).

- Cases with at least one broken check: **968 of 1230 (79 %)**; 3737 broken-check instances.
- By check (cases broken): foot_float 660, foot_slide 621, accel_spike 727, leg_in_body 529, legs_cross 345, foot_under 326, knee_flip 276, overstretch 96, far_from_core 81, body_in_terrain 76, stalled 0, nan 0.
- Mean plausibility by course: walk 0.43, gallop 0.50, turn 0.28, climb 0.99, flat_walk 0.44, flat_trot 0.54, flat_run 0.53, slope_up 1.00, slope_down 0.98, cross_slope 0.95, rough 0.54, drop 0.07 (19 scored), jump 0.82; steps and stopgo score at set level only. Overall 0.666.
- Weakest plausible checks: `stride_scaling` 0.25 (strides are about half of Alexander's at the speeds the C world gives), `turn_lean` 0.28 (the body leans 2 to 5 degrees where v w / g asks for 17 to 20), `gait_froude` 0.38 (duty factors do not move with Fr), `com_support` 0.62. Strongest: slope and cross-slope tilt, bob and roll.
- Set level: stop and start time grow with hip height (rho +0.71); 199 of 219 (body, slope) pairs keep their leg extension on a slope.
- Honest caveat on the 79 %: the detectors are quiet on a calm walk (`flat_walk`: 5 to 8 bodies of 82 per check) and loud on trot, run, jump, stop-go and slopes, as expected of a procedural rig; the legacy `climb` course includes ramps steeper than any body can climb, so its counts are inflated by design.

## Proofs

- **Determinism:** two runs of the same commit (3 shards and 2 shards) wrote byte-identical `cases.json` (md5 `28ca611bc030b383111eaf1c86b02ffe`); `eval_compare.py` between them reports 0 newly broken, 0 fixed, all deltas +0. Nothing was rounded or excluded; wall time and commit are in `run.json`, outside `cases.json`.
- **Planted faults:** `test_motion_eval.gd` (devtools suite) breaks a real recorded run by hand, once per check, and asserts the check fires and adds frames over the clean run.
- **Wall time:** `make godot-motion-eval` = 396 s with 3 shards (6.6 min, under the 10 min aim), 535 s with 2 shards; 1230 cases at about 0.8 s of one core each. `make godot-motion-eval-full` (adds 20 fresh bodies = 300 more cases and the 10 sheets): 1530 cases in 494 s plus the sheets, 8 min 39 s in all (3 shards, niced, while another agent was also running the zoo). Not run under `make test`.

## Not verified

- The broken detectors are proven to fire on planted faults, but false positives were checked only by looking at three sheets (they show real faults: a limb flying off a body, a neck curled round, legs pointing up). The two noisiest checks, `foot_float` and `foot_slide`, depend on the controller's contact flags; a foot flagged in stance but still arriving is counted.
- Thresholds are starting values (the sources are in the table); `gait_froude`'s duty line (0.5 at Fr 0.5, falling 0.12 per doubling) is my fit through Alexander's anchors.
- The `bank` set was designed by me; the generator does not reach every body the creator can make (no radial plans, no one-sided legs).
- The owner sample (`eval_sample.py`) was run end to end with the same build on both sides (2 cases, 16 s: the frames came out identical, key.json written); it was not run against two different builds, which does not exist yet. To compare two builds the older one needs this branch's `motion_*.gd`, `zoo.gd` and `zoo_genomes.gd` copied in.
- A first look at the fresh set (seed 77000, 20 bodies, a test run, not committed): 88 % of its cases are broken against 84 % for the bank and 60 to 70 % for the fixed bodies, mean plausibility 0.69 against 0.67: no sign that the bank was tuned to, as nothing has been tuned.
- In the sheets, legless bodies hover over the ground by a hand's breadth (shadow gap); not a check yet (`BELLY_GAP` is 3 cm in the rig, the visible gap looks larger).
- Software GL prints a shader error for the creature skin material (pre-existing, `creature_materials.gd`); the sheets render without that detail.
