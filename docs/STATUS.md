# Status

Updated 2026-12-07. Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. **Codex (separate subscription) carries work when Claude quota is low** (owner: "harness as well the codex subs"); Codex can't commit or open X, so Claude commits its work and takes its stills.

**Deadline: itch.io alpha live by 2026-12-20 (A221). The dated plan is the first section of `docs/plans/alpha.md`; feature freeze 15 Dec.**

## Main (`claude/v0.1-restore`)
- Code: loop lab and matrix (with the owner fixes: pack everywhere, Garfio push, bodies never overlap, catchable fleeing foes, visible 18 m spit), CR-0 gallery and combat grid, info card (A202), gallop.
- Plans: topography rev 3, combat-roles, atlas rev 2 (species-first), growth-loop, action-anims.
- Lore: 15 atlas creatures, all **canon** (A207).
- DESIGN up to **A220** (A219 bite-only loop then two-note singing; A220 repeat-the-song design, plan docs/plans/song-repeat.md, stages SONG2-1..8 after the bite loop)
- Earlier: DESIGN up to A218 (A215 body-first plan and beat method, A216 movement-eval gate, A217 references, A218 goal is the fight and befriend loop) (A211 conflicts settled, A212 old tracker questions closed, A213 feel layer, A214 build limits; the last two were renumbered on 2026-12-07 after two sessions both used A211 and A212). Merged 2026-12-06: `plan/gl0-curve`, `art/canon-creatures`, `sim/species-id` (snapshot 23). Merged 2026-12-07: `plan/build-limits`. **Decision register (DR-1, merged 5a852e48):** `docs/decisions/register.json` (now 214 decisions, 728 rules, each with a status), `docs/decisions/holds/<area>.md` (what holds now; planners read this), `COVERAGE.md` (62 of 558 number and behaviour rules have a test), `make decisions-check` (0 stale citations in code, 384 warnings to triage). A new decision that changes an old one names the rule it replaces; see `docs/decisions/README.md`.

## Finished, waiting for the owner to try on the RTX, then merge
| Branch | What | How to try |
|---|---|---|
| `sim/first-loop-3` 79edf3d5 (contains `sim/cr1-multifight` 6ab7bebb) | CR-1 multi-fighter (4 foes, 2 wind-ups, 2-8 fighters at 2-7 µs a tick; 19 needs-C matrix scenarios run) + FL3 raid (egg thief, grazer sorties, help hook into FL4; balance bands asserted) | Play the first loop: watch for the egg thief, bite the raider mound |
| `look/fix-1128` 8f8c0ed6 | Earlier shrubs, grounded trees, draped streams, high-tier water, far haze by the hour, blurred look-map zones, **dark-square grid fixed** (wet-band threshold 0.15 → 0.5 m) | Walk the valley: no dark tiles; check the ground zones and teal crowns |

## In flight
- **Direction change 2026-12-09 (A226):** the owner played the wind-up card (marked it no; "it should open its mouth then close it", A225) and asked for a more melee-like style tried with blobs. `lab/blobs` (Sonnet, running, brief docs/briefs/blob-lab.md, tracker LAB-1): `--blob-lab`, four fight styles, all 15 moves, kits, foe brains, marks. Stage 2 (LAB-2): flying, canopy, digging, swimming, climbing. Stage 3 (LAB-3): four bonding styles. BITE-2/3/4 stop until the owner picks a style.
- **Merged 2026-12-09 (022f0bbd):** `combat/bite-beat-1` + `tools/eval-fight-courses`: foe wind-up 600 ms, foe bite x1.55, mouth opens then shuts (the mid wind-up pose rears the head up; the owner has not seen it), wind-up card, play-test fix; movement-eval baseline is now `baseline-f05a9d86`. Gate quick PASS, godot-test 4269/0, devtools 4244/0, play test 251/0. `sim/first-loop-5` un-parked: an agent is merging main into it (brief docs/briefs/first-loop-5-update.md); it must merge main again now that the bite landed. Blob lab: stages 2 (modes) and 3 (bonds) built on `lab/blobs-modes` / `lab/blobs-bonds`; an agent integrates both into `lab/blobs`. Next: five combat experience presets in the lab (Duelist, Brawler, Hunter, Pack leader, Jaws).
- **Merged 2026-12-09:** `ship/first-build` (`make ship`), `data/movement-labels`. The packaged Linux build starts on the owner's RTX; it prints `scenario slot1.json: snapshot format is newer or older than this build reads` for an old save (needs a clear message, fix list 16-17 Dec). `tools/movement-label` (labelling tool) is finished, not merged: the owner opened it and no label was saved (keys or just closed: not known).
- Plan `docs/plans/body-first-motion.md` (A215): B1 → C1 → B2 → B3 → B4, D1; then the bite beat by beat.
- **Parked until the bite loop is done (A220.11):** `sim/first-loop-3`, `sim/first-loop-5`. **`game/song-world` merged 2026-12-07** (A220.9); the island test bonds through the song duel only with the clock slowed to 0.2 (software GL too slow for the bot), so nobody has bonded at real speed in the open world yet.
- `ship/first-build` (Sonnet, brief docs/briefs/ship-first-build.md, tracker SHIP-1): first Windows and Linux export from main, wine smoke test, butler script.
- `combat/bite-beat-1` 60f4e10d (tracker BITE-1): wind-up card (`--arena=beats:bite`, L cycles 300/500/600/800 ms, Q/E dodge), foe wind-up 600 ms (A222), foe bite x1.55 (A223, starting value, cliff at 1.57), play-test fix (251/0 there). Pack bands back (45.5 % alone, 79 % with a friend); one-on-one table off (Espinodo 96.5 %, mirror 98 %, Garfio 0 %); a wild Espinodo does not engage a passive player at damage >= 1.5 (unexplained). Quick movement-eval gate FAILS on it: cause is stale scripted fight timing, not worse movement (docs/briefs/bite-windup-length-result.md). **Not merged: waits for the owner to play the card and for the eval fix.**
- `tools/eval-fight-courses` (Sonnet, running 2026-12-08, brief docs/briefs/eval-fight-courses.md, cut from the bite branch): fight courses react to the foe, scripted player cannot be KO'd, face_foe skips dodges, gate print crash (`eval_gate.py:260`) fixed. Does not re-take the baseline: that is the owner's word (A216.2).
- **Movement labels (A224):** `data/movement-labels` 58aa69a2 finished: 59 past owner judgements in `docs/evidence/loco/labels/seed.jsonl` (34 off, 24 good); finding: the owner's most frequent complaints (too slow, gallop, starts/stops, turns) have no eval check. Tracker M10.1; owner to say whether their quotes may stay in git. `tools/movement-label` (Sonnet, running, brief docs/briefs/movement-label-tool.md, M10.2): labelling mode `--label`, fight courses on the 17 player-met bodies first.
- **Owner steer (A218):** movement is good enough; the work is to unlock the fight and befriend loop. Bite beat by beat first.
- **movement-eval merged (59755ca1, A216):** `make movement-eval` (about 10 min quiet, far longer when loaded), `movement-eval-quick` (about 100 s), `movement-eval-gate` (fails on a regression for the starter + canon set or the zoo set; warns on the random bank; refuses a branch that edits the ruler unless `--eval-change`), replay `godot --path godot -- --zoo-case=<body>:<course>` with overlay. Baseline `baseline-74f4c3c6`: starter + 15 canon, 578 cases, 80 % trip a check, plausibility 0.50; worst five are all `fight_dodge`. False alarms: 4 of 15 judged by eye (27 %), 13 checks not yet auditable from stills. Not covered: swimming, shove, ragdoll, flight. Triage: docs/evidence/loco/movement-eval/baseline-74f4c3c6/triage.md.
- `anim/body-first-b1` d5290e23: **parked, unmerged** (A218.3). The stop is visible (off / subtle / clear / bold) but ends in a deep crouch; starts not better; trotter slides. Needs the owner's look only if a beat needs it.
- Muybridge plates (52) in `~/Desarrollo/cpore-refs/muybridge/`; references are Muybridge and papers only (A217).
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

## Known failure on main
- (fixed 2026-12-09 by the bite merge) `make godot-play-test`: 251 checks, 1 failure on a fresh build of main (5122d87a, before song-world): "during an enemy wind-up the action weight is >= 0.99 after the first 4 frames" (46 of 54 frames bad). Cause not found; the wind-up agent (combat/bite-beat-1) is asked to find and fix it. The main checkout's compiled core was last built 30 Nov: run `make godot` there before playing. **Update 2026-12-08:** cause found (the test read a pack sibling, and `spit` vs `spit_far`); fixed in `play_test.gd` on `combat/bite-beat-1`, not on main yet.
- `ship/first-build` 496e1dc8 finished: `make ship` makes Linux and Windows builds (141 / 151 MB zips), both reach the island (Windows under wine), same world hashes on all three builds. **Waits for the owner's merge OK**; unverified: real Windows, real GPU, sound, input.

## Waiting on the owner
- Conflicts settled: **A211** (owner "yes to all", tracker D-29 to D-41). The owner wants each confirmed live: tracker DR-2a.
- **Game does not match A211 yet** (each needs a task): `edit_anywhere` still defaults on (A211.4), 4-move kit outside first-loop mode (A211.5), `primigenia` island not in the game (A211.2), oil gland, Globo's ride and old ones not built.
- **Owner note 5b1ec7 (open):** "the trees next to the water are floating again" on `look/fix-1128`; that branch is not ready until fixed (no task yet).
- Four open decisions: D-12 arms, D-04 head bob, D-03 Truebones, D-22 extra motion references.
- **Work-in-progress limit:** 4 finished branches (first-loop-3, first-loop-5, song-world, look-1128); was 7 finished branches wait to merge, so no new game task starts (FL6, GL-2) until some merge.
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
