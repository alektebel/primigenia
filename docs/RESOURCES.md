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

## Ground textures in the game (I1-2, 2026-11-27)
The lab's CC0 ground sets, already recorded on `lab/forest-real-2` as F4 and F8, packed by `tools/bake_ground_textures.py` into two Texture2DArray atlases in `godot/game/textures/ground/` (credits in `godot/game/textures/CREDITS.md`). No new downloads.
| Id | Resource | Licence | Use |
|---|---|---|---|
| F4 | Poly Haven textures (https://polyhaven.com/textures): `leafy_grass` (grass), `forest_leaves_04` (forest floor), `rock_wall_02` (rock), `rocky_terrain_02` (moss), `mud_forest` (mud), `river_small_rocks` (pebbles); 2K, packed albedo+height and normal(DirectX)+rough, WebP | CC0 | Terrain3D texture array, `godot/labs/forest_real/assets/pbr/ and, packed, `godot/game/textures/ground/` (terrain_lit, high tier only)` |
| F8 | Poly Haven textures (round 2, 2K, WebP like F4): `forest_leaves_02` (twig / needle / moss litter ground layer `litter`), `dry_ground_01` (`dry_soil`), `pine_bark` (`bark_pine`, conifer trunks), `bark_brown_02` (`bark_broad`, broadleaf trunks). Fetched with `tools/forest_real/fetch_pbr.py` | CC0 | `godot/labs/forest_real/assets/pbr/ and, packed, `godot/game/textures/ground/` (terrain_lit, high tier only)`; ground layers 6, 7 of the Terrain3D array; bark in `shaders/fr_conifer.gdshader`, `fr_leafy.gdshader` |

## Smithsonian Open Access 3D scans (fetched 2026-12-20, A246)
Shape references and bases for body parts (teeth, jaws, skull forms). Files live outside the repo in `~/Desarrollo/cpore-refs/scans/smithsonian/` (with `SOURCES.md`); the raw scans are not committed. Source: the public mirror of the Smithsonian Open Access archive kept by Harvard Law School Library Innovation Lab, `https://data.source.coop/harvard-lil/smithsonian-open-access/` ("a mirror of public domain data archived from the Smithsonian Institution's Open Access S3 bucket"). Each object's own record in that archive (`metadata/edan/...`) lists its 3D package with `access: CC0`; checked for all nine. Each folder's `scene.svx.json` carries the viewer's default text "(c) Smithsonian Institution. All rights reserved.": that is the viewer file, not the object's licence. Not checked: the object pages on 3d.si.edu (the site refuses automated requests). The archive has no bovid horns, claws, talons or bird beaks: those need another source. Any part derived from a scan names it in the credits file (`tools/ship/CREDITS.txt`) even though CC0 does not require it.

### Smithsonian CC0 3D scans (Harvard LIL mirror)

Source: Smithsonian Open Access 3D, via the Harvard LIL mirror https://data.source.coop/harvard-lil/smithsonian-open-access/ (fetched with curl, one request at a time).

Archive licence statement (mirror README, https://data.source.coop/harvard-lil/smithsonian-open-access/README.md): "This is a mirror of public domain data archived from the Smithsonian Institution's Open Access S3 bucket" (Smithsonian Open Access = CC0). Object-level statement: in the object's own EDAN record (metadata/edan/<unit>/<shard>.txt, url = the record id) the `3d_voyager` media entry whose URL is `https://3d-api.si.edu/voyager/3d_package:<uuid>` carries `usage: {access: CC0}`. Note: the Voyager scene.svx.json in each folder carries a generic `(c) Smithsonian Institution. All rights reserved.` string in its asset block; that is the Voyager default, not the object licence (the EDAN record is the object licence). Not checked on the 3d.si.edu object pages (site returns 403 to curl).

| short name | what it is | object record (EDAN) | CC0 evidence | download URL | file | size B | triangles | bbox | fetched |
|---|---|---|---|---|---|---|---|---|---|
| mammoth-skeleton | Woolly mammoth, Mammuthus primigenius (whole mounted skeleton; tusks, molars) | edanmdm:nmnhpaleobiology_3447777 (http://n2t.net/ark:/65665/3a0f8f423-9320-45fc-93c0-6f5cabd957bf) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhpaleo/af.txt: `3d_voyager` package 341c96cd-f967-4540-8ed1-d3fc56d31f12, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/341c96cd-f967-4540-8ed1-d3fc56d31f12/woolly-mammoth-150k-1024-low.glb | woolly-mammoth-150k-1024-low.glb | 986452 | 150000 | 1921x3445x5080 (mm) | 2026-12-19 |
| megalodon-tooth | Megalodon tooth, Carcharocles megalodon, USNM V 10333 | edanmdm:nmnhpaleobiology_3421187 (http://n2t.net/ark:/65665/3df1abf73-9545-44c4-8f5b-6301cc94e840) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhpaleo/ad.txt: `3d_voyager` package 106e215b-a829-40c6-8e4d-dfba37350f36, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/106e215b-a829-40c6-8e4d-dfba37350f36/carcharodon-megalodon-%28usnm-v-10333%29-150k-1024-low.glb | carcharodon-megalodon-(usnm-v-10333)-150k-1024-low.glb | 738832 | 150000 | 122x43x145 (mm) | 2026-12-19 |
| diademodon-skull | Diademodon tetragonus (cynodont, USNM V 23352): skull with teeth | edanmdm:nmnhpaleobiology_3450132 (http://n2t.net/ark:/65665/344db1ac5-149c-4ff1-982d-19513e74e094) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhpaleo/77.txt: `3d_voyager` package 6758ddb3-2eea-49ad-89e2-a2973e7143eb, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/6758ddb3-2eea-49ad-89e2-a2973e7143eb/usnm-v-00023352-diademodon-tetragonus--150k-1024-low.glb | usnm-v-00023352-diademodon-tetragonus--150k-1024-low.glb | 1008604 | 150000 | 228x193x88 (mm) | 2026-12-19 |
| thrinaxodon-skull | Thrinaxodon liorhinus (cynodont, USNM V 22812): skull with teeth | edanmdm:nmnhpaleobiology_3450090 (http://n2t.net/ark:/65665/3014039cd-8663-4996-8895-44e7862bf91e) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhpaleo/1a.txt: `3d_voyager` package e0ac6fea-5384-4787-9abc-cdfffec833c1, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/e0ac6fea-5384-4787-9abc-cdfffec833c1/usnm-v-00022812-thrinaxodon-liorhinus-seeley-150k-1024-low.glb | usnm-v-00022812-thrinaxodon-liorhinus-seeley-150k-1024-low.glb | 1110584 | 150000 | 227x101x70 (mm) | 2026-12-19 |
| proalopecopsis-skull | Proalopecopsis haughtoni (gorgonopsian, sabre-toothed predator): skull (file named synapsid-fossil) | edanmdm:nmnhpaleobiology_3449928 (http://n2t.net/ark:/65665/3cfcbd8a7-a142-42ac-9fdc-2a47aff247c6) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhpaleo/3e.txt: `3d_voyager` package 7f87a348-923f-4f4c-8b99-8754ee39196a, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/7f87a348-923f-4f4c-8b99-8754ee39196a/synapsid-fossil-150k-1024-low.glb | synapsid-fossil-150k-1024-low.glb | 1077472 | 150000 | 222x115x86 (mm) | 2026-12-19 |
| ontocetus-tooth | Ontocetus oxymycterus (fossil walrus-like pinniped), tooth/tusk, USNM V 10923 holotype | edanmdm:nmnhpaleobiology_3446197 (http://n2t.net/ark:/65665/3654eed16-49b1-42be-978c-59d3d43b9128) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhpaleo/db.txt: `3d_voyager` package 436bba7a-4593-4802-a281-4b426e9ba7f1, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/436bba7a-4593-4802-a281-4b426e9ba7f1/ontocetus-oxymycterus-tooth-%28usnm-v-10923%29-150k-1024-low.glb | ontocetus-oxymycterus-tooth-(usnm-v-10923)-150k-1024-low.glb | 700516 | 150000 | 96x74x95 (mm) | 2026-12-19 |
| papio-cranium | Hamadryas baboon, Papio hamadryas, USNM 258502: cranium (large canines) | edanmdm:nmnhvz_7289702 (http://n2t.net/ark:/65665/32e614c13-3ce2-48e3-8e9a-d3f38811bad0) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhmammals/35.txt: `3d_voyager` package 0fc5ad79-626e-45ea-8b56-ab60cbd75895, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/0fc5ad79-626e-45ea-8b56-ab60cbd75895/USNM258502_cranium_-600_dec-150k-1024-low-nondraco.glb | USNM258502_cranium_-600_dec-150k-1024-low-nondraco.glb | 1690992 | 149999 | 114x210x89 (mm) | 2026-12-19 |
| papio-mandible | Hamadryas baboon, Papio hamadryas, USNM A49732: mandible | edanmdm:nmnhvz_7424616 (http://n2t.net/ark:/65665/37588e26d-da72-47d9-adbb-260285b91010) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhmammals/c0.txt: `3d_voyager` package 241fa451-5d11-443c-8cc6-3025200eb35f, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/241fa451-5d11-443c-8cc6-3025200eb35f/USNMA49732_mandible_-400-150k-1024-low-nondraco.glb | USNMA49732_mandible_-400-150k-1024-low-nondraco.glb | 935228 | 150000 | 72x93x46 (mm) | 2026-12-19 |
| gorilla-cranium | Western lowland gorilla, Gorilla gorilla gorilla, USNM 574138: cranium (sagittal crest, canines) | edanmdm:nmnhvz_7071972 (http://n2t.net/ark:/65665/38b8ed7a2-b2a6-48a3-8f8c-278d512ba5c1) | https://data.source.coop/harvard-lil/smithsonian-open-access/metadata/edan/nmnhmammals/35.txt: `3d_voyager` package 007d262e-2ff0-45a7-b820-b923d395b055, access CC0 | https://data.source.coop/harvard-lil/smithsonian-open-access/3d/007d262e-2ff0-45a7-b820-b923d395b055/USNM574138_Cranium_-600_dec-150k-1024-low-nondraco.glb | USNM574138_Cranium_-600_dec-150k-1024-low-nondraco.glb | 1638120 | 150000 | 179x321x162 (mm) | 2026-12-19 |
