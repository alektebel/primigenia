# Caribou (Rangifer tarandus): derived head look `caribou`

- Source file: `lowpoly_animal_skulls_-_1.glb` ("Lowpoly animal skulls - 1", Loic Norgeot, CC BY 4.0, https://sketchfab.com/3d-models/lowpoly-animal-skulls-1-2938b8237531482d9750ce2717fbe099). The file is not in the repository.
- Node: `15_caribou_15_caribou_0` (about 2,500 triangles, 1024 px texture; the texture is NOT used).
- Done by `tools/skulls/convert.py` with `tools/skulls/specs.json`: oriented to the mouth frame, scaled to the unit cheek width, join plane and occlusal plane fixed, jaw: split from the cranium by geodesic seed competition (tools/skulls/convert.py). antlers removed (faces above the skull dropped) a loose flap below the skull removed
- Cut behind the buried end, decimated (Blender collapse) to two tiers, vertex normals, baked vertex ambient occlusion and a tooth flag, two skin shells (rings the game welds into the body head).
- Output: `caribou.skull.json` (base64 arrays; read by `godot/creature/skull_head.gd`). Rendered with our own bone shader and the creature's skin material.
