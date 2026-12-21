# Brown hyena (Parahyaena brunnea): derived head look `hyena`

- Source file: `brown_hyena_skull.glb` (University of Dundee Museum Collections, CC BY 4.0, https://sketchfab.com/3d-models/brown-hyena-skull-db5a9af4646344c3b69fb6cad5a7a2b2). The file is not in the repository; the original texture is NOT used.
- Groups: cranium (parent `Hyaena brunnea_0`, 28 chunks) and mandible (`Hyaena brunnea_down_1`, 28 chunks), 1.19 million triangles in all, each group reduced to 30,000 before the converter.
- Done by `tools/skulls/convert.py` with `tools/skulls/specs.json` (big scans are joined by chunk, decimated hard in Blender, then oriented to the mouth frame, scaled to the unit cheek width and cut behind the buried end). The mandible is the real separate one, with its own condyle hinge.
- Decimated (Blender collapse) to two tiers, vertex normals, baked vertex ambient occlusion and a tooth flag, two skin shells (rings the game welds into the body head).
- Output: `hyena.skull.json` (base64 arrays; read by `godot/creature/skull_head.gd`). Rendered with our own bone shader and the creature's skin material.
