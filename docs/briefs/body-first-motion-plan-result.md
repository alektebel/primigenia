# Result: body-first-motion plan (Opus, 2026-12-07)

Plan: `docs/plans/body-first-motion.md`. Planning only; no project code, no Godot runs, nothing installed or merged.

## What the plan says
- Today the feet lead: a clock lifts each foot, it lands at "home + velocity × time", and the body is a plane fitted through the feet (`loco_controller.gd` sections 5-8). The last full scorecard (`gallop-after`) still fails crouch 28/28, pivots 25/74 and gallop flight 3/5.
- Body-first: a spring or pendulum body per girdle leads; feet land at each girdle's capture point; the clock keeps the rhythm, and support can make a step early or late.
- C: acceleration and braking scale with size (today a 3 m body loses only 7 %); no pivot while moving. The face-off (`combat.c`) has no acceleration at all and stays crisp unless the owner says otherwise.
- Stages: B1 starts and stops (no C, no data) → C1 inertia in C → B2 capture-point feet → B3 per-girdle bob and roll → B4 loose parts on physics (with the A213 ragdoll) → D1 retune to real animals.
- Data: T0 hand-labelled Muybridge plates and the heron clip (no installs), then T1 SAM 2.1 + SuperAnimal on the GPU (about 5-7 GB of installs, under 2 h of GPU).
- Bite: one card per FIGHT beat, in the order windup, lunge, dodge, punish, lockon, notice, flee_kill, eat, siblings_join.

## Findings that change the brief's assumptions
1. The 2.16 speed multiplier (A164) means a physical body model must run under about 4.7 g to match the steps, while C jumps and falls use real g (owner question 1).
2. The C core barely scales acceleration with size, and almost every creature (r ≤ 3.2 m) can pivot. Most of the "weight" problem is in C, not only in the rig.
3. Fights move bodies through `combat.c` with instant velocity changes, a second root-motion path the brief did not mention.
4. `tools/gaitopt` is merged as tooling (it failed as a method). `anim/physics-body` is unmerged and 304 commits behind; B4 and A213 need it merged or ported.
5. The reference clips have no real quadruped walking: the croc and mantis-shrimp clips are bite and strike footage; the only usable walk is a heron (biped). Muybridge plates fill the gap.
6. The disk is 96 % full (41 GB free).

## Owner questions
In the plan, §6 (five questions).
