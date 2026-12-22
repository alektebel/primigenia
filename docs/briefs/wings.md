# Wings of our own: membrane, feathered, flipper (look only)

Tracker test: **PART-1 / SP-1**. Pillar: the creature is the player's own, readable as an animal (`docs/VISION.md`).
Owner (2026-12-22): "why dont you take the wings from downloads?", "use the dragon … as well and show me", "queue em".
Branch `art/wings`, worktree `cpore-wt/wings`.

**LOOK ONLY.** Nothing the sim reads changes: part types, genomes, `wing_info` (span, area, L/D, e, muscle, from the old
`_wing_layout`), the beat rate in Hz. First-quest e2e stays tick 7398, hash `842cb0e89089d1c4`.

## Today
- Part types: `wing_glider` (Aceitera, canon creature), `wing_vane` (flyer.json = **Planeador**, one creature, copied into
  the `flight_cliff` scenario; also the part the first quest unearths), `wing_flap` (generated test bodies), `wing_insect` (no
  shipped creature). All built in `godot/creature/creature_parts.gd` `_wing_shape`: flat curved fans ("sails") with tube ribs.
  Folded and spread are the same flat plank, only tilted (`action_rig.gd`: rotation.z 0.12 rest, 0.92 display).

## Measured (references outside the repo, all CC BY 4.0; nothing imported)
| What | Number | Source |
|---|---|---|
| chord / half-span at 0.3–0.7 of the span | 0.25–0.29; 0.23 at 0.8; 0.14 at 0.9; 0.08 at 0.95 | eagle (Pigcraft), top silhouette of the mesh |
| chord rows at mid span: small coverts / greater coverts / secondaries | 0.40 / 0.15 / 0.45 | eagle, top render (read by eye: estimate) |
| separated primaries; free length beyond the slot | about 7; about 0.18 half-span | eagle silhouette (estimate) |
| fingers from the wrist, angle back from the span axis | 18°, 52°, 76°, 99° | red dragon (walidrai85), top silhouette, by eye |
| shoulder→wrist; longest finger (share of half-span); finger lengths | 0.39; 0.68; 0.75 : 0.92 : 1.0 : 0.92 | red dragon (proportions only) |
| scallop depth / tip spacing | about 0.5 on the dragon; **ours 0.22 on purpose** (not that dragon) | red dragon; ours is a starting value |
| humerus : forearm : long finger | 1 : 1.8 : 1.8 (0.27 : 0.49 : 0.49 units) | `bat.glb` (Dzimge) rest bones |
| forearm / humerus | 1.5 | `bat_attack.glb` (LostBoyz2078) bones |
| membrane attachment | flank, from the shoulder back to the hip / hind leg | both bats, renders |
| folded wing: length : depth; where | about 2.2 : 1; upper two thirds of the flank, tips past the body | grey heron (Pigcraft), side render (estimate) |
| beat period | 0.43 s (2.3 Hz); 0.33 s (3 Hz) | `bat.glb`; `bat_attack.glb` |
| downstroke share; tip elevation | 0.50; +49° to −69° | `bat.glb` |
| span on the upstroke | 0.64 of the downstroke reach | `bat.glb` |
| fruit bat flap (cross-check, added later) | 1.1 s per beat (slow, not used); downstroke 0.53; +66° to −24°; reach 0.82 at its lowest; no fold animation | `fruit_bat.glb` (ghosttacticsb03) |
| pigeon flap; take-off unfold; landing fold | 0.40 s (downstroke 0.37, animator's, not used); 0.13 s; 0.4 s | pigeon (dudecon) animations |

## Build
- `godot/creature/wing_looks.gd`: own procedural geometry. One mesh per material per side, with two blend shapes (half,
  folded), so folding costs no draw call. The folded shape is wrapped onto the creature's own body surface.
- Membrane (`wing_glider`, `wing_flap`, and **Planeador** by name): arm, four long fingers, scalloped skin to the flank.
- Feathered (`wing_vane`): arm, small and greater coverts, secondaries, separated primaries.
- Flipper (**Aceitera** by name): short, stiff, scale-like feathers, held along the flank.
- Which look is a look-only table by creature name, else by part type. Genome types are untouched (switching Planeador's
  type would change its glide ratio, which the flight model reads).
- Motion (visual): folded on the ground; display and flight spread it (unfold about 0.15 s, fold about 0.4 s). Membrane beat:
  downstroke 0.50, upstroke partial fold. Feathered keeps the existing 0.58 downstroke.

## Numbers that prove it
No more draws per wing than before; triangles reported; `eval-collide` for flyer and Aceitera no worse than the baseline;
the suites; e2e hash unchanged.

## Second pass: the Planeador (owner 2026-12-22 on the Blender view: "it need significant improvements. use the material we have here to improve it.")

Look only, keyed by the name `Planeador` (`godot/creature/planeador_look.gd`). The genome, `rest`, `rad`, the leg chains and `wing_info` are unchanged; only body-tube vertices, part meshes and mounting points move. `CPORE_OLD_WINGS=1` shows the old creature.

| What | Reference (read off my own renders, so ± a fifth) | Built |
|---|---|---|
| Keeled chest | eagle and heron side views: deepest just ahead of the middle, belly much deeper than the back | radius 0.114 m at t 0.58, lower half x1.30 |
| Neck | heron: thin S rising from the chest | radius 0.042 m, head lifted 0.10 m |
| Tail | eagle top: fan about a quarter of the half-span | 9 feathers 0.30 m, spread 9/20/36 deg; the body's thin tail stem halved |
| Beak, hooked | eagle: short, deep, tip turned down | about 1.3 head radii past the head |
| Beak, long | heron: straight, about one head length or more | about 2.9 head radii |
| Folded wing | heron side: on the flank, tips over the tail | shoulder at t 0.64, tips 0.15 m past the spine end |

Choices for the owner: feathered (default, recommended: the body now reads as a bird) or membrane (`CPORE_PLAN_WING=membrane`); hooked (default) or long beak (`CPORE_PLAN_BEAK=long`). 1.5x size is shown on the page as a display scale only: a bigger animal in the game changes what the sim reads, so it needs its own task.
