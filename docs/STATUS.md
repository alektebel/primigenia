# Status

Updated 2026-11-30, end of session 5. Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. Older history: git log of this file.

## Main (`claude/v0.1-restore`)
Contains everything through the big merge (5947d2d8) plus the merged plans:
- topography rev 3 (8.3 × 8.5 km);
- combat-roles;
- the lore for 15 creatures;
- the species-first atlas rev 2 and VISION (A201, A204).

DESIGN is up to **A205**. **Main fails 4 `test_flora` recipe checks** (new lore plants, no recipes); the fix is on `ui/info-card`.

## Update 2026-11-30 evening
- Merged to main: loop-lab-2, cr0-gallery, info-card, gallop, plan/growth-loop (A205).
- **Finished, waiting for the owner:** `sim/cr1-multifight` 6ab7bebb (CR-1 multi-fighter; all gates green; the 19 needs-C scenarios run; 2-8 fighters 2-7 µs a tick); `game/song-world` e2710ab8 (open-world song duel: the creature engages, faces you and holds an 8 m ring; note highway; sing, listen, dance, show-off, mirror and bond-hop animations. island_soak stage 1 still uses keys 1-4, fix it); `look/fix-1128` 8f8c0ed6 (dark-square grid fixed: the wet-band threshold was 0.15 m, now 0.5 m; owner to re-check on the RTX); `plan/action-anims` ad6fd6f5 (73 actions, 23 exist; in-Godot action lab with 4 variants and a clip page; 3 owner questions).
- Codex (committed by Claude): `sim/first-loop-3` (FL3 raid on CR-1; all gates green; balance bands asserted; e2e 1/7/42 44/0) and `plan/gl0-curve` 3a5dadf0 (paper curve flags befriend 1810 vs hunt 936 DNA: retune).
- Next: owner tries the song duel and CR-1, then merge; GL-0 growth paper curve; the action lab (social first); 3D creator renders for the canon cards (https://claude.ai/artifact/Wv8jZ2Q7tqs8RN8wViBkAG); FL3 raid on CR-1.

## Finished branches waiting for the owner (older list) (try on the RTX, then merge)
| Branch | What | Notes |
|---|---|---|
| `ui/info-card` 8fa16ef5 | A202 info card, top left: name, diet, friendship ring, temperament, Old-one badge (explicit list), weakness hint, "?" for unlearned facts, ES/EN | **Also fixes main's 4 flora failures.** Facts learned on the GDScript side for now (AT-3 part 2 puts them in C). Stills in docs/evidence/info-card/{en,es}/ |
| `lab/loop-lab-2` 0ddc22e1 (contains `fix/play-1128`) | Fight and social matrix with the question cards; owner fixes: pack and own-species recruit in every new game, the Garfio push, body keep-out, camera after the creator; **bodies never overlap; fleeing creatures catchable (chase sprint, lunge, runners tire after 6 s); spit is a visible projectile up to 18 m with a real dodge** | Gates green. `CP_PACK_JOIN_BASE` 24→20 to keep Garfio + friend at 76 %. Owner's RTX window (pid 71001, `-- --arena=matrix`) runs this build |
| `sim/cr0-gallery` eb02649d (from loop-lab-2) | CR-0: attack gallery (`-- --arena=gallery`, 47 cards) and `make combat-grid` (950 cells, 33 s, heat map docs/evidence/combat-grid/grid.jpg; `-- --arena=grid:ATTACK:CREATURE`, F = next flagged cell) | 104 real cells, 846 stand-ins; 96 weakness contradictions, all expected until CR-4 (damage types). Peck, pounce and charge can't finish fights: a balance question |
| `anim/gallop` 12726937 | Sprint gallop: near-constant cadence (2.9→2.0 Hz), long flight phase, a leap every ~5 strides; jog stays a trot (Fr 1.8 switch) | Starter foot-slip down. Hexapod and centipede already slid at sprint before this change: needs its own pass. Clips in docs/evidence/gallop/ |
| `look/fix-1128` 180cbd5f | Earlier shrubs back; trees grounded at every LOD; streams draped on the terrain; high-tier water; far haze tinted by the hour; look-map zones blurred (no hard rectangles) | **Not right yet:** the ground shows mint vs grey zones; teal crowns behind the lake are probably one species' palette, not haze. The owner should look on the RTX and drop N notes in that view |

## In flight
- `sim/cr1-multifight` (from loop-lab-2): CR-1 multi-fighter. Done so far: core, lock-on, the raider nest defending 3 at a time (CP_STAGE_VERSION 7, snapshot 22).
- Left: e2e seeds 7 and 42, turning the 19 "needs C" matrix scenarios into runnable ones, the pre-pass rerun and the cost per tick.
- Stopped at shutdown: **WIP a09540f5**. To rerun: first-loop e2e seeds 7/42, first-quest e2e, make test, devtools; then turn the 19 needs-C scenarios runnable and rerun the pre-pass.

## Next (in order)
1. Owner tries and approves; then merge: info-card (fixes main), loop-lab-2, cr0, cr1, gallop, look (after the RTX check).
2. Finish CR-1, then the **FL3 raid** (needs CR-1), FL5, FL6.
3. CR-4: damage types and weaknesses (turns the grid's 96 flags), then CR-2/3 roles, CR-5 combos, CR-7 fliers (combat-roles.md order; after the alpha except as noted).
4. AT-3 part 2 (facts in C) and the journal screen; AT-4 species calls and motifs (*Low step* also lures the pass Coloso, A204).
5. A198 valley hunt; A190 menu fly-in; I1-3 undergrowth; the hexapod/centipede sprint pass.
6. Not started: TOPO-0 preview tool; sound plan (ambience, calls, themes A196).

## Owner to decide or do
- Merge OKs above.
- Look at the look branch on the RTX: ground zones, teal crowns.
- Mark canon on the 15 new creatures. Offer: one page of 15 cards.
- Proposed, not decided: new procedural islands after the ending (New Game+); creature sharing.
- Older notes still open: unstable walk and legs uphill, vertebrae, shoulders, hatch and dig animations, leaves see-through, a camera setting, mountain look.

## Next free ids
C events: next free **40** (39 song). Snapshots: 21 song, **22 CR-1 roster** (on cr1); next free **23**. CP_STAGE_VERSION **7** on cr1 (6 on main). Terrain version 5.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan [-- --arena=song|fight|matrix|gallery|grid:A:C]`. Record the real pid in `cpore-wt/_agent/owner-*.pid`.
- Owner notes land in the worktree they played from (`cpore-wt/<wt>/feedback/notes/`).
- Repeat in every brief: kill only pids you recorded (two agents broke this on 11-28).
- Software-GL colours mislead (ground tint, haze): judge colour on the owner's RTX.
