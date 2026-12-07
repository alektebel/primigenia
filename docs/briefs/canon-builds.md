# Canon creator builds

Owner task, 2026-12-06. Advances the **3D creator renders for canon cards** owner test (STATUS Next 6, A207); no numeric tracker id was supplied. Pillars 4 (recognisable species), 5 (shared procedural look), 6 (creator-native bodies), 7 (lore anatomy).

Deliver 15 creator genomes using the existing catalogue, an explicit approximation/scale/palette table, headless body-building coverage in `make godot-test`, and an offline JPG renderer. Acceptance numbers: 15/15 import and build, finite nonempty geometry, built body footprint radius within 20% of target. Lore has qualitative sizes and colours only; centimetres and hex palettes are starting interpretations for owner confirmation, not accepted lore facts. Validate those interpretations through the canon-card render test. Do not edit the lore to invent dimensions.

Read model.gd, both genome validators, e_first.json and game loading, studio/runtime parts catalogues, C stage_parts/stage_recipes, all 15 lore body/body_plan/chains. Use the same `Creature.load_genome` path as game actors, and studio import as a second format check. No mechanics, event ids, snapshots or new parts. Renderer is syntax-checked only: owner/Claude runs software GL + xvfb and confirms silhouettes/palettes. No commit, push or render during this task.
