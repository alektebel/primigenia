# Where the body-shape handles must stop: result (A261)

Brief: `docs/briefs/creator-shape.md`. Branch `test/creator-shape`, from f38cd2bc. No existing file was edited. Every limit and threshold here is a **starting value**; the test that checks it is `make -f tools/eval/creator-shape.mk creator-shape`.

## Verdict
1. **Not safe today.** The creator lets the player drag, thicken, add and remove far past the point where the starter still walks: a body at 0.7 of its thickness, or legs at 1.5 of theirs, swims through the air with its feet off the ground (`docs/evidence/creator-shape/primer-fallo.jpg`).
2. **There is no leg-length handle.** The rig puts every sole on the ground (`creature.gd:1148`), so a leg is as long as its hip is high. The wheel over a leg says "Largo" and changes the knee, the foot's place and the thickness.
3. **"Looks only" is false today.** Length sets the C radius, and the radius sets speed, turning, jump, reach and what can be hit.
4. **The family is half right.** On evolving, look and C both follow. On "Hecho" / "Aplicar" without evolving, the siblings already *look* reshaped while C keeps their old size.
5. **Placed parts do not stay put.** A 40 cm longer tail slides the hind legs 22 cm and a mid-back spike 18 cm.

## 1. What the creator allows today
| Control | Input | Code | Limit today | From |
|---|---|---|---|---|
| Spine ends (length, bend) | arrow or end vertebra drag | `studio.gd _stage_press`, `_follow_end` -> `model.gd:683 bend_end` | 4..14 vertebrae per drag, last segment 0.5..1.5 spacings; y <= 20, z +-30 | `MAX_NODES_EDIT` `model.gd:14`, genome |
| Inner vertebrae (curve) | drag | `model.gd:622 pull` | slope 76 deg, bend 48 deg, 30 deg at a leg | `model.gd:530-532` |
| Vertebra count | panel "Anadir / Quitar vertebra" | `studio.gd:1552,1558` -> `model.gd:773,805` | 4..32 | genome |
| Thickness | wheel over a vertebra, 8 % a notch; the head too | `studio.gd _stage_wheel` -> `model.gd:760` | 0.03..1.7 m | `model.gd:762` |
| Leg thickness, knee and foot spread | wheel over a leg, 6 % | `model.gd:424 scale_part` | reach 0.15..6 m | `model.gd:421-422` |
| Knee, foot | joint handles | `creature_view_real.gd:996 leg_drag` -> `model.gd:390` | 6 m from the hip | view |
| Leg **length** | none | the rig derives it | - | `creature.gd:1148-1149` |
| Number of legs | an owned leg part can be added again for free, or dragged off | `studio.gd:2710 nest_pending_cost` counts part types | 256 parts | genome |
| Whole other body | seeds, "Al azar" | `studio.gd:1570,1575` | - | - |

The genome check (`studio/genome.gd`, `core/src/stage_genome.c:104-106`) only asks for 4..32 vertebrae, y -5..20, z +-30, r 0.03..3. It says nothing about a body that can walk.

**DNA.** At the nest shape is already free (`nest_pending_cost` counts parts). Outside the nest `model.gd:254 standalone_cost` charges 5 per vertebra beyond six.

## 2. Is shape looks only? No
| C reads | From the shape | Changes |
|---|---|---|
| `radius_cm` (`stage_genome.c`, `cp_stage_genome_form`) | half the larger of the z length and twice the thickest radius, 40..400 cm | walk, run and sprint speed (goes with its square root, `gait_speed`), jump height, turn rate, acceleration, braking and climb (`steer.c cp_steer_body`), collision, hit circle and gaps in fights, reach to the nest |
| `cp_stage_safe_drop` (`stage_genome.c:281`) | the legs' genes k and f | the fall that hurts |
| grip (`cp_stage_grip_project`) | feet spread and body height | +5 deg of grip for a low, sprawled body; no shape inside the limits below gets it |

Health and damage do not read the shape.

| Shape | C radius | Speed | Safe fall |
|---|---|---|---|
| starter | 51 cm | 1.00 | 0.80 m |
| tail +0.40 | 71 | x1.18 | 0.80 |
| head +0.10, tail +0.40, one vertebra | 80 | x1.25 | 0.80 |
| head -0.10, tail -0.10 | 42 | x0.91 | 0.80 |
| legs +0.20 | 51 | 1.00 | 0.97 |
| both ends +2.0 (today's cap) | 108 | x1.46 | 0.80 |

Speed is the formula's ratio, sqrt(radius / 51), not a stopwatch. The bot runs confirm that the simulation changes: the first quest with the starter ends on hash 013f320e700c9997, and with three reshaped bodies on three other hashes (even the leg-only one, because the genome text and the safe fall are part of the state).

## 3. The survey
**Bodies.** 342 different ones in the main set, all made by the editor's own functions (`bend_end`, `pull`, `add_vertebra`, `set_node_radius`), plus 30 of the valley's and 9 at today's extremes. Two things the editor lacks are added by the test library: parts kept in place, and leg length. The C circle is held at the starter's 51 cm, because A261.3 asks for that.

**Measures, against the unchanged starter** (`godot/game/tests/creator_shape_measure.gd`):
- `make eval-collide`'s checker (`devtools/collide`) in idle, walk, run, turn on the spot, tight arc, backwards, uphill, bite and sing: legs, belly, ground, part roots;
- the movement scorecard's BROKEN checks (`motion_eval_core.gd`, skill `cpore-motion`) on the real C world: walk, trot, 90 and 180 degree turns, up and down a slope of 85 % of the steepest C lets it climb, a fight bite, a dig;
- at rest: soles, belly and tail over the ground, mirror symmetry; mouth reach in a bite and in a meal; tail outside the hit circle; the eggs' place in the nest.

**The starter itself is not clean.** Its fore and hind shins already cross by 2.3 cm, the drawn body strays up to 37 cm from its C place on the steep slope, and when it eats its mouth stops 57 cm above the food. A shape fails only when it is clearly worse than that. The multipliers are the constants at the top of `creator_shape_measure.gd`. One was relaxed while reading the results: feet sinking on the steep slope counts from 3 times the starter's 4.8 cm, not 2 times. At 2 times, several shapes that sink 10 to 12 cm would also fail.

### One control at a time (metres; thickness is a multiple of today's)
| Control | Passes | First failure | What breaks |
|---|---|---|---|
| Head end, out / in | -0.17 .. +0.30 | +0.45 / -0.34 | legs cross and feet sink on the slope, the mouth stays 80 cm over food / the dig no longer moves the body |
| Tail end, out / in | -0.16 .. +0.45 | +0.60 / -0.32 | 68 cm of tail outside the hit circle / the drawn body strays from its C place |
| Head up / down | -0.35 .. +0.45 | none up to +0.45 / -0.45 | feet sink on the slope |
| Tail up / down | -0.20 .. +0.50 | none up to +0.50 / -0.35 | the tail cuts into the slope |
| Trunk vertebrae | -2 .. +2 | +3 / -3 | legs cross in the running turn / the drawn body strays |
| Middle of the back | -0.20 .. +0.30 | +0.45 / -0.30 | the shin goes 4 cm into the belly / body in the ground, knees flip |
| Neck up / down | -0.15 .. +0.15 | +0.30 / -0.30 | fore foot into the hind shin in the bite / body in the ground, knees flip |
| Whole body's thickness | 0.85 .. 1.8 | 2.1 / 0.7 | a foot floats in the running turn / **the body floats** |
| Belly alone | 0.7 .. 3.0 | 4.0 / 0.4 | knees flip on the slope / a sole off the ground |
| Neck alone | 0.6 .. 1.8 | 2.4 | the dig no longer moves the body |
| Leg length | -0.05 .. +0.20 | +0.30 / -0.10 | the drawn body strays on the slope / a shin goes into the ground in the bite |
| Leg thickness | 0.6 .. 1.25 | 1.5 | **the body floats**, shin 7 cm into the belly |
| Feet apart, sideways | -0.08 .. +0.15 | +0.25 | a foot on an egg |
| Feet apart, lengthways | -0.05 .. +0.15 | +0.25 / -0.10 | feet sink on the slope / feet cross |

### Together
Controls add up, so the box for all of them at once is smaller than the ranges above. What interacts: longer legs with a raised back or a short body (it strays), a thick body on low legs, and a lowered head on a short neck. Removing a trunk vertebra failed in most mixes, so the trunk may only grow.

## 4. Proposed limits (starting values)
Measured from the body the creature hatched with, not from the shape at the last visit; otherwise ten visits walk past any limit. "Alone" is the widest value that passed and the first that failed with only that control moved; the real edge is somewhere between. The proposed number is smaller because controls add up.

| Control | Proposed | Alone: passed / failed | What breaks beyond | How sure |
|---|---|---|---|---|
| Head end, along the body | -0.10 .. +0.10 m | -0.17, +0.30 / -0.34, +0.45 | in: the dig stops moving the body; out: legs cross and feet sink on the slope, mouth far above food | measured, alone and mixed |
| Tail end, along the body | -0.10 .. +0.40 m | -0.16, +0.45 / -0.32, +0.60 | in: the drawn body strays from its C place; out: 68 cm of tail that nothing can hit | measured. The outer edge rests on my choice of 60 cm of tail outside the circle |
| Head up / down | -0.05 .. +0.10 m | -0.35, +0.45 / -0.45, none | feet sink on the slope; up in a mix: mouth far above food | measured; +0.10 cut from +0.15 after the last sweep, only the short test repeated |
| Tail up / down | -0.10 .. +0.30 m | -0.20, +0.50 / -0.35, none | down: the tail cuts into the slope | down measured; **up is a cautious choice**, no failure was found |
| Trunk vertebrae | 0 .. +1 | -2, +2 / -3, +3 | legs cross in the running turn; -1 failed in most mixes | measured |
| Middle of the back | 0 .. +0.12 m | -0.20, +0.30 / -0.30, +0.45 | up: shin 4 cm into the belly; down: body in the ground, knees flip | measured; +0.12 cut from +0.20 because mixes near 0.16-0.20 failed |
| Thickness, whole body | x0.90 .. x1.5 | 0.85, 1.8 / 0.7, 2.1 | thin: **the body floats**; thick: a foot floats in the running turn | thin side very sure (seen in the pictures); thick side measured |
| Thickness, one vertebra | x0.85 .. x1.6 (neck x1.3) | belly 0.7, 3.0 / 0.4, 4.0; neck 0.6, 1.8 / none, 2.4 | thick: a flank spike's root comes off the skin; thin: a sole off the ground | 1.6 measured in mixes on belly and neck; **estimated** for the other vertebrae |
| Leg length | 0 .. +0.20 m | -0.05, +0.20 / -0.10, +0.30 | short: a shin into the ground in the bite; long: the drawn body strays on the slope | measured on the genome such a handle would write; the handle does not exist |
| Leg thickness, knee, foot | fixed | thickness 0.6, 1.25 / none, 1.5 | thick legs: **the body floats** | measured alone only |
| Head size, number of legs | fixed | - | - | owner's rule (A261.1), not measured |

Two rules on top, in metres, both fitted to the failures of the mixes:
- legs + back + half of head-up <= 0.20
- legs + back - head out - tail out <= 0.20

Today's limits are in section 1: up to 14 vertebrae by dragging (32 with the button), 48 degrees per joint, 0.03 to 1.7 m of thickness.

The data is `godot/game/tests/creator_shape_limits.json`; `creator_shape_sweep.gd allowed()` is the rule in code. It takes control values, not a genome.

**How well it holds.** The last random run (seed 4, 40 bodies at the edges and inside, 20 of them with a spike in one of five spots) had 37 clean. The three misses are within 3 % of a threshold: legs 2.6 cm into each other against 2.55, a body 56 cm from its C place against 55, a mouth 78 cm over food against 77. After that run head-up was cut from +0.15 to +0.10, which removes two of them; the cut limits were not swept again at random, only by the short test. Earlier, wider drafts of the box had 13, 4 and 6 misses in 40 with the same measures.

**Other bodies.** With +0.3 / +0.4 m, 1.3 times and +0.15 / -0.10 m on Rondo, Zanco, Espinodo, Garfio and Babosa, 21 of 25 shapes fail something. These limits belong to the starter's line. A later body needs its own row.

## 5. Stop, or correct
**Stop the handle:** all the rows above.

**Correct the body, silently:**
- **Legs follow the back.** When the legs lengthen, the knee must scale with the hip's height (`creator_shape_lib.gd _lift`); today only the foot moves and the leg straightens.
- **Parts keep their spot.** `t` is a share of the whole spine, so it must be recomputed when vertebrae come or go (`_glue`). Drift today, in cm, for a mid-back spike / fore leg / hind leg: tail +0.40 -18 / -11 / -22; head -0.10 -9 / -10 / -6; one trunk vertebra 0 / -5 / +6. With the correction it is 0 by construction, and pairs stay mirror images (0.0 cm of difference in the last 40 bodies).

## 6. The family
| Moment | What the siblings look like | What C thinks |
|---|---|---|
| "Aplicar" / "Hecho" with a shape change only (`cp_stage_apply`, `stage_genome.c:236`) | reshaped as soon as the editor closes (`stage_ui.gd reload` -> `island.gd` rebuilds the family with `_genome`) | player's radius 51 -> 76, siblings stay at 51, same generation |
| "Evolucionar" (`cp_stage_evolve` -> `cp_stage_family_hatch`, `stage_pack.c:111`) | the player's shape | the same as the player, new generation |

Measured by `creator_shape_family.gd`. Eggs are a count, not bodies: they wear the player's genome and a respawn uses the player's current body. `nest_family_test.gd` assumes siblings carry the player's genome with another colour.

A shape-only change costs 0 DNA, so "Hecho" applies it and never evolves (`studio.gd:399 _done_evolves`). A261.6 says "on evolving". **Choice for the owner of package 3:** keep the free apply for the player and let the siblings change at the next evolution, by keeping the last evolved genome for them. The alternative, everybody at once, is what the screen shows today and needs no work once the radius is frozen.

**Saves.** A save carries both the genome and the C profile; no field is added, so the snapshot version stays. A save made with an extreme shape still loads: clamp only when a handle moves, never on load.
**Golden.** Limits in the editor do not touch it. Freezing the radius should not either, because the golden run evolves with an unmodified spine and gets 51 either way; run it to confirm.

## 7. Where it plugs in (`integration/creator` at 374518e7, read only)
Lines are that branch's `godot/studio/model.gd`. Its comment at line 15 already reserves the place: just before `_touch()`, from the body the creature hatched with. None of this code was written or run there.

| Function | Line | What to add |
|---|---|---|
| `bend_end` | 703 | head and tail rows, trunk count, the two rules; keep every part's `t` on its spot (`creator_shape_lib.gd _glue`, `_end_drag`) |
| `pull` | 642 | middle-of-the-back row, the two rules |
| `add_vertebra`, `remove_vertebra` | 793, 825 | trunk row; keep `t` |
| `set_node_radius` | 780 | thickness rows; refuse the last vertebra (the head) |
| `scale_part`, `set_leg_joint` | 444, 410 | refuse legs |
| `add_part`, `remove_part` | 270, 381 | refuse legs in the alpha's nest |
| new `set_leg_length(dy)` | - | 0 .. +0.20, knee and foot as in `creator_shape_lib.gd _lift` |

**Missing piece:** the seven functions hold vertebrae, while my rule speaks in control values. Somebody has to write the small function that reads "head out", "back up" and so on from the vertebrae against the hatched body. The model must also keep that hatched body. The fuzz bot needs the same function.

Other files:
1. `core/src/stage_genome.c`, `cp_stage_edit` and `cp_stage_apply` (core is unchanged on that branch): keep the current form's `radius_cm`, and take the safe fall from the first form's legs. This makes "looks only" true, and the limits were measured with that circle. Do it together with the limits.
2. `godot/studio/ui/studio.gd`: a handle for leg length; no seeds and no "Al azar" at the nest.
3. `godot/game/island/island.gd:131`: the nest's scale should read the C profile's radius, not the genome's.
4. `godot/game/stage/stage_ui.gd reload`: the siblings' genome, as chosen in section 6.

That branch draws weapons twice as big (`CATEGORY_SIZE`, line 301). My spikes were the older, smaller ones, so run the short test again after merging.

## 8. The bots
- First quest (`creator_shape_quest.gd`), reshaped at the evolution as a long body, long legs, and a thick arched body: all finish, 27 checks, 0 failures. **This is one run per shape, not three seeds:** the bot starts from a saved snapshot and seeds 1, 7 and 42 give the same hash. The thick body ran with the back at +0.20, above the final +0.12.
- Prologue (`creator_shape_loop.gd`: raid, stolen egg, fight, first evolution), where the seed does count, on seeds 7 and 42: played from the start as the long body and as the long-legged one, and reshaped into each at the evolution. 8 of 8 finish, 62 to 72 checks each, 0 failures.
- Valley, pond and slopes (`trap_sweep.gd`, seed 1, 4 m cells instead of 3): a long allowed body (radius 80 cm) and a large one of today's (105 cm): 0 traps.

These run with today's C, so the long bodies really were bigger in the simulation.

**Trap for the next person.** `first_loop_e2e.gd` on seed 1 `friend_first` re-saves `scenarios/creature/after_first_loop`, the golden's start. I did this once with a reshaped body and the golden moved to 386fa504a69ee5cf. The two files were restored from git, the golden is back at 013f320e700c9997, and `creator_shape_loop.gd` now refuses that combination.

## 9. Not measured
- The final box in a fresh random sweep (it was tightened after the last one).
- The prologue with the thick body (stopped at the wrap-up).
- The proposed limits on any other body; see the valley bodies above.
- Any of this on `integration/creator`, including its bigger spikes.
- The leg handle itself, and the C change that freezes the radius.
- Vertebrae other than belly, neck and rump thickened one at a time; the rump failed at 0.5 and 3.0.
- Wading as a picture; the editor's camera on the extremes; siblings and raiders bumping into a longer body.
- A fight against a reshaped body: only the hit circle was compared with the body's extent.
- Spikes outside five spots.

## Run it
`make -f tools/eval/creator-shape.mk creator-shape` (19 bodies) | `creator-shape-long` (every set, about 2 hours, resumable) | `creator-shape-bots`. `creator-shape-bots` in its present form was only dry-run. Pictures: `creator_shape_shots.gd` under xvfb.
