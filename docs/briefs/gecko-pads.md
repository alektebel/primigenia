# Gecko pads (GECKO-1): plan and brief

Decision A249 (owner 2026-12-21). Pillars: your body, your rules; walls that matter; real biology. Tracker test to add: **GECKO-1**. Planned by Opus from reading only: nothing built or run. "Read" = checked in code; "assumed" = to be measured in the stage named.

## What already exists (read)
- Grip table `cp_stage_grip_deg` (`core/src/steer.c:192-210`), degrees: base `CP_GRIP_BASE_DEG` 51.6; claws +10, arm +8, six legs +8, low sprawl +5, tail +5; cap 70 for ordinary bodies; **`CP_GRIP_CLING` +20, clamped 75–80°**.
- `cp_stage_grip_project` (`core/src/stage_genome.c:303-313`): **`foot_gecko` and `leg_sucker` already set CLING** (also radial bodies with tubefeet). Evidence `docs/evidence/sim/slope-grip.md` (A66). So the slope rule exists; what is missing is cost, slowness, the unlock, the look and the climbing motion.
- 57.8° is the clawed body's keyboard climb, not its grip. Starter: grip 51.6, climb 45.0, stall 54.5. A CLING body: climb = stall = grip = 75.
- `cp_stage_can_walk` (`core/src/stage_world.c:257`) has a body-independent step test (each ≤25 cm sub-step may rise 1.2·s + 4 cm): a planned 4 m nav edge is capped near 54° for every body; by keyboard a pad body would creep at about 0.16 m/s at 75° (**assumed**, the main hidden obstacle; measure first, B1).
- A heightfield has no overhangs: the rule is a maximum angle. Steepest known: valley ring 71.9–77.6°; crater crown ≥73.3°; caldera ring ≥71.7° (67° west). Island maximum unmeasured.
- The CLING body in `tests/test_caldera_gate.c:73` leaves the sealed crater and reaches all four crests including the west (flood only, no moving bots).

## Caldera options and pads (not decided here)
(a) climbing costs stamina: pads must pay too (per vertical metre) or the west wall stops mattering; the only option where walls matter after pads; gate the drain on CLING to keep the first-quest hash. (b) widen the grip gap: pads unaffected. (c) accept: pads pass every wall; only the unlock protects the prologue.

## Rule (all starting values, checked by GECKO-1 B)
| Item | Value | Test |
|---|---|---|
| Slope | CLING unchanged, 75° floor / 80° cap | B1 planes 60/70/74/76/80° |
| Climb speed above 51.6° | 1.0 m/s along the ground, no sprint | B2: 50 m rise on 70° in 50–70 s, keyboard and GO |
| Flat speed | ×0.85 below 25°, linear to ×1.0 at 40°; travel only, not fights (same as visual `FOOT.gecko.speed`, `loco_morphology.gd:34`) | B3 ratio 0.85 ± 0.005 vs `pata` |
| DNA cost | 60 (from 16; `stage_parts.c` and `parts.json`) | B4 C and JSON agree; owner judges in play |
| Unlock | a carrier species outside the caldera (kill drop 1 of 6, befriend signature); never fossils, bones, cell legacy, crater or caldera species | B5 scan of every CLING source |
| Stamina | only if caldera option (a): half the claws rate per vertical metre, one bar = 200 m, refill under 51.6° | B6 |
| Other gates | pads flood vs claws flood on the island | B7 |
Gates only the unlock protects: valley ring and prologue end, crater crown, the three caldera sectors, the west sector. Other CLING sources to guard: `leg_sucker` (Brújula, `RADIAL_WILD_CAP`), radial tubefeet.

## Core
Files `core/src/steer.c`, `stage_world.c` (grip-aware step test for CLING only), `stage_parts.c`, `godot/game/data/parts.json`. No new event (44), no snapshot change (27), `CP_STAGE_VERSION` 9 → 10. Every new path gated on CLING so plain bodies stay bit-identical (first-quest tick 7398 hash `842cb0e89089d1c4`). A carrier species changes roster hashes: its own later step.

## Stages
- **A, look only (Sonnet; after `art/eyes` and `art/feet` merge).** Pad foot keyed on part `foot_gecko` (today `_creator_foot`, `creature_parts.gd` ~1266, puts its bars on top of the toe; lamellae belong underneath). Rules: 4–5 toes, splay 100–160°, tip/base width ≥ 1.5, 5–10 lamellae under each toe (shader stripe in low tier), claw ≤ 0.15 toe length, contact area/S² 0.06–0.16, ≤ 2500/800 triangles, draw calls +0. Eye kind `gecko` in `eye_looks.gd`: lidless (cover ≤ 0.05), spectacle dome, globe 0.38–0.46 head diameter, vertical slit 0.65–0.85 of iris, width ≤ 0.10. Scan (CC BY-NC) looked at only. Evidence page `build/parts-review/gecko/`.
- **B, rule in the core (Sonnet 5.5 or Codex).** Measure B1 first, then B2–B7. Evidence `docs/evidence/sim/gecko-pads.md`. Risks: leak into plain bodies; companions cannot follow up walls.
- **C, climbing motion (Sonnet).** Feet and swing in the surface frame above grade 1.0, body pressed (clearance 0.2–0.5 hip height), head up-slope. Checks on 60/70/75° planes: contact ≤ 1.5 cm, slip ≤ 2 cm, no leg crossing. Deferred: spine waves, tail prop, head-first descent, crest roll-over, wall camera.

## Owner questions (planner's recommendation)
1. Who carries the pads? (Ventisca, the cliff glider, remade as a gliding gecko on the caldera's outer cliffs.)
2. Do pads pay climbing stamina if the caldera gets option (a)? (Yes, half the claws rate.)
3. "100% hill" is 45° read literally; keep today's 75–80° rule as "any hill"? (Yes.)
4. Suckers share the trait: same cost and slowdown? (Yes.)
