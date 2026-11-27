# Brief I1-3: grass species, ground clutter, props, decals, contact darkening (AL-4)

**Tracker:** AL-4. Pillar 5 (and 4: sight lines kept). Plan: `docs/plans/i1-forward-plus.md` §2.4, §4 rows 3 and 5.
**Where:** branch `look/i1-3-scatter` from main after I1-2 merged, worktree `/home/diego/Desarrollo/cpore-wt/i1-3-scatter`. Sonnet 5.5 or Codex.
**Pass if:** at the 0.8 m eye the valley floor has varied grass in clumps, pebbles/twigs/fungi, mossy rocks, logs and stumps that sit in the ground;
nothing stands on the nest, the marks, the channel centre lines or the pass; grass ≤ 1.2 ms and clutter+props+decals ≤ 0.8 ms GPU; main thread ≤ 1 ms/frame for streaming.

## Steps (one commit each)
1. **Grass species.** In `godot/game/island/grass.gd` keep the torus model; add two MultiMeshes (fine alpha cards, seed-head grass) beside today's blade
   (tussock, half width 0.026 m), counts within the current `grass` setting total; `grass.gdshader`: 12 % dry (half broken short), two-scale colour noise,
   clumping noise, backlight 0.35 (lit variant), root darkening 0.4 -> 1 over 30 %; density x look weight (meadow 1.0, forest 0.25, bank 0.5, keep-outs untouched).
   Values from `fr_veg.gd:394-412`. `off=grass` ablation key.
2. **Models.** From `lab/forest-real-2:godot/labs/forest_real/assets/models` copy `rock_moss_set_01`, `dead_tree_trunk_02`, `tree_stump_01`,
   `dry_branches_medium_01` `.res` + textures into `godot/game/actors/props/ground/` (RESOURCES F9). Procedural pebbles, cones, fungi, sticks from
   `fr_meshes.gd` ported as static functions.
3. **`godot/game/island/ground_scatter.gd`.** Chunk streaming after `fr_veg.gd:847` `_update_streams` and `:475` `_gen_layer`: generation on
   `WorkerThreadPool`, seeded by `hash(chunk, world seed)`, main thread applies at most one chunk per frame (FrameProfile bucket `scatter`).
   Clutter: 24 m chunks, radius 30 m, no shadows, densities `fr_veg.gd:454`. Props: 64 m chunks (fewer draw calls than the lab's 48), radius 100 m,
   shadows on (lever), one per 100-300 m², sunk 20-40 %. Reads `look_tex`, slope, wetness. **Placement rules:** props ≤ 0.45 m above ground where the
   slope is walkable, taller only on > 35°; skip keep-outs from `greybox.look.json` and points failing `StageSetup.trunk_free` margins
   (`godot/game/stage/stage_setup.gd:102`). Visual only: no colliders, no entity ids, not saved.
4. **Prop shader.** `godot/game/shaders/prop_ground.gdshader` from `fr_prop.gdshader` (moss on up faces, `fr_contact` 0.5 -> 1 over 25 cm, dithered fade
   at 60-80 m clutter / 85-100 m props); light-tier variant via the `scene_out` path (unlit-ramp as `prop_rock.gdshader`).
5. **Decals (high tier only).** AO blob under props, leaf drifts against logs (`fr_veg.gd:764` `_make_decal`), max 420, `off=decals`.
6. **Light tier.** Props within 40 m without shadows, no clutter, no decals; the grass species stay.

## Checks
- Counts per bench spot: draw calls (≤ 1,500 high, ≤ 600 light), instances, VRAM; software-GL frame ratio ≤ 1.10 light tier vs I1-2.
- A test: no prop or clutter instance inside any keep-out, and no prop > 0.45 m on walkable cells (seeds 1/7/42).
- FL1 framing test green; new check: the far needle and both hollow markers unoccluded from the hatch camera.
- `first_loop` e2e green in both looks; the scatter is hidden in grey.
- Popping dolly through the clutter and props fade bands < 0.06. Stills JPG in `docs/evidence/i1/step3/`.

## What the owner checks on the RTX
Walk the valley floor at the creature's eye: grass variety and clumps, clutter under the forest edge, logs and rocks sitting in the ground, no
prop on paths or nests, nothing popping as you walk. `make bench BENCH_TIER=high BENCH_ABLATE=1` -> `grass`, `clutter`, `props`, `decals` rows and the p95.

## Rules
As I1-1. No changes to sim placement, trunks, `core/` or descs.
