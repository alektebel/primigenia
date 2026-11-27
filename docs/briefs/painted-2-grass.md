# Brief painted-2: painted grass, patches, wind and flowers (PW-2, AL-4)

**Tracker:** PW-2 "Painted grass" (new row, plan §8) and AL-4. Pillar 5.
Plan: `docs/plans/painted-world.md` §4.1, §6 row 3. Replaces step 1 of I1-3.
**Where:** branch `look/painted-2-grass` from main after **I1-1** and painted-1 are merged, worktree `/home/diego/Desarrollo/cpore-wt/painted-2-grass`. Sonnet 5.5 or Codex.
**Pass if:** on the RTX grass and ground are one surface (no visible ring where the grass ends, no ground showing through as a different colour); light and
dark patches drift across the meadow; a gust bends and brightens the grass and reaches the crowns; flowers stand in drifts; `grass` ≤ 1.0 ms GPU.

## Steps (one commit each)
1. **`godot/game/shaders/paint_ground.gdshaderinc` with `paint_meadow(xz)`:** base `#73BE62`..`#8FCB63` by today's `tone()`, light patches `#A6DE5E`, dark
   patches `#559861` (warped noise 0.012 /m, two thresholds, edges 1-2 m, drift 0.3 m/s along the wind). `terrain_lit.gdshader` uses it for the meadow albedo
   (replacing `meadowColor` on the lit path only) with `paint_light` row "Ground". The old self-lit path is untouched.
2. **Tuft mesh:** `grass.gd blade_mesh()` gains a 5-blade tuft (15 triangles, half width 3 cm, tallest in the middle, tips curved 25°). Counts: near ring
   0-32 m 70,000 tufts, far ring 32-90 m 50,000 low tufts at 1.6x width (`NEAR_R` 32, `FAR_R` 90); the `grass` setting scales both. Torus wrapping unchanged.
3. **`godot/game/shaders/grass_paint.gdshader`** (lit variant chosen with `RenderTier.lit()`): root colour = `paint_meadow(root)` (or the zone colour once
   painted-3 lands: call one function `paint_ground_albedo(xz)`), tip `#C2E48A` in sun patches and `#8ABD7D` elsewhere, curve `h^1.5`, lowest 20 % 8 % darker;
   **normal = the ground normal at the root**; `paint_light` row "Grass" (rim 0.30); receives shadows, casts none; shrink fades 26-32 m and 75-90 m;
   keep the nest mask, `veg_tex.b` density, the occluder push and `rock_shadows`.
4. **Wind:** `meadowWave` bends tufts up to 35° and adds half a band of brightness as the front passes; the 1.6 Hz gust stays small.
5. **Height drifts:** tufts x 1.5 along forest edges and wet ground (look weights when present, else `veg_tex`), short and sparse on dirt, none on rock and
   keep-outs. Acechador's tall grass keeps its height.
6. **Flowers:** one MultiMesh of 4-petal cards on a stem (white `#F4F1E4`, yellow `#FFD23F`, 10 % violet `#9C7BD8`), drifts from a noise mask covering about
   12 % of the meadow, 1.5 per m² inside a drift, to 45 m; the same mask paints speckle into `paint_meadow` beyond. Off in keep-outs.
7. **Light tier:** tufts x 0.5, far ring off, flowers to 25 m. **Evidence:** stills at eye 0.8 m, 3 m and crest, a 5 s clip of the gust (cpore-media skill), counts.

## Checks
- Instances 120,000 and ≤ 1.8 M grass triangles on high; grass + flowers ≤ 4 draw calls.
- **Seam check by pixel:** on the eye-level still, mean colour of the ground band just beyond the grass fade vs the grass band just inside it: ΔE ≤ 4.
- Palette: sun patch, base and shade patches within ΔE ≤ 8 of `#A6DE5E`, `#73BE62`, `#427C53` at midday.
- Popping dolly across both fades < 0.06. Software-GL frame ratio ≤ 1.10 vs the previous commit. `make godot-test`, `first_loop` e2e green; grass hidden rules in `--grey` as today.

## What the owner checks on the RTX
Stand at the nest and look across the meadow, then lie low (0.8 m): one green surface, patches drifting, the gust crossing grass then trees, flowers in drifts,
grass parting round the creature. Bench: the `grass` row and p95.

## Rules
As painted-1. No change to `core/`, the grass map or the sim.
