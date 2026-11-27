# Brief painted-5: creatures join the painted light (PW-5, AL-4)

**Tracker:** PW-5 "Creatures in the painted world" (new row, plan §8) and AL-4 (creature notes). Pillar 5 (one style for land and creatures, A24, A161).
Plan: `docs/plans/painted-world.md` §4.6, Q5.
**Where:** branch `look/painted-5-creatures` from main after painted-1 is merged (it needs `painted.gdshaderinc`), worktree
`/home/diego/Desarrollo/cpore-wt/painted-5-creatures`. Sonnet 5.5. Can run beside painted-2..4.
**Pass if:** on the RTX the player, siblings, grazers, raiders and the pass giant look part of the valley with `paint creatures 1` and visibly apart with 0;
the player's base, pattern and belly colours are unchanged (A24: hue never shifted); creature frame cost not higher than before.

## Steps (one commit each)
1. **Inventory.** List every creature material that lights itself or uses the default light: `godot/creature/shaders/skin_common.gdshaderinc`, `skin*.gdshader`,
   `keratin.gdshader`, `membrane*.gdshader`, `eye_iris.gdshader`, and part GLB materials. Write the list and the plan per file in the evidence README before editing.
2. **Shared light:** a `light()` in `skin_common.gdshaderinc` (and keratin, membranes) calling `paint_light` with the creature row (wrap 0.25, softness 0.18,
   rim 0.10, rim colour from the sky zenith), blended with today's lighting by the global `creature_paint` (0 = today, 1 = painted). Moonlight, glow
   organs and other lights keep working unbanded. Eyes, gel and wet skin keep their specular.
3. **Calmer relief:** normal-map strength x mix(1.0, 0.5, creature_paint); detail normals fade out by 6 m; roughness floor 0.75 except eyes, wet skin, keratin tips, gel.
   Patterns and colours are not touched.
4. **Air and contact:** creatures take `paint_air()`; the ground's occluder disc keeps today's strength.
5. **Toggle:** setting `creature/paint` (default 1.0), console `paint creatures 0|0.5|1`, live. The creator's preview uses the same value so what the
   player designs is what walks out.
6. **Evidence:** the same five species at midday in sun and under the tree shade, at 0 and 1, side by side (JPG, `docs/evidence/painted/creatures/`).

## Checks
- **Hue kept:** mean hue of the lit side of a flat-coloured test creature at `creature_paint` 1 within 3° of its genome colour; shaded side hue shifts toward blue (expected) but the
  albedo passed to the light is byte-identical to today's (assert in a shader test scene).
- Creature suites and the creator tests green (`make godot-test`); look-score of the starter not lower than main.
- Bench rows with creatures in view: GPU ms not above the previous commit by more than 2 %.

## What the owner checks on the RTX
Stand the player in sun, then under the pines; `paint creatures 0`, `0.5`, `1`. Open the creator: colours picked there match the creature outside.
Say which value stays as default, and whether creatures read too smooth or too real (the two dials are softness and normal strength).

## Rules
As painted-1. No change to meshes, parts, genome, the creator's controls or the sim.
