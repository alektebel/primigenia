# valley-look: the valley in play looks as good as in the cinematics

Owner, 2026-12-24: "perhaps we can use the grass from the cinematics for the game? what about using existing tree art from downloads, rock art, texture art etc..."
Branch `art/valley-look`, from `1a940657`. Pillar 5 of `docs/VISION.md` (a world that looks real, one style for land and creatures), look holds A189.1/.2, A161.5, A36.2-.5, A182.6.
Tracker test: VAL-4 family (look of the valley, judged by the owner). No sim change: golden stays 4015 `013f320e700c9997`.

## Facts before any change
1. **The owner did not play at night.** The notes' `hour` is `tick / 500` (`devtools/notes/note_meta.gd:182`, `flag_mode.gd:256`) and leaves out `start_clock 4000` (08:00). Real hours of the nine notes: 10:05 to 16:53.
2. **Another light path.** Forward+ turns on `RenderTier.lit()`: engine light, AgX, exposure 0.85, sun energy 1.0. The cinematics ran in Compatibility: self-lit shaders, ACES, sun 4.4.
3. **Painted trees and bushes are at 23 % light on Forward+:** `paint_foliage.gdshader` divides the sun by `SUN_REF` 4.4, the lit sun is 1.0 (`look.gd` HQ_SUN_ENERGY).
4. **Blades have no normals** (`grass.gd` blade_mesh) and are drawn two-sided: engine light gets a meaningless normal, flipped on back faces.
5. **Holes in the grass:** near blades fill a circle of radius 44 m inside a square tile of 88 m (`grass.gd` make_buffer). The corners, 21 % of the ground, have none. Six of the owner's shots stand at 44 to 58 m.

## Work, in this order
Light parity of the two paths; grass (a); dusk and night (b); trees, bushes, rocks, hills (c); inventory of downloads (d); cost per tier.

## Numbers that prove it (starting values, each with its test)
| Number | Value | Test |
|---|---|---|
| Near blades per m2, any place of the valley | min >= 60 % of the mean, no empty 4 m cell | `valley_look_test` |
| Grass against the starter | blades beside a creature <= 0.6 of the starter's belly height | `valley_look_test` |
| Starter seen through grass, play camera | >= 75 % of its silhouette | stills, `valley_look_shots` |
| Ground at any hour, display luminance (0-1) | >= 0.10 | stills |
| The player's creature at any hour | >= 0.18, and >= 1.25 x the ground round it | stills |
| Forward+ path against self-lit path, midday mean luminance | within 20 % | stills with `CPORE_LIT=1` |
| Light tier frame time, soak views | <= 1.10 x before | `soak_render` |

## Limits
Only software OpenGL here. `CPORE_LIT=1` runs the Forward+ shader code in Compatibility; SSAO, SDFGI, volumetric fog and TAA are not in it.
The owner's own screenshots (never committed) are the only record of real Forward+ and are used to calibrate. `build/gpu_look_capture.sh` lets the owner capture the same views.
Not touched: plant placement (branch `fix/play-notes-1224`), clock speed, start hour (proposal only), on-screen text.
