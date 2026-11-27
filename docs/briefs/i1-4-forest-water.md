# Brief I1-4: bark and forest stands, LOD distances, the water look, the full budget run (AL-4, AL-5)

**Tracker:** AL-4 and AL-5. Pillar 5. Plan: `docs/plans/i1-forward-plus.md` §2.5, §3, §4 (whole table).
**Where:** branch `look/i1-4-forest-water` from main after I1-3 merged, worktree `/home/diego/Desarrollo/cpore-wt/i1-4-forest-water`. Sonnet 5.5 or Codex.
**Pass if:** the valley's ring slopes read as forest (bark, crowns, backlight, hue specks) from the floor and from 150 m; the pond reads as water up
close (depth colour, see-through bed, Fresnel reflections, soft rim); on the RTX at 2560x1440 the full bench shows ≥ 60 fps avg and p95 ≤ 20 ms
at every valley spot, or the report names the levers taken and the gap left.

## Steps (one commit each)
1. **Bark.** Copy `bark_pine` and `bark_broad` ah/nr (lab `assets/pbr`, RESOURCES F8) to `godot/game/textures/ground/` (or a 2-layer bark array);
   `godot/game/shaders/flora.gdshader`: where `UV2.x == -1` sample bark (1 repeat per 1.6 m along the seam UVs `flora_mesh.gd:34`), moss on one side
   (world-normal mask), base darkening `fr_contact`; leaf backlight 0.4; red/brown crown specks 5 % (`fr_veg.gd:263` `_broadleaf_tint`). Light tier: albedo only.
2. **Forest stands in the valley.** Trees placed by the look map's forest zones (ring slopes, crest shelf, channel walls) through the existing flora
   records and batches (`island_props.gd:81` `records_for`), never inside keep-outs or on walkable floor cells (plan Q4; visual only). Distances:
   hi to 170 m, mid 110-420 m, far/impostor beyond 330 m with dithered cross-fade (`fr_veg.gd:166-169`); `off=trees`.
3. **Water include.** Copy `fr_water.gdshaderinc` to `godot/game/shaders/water_look.gdshaderinc`; split `fr_water_core(depth, dir, speed, wpos, view ...)`
   out of `fr_water_surface` (`fr_water.gdshaderinc:82`) so the caller supplies depth and flow. High tier: `water.gdshader` passes depth = `wp.y - ground_tri()`,
   speed 0; `river.gdshader` passes the ribbon tangent and speed from `COLOR.b`. Screen and depth textures, own SSR (28 steps, `off=ssr`), Beer-Lambert
   sigma (0.45, 0.07, 0.04) + 0.10, foam at banks; light tier keeps today's water.
4. **Quality presets and levers.** One table `godot/game/data/look_budget.json` with every lever of plan §4 (value per tier); `RenderTier.set_feature`
   covers all `off=` keys; F10 options can switch each one (owner A/B).
5. **Full budget run.** Agent: bench smoke both tiers and looks; software-GL ratios. Write `docs/evidence/i1/budget.md` with the plan §4 table and an
   empty "RTX measured" column for the owner's numbers.

## Checks
- Heights, `vhash`, C world hash unchanged; `first_loop` e2e green in both looks; suites you touch.
- Draw calls ≤ 1,500 high / ≤ 600 light at every bench spot; VRAM added ≤ 120 MB high, 0 light.
- Popping dolly through the tree hi->mid and mid->far bands < 0.06 (the lab never ran mid->far: run it here).
- Sight-line check from I1-3 still green with the forest stands.
- Stills JPG in `docs/evidence/i1/step4/` (layout only, say so).

## What the owner checks on the RTX
1. Walk to the forest edge on the ring slope and look up through the crowns at midday and dusk; fly to 150 m over the valley.
2. Stand at the pond at the creature's eye: bed visible, colour by depth, reflections at grazing angles, no hard rim.
3. `make bench BENCH_TIER=high BENCH_ABLATE=1` and `make bench BENCH_TIER=light` -> paste into `docs/evidence/i1/budget.md` "RTX measured"; if a row is over
   budget, pick the next lever from the table (or say "take the defaults").
4. `--grey`: the bare grey box still plays (A177).

## Rules
As I1-1. No sim trunks, colliders or `core/` changes for trees or logs (that is a separate critical-C task if the owner asks for a walk-in forest).
