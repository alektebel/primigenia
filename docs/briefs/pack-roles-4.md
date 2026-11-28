# Brief pack-roles-4: big fights (16 fighters, swarm member, reinforcements) and the gates for a field of 6 and 8 (tracker test PK4; plan `docs/plans/pack-roles.md` §1, §8, §9.1)

**Pillar:** 3 (the pack is yours), 1 (friends outside the pack matter), 5 (60 fps). **Critical C: yes** (combat layout). Builder: Sonnet 5.5 or Codex sol for C; Sonnet 5.5 for the bench and Godot. Worktree `/home/diego/Desarrollo/cpore-wt/pack-roles-4`, branch `sim/pack-roles-4`, from main **after pack-roles-3 merged** and after FL3 (if FL3 has already built several wild foes in one fight, reuse its joiner rule).

## Tracker test PK4
- **How:** (1) Owner runs the bench on the RTX: `make bench` with the new `pack 5`, `pack 6`, `pack 8` spots (player + N + 4 foes fighting in the dressed valley). (2) Fight ring "army" preset: field 8 with an Alfombrilla swarm member, near a befriended Rondo nest, vs a giant stand-in. Pause 4 times.
- **Pass if:** bench rows meet F1 for each N that is to open; in the ring the 3 reinforcements arrive 8-12 s after the first blow with a "+3 from the Rondo nest" tag; the swarm member's bodies drop one by one as it is hurt; in 3 of 4 pauses you can say what the foe is about to do and what 3 named members are doing (R2). Field 6 opens only with F1, F2, R1 passing at 6; field 8 likewise at 8 plus R2.

## Design
- **`CB_MAX_CREATURES` 8 → 16** (`combat.h`). Every `[CB_MAX_CREATURES]` array grows (combat world, pack `threat[]`, hit buffers). Arena goldens and the tourney must stay byte-identical (they never exceed 8 fighters; hash loops run over `n`). Anything that hashes a fixed-size array (pack `threat[]` [code stage_pack.c:69]) hashes only the first `combat.n` entries from now on, under `roles_on`; old worlds keep the old loop.
- **Multi-wild fights:** a wild fighter of the same fight's hostile group (nest defenders, a swarm, a raid) within 25 m joins as team 1 by A108-like join rules. Up to 4 foes. If FL3 built this, reuse it.
- **Reinforcements:** in a fight within 40 m of a befriended nest (FL2 nest struct) that is a boss fight (a giant, or a flagged boss spawn) or a raid on your nest: up to 3 adult members join team 0 after 80-120 ticks [S] (hash of seed and fight start, no RNG), with role rules, no slot, no capacity, no trust. They walk home when the fight ends. Event: reuse 32 with a flag if the field allows, else one new id.
- **Swarm member:** a combat creature with `bodies` k (3-6 [S]), hp pool, damage × live share, each lethal-sized hit removes one body (k decreases, hp pool keeps the remainder), a footprint radius that grows with k. Costs one field slot and 2 capacity points. Godot draws k bodies as a visual-only flock around the C position (positions not in the sim; seeded by its id).
- **Field cap 6 and 8:** `field_cap` table extended (6-7 capacity → 6, 8-10 → 8) **behind a build flag per step** that the owner turns on after the gates pass. Until then the capacity is spent on guards and on the reinforcement count (+1 reinforcement per 2 unused capacity points, max 3).
- **Bench (`make bench`):** spots `pack 5/6/8`; scripted fight with N members + 4 foes for 30 s; prints avg, p95, GPU and CPU ms per tier (AL-5 format). Core bench: 16-fighter combat tick p95.
- **R1 occlusion counter:** in the ring and a headless Godot run, raycast from the game camera to 9 points on the active foe's silhouette on each wind-up frame; % visible. Printed per N.

## Ids and formats
From `docs/STATUS.md` at start: snapshot bump (combat layout, swarm fields, reinforcement state), `CP_STAGE_VERSION` +1, one event if 32 cannot carry the reinforcement flag. Write the ids into STATUS.md.

## Tests first
1. Arena goldens, `combat-*`, tourney byte-identical; `roles_on` = 0 worlds identical in trace to main.
2. 16 fighters (player + 8 + 3 + 4) for 10 000 ticks: replays bit-identical; save/restore every 50th tick equal; core tick p95 ≤ 1 ms on the dev CPU (F2) [S].
3. Swarm: k drops by one per lethal-sized hit; damage scales with k; never negative; k = 0 is dead.
4. Reinforcements: only in boss or raid fights near a befriended nest; ≤ 3; join window 80-120 ticks; leave at the end.
5. **Damage-sponge check (plan §9.1):** giant stand-in hp fixed; time-to-kill falls monotonically for the intended mix at N = 5, 6, 7, 8 (200 seeds). Late army (N = 8, 5+ roles, 4+ synergies, ranks 3) vs an ordinary species ≥ 98 % in ≤ 20 s, vs the giant stand-in ≥ 90 % with ≤ 1 member lost.
6. R1 at N = 5, 6, 8: foe ≥ 50 % visible on ≥ 90 % of wind-up frames; print the table.

## Gates
As pack-roles-3, plus `make core-bench`, `make bench` (software GL run only for correctness; the frame numbers come from the owner's RTX run), godot-test, devtools. Evidence: `docs/evidence/pack-roles/pk4-*.jpg` (army fight, swarm bodies, reinforcement tag) and the bench and R1 tables in the result section. Software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid only. Commit WIP before stopping.
