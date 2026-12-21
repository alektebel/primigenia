# Smilodon (saber-toothed cat): derived head look `smilodon`

- Source file: `smilodon_saber-toothed_tiger.glb` (ARS 3D HERITAGE, CC BY 4.0, https://sketchfab.com/3d-models/smilodon-saber-toothed-tiger-31366c27f22447fd869db6e0e98d2336). The file is not in the repository; the original texture is NOT used.
- Nodes `Object_3` and `Object_4` (both are pieces of the cranium; 161,234 triangles reduced to 30,000).
- Done by `tools/skulls/convert.py` with `tools/skulls/specs.json` (big scans are joined by chunk, decimated hard in Blender, then oriented to the mouth frame, scaled to the unit cheek width and cut behind the buried end). No mandible in the file: the lower jaw is Primigenia's generated cat jaw.
- Decimated (Blender collapse) to two tiers, vertex normals, baked vertex ambient occlusion and a tooth flag, two skin shells (rings the game welds into the body head).
- Output: `smilodon.skull.json` (base64 arrays; read by `godot/creature/skull_head.gd`). Rendered with our own bone shader and the creature's skin material.
