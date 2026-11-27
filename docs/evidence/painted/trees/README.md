# PW-1 painted trees: evidence

Branch `look/painted-1`, brief `docs/briefs/painted-1-trees.md`, decision A189 (tree style C, "natural painted").

## Step 0: renderer check (`godot/devtools/paint_check/`)
Run on software GL (Compatibility, 4.7.2.stable):
- `light()` with `ATTENUATION` and `render_mode ambient_light_disabled`: works. A sphere under a shadow-casting sun draws the banded
  colours (10 distinct colours) and none of the loud magenta ambient (0 magenta pixels), so the custom light is the only light.
- Spatial `fog()` with `FOG`: **fails in Compatibility** ("Unknown identifier in expression: 'FOG'"). So `paint_air()` through `FOG` is not
  possible on the light tier; the brief's fallback applies (engine depth fog from the `paint_air` colour). This work keeps the world's engine fog,
  because the painted air is not part of this task (the owner kept realistic ground and air).
- Forward+ (the owner's RTX) is **not verified** here (no Vulkan for agents). Run the same script on the RTX to compare:
  `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only godot --path godot --rendering-method forward_plus --rendering-driver vulkan --script res://devtools/paint_check/paint_check.gd`
