# Status

Updated 2026-11-29, end of session 4 (resume tomorrow). Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. Older history: git log of this file.

## Main (`claude/v0.1-restore`)
Holds everything through the big merge 5947d2d8:
- FL2, FL4 and FL7 (siblings, slots, portraits);
- loop lab fight and song arenas, own-species recruit (in the arena);
- C trees, I1-1 and I1-2 realistic ground, alpha-tools;
- speeds and face-off;
- plans: loop-lab, world-atlas, topography (rev 1), pack-roles;
- DESIGN up to **A202**.

## Finished branches waiting to merge (owner to try or approve)
| Branch | What | State |
|---|---|---|
| `lab/loop-lab-2` 2c28199f (contains `fix/play-1128`) | **Fight and social matrix** (`-- --arena=matrix`, F10 > World > Loop lab > Matrix), with the owner's play fixes merged in | 45 fight + 20 social scenarios. Tab cycles; Enter or scenario end opens one question at a time (looks, feels, felt, what was off, free text); A/B; R restarts. Push-instead-of-hit 1.1 %, all legitimate (roar fear, dodges). Gates green (pack-test timing passes alone). The owner's RTX copy predates the question cards: relaunch. |
| `fix/play-1128` 0f6ba9da | Owner notes 11-28 | Pack and slots in **every** new game with U own-species recruit; attack on a returning creature engages (Garfio push fix); player keep-out from bodies and creator creatures over 120 cm not used as the start body; camera restore after the creator. Golden change world-1 and world-987654321. Gates green. |
| `look/fix-1128` 371c772a (WIP) | Shrubs back to earlier look, trees grounded at every LOD (test), streams draped on the drawn terrain, high-tier water shader | **Open:** a high-tier still of the n1 lake (`look_1128_stills.gd` with `CPORE_LIT=1 only=n1`); check the lake edge after the near_river change. Cyan crowns are the approved C haze on very dark caramillo crowns at ~335 m, also in main; the owner should judge on the RTX. |
| `lore/atlas-batch` aedee942 | Lore for all 15 atlas creatures; dune sea is canon F28; cryo gland is legendary (A199); sky habitat | Checks green. Owner: check the F28 wording; Globo is a tether ferry in lore versus lifting in the combat plan; mark canon (offer: one page of 15 cards). |
| `plan/combat-roles` d45aef7d | Multi-fighter (4 foes + player + 3 friends), 8 roles, synergies, attack gallery, weaknesses, full attack × creature grid (`make combat-grid`, heat map) | **3 owner questions:** cap of 4 foes with 2 wind-ups at a time; weak ×1.5 / very weak ×2 / resist ×0.5 with a hint after the first hit; Globo lifts the player? Then CR-0 (gallery and grid, 2.5 d) and CR-1 (multi-fighter, 5 d, before the alpha, FL3 needs it). |
| `plan/topography-2` 79d31661 | Island rev 3: 8.3 × 8.5 km, 52 km², forest 33 %, main path ~7.9 h, 100 % ~20 h, central plain broken up | Owner to OK. 2.5 km² still featureless, which needs the feature-limit raise. Preview `docs/evidence/topography/2026-11-28-draft3-9km.jpg` (worktree plan-topography-2). |

## Next (in order)
1. Relaunch the matrix build for the owner; owner OK → merge loop-lab-2 (and play-1128 with it), look/fix-1128, lore, plans.
2. **Opus revises the atlas to species-first (A201):** field journal, species-motif Low Song, per-seed species variety and checker, giants as nature. Also update VISION (pillars and arc).
3. Combat: after the 3 answers, CR-0 then CR-1; then FL3 raid, FL5, FL6.
4. **Creature info card, top left (A202):** name, diet (carnivore/herbivore...), friendship level, temperament; "?" for facts not yet learned (field journal, A201).
5. **Running as a gallop** with big leaps when fast (owner note 92a551): use the cpore-motion skill and reference clips.
6. A198 valley hunt (alpha); A190 menu fly-in; I1-3 undergrowth under the C trees.
7. TOPO-0 preview tool; after the alpha: atlas queue, TOPO-1..6, Tejedora webs, creature-stage content.

## Older open owner notes (`python3 tools/feedback/notes.py list`)
- Unstable walk; legs going uphill; texture feels wrong.
- Dig animation; egg-hatch animation.
- Vertebrae and joints too big; shoulders detached.
- Leaves see-through over the creature; a semi-permanent camera setting.
- Mountain look.

Each becomes a task or tracker row when touched.

## Proposed, owner has not decided
- New procedural islands after the ending (New Game+).
- Creature sharing (export/import, later online).
- A one-page creature canon picker.
- A "Late game" section in the atlas, with its risks.

## Next free ids
C events: 34 nest, 35 raid (FL3), 36 beat, 37 face-off, 38 giant (FL6), 39 song; next free **40**. Snapshots: 18 FL2/FL7, 19 face-off, 20 FL6 reserved, 21 song; next free **22**. CP_STAGE_VERSION 6. Terrain version 5.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan [-- --arena=song|fight|matrix]`. Record the real pid in `cpore-wt/_agent/owner-*.pid`.
- Owner notes land in the worktree they played from (`cpore-wt/<wt>/feedback/notes/`), not in main's feedback folder.
- **Kill rule broken twice this session** by look agents (`ps | grep` kills). Repeat the rule in every brief: only pids you recorded.
- The core fight takes one wild fighter at a time until CR-1.
- Lore council: `bash -ic` for the key; copy planet_canon.md and the ctx/cmap json into the runs dir first.
