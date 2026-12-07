# Plan: body-first movement, then the bite beat by beat (Opus, 2026-12-07)

Brief: `docs/briefs/body-first-motion-plan.md`. Planning only: no project code changed.
**Pillar:** 6, *Your body, your rules*: "Movement looks physically right for any body you build". It also serves pillar 2 (fights are face-offs you read), because the bite reads only if the body carries weight.
**Tracker tests it advances:** M1.2, M2.1, M2.2, M3.2, M4.3 and M6.2 (motion stages M0-M6). New rows proposed in §4.9 and §5.

How to read the tags: **[code]** means I read it in the code or the committed evidence on `claude/v0.1-restore` (or on the named branch). **[inferred]** means my reasoning, not checked by running anything. **[source]** is a paper (list at the end). **(start)** is a starting value I chose; the line says which test checks it. Nothing was run in Godot.

---

## 0. Summary

1. **Today the feet lead and the body follows** [code]. A clock per leg decides when a foot lifts. The foot lands at "home + velocity × time". The body height and tilt are a plane fitted through the feet, capped so the legs reach, then springs add bob, lean and roll. The body has no say in where a foot goes. That is why it reads as "feet set up procedurally": starts, stops, turns and hits have no cause in the body.
2. **The C core gives the body little to react to** [code]. Acceleration and braking barely depend on size (a 3 m body loses 7 %). Creatures up to 3.2 m radius turn on the spot. In a fight, `combat.c` sets velocity directly with no acceleration at all.
3. **The plan:** a simple physical body per girdle (hips, shoulders) leads; each foot lands where its girdle needs support (capture point); the clock keeps the rhythm but support can make a step early or late. Then C gets size-scaled inertia and loses pivoting while moving. Physics only for loose parts and the death ragdoll (A213).
4. **One thing the owner must settle first** (§2.6, question 1): the game moves bodies 2.16 times faster than their size implies (A164). The legs already handle this by running the gait at v / 2.16. For a physical body model this means the body lives under an "effective gravity" of 2.16² × g ≈ 4.7 g, while jumps and falls in C use real g. Either we accept that, or jumps look floaty next to the legs.
5. **Stages:** B1 body leads in starts and stops (no C change, no data needed) → C1 inertia in C → B2 feet from capture point → B3 per-girdle bob and roll → B4 loose parts on physics → D1 retune to real-animal data. Each has 2-3 variants for the owner.
6. **Data trial:** start with no installs (Muybridge plates and our heron clip, footfalls labelled by hand), then the GPU trial with SAM 2 + SuperAnimal if the owner OKs about 5-7 GB of installs. We have no clip of a real quadruped walking.
7. **The bite:** the same method, one beat per card, in this order: wind-up, lunge, dodge, punish, lock-on, notice, flee or kill, eat, siblings join.

---

## 1. Take stock

### 1.1 Branches and briefs

| Item | State | What it gave, what failed and why |
|---|---|---|
| `loco` (brief `loco.md`, G73, web) | merged [code] | The original morphology → gait module (Froude gait choice, duty, stride, spring body). Ported to Godot as `godot/locomotion/`. |
| `tools/loco-score` (brief `loco-score.md`) | merged [code] | The L0 scorecard: `make godot-loco-score`, `tools/loco/compare.py`, targets in `docs/research/loco-reference.json`. Gorilla targets are still eyeballed ("replace with keypoint measurement"). |
| `anim/l1-posture` (brief `l1-posture.md`) | merged [code] | Head level now passes everywhere (head pitch 0 of 28 rows failing in the last full card). Crouch was not fixed (below). |
| `anim/gait-lab` (brief `gait-lab.md`) | merged [code] | three.js lab, 9 port rules in `docs/evidence/loco/gaitlab.md`. |
| `anim/speed-gait` (brief `speed-gait.md`) | merged [code] | C speed by Froude (A39) and the 9 gait-lab rules in Godot (`Gait.froude_mode = true` by default). |
| `loco-run-gait` (brief `run-gait.md`) | merged [code] | Heavy trot, gallop spine arch, metachronal ripple, run mode in the zoo. |
| `tools/gaitopt` (brief `gaitopt-codex.md`) | merged as tooling [code] | **Failed:** MuJoCo + CMA-ES pilot, 6 of 10 bodies fell at every speed. Cause (research doc §1): open-loop tracking with no balance feedback. M2/M3 paused. |
| `anim/physics-body` (A163 lab) | **unmerged**, 3 commits, 304 behind main [code] | Verlet chain bodies over the C root, 5 bodies × 8 scenes. Physics mode: lag at most 0.20 body length (octopus lunge), no foot slide, no ground penetration; the lab's "today" mode sinks the worm 95 cm into a slope. Cost 0.02-0.19 ms per creature per frame in GDScript (`docs/evidence/physics-body/cost.md` on that branch). A213 builds the death ragdoll from it. |

Last full scorecard on main: label `gallop-after`, 2026-11-30 (`docs/evidence/loco/score/gallop-after/summary.md`) [code]. Still failing:
- crouched legs: **28 of 28** rows (leg extension 0.77-0.88, target ≥ 0.9);
- pivot turns or periscope neck: 25 of 74 (hero turn: 43 % of turning time is a pivot, target under 15 %);
- gallop with no flight phase: 3 of 5 (hero and giant airborne 0.00);
- climb posture: 7 of 13; steps stall: 3 of 7; uneven left/right (limp): 5 of 7;
- gorilla posture: hero shoulder/hip 1.08 against 1.35, back slope 3.7° against 22°.

Two weeks of tuning the planner moved head pitch and slip, not crouch, pivots or flight. My reading [inferred]: crouch and missing flight come from the same place. The body height is the *output* of a fit through the feet, capped by reach, so it can never rise to straight legs or leave the ground on its own.

### 1.2 How the Godot rig drives the body today [code]

File: `godot/locomotion/loco_controller.gd` (1,019 lines), called each frame by `godot/game/actors/actor_driver.gd:327` as `controller.step(dt, pos, yaw, vel)`. The pose then goes to `loco_rig_adapter.gd`, and the legs are solved by two-bone IK in `godot/creature/creature_leg_chain.gd`.

- **Root:** `host.position = s.pos`, `host.basis = yaw` (actor_driver:311). The visual root is exactly the interpolated C position. The body may shift only by small balance offsets (`_sx`, `_sz`, at most 0.45 track width or 0.15 body length).
- **Feet first:** each leg has a phase (`theta`) driven by the master cadence = speed / stride. It lifts when its phase enters the swing window (section 5/6). Its target is `p + v·t_mid + rotated home` (line 516), clipped to leg reach. The body is not consulted.
- **Hip and shoulder height and pitch:** section 8 fits a plane (height, fore-aft slope, side slope) by least squares through the foot heights at the hips, then `_cap_fix` lowers it so no stance leg overstretches (inverted-pendulum caps). Springs `_a`, `_b`, `_c` follow the fit.
- **Bob:** spring-mass from half-sine leg forces (section 11), or in froude mode for bouncing gaits the gait-lab rule 6 (hip height from stance progress).
- **Pitch:** fitted slope + spring-mass pitch `_p` + acceleration lean `_lean` (section 12: braking dips the nose, launch leans in, `LAUNCH_K` 0.5).
- **Roll:** fitted side slope + turn bank `atan(v·ω/g)·BANK_K` + gait roll `_gr`, a pulse toward each planted front foot (`GAIT_ROLL` quadruped 0.15 rad).
- **Spine and girdles:** each station yaws toward its leading foot (`girdle_gain` 0.085) and along path curvature; neck and tail are springs.
- **Speed:** the gait reads the physical Froude number from v / M, with M = `LocoGait.game_k` taken live from the world (`stage_world.gd:182`), and `GAME_STRIDE_EXP = 0`, so cadence = M × the physical cadence.

So many body-model pieces exist (pendulum caps, spring bounce, lean, bank), but they all *correct* a body that was fitted to feet that were placed by a clock.

### 1.3 How the C core produces root motion [code]

**Stage walking** (`core/src/steer.c`, called from `walk()` in `core/src/stage_world.c:1411`; tick 0.1 s, `CP_STAGE_DT`; float maths with `+ - * / sqrtf`, no libm trig). Constants in `CP_STAGE_MOTION` (`stage_world.c:1251`), M = `CP_STAGE_GAME_K` = 2.16:

| Quantity | Rule | Value for the starter (r 0.64 m) |
|---|---|---|
| top speeds | v = √(Fr·g·h)·M, h = 0.56 r (A39, A164) | walk 2, run 6, sprint 9 m/s |
| acceleration | `accel / (1 + acc_mass·max(r−0.6, 0))`, accel = 7·M = 15.1 m/s², acc_mass 0.03 | 15.1 m/s²; a 3 m body still 14.1 |
| braking | same with brake = 7·M | same |
| ease | 0.45 of the speed error per tick; a run "burst" ×1.7 cap, ×1.2 ease | about 0.6-0.9 s to full run |
| turn rate | `turn0 = clamp(0.9·√(9.81/r), 0.6, 4.5)` rad/s; yaw accel `1.4·9.81/r` | 3.5 rad/s, 21 rad/s² |
| lateral grip | `11.8·M · clamp(0.7+0.1·legs, 0.8, 1.5) / (1+0.35·max(r−0.6,0))`; yaw rate ≤ grip / v | 28 m/s²; at 6 m/s the turn rate cap (3.5) binds: radius about 1.7 m |
| corner braking | wanted speed × (0.6 + 0.4·cos) | |
| pivot | only bodies r ≤ 3.2 m; target behind (cos < −0.5) and speed ≤ 0.3·jog → speed 0, spin at clamp(1.2·turn0, 3, 7) rad/s | almost every creature can pivot |

Position moves only along the heading (`nx = x + fx·v·dt`): no side slip, no drift. State per creature: `x, z, fx, fz, speed, omega, pivot, grade` (in the snapshot, version 23 on main).

**Face-off** (`core/src/combat.c`, A164). While a fight is locked, `cp_combat_step` moves the fighters (stage_world.c:1782). `fo_move` sets velocity directly each tick: forward = run speed, strafe = an arc at 0.5 × run, hurt retreat 1 m over 4 ticks. **No acceleration and no braking**: a strafe starts and stops within one 0.1 s tick. Turn: lock turn 0.4 rad per tick × √(0.6/r) (4 rad/s), 1.5 rad/s during a wind-up, none during the active and recovery ticks. Bite 3/1/2 ticks, reach 1.8 m, face-off lunge 0.8 m in the active tick, recovery 3; dodge 1/3/2 ticks, 2.2 m dash (`CP_COMBAT_MOVES`, `CP_FACEOFF_MOVES`).

**Gravity:** falls and jumps use g = 9.81 m/s² (`stage_world.c:1293, 1333`).

---

## 2. The body-first design

### 2.1 The idea in one paragraph
Each girdle (hips, shoulders; for many-legged bodies, each station) is a point mass on a leg spring. It follows the C root through a soft link, so it lags a little when the root accelerates, leans when the root brakes or turns, and bobs at the gait's rhythm. Each foot asks one question: where does my girdle need support at touchdown? The answer is the girdle's capture point. The clock still sets the rhythm. A foot may lift early when its girdle is about to fall out of support (a stop step, a recovery step after a hit), or late when it is not needed. The C root stays the truth for gameplay; the visual body never lags it by more than 0.25 body length (the limit the physics-body lab already used).

### 2.2 The body model, per girdle

| Piece | Formula | Source / status |
|---|---|---|
| Walk (duty > 0.5) | inverted pendulum: girdle height y = √(L² − d²), d = horizontal hip-to-stance-foot distance; highest at mid-stance | Cavagna, Heglund & Taylor 1977 [source]; already used as a *cap* today, here it becomes the *target* |
| Walk exaggeration | bob × k_walk, k_walk ∈ {1.0, 1.3} | (start); canon §1 "slightly exaggerated"; checked by `torso_bob_frac` against the gorilla (4 % ± 3) and the owner's pick |
| Run, trot, gallop (duty < 0.5) | spring-mass: lowest at mid-stance; leg stiffness k with k·L/(m·g) about constant across sizes | Blickhan 1989; McMahon & Cheng 1990; Farley, Glasheen & McMahon 1993 [source]. The exact constant: (recall, verify) from Farley 1993; until then (start) = today's bob, checked by `torso_bob_frac` and `airborne_frac` > 0.05 |
| Flight phase | falls out of the spring-mass when duty < 0.5: the girdle is ballistic between stances | Blickhan 1989 [source]; checked by `airborne_frac` (M3.2) |
| Pitch | from the height difference of the two girdles (each has its own phase) plus acceleration lean: tan θ = a·h_com / (g·wheelbase) for braking, 0.5 of that for launch | lean law: today's section 12 [code]; per-girdle phase: Hildebrand gait diagrams [source] |
| Roll | from left/right support of each girdle (the girdle sags toward the swing side) plus turn lean tan φ = v·ω / g | turn lean is plain mechanics; gait roll replaces today's pulse `_gr` |
| Lag to the C root | critically damped spring, ω_link = c·√(g/h) | (start) c ∈ {2, 3, 4}; checked by `lag/L ≤ 0.25` and the owner's pick (B1 variants) |
| Size | all times scale with √(h/g), all angles are the same at equal Froude number | dynamic similarity, Alexander & Jayes 1983 [source] |
| Gait choice | from Froude number: walk below about 0.5, trot/run to 2-3, gallop above | Alexander 1989; Alexander & Jayes 1983 [source]; already in `loco_gait.gd` (A39.4) [code] |
| Duty factor | falls with Froude number (existing ladders) | Alexander & Jayes 1983 [source] [code] |

Important: the model reuses today's gait tables (A39.4), owner styles (A42, A43) and radial modes (A45-A48). It changes what decides the body and the foot targets, not which gait is chosen.

### 2.3 Feet as a consequence

- **Where:** each girdle's capture point x_cp = x + v / ω₀, with ω₀ = √(g/h) (Pratt et al. 2006; the same quantity is Hof's "extrapolated centre of mass", Hof, Gazendam & Sinke 2005) [source]. A foot lands at the capture point plus its home offset plus Raibert's correction: x_foot = x_hip + v·T_stance/2 + k_v·(v − v_target) (Raibert 1986) [source], with k_v (start) ∈ {0, 0.1, 0.2}. In a steady gait this equals today's target, so steady walking does not change [inferred]. In a stop the feet land ahead (a braking step), in a launch behind, in a turn the outside feet go wide, after a hit a foot steps toward the push.
- **When:** the clock proposes the lift-off. A support check can bring it forward when the capture point leaves the girdle's support region by more than a margin (start: 0.15 h), or hold it while the foot is still under load. This is the SIMBICON idea of a fixed cycle plus foot-placement feedback (Yin, Loken & van de Panne 2007) [source], used here kinematically, with no physics simulation.
- **Reach:** a target still clips to leg reach (today's rule). If it cannot be reached, the body drops or the stride shortens (today's rule).

### 2.4 Root motion in the C core (gameplay)

Changes (stage walking only, `steer.c`; the face-off stays as it is unless the owner chooses otherwise, question 3):

1. **Acceleration and braking by size.** a = min(μ·g_eff, a_ref·(r_ref / r)^e). Hill 1950 [source]: muscle force grows with area, mass with volume, so the acceleration of similar animals falls about as 1/L. e (start) ∈ {0 (today), 0.5, 1 (Hill)}. The traction cap μ·g_eff keeps small bodies from absurd values. Top speeds do not change (A39.3, A164.3, A211.13 stay). Checked by `time_to_run_s` by size and the owner's pick.
2. **Turn radius by speed.** Keep the grip law (it already is a lateral acceleration cap, Tan & Wilson 2011 [source]: tight turns are grip-limited). The real change: **no pivot while moving.** Pivot only from a standstill (speed under 0.05 jog), at a yaw rate no faster than the legs can step: ω ≤ (start) 0.6 rad per step × the stepping frequency. Moving creatures that want to turn back slow down and arc. Checked by `pivot_frac` < 0.05 while moving and `pivot_frac_of_turns` < 0.15 (canon §5).
3. **No new state if possible.** Both changes are formulas on the existing state (`speed`, `omega`, `pivot`). r^(−e) for e = 0.5 is `1/sqrtf(r)`; for e = 1 it is `1/r`; both allowed operations.

What it touches [inferred unless marked]:
- **Determinism:** no libm; same tick. Hashes, goldens and every saved replay change once. Regenerate goldens once, with the reason in the commit.
- **Snapshots:** if no field is added, the version stays. If a field is needed (for example a stepping-turn timer), use **snapshot 24** (next free per STATUS) and bump `CP_STAGE_VERSION` (6 on main, 7 on cr1/fl3/fl5).
- **Combat ranges:** the bands are by gap and do not move. Big bodies reach the 5-20 m charge band later and overshoot it more. The A72.2 choice by distance still holds, but charges by giants arrive later. Re-run `tests/test_combat.c`, `tests/test_faceoff.c`, winnability (Garfio alone 45-50 %, with a friend about 75 %, A211 card), `chase_probe.gd`, `feel_test.gd`.
- **AI and paths:** without pivots, pure pursuit with lookahead `1.5 + 0.8·v` m makes wider turns near obstacles. Re-run the six grey-box routes (423 checks), the first-loop e2e on seeds 1, 7, 42, and `test_pack.c` (bodies never overlap).
- **Decisions** (`python3 tools/decisions/check.py impact <id>`, run 2026-12-07) [code]:
  - **A54.5** (accel 7, brake 7, ease 0.45, pivot 3.7 rad/s; 75 citations): replaced in part. Needs a new decision naming A54.5.
  - **A29** (mass slows acceleration and turning; 9 citations) and **A34.2** (size sets the rhythm; 5 citations): finally implemented.
  - **A39.3, A44.1, A164.3, A211.13** (speeds; A39 42 citations, A164 82): unchanged by design.
  - **A164.4, A164.5** (face-off): unchanged unless question 3 says yes.
  - **A163.1** (visual-only physics chain over the root), **A213.2, A213.3** (ragdoll): the physics part of §2.5.
  - **A59, A66** (slope grip in degrees): a different "grip", untouched.

### 2.5 Physics only for loose parts and death
- Loose parts (tail tip, antennae, ears, wattles, dangling tentacles, Globo's tentacles): verlet chains from `anim/physics-body` (`pb_body.gd`), attached to the body-first trunk. Cost from the lab: 0.02-0.06 ms per creature on flat ground [code, that branch].
- Death ragdoll: A213.2, its own task (already queued, "ragdoll first"). This plan only asks that it share the chain code with B4.
- Active ragdoll for big hits: A213.3, later. B2's recovery steps make most hits read without it [inferred].

### 2.6 The speed multiplier problem (needs the owner)
[code] The world runs at M = 2.16: the starter (hip 0.358 m) runs 6 m/s, which is Froude 10 at true size; the legs use v / M, Froude 2.2. [inferred] Using v / M is the same as running the body under g_eff = M²·g ≈ 45.8 m/s² (4.7 g). In that frame the C numbers make physical sense: acceleration 15.1 m/s² is 0.33 g_eff and grip 28 m/s² is 0.6 g_eff. So the body model should use g_eff for its pendulum, spring and capture-point timing, or the bob would be 2.16 times too slow for the steps. The catch: jumps and falls in C use real g, so a jump arc is 4.7 times floatier than the legs' world. Options: (a) accept it (jumps are a game convention); (b) a visual-only "jump gravity" that shortens the visible arc (would no longer match the C position); (c) C jumps use g_eff (gameplay change: jump length and fall damage, A151, A164.8, A29.7, A212.3). Recommendation: **(a) now**, revisit after B3.

### 2.7 Body plans: where it applies

| Body | Applies? | Notes |
|---|---|---|
| Starters (start0, A-D), hero, giant, trotter | yes | quadruped: two girdles, full model |
| Biped (upright, horizontal), heron-like waders | yes | one girdle; pendulum is the classic case; wader head-bob is a separate trait |
| Hexapod, mite, Tejedora (stilt spider) | partly | 3 stations; statically stable at walk, so capture point matters only when running or hit; running insects bounce like a spring-mass (Full & Tu 1991 [source]) |
| Centipede (many legs) | partly | each station a girdle; the wave gait dominates; the capture point barely changes targets at slow speed |
| Low sprawlers (Vinagrón, Aguijón, Saltarroca's wide stance) | partly | sprawled legs vault less (today's `erect` term); bob small; turn lean small |
| Long neck (longneck, Atalaya) | yes for the body; neck and head stay world-goal driven (L1) | |
| Radial (3-fold, 5-arm; A45, A46, A53) | partly | one central girdle; "lead-leg switch" stays; the capture point picks the leading leg |
| Legless, snakes, worms (A49-A52), Tizón (slug), Tragarenas (burrowing worm) | **no** | no support points; use the physics chain (A163 lab) and the authored waves |
| Arponera (sea snail), octopus (A53.2, A55) | **no** | water creatures; pedal or arm modes |
| Globo (floats), Aceitera in flight, wings | **no** | flight code (`loco_wing.gd`); Aceitera walking on land is a biped (yes) |
| Impossible bodies (legs on one side, A34.3) | yes, and it helps | the capture point falls outside the support, so the body limps and leans over its legs for a reason, not a random wobble |

### 2.8 Alternatives

| | Keep the planner and tune it | Motion matching on retargeted data | Body-first (this plan) |
|---|---|---|---|
| Any runtime body | yes | **no**: one skeleton per dataset; retargeting to 6 legs, tripods or legless is unsolved (AnyTop is offline research) | yes, except the "no" rows of §2.7 |
| C owns the root | yes | yes | yes (≤ 0.25 L visual lag) |
| Data needed | none | hours of mocap per skeleton (Truebones Zoo is paid; MANN dog data has licence doubts, research doc D-MANN) | none to start; real-animal data to tune (Part 3) |
| Starts, stops, hits, turns | no cause in the body: the owner's complaint | good, only for the animals in the data | caused by the body |
| Track record here | two weeks: crouch 28/28, pivots 25/74, flight 3/5 still failing | none | builds on existing pieces (pendulum caps, spring bounce, lean) |
| Cost | lowest | medium (a database per creature type) | about today's plus one capture point per girdle [inferred] |
| Verdict | loses: tuning cannot fix a body that is an output of the feet | loses at runtime; **wins as an offline reference**, which Part 3 uses | **chosen** |

Full physics or RL is not an option: the gaitopt pilot failed and A29.1 says no RL.

---

## 3. Real-animal data trial

### 3.1 What we have and what is missing
In `~/Desarrollo/cpore-refs/videos/` (checked with ffprobe and one contact sheet each, 2026-12-07) [code]:
- `spore-gorilla-knucklewalk.mp4` (13 s, 576×1280): the main reference, a Spore creature, not an animal.
- `yt-LBL_zoihdew.mp4` (96 s, 720p): a green heron stalking in a reed bed. **Usable** for a biped walk and head-bob hold and thrust.
- 8 × `croc-*` (14-298 s): the one I sampled (`croc-7KwYILC0yyc`) is bite and death-roll footage with people. Good for the bite (§5). Whether any shows a high walk is not checked.
- `mantis-vGxq2ZEFpKk.mp4` (342 s): a mantis shrimp striking a crab. Bite and strike reference; the crab's side walk is a bonus.
- `yt-9VUfW8-WcC4.mp4`, `spore-yt-QXihyFN0-b8.mp4`: Spore gameplay.
- The rest are UI, landscape and galaxy clips.

**Missing** (side view, fixed camera, steady speed, ideally 60 fps, 10+ strides each):
1. dog walk, trot, gallop; 2. horse walk, trot, canter, gallop; 3. cat walk (stalk, A42.2); 4. elephant walk (heavy body, Atalaya and giant); 5. monitor lizard or tegu walk (sprawlers); 6. crocodile high walk; 7. tarantula or harvestman walk (Tejedora); 8. centipede walk; 9. a real gorilla or chimp knuckle-walk; 10. front or rear views of a dog and a horse walking (roll needs them; side views give only pitch and bob).

**Muybridge's plates** (*Animal Locomotion*, 1887, public domain) cover 1-4 and 9 with a measuring grid behind the animal. That makes them the best first source: no tracking needed, scale is known. The research doc already recommends them.

### 3.2 Tools
- **T0, no installs, no GPU (first):** a small stdlib Python + ffmpeg frame stepper (an HTML page served locally) where a person or agent marks touchdown and lift-off per foot and clicks the hip, shoulder and head points every few frames. It gives footfall timing, duty factor and stride frequency; bob and pitch from the clicked points. Inputs: Muybridge plates (download to `cpore-refs/muybridge/`, never commit), the heron clip, the Spore gorilla. Codex, about 1 day.
- **T1, GPU trial (owner OK needed for every install below):**
  - one venv at `~/Desarrollo/cpore-wt/_agent/animal-venv` (made with `uv`, already installed);
  - **PyTorch with CUDA 12.8 wheels** (the RTX 5060 Laptop is a Blackwell card and needs CUDA 12.8 or newer builds, so PyTorch 2.7 or newer): about 1 GB download, 3-4 GB on disk with the NVIDIA libraries; plus torchvision (small);
  - **SAM 2.1** (`pip install` from github.com/facebookresearch/sam2, built without its CUDA extension): small code; checkpoint `sam2.1_hiera_base_plus` about 0.3 GB (large about 0.9 GB);
  - **DeepLabCut 3 with the model zoo** (`deeplabcut[modelzoo]`, PyTorch engine): about 0.5-1 GB of dependencies; **SuperAnimal-Quadruped** weights (pose model plus detector) about 0.3-0.5 GB, downloaded from Hugging Face on first use;
  - total about **5-7 GB**. The disk has **41 GB free (96 % full)** [code, `df`]. All sizes are estimates: check them first with `pip download --no-deps` and the model pages.
  - Lighter fallback: the same DeepLabCut model on the CPU, on 5-10 s clips only (slow, still needs the installs, no GPU).
- **GPU time** [inferred]: about 20 clips × 15 s × 30 fps ≈ 9,000 frames per pass; SAM 2 base+ and SuperAnimal at 720p should run at roughly 10-20 frames per second on an 8 GB laptop GPU, so 15-30 min per pass and **under 2 h in all**. Run only when the owner says the GPU is free; record the pid.
- Not used: human pose tools (RESOURCES A5), text-to-motion (A6).

### 3.3 What comes out
Per clip and gait, into `docs/research/loco-reference.json` as new `references` entries (for example `dog_trot`, `horse_walk`, `heron_walk`), each metric `{value, tolerance, source}` with the source = clip file name and frame range (the clip itself never enters the repo; raw tracks stay in `cpore-refs/`):
- footfall timing per foot (phase offsets) and duty factor;
- stride frequency and relative stride length (stride / hip height);
- Froude number (needs a hip height in metres: Muybridge's grid gives it; for clips, a species value from the literature, marked as an estimate);
- bob amplitude (% of hip height) for withers and pelvis, pitch amplitude, head nod;
- roll only from front or rear views;
- the gorilla's eyeballed numbers replaced by clicked ones.
The scorecard mapping then compares hero and giant to dog and horse, longneck to horse and elephant, bipeds to the heron, as well as the gorilla.

---

## 4. Stages

Each stage: one visible change, judged in the zoo (`--zoo=<bodies> --course=<course>`) or the arena, with an F10 option to switch variants live (DT-OPT). All visual stages run the full scorecard (`make godot-loco-score`, `compare.py gallop-after <label>`) and must not regress canon §5. Sizes are agent-days.

### 4.1 B1. The body leads in starts and stops (first; no C change, no data)
- **Visible:** on start the body leans into the push and the hind feet push off behind; on stop the body pitches forward, rocks back once, and one or two braking steps land ahead of the shoulders. Big bodies sway longer than small ones.
- **Build:** a per-girdle trunk state (height, fore-aft lag, pitch) linked to the C root by the §2.2 spring; foot targets move to the capture point *only in transients* (|acceleration| above a threshold); new zoo course `startstop` (run, stop, run, sprint, stop).
- **Variants:** link stiffness c = 2 / 3 / 4 (soft, medium, firm).
- **Metrics:** new `brake_steps` (feet landing ahead of the shoulders in the 0.6 s after a stop: target ≥ 1 for quadrupeds), new `lag_frac` (≤ 0.25), `foot_slip_cm` p95 < 3 in the transient window, knee flips 0.
- **Tracker:** new M7.1 (§4.9). **Who:** Sonnet. **Size:** 3-4.

### 4.2 C1. Inertia and turning in C (gameplay; owner gate before merge)
- **Visible:** a giant takes visibly longer to get going and to stop than the starter; nothing spins on the spot while moving; a moving creature that turns back swings round in an arc.
- **Build:** §2.4 items 1-3 in `steer.c` with an Opus-written brief. Goldens once.
- **Variants:** size exponent e = 0 (today) / 0.5 / 1; pivot = today / standstill only. As dev parameters (`world.param`), so the owner switches live.
- **Metrics:** `pivot_frac` < 0.05 while moving, `pivot_frac_of_turns` < 0.15 (hero turn 0.43 today), time to run speed by size (new, reported), plus the gameplay tests in §2.4: winnability bands, chase and flee outcomes, six routes, first-loop e2e, `make test`.
- **Tracker:** M2.1, M2.2, new M7.2. **Who:** Codex (gpt-6.1-sol) or Sonnet (critical code). **Size:** 2 + 2 verification.

### 4.3 B2. Feet from the capture point, always
- **Visible:** in the uturn and figure8 courses the outside feet go wide and the body leans in; a hit in the arena (knockback impulse, or the lab's `hit` scene) shoves the body and a foot steps to catch it; one-sided bodies limp over their legs.
- **Build:** §2.3 for all motion; support check that brings a lift-off forward; new zoo course `shove`.
- **Variants:** Raibert gain k_v = 0 / 0.1 / 0.2; early-step reflex on or off.
- **Metrics:** new `recovery_steps` (1-2 after a shove), feet never cross (existing spacing), `limp_index` ≤ 1.15 on symmetric bodies, slip p95 < 3, knee flips 0.
- **Tracker:** M2.1, M6.2, new M7.3. **Who:** Sonnet. **Size:** 3-4.

### 4.4 B3. Each girdle bobs and rolls on its own
- **Visible:** the walk vaults over straight legs (no crouch); the shoulders roll with each front-foot plant like the gorilla; the hind and front girdles are out of phase, so the back rocks; the gallop leaves the ground.
- **Build:** the §2.2 pendulum and spring-mass become the height *target*; the fitted plane is kept only for terrain slope.
- **Variants:** walk exaggeration k_walk = 1.0 / 1.3; spring stiffness at today's value / at Farley's constant (after D1, or the recalled value marked "verify").
- **Metrics:** `leg_extension` ≥ 0.9 (28/28 failing today), `torso_bob_frac` 4 % ± 3, `torso_roll_deg` 7 ± 3, `roll_plant_lag` 0 ± 0.15, `airborne_frac` > 0.05 in gallop (hero and giant 0.00 today).
- **Tracker:** M1.2, M3.2. **Who:** Sonnet. **Size:** 3.

### 4.5 B4. Loose parts on physics
- **Visible:** tails, antennae, ears and tentacles swing, sag and settle after a stop or a hit.
- **Build:** the lab's verlet chains on the B1-B3 trunk; shared with the A213 ragdoll task (do after or with it; requires merging or porting `anim/physics-body`).
- **Variants:** chain stiffness 3 levels.
- **Metrics:** penetration 0, jitter (lab metric) not above today, cost ≤ 0.06 ms per creature, M6.3 (30 creatures at 30 fps) holds.
- **Tracker:** new M7.4. **Who:** Sonnet. **Size:** 2.

### 4.6 D1. Retune to real animals (after Part 3)
- **Visible:** side by side with the dog, horse and heron, the timing and bob match.
- **Build:** T0, then T1 if OK'd; new reference entries; refit the B2/B3 constants.
- **Variants:** today's constants / fitted constants.
- **Metrics:** the new reference targets in the scorecard.
- **Tracker:** new M8.1. **Who:** Codex (tools, analysis), Sonnet (refit). **Size:** T0 1, T1 1-2 plus GPU time, refit 1.

### 4.7 Optional later: face-off inertia (only if question 3 says yes)
Give `combat.c` strafes and approaches the same acceleration caps. It changes dodge reach, band timing and the A211 winnability numbers, so it needs its own brief and a balance pass.

### 4.8 Order and limits
B1 → C1 → B2 → B3 → B4 (with A213), D1 when the data exists. B1 and C1 can overlap (B1 reacts to whatever C gives). That makes at most two Claude implementation agents at once. Per the WIP rule (STATUS: 7 finished branches wait to merge), **B1 should start only after some of those merge.**

### 4.9 New tracker rows proposed

| Id | Title | How | Pass if |
|---|---|---|---|
| M7.1 | Starts and stops have weight | zoo `--course=startstop`, hero, giant, mite; F10 variants | The body leans into a start and rocks once on a stop; a foot lands in front on each stop; the giant sways longest |
| M7.2 | Big is slow to start, small darts | island: run and stop next to a giant | The giant takes visibly longer to reach speed and to stop; nothing spins in place while moving |
| M7.3 | A shove is caught by a step | arena, knock a creature sideways | The body tilts and a foot steps toward the push; no sliding |
| M7.4 | Loose parts swing | zoo, bodies with tails and antennae, stop and hit | Parts lag, sag and settle; never through the ground |
| M8.1 | Timing matches real animals | side-by-side page: dog, horse, heron vs ours | You cannot tell the footfall rhythm apart |

---

## 5. The beat method for the bite

**The method:** one beat, one card. Build the rule in grey-box first (capsules, no art), so the owner judges timing and space only. Then the look (animation, juice from A213). Give 2-3 variants. When the owner marks it Y, lock it in the register (a decision rule with its numbers and a check) and freeze it: later beats may not change it without naming the rule they replace. Do not open a beat until the one before is locked.

**Where:** the loop lab (K) already lists the 9 FIGHT beats with read / didn't-read marks (`godot/devtools/arena/arena_checks.gd`) [code]. The rule cards on `devtools/rule-cards` (`data/rule-cards/cards.json`, 35 cards, unmerged, 4 commits ahead) have the fields `rule, text, stage, look_for, state, probe, expect, evidence, says` [code, that branch]. Each beat card adds two fields: `beat` (the arena_checks id) and `variants`. The probe is the number the arena measures live.

**Link to movement:** the wind-up crouch, the lunge lean and the recovery stagger are the B1 trunk and the B2 catch step. So the bite's look waits for B1-B2; its grey-box rules do not.

**Build order and what each card states** (numbers from `combat.c`/`combat.h` [code] unless marked):

| # | Beat | Why this order | The card must state |
|---|---|---|---|
| 1 | **windup** | the tell is the heart of a face-off you read (pillar 2) | rule A164.5 + A71.1: 3 ticks (300 ms) before the bite; turn 1.5 rad/s during it; readable pose within min(100 ms, 0.4 W) (AN-T2, action-anims plan); probe `windup_ms` = 300 and `tell_ms` ≥ 200; variants: crouch / draw-back / both |
| 2 | **lunge** | the commit the tell promised | 1 active tick, 0.8 m face-off lunge, reach 1.8 m, no turning in active and recovery; where the hit lands (gap at the active tick); probe `lunge_m` = 0.8; variants: straight / slight arc / A64 neck whip on top |
| 3 | **dodge** | the answer to 1-2 | A62.1 universal key; 1/3/2 ticks, 2.2 m dash, evade flag while active; Q/E side, S+Q/E back; probe `dodge_m` = 2.2 and "a bite in the evade window misses"; variants: hop / roll / skid |
| 4 | **punish** | the reward for 3 | recovery 3 face-off ticks; a hit in recovery flinches and staggers (stagger ticks from the move table); probe `punish_window_ms` = 300; variants: stagger length 2 / 3 / 4 ticks |
| 5 | **lockon** | the frame of 1-4 (already live, A164.2) | camera behind on the foe line; bands: grapple 0.5 m, strike 1.1 × reach, circle to 6 m; strafe at 0.5 × run; lock breaks above 24 m for 10 ticks; probe the band at each step; variants: camera height or offset |
| 6 | **notice** | the entry | the scout lifts its head and turns (A156.7 telegraphed sidestep then lunge for the raider); the hearing/sight range that triggers it (from `senses.c`, to be read when the card is written); variants: head-up only / head-up + call |
| 7 | **flee_kill** | the exit | under 30 % hp it runs, head up, tail out (arena text); flee is `CB_V_FLEE`, sprint until 14 m gap or 50 ticks; timid species leave the pack at 50 %; variants: threshold 25 / 30 / 40 % (start) |
| 8 | **eat** | the reward | F on the carcass; mouth must touch the food (M5.1); carcass DNA 6 × tier (A207 / GL-0); variants: tear-and-lift / gulp |
| 9 | **siblings_join** | the pack (pillar 3) | siblings join about 3 s after your first bite (arena text); up to 3 friends (A211.1); probe `join_s`; variants: 2 / 3 / 4 s (start) |

Each card also lists what stays frozen while it is open (every locked beat before it) and the tests that guard its numbers (`tests/test_faceoff.c`, `tests/test_combat.c`). Befriending follows the same way later; not planned here.

Proposed tracker rows: **BITE-1 … BITE-9**, one per beat above, "how" = `--arena=fight`, K checklist, Tab through the cards; "pass if" = the beat reads and the probe shows the expected number.

---

## 6. Questions only the owner can answer

1. **Speed and gravity (§2.6):** the body model will run under "game gravity" (about 4.7 g, from the 2.16 speed multiplier) so the bob matches the steps, while jumps and falls keep real gravity and look floatier. Accept that for now? *(recommended: yes)*
2. **C inertia (C1):** may big creatures really start and stop slower and lose the pivot while moving? This changes chases, charges and the route tests, and replaces part of A54.5. *(recommended: yes, judged with the live variants before merge)*
3. **Face-off:** keep fights crisp (instant strafes in C, only the visual body lags), or give the face-off inertia too (§4.7, needs a balance pass)? *(recommended: keep it crisp for now)*
4. **Data trial installs:** OK to install PyTorch (CUDA 12.8), SAM 2.1 and DeepLabCut with SuperAnimal (about 5-7 GB, 41 GB free) and use the GPU for under 2 h when you say it is free? And OK to download Muybridge plates and a few side-view animal clips (§3.1 list) into `cpore-refs/`? *(recommended: yes to the downloads now, the installs after B1)*
5. **Start B1 now or after merges?** Seven finished branches wait to merge, which blocks new tasks under the WIP rule. *(recommended: merge first, then B1)*

---

## Sources
- Alexander, R. McN. (1989). Optimization and gaits in the locomotion of vertebrates. *Physiological Reviews* 69:1199-1227.
- Alexander, R. McN. & Jayes, A. S. (1983). A dynamic similarity hypothesis for the gaits of quadrupedal mammals. *J. Zool.* 201:135-152.
- Blickhan, R. (1989). The spring-mass model for running and hopping. *J. Biomech.* 22:1217-1227.
- Cavagna, G. A., Heglund, N. C. & Taylor, C. R. (1977). Mechanical work in terrestrial locomotion: two basic mechanisms for minimizing energy expenditure. *Am. J. Physiol.* 233:R243-R261.
- Farley, C. T., Glasheen, J. & McMahon, T. A. (1993). Running springs: speed and animal size. *J. Exp. Biol.* 185:71-86.
- Full, R. J. & Tu, M. S. (1991). Mechanics of a rapid running insect: two-, four- and six-legged locomotion. *J. Exp. Biol.* 156:215-231.
- Hill, A. V. (1950). The dimensions of animals and their muscular dynamics. *Science Progress* 38:209-230.
- Hildebrand, M. (1965). Symmetrical gaits of horses. *Science* 150:701-708.
- Hof, A. L., Gazendam, M. G. J. & Sinke, W. E. (2005). The condition for dynamic stability. *J. Biomech.* 38:1-8.
- McMahon, T. A. & Cheng, G. C. (1990). The mechanics of running: how does stiffness couple with speed? *J. Biomech.* 23 (Suppl. 1):65-78.
- Pratt, J., Carff, J., Drakunov, S. & Goswami, A. (2006). Capture point: a step toward humanoid push recovery. *IEEE-RAS Humanoids*.
- Raibert, M. H. (1986). *Legged Robots That Balance*. MIT Press.
- Tan, H. & Wilson, A. M. (2011). Grip and limb force limits to turning performance in competition horses. *Proc. R. Soc. B* 278:2105-2111.
- Yin, K., Loken, K. & van de Panne, M. (2007). SIMBICON: simple biped locomotion control. *ACM SIGGRAPH*.
- Muybridge, E. (1887). *Animal Locomotion*. Public domain.
- Further sources for the existing rules: `docs/research/procedural-locomotion.md` §6.
