# A worm or a snake in the alpha (addendum to species-variety.md)

Owner, 2026-12-21: "can we have some worm or snake in alpha?" Read against main `claude/v0.1-restore` at 3cd235cd (A248 recorded). Plan first, then the brief for test SP-2 (section 6). Planner's work: no code was run, and each line cites the code it rests on.

## 1. What exists

**Decision A52** (owner 2026-11-22, `web/gaitlab/styles3.html`). All variants are acceptable. Proposed defaults:
- the slug moves by direct pedal waves (normal) and loping (fast);
- the eel on land uses the wide S (normal), the narrow fast S (fast) and coil-and-jump as a burst move;
- the two-legged snake uses "legs assist": the legs plant at the bend apexes.

These live only in the HTML lab.

**What the `legless` class does today.** A body with no legs is classed `legless` in `loco_morphology.gd:277` and gets the gait `slither` (`loco_gait.gd:40`). In `loco_controller.gd`:

| Question | What the code does |
|---|---|
| Does it travel by a body wave, or slide? | **It slides, with a wave drawn on top.** The root moves along the C path like any body (a rigid slide). Step 16 (l. 874) adds a travelling side-to-side wave for the rig: 1.5 waves along the body. Its amplitude is `0.09 × body_length × min(1, speed / (0.25·√(g·L)))`, about 9 % of the length at full speed and 0 at rest. The wave is larger toward the tail (`0.4 + 0.6·(1−u)`). It moves backward at about 1.1 × ground speed (`_wave_phase += speed/λ·1.1`). This is close to real lateral undulation, but the wave is a pattern laid on the body, not computed from the path: the body does not push off anything. |
| Does the spine bend along the path when turning? | **No.** Bending along the turn is done per leg station (`yw += kappa·(st.z − com.z)`, l. 795). A legless body has no stations, so `_yaw_at` returns 0 (l. 937). A turning snake is a straight wave pivoting about its middle "like a door"; only neck and tail yaw follow the turn rate (l. 872). |
| Does the belly touch the ground on slopes? | **No, it rests on one plane.** Height is the mean of 5 ground samples along the body (l. 602–607). Pitch comes from the slope plane of the whole body, with no lean and no bank (BANK_K = 0, lean 0). Over a crest or a ditch the middle floats or sinks. `belly_drop` (`loco_rig_adapter.gd:43`) only corrects the tube's ellipse. The motion eval names this H5 "legless bodies have no ground model": `hover` on all five legless canon creatures, 194/216 broken cases (`docs/briefs/motion-eval-result.md:33`). |
| How is the head carried? | **The head is left at its rest carriage.** Head stabilisation is skipped when there are no legs (`loco_rig_adapter.gd:249`, "a slug's head rests on the ground"). The head bobs with the wave and does not hold level. |
| Speed | Proposal only (`plan_k` 0.22, no Froude cap). Wild speed comes from the C table anyway. |

**What in A52 is NOT implemented:**
- the pedal wave and loping (slug);
- wide versus narrow S by speed: only the amplitude scales, the wave count is fixed at 1.5;
- coil-and-jump;
- legs assist;
- sidewinding, concertina and rectilinear (straight-line creeping) movement;
- bending along the path;
- per-segment ground contact;
- a coiled resting pose.

The `wave_offset` test (`locomotion/test/run_tests.gd:572`) checks only that a wave exists.

**Other systems:**
- **Builder.** `creature.gd` builds a spine Skeleton3D (`spine_NN`, tail to head) with or without legs. `hatch_anim.gd:745` returns early for zero legs, and `belly_drop` exists, so a zero-leg body builds and draws. Five canon bodies already have no legs.
- **Materials.** These are the skin of the tube, and nothing in them depends on legs.
- **Actions.** `action_body_map.gd:213` gives the cap `legless`. With it, a lunge is capped at 12 % of the length, a sideways move at 10 %, and pitch is clamped to roughly ±0.1 m at the ends while roll is free (`action_solver.gd:42`). So a bite is a short forward jab of the front of the tube; eating is a nod. Singing and befriending use neck and root channels only, so they play as a sway. The actions test checks a legless Babosa seed for the caps `legless`, `jaw`, `plates` and no `arms` (`actions/test/run_tests.gd:274`). None of this has been judged by eye.
- **Nest editor and starter.** A244 gives the starter "one pair of default legs". I found no code that refuses a zero-leg body in `studio/model.gd`; its refusals are about budget and vertebra spacing. I did not prove that removing every leg is allowed. Before the player can make a legless body, someone has to read `model.gd` remove-part and run it. That question is outside the alpha recommendation below.
- **Sim.** `cp_stage_grip_grade(profile, legs)` uses the leg count. For look-only wild species the legs come from the species table, so drawing no legs changes nothing in C.

## 2. Length against the 0.6 m disc

Every wild animal is a 0.6 m-radius disc in C (`radius_cm` 0). A snake wants to be 2–3 m.

| Option | What breaks | Verdict |
|---|---|---|
| Short thick worm or caecilian, ≤ 1.4 m | Nothing. It reads as a worm, not a snake. | Fine for a worm. |
| Snake drawn longer than its disc, tail look-only | Bites and hits register only on the front disc. Other creatures and the player walk through the tail. Paths squeeze through gaps the tail then crosses rocks in. The camera can clip the tail. The motion eval's `far_from_core` would flag it. | Acceptable for a sim species if the tail **follows the head's path** (then it lies where the body already passed and rarely enters rock). Not with the current rigid wave. |
| Coiled at rest within the disc, stretches when moving | Needs a coil pose, which does not exist. Moving, it has the same problems as the previous row. | Good as a resting pose; it doesn't solve length. |
| Sim change (capsule or segment-chain collision) | Touches `core/` collision, nav and every hash. | Not before the alpha. |

**Recommendation.** No sim entity in the alpha, so the cap doesn't apply: an ambient snake can be 2 m. For a sim snake after the alpha: a disc on the head end, a coiled rest pose within the disc, and a tail that follows the path as look-only. Accept that the tail can be walked through.

## 3. Where it goes in the alpha

- **(a) Repurpose an unused species and not spawn it.** The player never sees it, so it does nothing for the alpha. No.
- **(b) Make one of the four alpha species legless, look-only.** **None fits.** A248 just gave each one a defining body:
  - Rondo: a barrel on stumps.
  - Zanco: the first biped.
  - Espinodo: a flat sprawler with pincers. Its sim role is to scurry in a group and raid the nest; a snake egg-thief reads well, but it would undo the sprawler and the pincers the owner approved today.
  - Garfio: its body feeds the sim (`grip_legs` from 2 `pata` parts), so it can't lose its legs without moving the hash.
- **(c) Ambient, no sim entity.** A snake basks on a warm rock, lifts its head as you come near, and pours into a crevice. Worms surface from the soil after you dig or in the rain. It is cheap and charming and touches no rules. **Yes, for the alpha.** This follows A248.5, which put the octopus in the same lane.
- **(d) New sim species after the alpha, with a re-baseline.** Best role: **ambusher in the grass.** It lies coiled and invisible until you step within ~3 m, then strikes once and flees. It gives the meadow a reason to be watched. Egg thief overlaps Espinodo's raid; a burrower needs a burrow mechanic (`excavadora` and dig exist for the player, not for wild AI). **Right after the alpha.** This is A248.4: bolder changes the sim reads wait until after the alpha, one at a time, each with a re-baseline.

**What changes in the ambient version.** It doesn't use `loco_controller` at all. The script drives the spine bones directly with **follow-the-leader**: it records the head's path, and each bone takes the position and heading of the path at its arc distance behind the head and samples the ground under itself. Real lateral undulation looks like this: every point of the body passes through the same track. It also fixes the three gaps of section 1 for this one animal: bending along the path, a belly on the ground per bone, and a level head. All of it stays in one new file; `locomotion/` is untouched, so the motion-eval baseline holds. If it works, the same follow-the-leader becomes the plan for the H5 fix and the sim snake in (d).

## 4. Two concepts (original, from real animals)

**Snake: Sesgo (working name; Spanish "slant").** *A desert snake that moves sideways, leaving ladder marks in the dust.* Basis: sidewinding vipers (horned adders, sidewinders) for the gait, and the hognose snake for the bluff (hood, then playing dead).
- **Body.** 14–16 nodes along z, about 2.0 m with no sim cap (ambient). Radius .05 at the neck, .09 at mid-body and .012 at the tip, with a long taper over the last 35 %. The head is a flattened wedge wider than the neck (head node r .075, neck node r .045): that narrow-neck, wide-head spade is the viper read.
- **Mouth.** No mammal skull. A small `fauces` or the default mouth, scaled down. For the strike the jaw opens wide (a gape, not a lunge). If the mouth looks can't gape, leave it closed and have it hiss with its mouth shut.
- **Eyes.** One `ojo` per side, set high on the wedge, with a vertical-slit pupil (`pupil` field). Horn-like scales above the eyes: two tiny `pua` at t .97, ang ±.6, size .3.
- **Palette.** Sand and ochre with a row of darker saddles down the back (skin bands). The belly is pale cream, shown when it rears.
- **Movement.**
  - Default: lateral undulation (wide S).
  - On the sunny rock: a loose coil, head raised and flicking its tongue (a `tongue_spring` flick if it reads; otherwise none).
  - Alarmed: it rears the front third, flattens its neck and hisses. If you keep coming, it pours off the rock in a narrow fast S into a crevice.
  - Stretch goal: sidewinding on open sand.
  - Cut: playing dead (rolling belly-up). It's charming but a second behaviour.
- **What makes it unmistakable at game distance.**
  - At rest, a coil with a raised head: no other cast member has a coil.
  - The S silhouette moving.
  - The spade head on a thin neck.

**Worm: Anillado (working name; "ringed").** *A blind, ringed digger that rises out of the soil to taste the air and pulls back like a spring.* Basis: caecilians (blind ringed amphibians with a sensory tentacle by the nose and a hard bullet head), and the earthworm's peristalsis.
- **Body.** 10 nodes, 0.9–1.1 m, almost uniform radius .06–.07, a blunt rounded tail and a bullet head (head node r .055 with the tip node pulled to a point). This version fits the sim disc, should it ever become a sim species.
- **Mouth.** An underslung slit: no visible mouth part, or the smallest default mouth turned down.
- **Eyes.** Pin eyes under the skin: `ojo` size .2, dark, sunk. Two `antena` at t .99, size .25 as the tentacles.
- **Palette.** Slate blue-grey with pale rings every ~4 cm (skin bands), and a pink-lilac head tip.
- **Movement.** Peristaltic: rings swell and thin as a wave runs head to tail, and the body creeps straight along. It surfaces head-first: half the body rises like a periscope, sways, tastes the air, then withdraws fast.
- **What makes it unmistakable at game distance.**
  - The vertical rise out of the ground.
  - The rings.
  - No legs, no head shape.

## 5. Recommendation and order

1. **Alpha: an ambient Sesgo snake (c) on a warm rock** near the first route. Brief SP-2 below. 2–3 agent-days. It comes after stage 1 and is in the alpha only if ready (same rule as the octopus). It needs no hash change.
2. **Optional in the same branch, cut first: ambient Anillado worms** that surface at 2–3 spots of soft ground. +1 agent-day. They reuse the same spine driver, with no travel.
3. **After the alpha: Sesgo as a sim ambusher in the grass (d).** It needs a C species row, the coiled rest pose, a follow-the-leader tail and a re-baseline. Same lane as A248.4, one at a time. About 6–8 agent-days.
4. **After that: the H5 fix for every legless body.** Port the ambient follow-the-leader into `loco_controller` for `legless`: path bending, per-bone ground contact, a level head. Starter bodies with no legs (the editor rule) are asked about then.

**Note on the cast.** Today's Babosa (`godot/game/data/babosa.json`) has 2 `pata` parts (4 legs), and A248's plan gives it ten stubby legs, so after stage 1 no bilateral cast member is legless. The ambient snake fills that gap in the alpha. The sim ambusher (d) fills it in the game proper.

## 6. Brief: SP-2 ambient serpent (for a Sonnet 5.5 agent)

**Test advanced:** SP-2 "A snake lives in the valley". In the greybox first loop, on the route from the nest, the owner finds a snake basking on a rock. It rears and hisses as they approach, then slides into a crevice. It moves like a snake: every part of the body follows the same track, the belly stays on the ground, and the head stays level. The owner confirms from video and in game.
**Pillar:** the world is alive and worth looking at (`docs/VISION.md`); no sim rules.
**Decision:** A248 (cast variety); owner 2026-12-21 "can we have some worm or snake in alpha?". Concept in `docs/plans/species-variety.md` addendum (copy section 4 of this file there).
**Worktree and branch:** `/home/diego/Desarrollo/cpore-wt/serpent-ambient`, branch `art/serpent-ambient` from `claude/v0.1-restore`. Work only there.
**Model:** Sonnet 5.5. Code is GDScript in `godot/game/island/` and data in `godot/game/data/`; nothing in `core/`.

### Files
- **New `godot/game/data/sesgo.json`:** the body from section 4. Schema `cpore.creature/5`, no legs, `name` "Sesgo". Look only.
- **New `godot/game/island/ambient_serpent.gd`:** spawner and behaviour. Precedent: `radial_fauna.gd` (visual only, no C entities) and the octopus's `pond_fauna.gd` (OCT-1). If both land, use one pattern.
- **`godot/game/island/island.gd`:** add the node next to the radial fauna block (l. 532). **Note:** radial fauna is off when `first_loop` and island `greybox`. The serpent must be **on** there, behind its own setting `Game.settings.ambient_serpent` (default true). Do not change the radial-fauna condition.
- **New `godot/game/tests/test_ambient_serpent.gd`:** unit test (see Tests).
- **`docs/lore/fauna/sesgo.md`:** lore draft in the house style of the other fauna notes, marked draft.
- **Optional, cut first:** `godot/game/data/anillado.json` plus a worm mode in the same script.

### Work
1. **Place it.** Pick one rock or raised flat spot 15–40 m from the nest, beside the first route toward the Rondo meadow. Read it from the greybox descriptor or terrain at load; do not add a rock. It must not be on the C path the first-quest e2e walks: keep at least 4 m from the logged player track of `godot-first-quest-e2e`. Write the coordinates, and how you chose them, in the result note.
2. **Spine driver (follow-the-leader).**
   - Build the creature with the normal builder; do not attach `loco_controller`.
   - Each frame, move the head along a scripted path (a Curve3D or a list of points) and record the head's track.
   - For bone k at arc distance s_k behind the head, set position and yaw from the track at s_k. Add a lateral wave only when the path itself is straight: 1–1.5 waves, amplitude 6–10 % of the length, starting values.
   - Set each bone's height from `ground` under it plus its radius (belly on the ground, no hover).
   - Keep the head level, pitched only by the local slope.
   - Skin with the bone poses, setting Skeleton3D bone poses directly.
   - Don't touch `godot/locomotion/` or `godot/actions/`.
3. **Behaviour.**

   | State | When | What it does |
   |---|---|---|
   | `bask` | default | Loose coil on the rock (bones laid on a spiral of radius ~0.25 m). Head raised about 10 cm. A slow breathing scale, a tongue flick every 3–6 s if a tongue part reads. |
   | `alert` | player within 10 m | The head turns to track the player. |
   | `rear` | player within 6 m | The front third lifts about 25 cm and the neck flattens (scale x 1.3), held 1.5 s. Hiss: an existing sound, quiet; skip if none. |
   | `flee` | player within 4 m, or 3 s in `rear` | It uncoils and slides along a scripted 3–5 m path to the crevice, in a narrow fast S, then the body shortens into the hole: bones drop under the ground in order, head first. |
   | `hidden` | after `flee` | Invisible. After 40 s with the player beyond 20 m, the head pokes out, then it slides back to `bask` along the reverse path. |

   All distances are starting values, checked by the owner in SP-2.
   - **Ease:** coil to uncoil is driven by the path, not tweened.
   - **Randomness:** its own RNG seeded from the island seed. Never draw from a shared RNG the sim or other systems use.
4. **Look.** Sand, ochre and dark saddles via `set_skin` or the skin fields. Spade head and slit pupils as in section 4. Use the part-proportion heuristic (`part_proportions.gd`) if it applies.
5. **Optional worms** (only after 1–4 pass): 2–3 spots of soft ground; the worm rises halfway, sways 2–4 s, then withdraws; same driver, vertical path.

### Guards
- The first-quest hash stays `842cb0e89089d1c4`. `make godot-first-quest-e2e` passes, and `make godot-first-loop-e2e` gives the same result as main.
- No new event id, no snapshot number, no change to `CP_STAGE_VERSION` or the terrain version. Nothing in `core/`, `godot/locomotion/`, `godot/actions/`, the species table or any existing genome.
- `bilateral_mesh_hashes.json` is unchanged: the serpent is not one of its species.
- Frame time: on the greybox first loop under software GL, the serpent costs ≤ 0.5 ms per frame when visible and nothing when culled (> 60 m or off camera: skip the spine update). Report the numbers.
- Machine rules: software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first on new scripts. Kill only pids you recorded. Never `pkill` or `killall`.

### Tests
- **New `test_ambient_serpent.gd`:**
  - `sesgo.json` loads and has zero legs.
  - On a flat plane, every bone's track position lies within 3 cm of the head's recorded track (follow-the-leader).
  - On a 20° test slope, no bone's underside is more than 3 cm above the ground or 2 cm below it.
  - States change in order at the set distances with a scripted player position.
  - The same seed gives the same placement.
- **Suites:** `make godot-first-quest-e2e`, `make godot-first-loop-e2e`, `make godot-first-loop-valley-check`, the creature tests (`creature/tests/test_creature.gd`, `test_radial.gd`), plus the new test.

### Evidence (video: the movement is the point)
Put it under `build/parts-review/sp2/index.html` and copy small versions to `docs/evidence/species/sp2/` (JPG and MP4, small).
1. **Silhouette:** Sesgo black on white beside the stage 1 lineup (reuse SP-1's `silhouette_lineup.gd` if merged; otherwise the same layout by hand). Once coiled, once stretched.
2. **Flat ground:** 6 s, side and top views, travelling straight then a wide S.
3. **Turning:** a 90° and a 180° turn, top view, with the head's track drawn as a line on the ground. The body must lie on the line.
4. **Slope:** across and along a 20° slope and over a crest. Side view close to the ground, with a shadow visible (no gap under the belly).
5. **In game:** the greybox first loop, the player walking up: bask, alert, rear, flee, hidden and return, in one 20–30 s clip.
6. **Optional:** worms surfacing, 6 s.

Record the clips with the `cpore-media` recipes (software GL).

### Result note and stop
- Write `docs/briefs/serpent-ambient-result.md`: placement, the starting values used, frame cost, suites run with pass or fail, and anything cut.
- Commit to `art/serpent-ambient`. **Do not merge.** Claude reviews; the owner confirms SP-2.
- Before stopping for any reason, commit WIP.

### Size
2–3 agent-days for the snake; +1 for the worms.
