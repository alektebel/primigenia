# Wolf (Canis lupus): derived head look `wolf`

- Source file: `lowpoly_animal_skulls_-_1.glb` (Loic Norgeot, CC BY 4.0, https://sketchfab.com/3d-models/lowpoly-animal-skulls-1-2938b8237531482d9750ce2717fbe099). The file is not in the repository; the original texture is NOT used.
- Node `25_wolf_25_wolf_0` (about 2,500 triangles, cranium only).
- Done by `tools/skulls/convert.py` with `tools/skulls/specs.json` (big scans are joined by chunk, decimated hard in Blender, then oriented to the mouth frame, scaled to the unit cheek width and cut behind the buried end). No mandible in the file: the lower jaw is Primigenia's generated wolf jaw.
- Decimated (Blender collapse) to two tiers, vertex normals, baked vertex ambient occlusion and a tooth flag, two skin shells (rings the game welds into the body head).
- Output: `wolf.skull.json` (base64 arrays; read by `godot/creature/skull_head.gd`). Rendered with our own bone shader and the creature's skin material.
