# Brief: terrain chunks ignore the visual factor (playtest notes 6ab42a, b2d7f2, d4e6a7)

Tracker test: none yet; owner playtest P1, docs/feedback/2026-11-25-star-massif-playtest.md. Files: godot/game/island/terrain_chunks.gd, tests. No C changes.

## Cause (measured 2026-11-25 on ac5801e6+docs, Star massif seed 1)
`TerrainData.visual_factor(n)` is 4 for n = 1024 but 2 for n = 1536 (Star massif: vn 3072, vcell 2.604 m). `terrain_chunks.gd` hardcodes
`CHUNK := CHUNK_CELLS * VISUAL_FACTOR` = 256 visual cells, so on this island a chunk is 666.7 m wide, not 333.3 m:
- the 24 x 24 chunks span 16 km; only 144 of 576 are on the island, the rest are clamped edge sheets outside it;
- chunk (ci, cj) uses `chunk_bounds` (64 sim cells) of another place: 44 of 144 on-island chunks rise above their culling box, worst by 813 m.
  Looking up culls chunks that are on screen (b2d7f2), leaving loose sheets and skirts (6ab42a);
- LOD distances use the same wrong boxes.
Not the cause: the camera is 2.1, 2.4 and 5.2 m above the visual ground in the three notes.

## Task
1. Make the chunk width `CHUNK_CELLS * (vn / n)` of the data in use. `build_lod_mesh` must take it too. Other users of `CHUNK` / `VISUAL_FACTOR`: grep.
   Layout-0 islands (factor 4) must stay exactly as they are.
2. Check that LOD steps and thresholds still make sense at vcell 2.6 m (STEPS up to 64 over 128 cells; geomorph lattice, skirt depth 1.15 * step * cell).
   Retune nothing without a measured reason; report it instead.
3. Check the culling box contains the visual heights including the coarse-LOD geomorph and the skirt depth of the LOD in use.
4. Test on the REAL game island (TerrainCache.game_params): chunk span equals the island, every chunk's box contains its visual heights.
   It must fail on the old code.
5. Evidence (SwiftShader/llvmpipe, xvfb, opengl3): before/after from each note's scenario.json (feedback/notes in the main checkout, read only:
   /home/diego/Desarrollo/cpore/feedback/notes) to docs/evidence/godot/chunk-factor/ as JPG. Also a frame with the camera looking at the massif
   (note 08044b) and the triangle/chunk counts before/after.
   If tearing or vanishing remains in any of the three views after the fix, say so plainly: 6ab42a is inferred, not reproduced.
6. Run make godot-test, make godot-play-test and the terrain/LOD tests. Report exact numbers. Commit to the branch; do not merge or push.

Probe: /home/diego/Desarrollo/cpore-wt/_agent/chunk-factor-probe.gd (its bounds check hardcodes the old 256).
