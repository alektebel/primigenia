# Brief: biome look round 1, mesa and canyon on Star massif (A172)

**Tracker test (new, proposed id WL-B1):** "Mesa and canyon look (RTX)". How: run the lab on the RTX, presets canyon eye, canyon 30 m,
mesa cliff foot, mesa aerial. Pass if: it is clearly the Star massif canyon and mesa (same shapes), the walls show layered strata with talus
at their feet and dark varnish streaks, the canyon floor reads as a dry wash at the 0.8 m eye, there is no visible tiling, and every preset
holds ≤ 16.6 ms at 1080p. Plan: `docs/plans/world-look.md` §1 (mesa row), §3.4, §4.

**Where:** branch `lab/biome-look-1` from `lab/forest-real` (after `lab/forest-real-2` has merged into it, or in parallel if this branch only
adds files: `bl_*.gd`, `bl_play.tscn`, `data/crops/`, new includes), worktree `/home/diego/Desarrollo/cpore-wt/biome-look-1`. Same Godot project
`godot/labs/forest_real/` (reuses Terrain3D, Sky3D, the env and the scatter), new main scene `bl_play.tscn`. Lab code: Sonnet 5.5 or Codex.
No `godot/game/`, no `core/` edits.

## Two crops of the real island (Star massif, seed 1, the frozen desc)
`build/terrain_cli crop --desc build/island/star_f0.isl --crop X,Z,1024 --out …` (`apps/terrain_cli.c write_crop`, sim grid 5.21 m):
- **Canyon:** centre (−560, 700): the canyon channel (−430, 400) → (−600, 760), 42 m wide, 100 m walls; the badlands (−560, 1000, r 400 m,
  relief 130 m); Split Spire (−640, 920).
- **Mesa:** centre (−1060, −560): plateau r 270 m, 50 m cliff, top 490 m (the generator's cap rock is above ~342 m, layers every 47 m with dip
  +0.025 x −0.018 z: `core/src/terrain.c`, `godot/game/shaders/rock.gdshaderinc` lines 50-150).
Check the exact command and the desc path in the Makefile (`ISLAND_F0`) before use.

## Steps (one commit each, numbers are starting values)
0. **Assets.** Pick CC0 sets (Poly Haven / ambientCG; search: red sandstone, layered sandstone, dry cracked clay, desert sand, canyon gravel)
   and reuse the game's Rock022 (strata) and Ground108 (talus) from `godot/game/textures/CREDITS.md` sources. 2K, packed like the lab.
   Record each in `docs/RESOURCES.md` (id, URL, licence).
1. **Crop refinement tool** `tools/forest_real/crop_refine.c` (or a `terrain_gen.c` mode): read the crop, bicubic to 1 m, add droplet erosion
   with a strata-aware erodibility (cap rock 0.3 x, soft layers 1.5 x, so cliff edges undercut and talus builds at the foot) and thermal talus at 34°,
   then **clamp to the visual-erosion budgets** (`godot/extension/visual_terrain.cpp`: 0.4 m on walkable ground, 0.06 m at water, 10 m on steep rock).
   Writes the same data files the lab loads (height, control, colour, flow) plus a strata phase map. Report max |refined − sim surface| by class.
2. **Strata include** `shaders/bl_strata.gdshaderinc`: the generator's cap-rock function and the cosmetic bedding bands ported from the game's
   `rock.gdshaderinc` (same period and dip, so the bands line up with the shape), per-band colour and roughness variation (cream, ochre, red,
   grey-purple), band thickness noise, applied triplanar on faces steeper than 40°, through Terrain3D's shader override in the lab.
3. **Material rules** (in the crop tool's control map and the include): strata on faces; talus layer on aprons below cliffs (thermal mask);
   sand and gravel in washes (flow); caliche on flat tops; **desert varnish**: dark streaks running down vertical faces from the cap rock
   lip, stronger where water runs over the edge (flow above the face), noise-broken; a pale undercut band under the cap rock.
4. **Scatter** (lab streaming model): fallen blocks at cliff feet (rock meshes, CC0 or the game's `prop_rock` style, sized 0.5-4 m, denser
   near the wall), rounded boulders in washes, sparse dry shrubs and grass tufts on the badlands (density from moisture), dead snags. Mesa top:
   tundra tussocks and lichen (the region's climate biome is tundra).
5. **Light and air.** Warm low sun preset (dawn/dusk), dusty yellow haze, stronger bounce off canyon walls (SDFGI on the RTX tier); a light tier
   without SDFGI/fog must still read.
6. **Presets and stills.** 1 canyon floor eye 0.8 m looking up-canyon, 2 canyon 30 m, 3 rim of the canyon looking down, 4 mesa cliff foot eye
   0.8 m, 5 mesa from 150 m, 6 badlands with Split Spire. Software GL stills of each.

## Checks (in `docs/evidence/biome-look/mesa-1/README.md`, JPG)
- Shape kept: max |refined − sim surface| within the budgets; a side-by-side of each crop from 150 m against the game's P0 review still of the same spot.
- Texel density ≥ 400 px/m within 5 m at presets 1 and 4; tiling score at presets 1, 2, 4 at or below the forest round's value.
- Popping: 30-frame dolly test < 0.06 per-frame luminance change in each LOD band.
- Frame-time ratio on software GL vs forest round 2 presets ≤ 1.10; counts table per preset; the RTX number is the owner's (F3 overlay).
- "For the game" list: the recipe as a `biome_looks.json` draft row, the includes, which game maps (relief, vmaps, material, biome) replace the lab data.

## Rules
Same as `docs/briefs/forest-real-2.md`: software GL only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first, no GPU flags,
no installs beyond recorded CC0 downloads, no pushes, kill only recorded pids, never `pkill`/`killall`, no `cpore-refs` in git, commit WIP
before stopping, end with the owner's RTX command.
