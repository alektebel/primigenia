# Status

Updated 2026-12-01, end of session 6 (resume tomorrow). Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. **Codex (separate subscription) carries work when Claude quota is low** (owner: "harness as well the codex subs"); Codex can't commit or open X, so Claude commits its work and takes its stills.

## Main (`claude/v0.1-restore`)
- Code: loop lab and matrix (with the owner fixes: pack everywhere, Garfio push, bodies never overlap, catchable fleeing foes, visible 18 m spit), CR-0 gallery and combat grid, info card (A202), gallop.
- Plans: topography rev 3, combat-roles, atlas rev 2 (species-first), growth-loop, action-anims.
- Lore: 15 atlas creatures, all **canon** (A207).
- DESIGN up to **A207**.

## Finished, waiting for the owner to try on the RTX, then merge
| Branch | What | How to try |
|---|---|---|
| `sim/first-loop-3` 79edf3d5 (contains `sim/cr1-multifight` 6ab7bebb) | CR-1 multi-fighter (4 foes, 2 wind-ups, 2-8 fighters at 2-7 µs a tick; 19 needs-C matrix scenarios run) + FL3 raid (egg thief, grazer sorties, help hook into FL4; balance bands asserted) | Play the first loop: watch for the egg thief, bite the raider mound |
| `game/song-world` e2710ab8 | Open-world song duel: the creature engages, faces you and holds an 8 m ring; note highway with hit flashes, combo and Perfect/Good/Miss; sing, listen, dance, show-off, mirror and bond-hop animations. Old 1-4 UI kept for voiceless species, nest grazers and kin | B near a Zanco, Rondo or Acechalunas; 1 2 3 (4 dance, 5 show-off); Tab or Esc to leave. **Fix:** island_soak stage 1 still befriends with keys 1-4 |
| `look/fix-1128` 8f8c0ed6 | Earlier shrubs, grounded trees, draped streams, high-tier water, far haze by the hour, blurred look-map zones, **dark-square grid fixed** (wet-band threshold 0.15 → 0.5 m) | Walk the valley: no dark tiles; check the ground zones and teal crowns |
| `plan/gl0-curve` 229f78f9 | GL-0 paper growth curve, retuned per A206: kill 12, carcass 6, bond 6, recruit 12 DNA × tier; both paths 1,349 DNA; stage-ups at 10/64/150/240/337 min; validator 77/77 | Docs only: merge on OK |

## In flight (stopped at shutdown)
- `sim/first-loop-5` **WIP 93fd1f25** (Codex round 2 interrupted): FL5 quest bar, call glyphs, raid ping, the First loop quest (either order), loop bot.
- **Not passing:**
  - pacing bands: friend too fast or too late, evolution early;
  - seed 7 friend-first lineage loss;
  - seed 42 nest-first quiet approach;
  - devtools: 20 scenario hashes; play-test: 1 wind-up weight.
- Round 2 was fixing these with the GL-0 thresholds. Gates were not rerun; read docs/briefs/first-loop-5-result.md, then resume Codex or a Sonnet.

## Also finished 2026-12-06 (waiting for merge OK)
- `sim/species-id` 782430c8: per-species tables sized to the roster with asserts (UBSan/ASan test), cousin ids as `cousin:<gen>` keys, lore slug as the lasting species key with round-trip test; snapshot 23. Note: main's first-loop e2e seed 42 fails the raider mound (pre-existing; FL3/CR-1 retune fixes it).
- Content: field guide https://claude.ai/artifact/4obg5drLwcsbeR6sjPZmEo; canon cards with 3D renders (art/canon-creatures 53ff8917); content bible + herd concept merged (A208); social organs and musical traits (A209) being designed by Fable on plan/social-organs.

## Next (in order)
1. Owner tries the 3 branches above and gives merge OKs (merge first-loop-3 before first-loop-5).
2. Finish FL5, then **FL6 the giant at the pass** with the *Low step* no-fight way (A204).
3. **GL-2:** the growth system in the game (A205): free part swap at nests, stage-up by lifetime DNA, complexity budget, DNA table from GL-0.
4. **Action lab** (plan/action-anims, A206): in-Godot lab, 4 variants, clip page; social moves first; pick the 5 old-lab attacks.
5. CR-4 damage types and weaknesses, which turn the combat grid's 96 flags; AT-3 part 2 (facts in C) and the journal.
6. 3D creator renders for the canon cards (https://claude.ai/artifact/Wv8jZ2Q7tqs8RN8wViBkAG; db collection `picks`).

## Owner, optional
- The growth plan's other 9 questions (defaults in use).
- Ideas not decided: New Game+ procedural islands; creature sharing.
- Older notes: walk and legs uphill, vertebrae, shoulders, hatch and dig animations, leaves see-through, camera setting, mountain look.

## Next free ids
Events: next free **40** (35 raid used by FL3). Snapshots: 22 CR-1 roster (on first-loop-3 and cr1), 23 species-id (sim/species-id); next free **24**. CP_STAGE_VERSION 7 on cr1/fl3/fl5 (6 on main). Terrain version 5.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan [-- --arena=song|fight|matrix|gallery|grid:A:C]`. Record the pid in `cpore-wt/_agent/owner-*.pid`.
- Owner notes land in the worktree they played from (`cpore-wt/<wt>/feedback/notes/`).
- Codex runs: `codex exec -m gpt-6.1-sol -s workspace-write --add-dir /home/diego/Desarrollo/cpore/.git "<brief>" < /dev/null`, pid in `_agent/codex-*.pid`; it needs `make -o senses-test -k test` (sandbox) and a /tmp copy of godot-cpp.
- Kill only recorded pids (agents broke this twice). Judge colour on the RTX, not software GL.
