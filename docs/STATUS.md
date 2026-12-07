# Status

Updated 2026-12-07. Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. **Codex (separate subscription) carries work when Claude quota is low** (owner: "harness as well the codex subs"); Codex can't commit or open X, so Claude commits its work and takes its stills.

## Main (`claude/v0.1-restore`)
- Code: loop lab and matrix (with the owner fixes: pack everywhere, Garfio push, bodies never overlap, catchable fleeing foes, visible 18 m spit), CR-0 gallery and combat grid, info card (A202), gallop.
- Plans: topography rev 3, combat-roles, atlas rev 2 (species-first), growth-loop, action-anims.
- Lore: 15 atlas creatures, all **canon** (A207).
- DESIGN up to **A214** (A211 conflicts settled, A212 old tracker questions closed, A213 feel layer, A214 build limits; the last two were renumbered on 2026-12-07 after two sessions both used A211 and A212). Merged 2026-12-06: `plan/gl0-curve`, `art/canon-creatures`, `sim/species-id` (snapshot 23). Merged 2026-12-07: `plan/build-limits`. **Decision register (DR-1, merged 5a852e48):** `docs/decisions/register.json` (now 214 decisions, 728 rules, each with a status), `docs/decisions/holds/<area>.md` (what holds now; planners read this), `COVERAGE.md` (62 of 558 number and behaviour rules have a test), `make decisions-check` (0 stale citations in code, 384 warnings to triage). A new decision that changes an old one names the rule it replaces; see `docs/decisions/README.md`.

## Finished, waiting for the owner to try on the RTX, then merge
| Branch | What | How to try |
|---|---|---|
| `sim/first-loop-3` 79edf3d5 (contains `sim/cr1-multifight` 6ab7bebb) | CR-1 multi-fighter (4 foes, 2 wind-ups, 2-8 fighters at 2-7 µs a tick; 19 needs-C matrix scenarios run) + FL3 raid (egg thief, grazer sorties, help hook into FL4; balance bands asserted) | Play the first loop: watch for the egg thief, bite the raider mound |
| `game/song-world` e2710ab8 | Open-world song duel: the creature engages, faces you and holds an 8 m ring; note highway with hit flashes, combo and Perfect/Good/Miss; sing, listen, dance, show-off, mirror and bond-hop animations. Old 1-4 UI kept for voiceless species, nest grazers and kin | B near a Zanco, Rondo or Acechalunas; 1 2 3 (4 dance, 5 show-off); Tab or Esc to leave. **Fix:** island_soak stage 1 still befriends with keys 1-4 |
| `look/fix-1128` 8f8c0ed6 | Earlier shrubs, grounded trees, draped streams, high-tier water, far haze by the hour, blurred look-map zones, **dark-square grid fixed** (wet-band threshold 0.15 → 0.5 m) | Walk the valley: no dark tiles; check the ground zones and teal crowns |
| `devtools/rule-cards` c35df9ea | Rule cards (DR-2a): 35 cards (18 live, 7 differs, 10 not built), marks Y/X/N saved and imported into the register; devtools suite 3982/0. Not checked: the 18 m limit itself (dummy stands at 14 m), the sprint key, the two island cards | `godot --path godot -- --arena=rules:A211`; Tab walks, Y holds, X does not, N note |

## In flight
- `plan/body-first-motion` (Opus, brief docs/briefs/body-first-motion-plan.md): plan for body-first movement (body driven by a spring model, feet follow; root motion by size and speed in the core; real-animal data trial, owner said yes to the GPU), then the bite beat by beat. Owner order 2026-12-07: movement first, then bite, then befriending.
- `tools/decisions-dup-ids` (Sonnet, brief docs/briefs/decisions-dup-ids.md): `make decisions-check` rejects duplicate ids in DESIGN.md and the register.
- `sim/first-loop-5` da033dda is **finished** (merge after first-loop-3): quest bar, call glyphs, raid ping, First loop quest in either order. Gates: godot-test 3121/0, devtools 3987/0, play-test 251/0, six grey-box routes 423/0; `make test` fails only the accepted seed-7 routes assertion. See docs/briefs/first-loop-5-result.md.

## Also finished 2026-12-06 (waiting for merge OK)
- (merged) species-id, canon creatures.
- Content: field guide https://claude.ai/artifact/4obg5drLwcsbeR6sjPZmEo; canon cards with 3D renders (art/canon-creatures 53ff8917); content bible + herd concept merged (A208); social organs and musical traits merged (A209, A210; docs/plans/social-organs.md).

## Next (in order)
1. Owner tries the branches above and gives merge OKs (merge first-loop-3 before first-loop-5).
2. **FL6 the giant at the pass** with the *Low step* no-fight way (A204).
3. **GL-2:** the growth system in the game (A205): free part swap at nests, stage-up by lifetime DNA, complexity budget, DNA table from GL-0.
4. **Action lab** (plan/action-anims, A206): in-Godot lab, 4 variants, clip page; social moves first; pick the 5 old-lab attacks.
5. CR-4 damage types and weaknesses, which turn the combat grid's 96 flags; AT-3 part 2 (facts in C) and the journal.
6. 3D creator renders for the canon cards (https://claude.ai/artifact/Wv8jZ2Q7tqs8RN8wViBkAG; db collection `picks`).

## Waiting on the owner
- Conflicts settled: **A211** (owner "yes to all", tracker D-29 to D-41). The owner wants each confirmed live: tracker DR-2a.
- **Game does not match A211 yet** (each needs a task): `edit_anywhere` still defaults on (A211.4), 4-move kit outside first-loop mode (A211.5), `primigenia` island not in the game (A211.2), oil gland, Globo's ride and old ones not built.
- **Owner note 5b1ec7 (open):** "the trees next to the water are floating again" on `look/fix-1128`; that branch is not ready until fixed (no task yet).
- Four open decisions: D-12 arms, D-04 head bob, D-03 Truebones, D-22 extra motion references.
- **Work-in-progress limit:** 5 finished branches (first-loop-3, first-loop-5, song-world, look-1128, rule-cards); was 7 finished branches wait to merge, so no new game task starts (FL6, GL-2) until some merge.
- DR-2 (proving rules in the game): plan in `docs/plans/decision-proof.md`, not started.
- Small fix for a Sonnet: `core/src/stage_parts.c` and `tests/test_parts_nest.c` cite A32 for the cell legacy; the rule is A26.3.

## Owner, optional
- The growth plan's other 9 questions (defaults in use).
- Ideas not decided: New Game+ procedural islands; creature sharing.
- Older notes: walk and legs uphill, vertebrae, shoulders, hatch and dig animations, leaves see-through, camera setting, mountain look.

## Next free ids
Events: next free **40** (35 raid used by FL3). Snapshots: 22 CR-1 roster (on first-loop-3 and cr1), 23 species-id (on main); next free **24**. CP_STAGE_VERSION 7 on cr1/fl3/fl5 (6 on main). Terrain version 5.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan [-- --arena=song|fight|matrix|gallery|grid:A:C]`. Record the pid in `cpore-wt/_agent/owner-*.pid`.
- Owner notes land in the worktree they played from (`cpore-wt/<wt>/feedback/notes/`).
- Codex runs: `codex exec -m gpt-6.1-sol -s workspace-write --add-dir /home/diego/Desarrollo/cpore/.git "<brief>" < /dev/null`, pid in `_agent/codex-*.pid`; it needs `make -o senses-test -k test` (sandbox) and a /tmp copy of godot-cpp.
- Kill only recorded pids (agents broke this twice). Judge colour on the RTX, not software GL.
