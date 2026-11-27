# Resources inventory

Every tool, repo, skill and reference the owner has shared, with a verdict and how it fits Primigenia. Assessed 2026-11-20/21. The tracker (https://claude.ai/artifact/AVN2K7HLTX7c8fzZPgAvuR, "Tools inventory" tab) mirrors this table; ids match. **Verdicts:** use = adopt now; trial = small test first; later = when that work starts; skip = does not fit (reason given).

Project skills that turn the "use" and "trial" items into procedures: `.claude/skills/cpore-motion`, `.claude/skills/cpore-assets`, `.claude/skills/cpore-media`.

## Installed and in use
| Id | Resource | Status | Where |
|---|---|---|---|
| G1 | game-design skill (MCP Market, https://app.mcpmarket.com/dratencia/skills/game-design) | use; connected via the MCP Market connector (`mcp__claude_ai_MCP_Market_Hub__skill_game_design`). Adoption as the brief template = decision D-19 | 5-part filter: Clarity, Motivation, Response, Satisfaction, Fit; numbers must cite a source or be a starting value with a test |
| G2 | Godot / art skills: godot-shaders, godot-3d-essentials, game-feel, create-game-assets (gamedev-skills, Apache-2.0); godot-particles, godot-3d-lighting, godot-3d-materials (gd-agentic-skills, LGPL-3.0); godot (haxqer, MIT); texture-workflow, procedural-modeling (arjun988/blender-skills, MIT) | installed 2026-11-20 in `~/.claude/skills/` (user level; provenance in `~/.claude/skills/.game-skills-provenance.txt`). godot-agent-vision skipped: it captures the host screen | |
| — | Owner creator-flow reference video, `~/Desarrollo/cpore-refs/videos/creator-flow-2026-11-22.mp4` (77 s, 576×1280) | use as visual/interaction reference; never commit footage or derived frames | C1/C2 stage/HUD direction, `docs/briefs/creator-flow.md`; local reference frames in `/tmp/creator-flow-reference/` |
| V2 | FFmpeg (https://github.com/FFmpeg/FFmpeg) | use; installed (`/usr/bin/ffmpeg`) | frame sheets, side-by-side clips: `cpore-media` skill |
| — | Blender MCP bridge (in repo) | in use for assets | `tools/blender-mcp/`, `docs/BLENDER_MCP.md`, `make blender` |

## Design / UI repos (pasted list 1)
| Id | Repo | Verdict | Why |
|---|---|---|---|
| U1 | shadcn/ui https://github.com/shadcn-ui/ui · Tailwind CSS https://github.com/tailwindlabs/tailwindcss · Magic UI https://github.com/magicuidesign/magicui | skip | Our UI is Godot, not a web app |
| U2 | Lucide https://github.com/lucide-icons/lucide | use (not installed) | Consistent SVG glyphs for HUD, radial menu, creator; ISC licence. Import SVGs into Godot as textures |
| U3 | Adobe Leonardo https://github.com/adobe/leonardo | use (not installed) | Palettes from a target contrast ratio: fixes low-contrast cell tabs (phases 5–6), legible ES/EN text |
| U4 | ui-ux-pro-max https://github.com/nextlevelbuilder/ui-ux-pro-max-skill · theme-factory https://github.com/anthropics/skills/tree/main/skills/theme-factory · stitch-skills https://github.com/google-labs-code/stitch-skills · Astryx https://github.com/meta/astryx | skip | Web looks; Emil skills already set our motion rules |
| — | frontend-design https://github.com/anthropics/skills/tree/main/skills/frontend-design | already available as a user skill | For web pages (tracker, studio), not the Godot HUD |
| U5 | DESIGN.md spec https://github.com/google-labs-code/design.md | later | Becomes `docs/UI-STYLE.md` once the HUD style settles |
| U6 | Figma Context MCP https://github.com/GLips/Figma-Context-MCP · tldraw https://github.com/tldraw/tldraw | skip | No Figma in the workflow; whiteboards available as artifacts |
| U7 | Excalidraw https://github.com/excalidraw/excalidraw | later | Menu/HUD wireframes before building |
| U8 | rembg https://github.com/danielgatis/rembg | use (not installed; ask before `pip install rembg`) | Local background removal for concept/UI art cutouts |

## Video / audio repos (pasted list 2)
| Id | Repo | Verdict | Why |
|---|---|---|---|
| V1 | SAM 2 https://github.com/facebookresearch/sam2 | trial | Track real animals (and the reference clips) to measure gait timing and keypoints: research step R1. Needs a GPU model; run only with owner OK (GPU is the owner's) or CPU on short clips |
| V2 | FFmpeg | use | see above |
| V3 | Demucs https://github.com/adefossez/demucs · DeepFilterNet https://github.com/Rikorose/DeepFilterNet | later | Only if we record real sounds for the audio pass |
| V4 | Real-ESRGAN https://github.com/xinntao/Real-ESRGAN | later | Texture upscaling if needed |
| V5 | RobustVideoMatting https://github.com/PeterL1n/RobustVideoMatting · ProPainter https://github.com/sczhou/ProPainter · video-subtitle-remover https://github.com/YaoFANGUK/video-subtitle-remover · LatentSync https://github.com/bytedance/LatentSync · faster-whisper https://github.com/SYSTRAN/faster-whisper · WhisperX https://github.com/m-bain/whisperX · AutoSubs https://github.com/tmoroney/auto-subs · FunClip https://github.com/modelscope/FunClip · LosslessCut https://github.com/mifi/lossless-cut | skip (for now) | Trailer and devlog editing, not the game. LosslessCut is the pick for quick trims when trailers start |

## 3D / rig / motion repos (pasted list 3)
| Id | Repo | Verdict | Why |
|---|---|---|---|
| A1 | Agent-driven Blender: Blender MCP https://github.com/ahujasid/mcp-for-blender (we have our own bridge), the keno / Yokohara / rewind workflows (article, see below) | trial, props only (D-20) | Rocks, fossils, nest, cave dressing. Not creatures: ours are generated and rigged at runtime from the genome |
| A2 | texture-workflow, procedural-modeling skills | trial | Pair with A1 |
| A3 | AnyMachine https://github.com/apekshik/anymachine | skip | Machines rigged in Blender; our creatures are rigged at runtime. Worth reading for its script-driven rig ideas |
| A4 | UniRig https://github.com/VAST-AI-Research/UniRig · Puppeteer https://github.com/Seed3D/Puppeteer · Make-It-Animatable https://github.com/jasongzy/Make-It-Animatable · Mesh2Motion https://github.com/Mesh2Motion/mesh2motion-app | skip | Rig fixed meshes; ours are procedural |
| A5 | FreeMoCap https://github.com/freemocap/freemocap · MediaPipe https://github.com/google-ai-edge/mediapipe · Kalidokit https://github.com/yeemachine/kalidokit · GVHMR https://github.com/zju3dv/GVHMR · 4D-Humans https://github.com/shubham-goel/4D-Humans | skip | Human skeletons only. For animals use SAM 2 + SuperAnimal (DeepLabCut), see `docs/research/procedural-locomotion.md` |
| A6 | HY-Motion https://github.com/Tencent-Hunyuan/HY-Motion-1.0 · MDM https://github.com/GuyTevet/motion-diffusion-model · MoMask https://github.com/EricGuo5513/momask-codes | skip | Human (SMPL) text-to-motion, offline; no arbitrary bodies |
| A7 | three-vrm https://github.com/pixiv/three-vrm | skip | Web avatars, not our engine |

## Other
| Id | Resource | Verdict | Why |
|---|---|---|---|
| X1 | "Floating Island" three.js one-shot prompt | skip | A model-comparison benchmark, not a tool. Full text kept in `docs/research/floating-island-prompt.md` to compare agent models on a fixed task |
| X2 | "UI Moments" video, 36 loading animations | later | Pick one or two for the loading screen / creator "thinking" state; Emil rules. Local copy: `~/Desarrollo/cpore-refs/videos/ui-moments-loading-36.mp4` |
| X3 | Spore gorilla knuckle-walk video | use: main motion reference | Head level, shoulders above hips, knuckle-walk on long arms, torso rolls with each hand plant. Local copy: `~/Desarrollo/cpore-refs/videos/spore-gorilla-knucklewalk.mp4` (never commit) |
| X4 | Second twimg video from the Blender article (`lmv4sHs8MDBAgsS5.mp4`) | not downloaded | Download to `~/Desarrollo/cpore-refs/videos/` to assess |
| X5 | Andy Weir's world-building method (owner's research notes, 2026-11-21): Physics Today "Science inspires, but does not limit"; Scientific American podcast "The real science behind Project Hail Mary"; Huge Conversations (Cleo Abram) transcript; Film Threat; IFLScience; Planetary Radio Book Club | use: lore method | Derive forward from a few fixed constraints, biosphere before characters, auditable numbers in a spreadsheet, at most one physics violation, internal coherence over source data. Written as `lore/rules/derivation.md`. Medium confidence on the exact Erid figures (from summaries) |

## The agent-driven Blender article (summary)
Source: owner paste 2026-11-20 (keno "GPT Dot" builds itself and a Tesla Roadster scene in Blender; Hirokazu Yokohara's AI-only Blender test; rewind's Claude + Blender + Unreal + Meshy game pipeline, "every tool one job").
- Three routes: an agent operates Blender (editable scenes); a model is generated elsewhere (Meshy etc.) then refined; AI assists a person.
- Decide the deliverable first (still, video, game asset, print): it changes the brief. For us it is always **a game asset loaded in Godot**.
- Workflow with checkpoints: **brief → rough shapes → preview → correction → detail → final test → delivery.** Name failures precisely instead of "make it better"; keep approved camera/lighting while changing one part.
- **Five checks before an asset is usable:** turn it around; inspect the parts (separately selectable/renamable); test the actual output (load it in the game); reopen the delivered project from its files alone; estimate the final cost (render time / runtime cost).
- Procedure for us: `.claude/skills/cpore-assets`.

## Shared 2026-11-25 (owner)
| Resource | Verdict | Why |
|---|---|---|
| akella, codevember-2026 day 19 "erosion" https://akella.github.io/codevember-2026/19/ (notes: `coast-notes.html`; source: `19-erosion/`) | technique only: the repo has **no licence**, copy no code or data | Dune coast loop. Continuum dune model after Kroy, Sauermann and Herrmann (published): separation envelope, Fourier wind stress, saturation length 2 m, slides at slope 0.62, sea erosion; 0.6 m cells, about 15 min offline in Python. Candidate for desert dunes; our terrain has no wind erosion |
| Liam Tart, volumetric cloud shot (Enviro 3), X 2026-11-25; `~/Desarrollo/cpore-refs/look/clouds-liamtart-2026-11-25.jpeg` | look reference for cloud lab V0 | Blue shaded side, warm edges, haze at the base, empty sky. No code |
| EmberGen 2 alpha (text only, no link seen) | later | Paid fire/smoke simulation; try Blender bakes first. 2.0 licence and Linux support unchecked |
| Unity Labs flipbooks https://unity.com/blog/engine-platform/free-vfx-image-sequences-flipbooks | trial only | CC0 fire, smoke and explosion sheets (2016) to test a flipbook look |
| ZyFou/ProceduralTerrains https://github.com/ZyFou/ProceduralTerrains (cloud code `src/engine/sky/Cloud*.js`, `docs/clouds.md`) | use for cloud lab V0 (three.js); port ideas to Godot later; keep the MIT notice with any copied code | **MIT**, 737 stars. Slab raymarch with depth clamp, low-resolution pass, occupancy grid, sun shadowing, silver lining, sky/ground ambient; defaults 24 steps at half resolution. Skip its terrain (ours is deterministic C). "Realistic V2" not seen in the repo docs |
| ZyFou/ProceduralPlanets https://github.com/ZyFou/ProceduralPlanets | reference for the start page planet (`docs/briefs/start-page.md`) and O1 | **MIT**, Copyright (c) 2026 ZyFou. Planet, atmosphere, clouds, stars in three.js. Round 3 (2026-11-25): read `src/engine/PlanetPipeline.js` (`atmosphere()`: single scattering with Rayleigh, Mie (Henyey-Greenstein g 0.76) and ozone; `shadeOcean()`: GGX glint with wave-slope roughness, Schlick Fresnel, Beer-Lambert water column) and `Planet.js` `_syncAtmosphere()`. **Technique only, no code ported**: the integral, the LUT bake and the shader are written from scratch for our orthographic view and the canon parameters (`atmosphere.cpp`). If any of its code is ever copied, the licence text above must travel with it |
| Noniv/abyssal-garden https://github.com/Noniv/abyssal-garden (`source/src/shaders.js`, `world.js`; prompt in `prompt.txt`) | use as look and technique reference for the underwater world (G64, W7, P6); keep the MIT notice with any ported code | **MIT** (Maksymilian Dendura), 2,969 stars. Raw WebGPU with compute: kelp, caustics, half-res volumetric shafts, depth-coloured fog, surface from below, fish and mantas. Our renderer is gl_compatibility (no compute), so port ideas, not the pipeline |

## Godot and engine tools list (owner, 2026-11-25; item 1 of the pasted list was cut off)
Licences read from the GitHub API the same day. Nothing installed. "Use" still needs a brief and the no-installs rule.
| Resource | Licence | Verdict | Why |
|---|---|---|---|
| TokisanGames/Terrain3D | MIT | reference | Sculpted, textured clipmap terrain for Godot. Ours comes from the C core (rules, saves); its blending, LOD and foliage instancing are worth reading for G (ground materials) and T4 |
| RodZill4/material-maker | MIT | **use (tool)** | Node-made tiling textures (bark, soil, rock, sand, snow, skin) exported to our shaders: G1 ground materials, T1/T2 plants and rocks. Desktop app, a graph per material kept in the repo |
| effekseer/Effekseer | MIT | trial (tool) | Effects editor with flipbook export: candidate in the fire lab against CC0 sheets and Blender bakes. Not the runtime plugin (our effects are Godot particles and shaders) |
| Zylann/godot_voxel | MIT | no for the island; keep for later | Diggable voxel ground conflicts with the deterministic heightfield, nav and saves; ideas for caves and dug burrows (W5, G27) |
| recastnavigation/recastnavigation | Zlib | reference | Float navmeshes are not bit-identical across compilers; our A* must be. DetourCrowd and the corridor funnel are good reading for companions (A108) and gaps thinner than a cell (M3) |
| guillaumeblanc/ozz-animation | MIT per its repo, API says NOASSERTION: check the file | skip | Plays authored clips; our motion is procedural |
| ConfettiFX/The-Forge | Apache-2.0 | skip | For building an engine; we use Godot |
| zeux/meshoptimizer | MIT | **use (already partly)** | Godot uses it for LODs and its mesh import; run gltfpack/simplifier in the flora and rock pipeline (T0-T3) and for creature far LODs |
| Auburn/FastNoise2 | MIT | reference | SIMD noise is not bit-identical across CPUs, so not in the terrain core; fine for baking textures offline |

## Forest real lab: add-ons, CC0 assets, methods (agent 2026-11-26, A168/A169; lab in `godot/labs/forest_real/`)
Fetch scripts: `tools/forest_real/fetch_pbr.py`, `fetch_models.py`; terrain: `tools/forest_real/make_terrain.sh` (C, erosion). Never commit anything from `cpore-refs`.
| Id | Resource | Licence | Use |
|---|---|---|---|
| F1 | Terrain3D v1.1.0-stable https://github.com/TokisanGames/Terrain3D (GDExtension; only the Linux x86_64 release/debug libs and editor brushes-free add-on are committed in `addons/terrain_3d/`) | MIT | clipmap terrain, 6-texture PBR array, control map from our slope/moisture/height rules |
| F2 | Sky3D v2.1.0 https://github.com/TokisanGames/Sky3D (GDScript, `addons/sky_3d/`) | MIT (Moon/Milky Way textures: see `addons/sky_3d/ThirdParty.md`) | physical sky, clouds, screen-space aerial haze, sun light |
| F3 | ProtonScatter https://github.com/HungryProton/scatter | MIT | NOT added: own streamed MultiMesh scatter (`fr_veg.gd`) because the camera moves and the layers must rebuild at run time |
| F4 | Poly Haven textures (https://polyhaven.com/textures): `leafy_grass` (grass), `forest_leaves_04` (forest floor), `rock_wall_02` (rock), `rocky_terrain_02` (moss), `mud_forest` (mud), `river_small_rocks` (pebbles); 2K, packed albedo+height and normal(DirectX)+rough, WebP | CC0 | Terrain3D texture array, `godot/labs/forest_real/assets/pbr/` |
| F5 | Poly Haven models (https://polyhaven.com/models): `shrub_03` (a-d), `shrub_04`, `fern_02` (a-d); 1K glTF, shrub_04 decimated with Godot's meshoptimizer (`godot/labs/forest_real/tools/bake_models.gd`). `fir_sapling` and `pine_sapling_small` were downloaded and REJECTED: geometry needles collapse to a bare skeleton when decimated, and the packed atlas is not usable as cards. Conifers and broadleaf crowns are procedural (`fr_meshes.gd`) | CC0 | undergrowth |
| F6 | Particle hydraulic erosion: Hans Theobald Beyer, "Implementation of a method for hydraulic erosion" (2015); Sebastian Lague's write-up; Nick McDonald SimpleHydrology https://github.com/weigert/SimpleHydrology (MIT, discharge map idea) and SoilMachine | papers / MIT | `tools/forest_real/terrain_gen.c`: 1025^2 heightfield at 1 m, 2 M droplets, moisture = per-cell discharge |
| F7 | Mesa lavapipe (Android SDK emulator copy at `~/android-sdk/emulator/lib64/vulkan/lvp_icd.json`) | MIT | tried for Forward+ captures: crashes in the driver on this machine (see lab README); owner installs `vulkan-swrast` |
| F8 | Poly Haven textures (round 2, 2K, WebP like F4): `forest_leaves_02` (twig / needle / moss litter ground layer `litter`), `dry_ground_01` (`dry_soil`), `pine_bark` (`bark_pine`, conifer trunks), `bark_brown_02` (`bark_broad`, broadleaf trunks). Fetched with `tools/forest_real/fetch_pbr.py` | CC0 | `godot/labs/forest_real/assets/pbr/`; ground layers 6, 7 of the Terrain3D array; bark in `shaders/fr_conifer.gdshader`, `fr_leafy.gdshader` |
| F9 | Poly Haven models (round 2, 1K glTF, decimated with `tools/bake_models.gd`, textures re-saved as JPG q70-80): `dead_tree_trunk_02` (fallen log, 83k -> 2.6k tris), `tree_stump_01` (41k -> 1.3k), `rock_moss_set_01` (six mossy rocks, ~1.2k each; roughness map dropped, constant roughness), `dry_branches_medium_01` (three twig clusters, ~1.4k each) | CC0 | ground props in `fr_veg.gd` (layers `props`, `clutter`), shader `fr_prop.gdshader` |
| F10 | Water look techniques (no code copied): Beer-Lambert absorption with Pope and Fry 1997 coefficients (red 0.45 /m, green 0.07, blue 0.04); Vlachos 2010 "Water Flow in Portal 2" (SIGGRAPH) two-phase flow map; Schlick Fresnel; Dave Hoskins tileable water caustic trig loop (Shadertoy, public domain) re-written in `fr_ground_detail.gdshaderinc` | references | `shaders/fr_water.gdshaderinc` |

## WL-B1 offline mesa/canyon material reuse (2026-11-27)

No network requests or new downloads. `tools/forest_real/pack_biome.py` extracts the already-credited game atlas into lab-only AH/NR WebP
pairs. Normal Z is reconstructed from the atlas XY, GL Y is flipped to the forest lab's DX packing, roughness is a starting constant 224/255.
Source detail is retained honestly: Rock022 1024 px, Ground108/Ground079S/Gravel040 512 effective px despite their 1024 atlas slots.
The dry-ground proxy reuses F8 unchanged. No game files or originals changed.

| Id | Source URL | Licence | WL-B1 use / next download |
|---|---|---|---|
| Rock022 | https://ambientcg.com/a/Rock022 | CC0 1.0 (game textures/CREDITS.md) | bedded cliff and blocks; request original 2K Color, NormalGL, Displacement, Roughness later |
| Ground108 | https://ambientcg.com/a/Ground108 | CC0 1.0 | thermal talus; original 2K later |
| Ground079S | https://ambientcg.com/a/Ground079S | CC0 1.0 | wash sand; original 2K later |
| Gravel040 | https://ambientcg.com/a/Gravel040 | CC0 1.0 | gravel wash; original 2K later |
| Rock061 | https://ambientcg.com/a/Rock061 | CC0 1.0 | candidate warm cracked second rock set, original 2K later; not added in WL-B1 |
| dry_ground_01 | https://polyhaven.com/a/dry_ground_01 | CC0 (F8) | existing 2K dry soil; caliche proxy, not a claimed scan of caliche |

Specific future downloads and current validation limits: `docs/evidence/biome-look/mesa-1/README.md`. The URLs/CC0 provenance above come
from existing repository records; remote availability and the later original 2K files were not checked in this offline session.
