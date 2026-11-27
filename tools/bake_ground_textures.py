#!/usr/bin/env python3
"""I1-2 step 1: packs the 8 forest-round-2 ground sets (lab/forest-real-2, godot/labs/forest_real/assets/pbr/*_ah.webp, *_nr.webp, CC0 Poly Haven,
docs/RESOURCES.md F4/F8) into two 4 x 2 atlases that Godot imports as Texture2DArray (layer = row * 4 + column):
  godot/game/textures/ground/ground_ah.webp  albedo (sRGB) + height (A)
  godot/game/textures/ground/ground_nr.webp  normal (DirectX, RGB) + roughness (A)
The lab packs height in A only for rock, mud, pebbles, litter and dry_soil; for grass, forest_floor and moss (RGB files) the height is derived from the
albedo luminance (darker = lower), so the height blend has something to work with. Usage: bake_ground_textures.py <dir with the lab's pbr/> [quality, default 76]
"""
import sys
from PIL import Image

LAYERS = ["grass", "forest_floor", "rock", "moss", "mud", "pebbles", "litter", "dry_soil"]
SIZE = 2048

def height_from_luma(rgb):
    g = rgb.convert("L")
    lo, hi = sorted(g.get_flattened_data())[len(g.get_flattened_data()) // 100], sorted(g.get_flattened_data())[len(g.get_flattened_data()) * 99 // 100]
    return g.point(lambda v: max(0, min(255, int((v - lo) * 255 / max(hi - lo, 1)))))

def main():
    src = sys.argv[1]
    q = int(sys.argv[2]) if len(sys.argv) > 2 else 76
    out = "godot/game/textures/ground/"
    ah = Image.new("RGBA", (SIZE * 4, SIZE * 2))
    nr = Image.new("RGBA", (SIZE * 4, SIZE * 2))
    for k, name in enumerate(LAYERS):
        a = Image.open("%s/%s_ah.webp" % (src, name))
        n = Image.open("%s/%s_nr.webp" % (src, name)).convert("RGBA")
        assert a.size == (SIZE, SIZE) and n.size == (SIZE, SIZE), name
        if a.mode == "RGBA":
            a = a.copy()
        else:
            rgb = a.convert("RGB")
            a = rgb.copy()
            a.putalpha(height_from_luma(rgb))
        x, y = (k % 4) * SIZE, (k // 4) * SIZE
        ah.paste(a, (x, y))
        nr.paste(n, (x, y))
        print(name, "layer", k)
    ah.save(out + "ground_ah.webp", quality=q, method=5, alpha_quality=70)
    nr.save(out + "ground_nr.webp", quality=q, method=5, alpha_quality=70)

main()
