# Brief FL7: siblings, the three shared slots, recruit and disband (tracker test FL7; plan `docs/plans/first-loop.md` §3; A137, A167)

**Critical C: yes** (setup roster, pack, a new input). Builder: Sonnet 5.5 or Codex sol, Opus-planned (this brief). Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-7`, branch `sim/first-loop-7`, from main **after FL2 merged** (it uses the HOME nest kind). Built before FL3.

## Owner extension: AL-3 (A174, 2026-11-27)

The owner explicitly extends this task with `docs/plans/alpha.md` AL-3: hatch and every evolution start with **three active allies of the player’s species**, with portraits and health on the right. This supersedes the older two-followers/third-at-home and two-occupied/one-free wording below. The three shared slots become available through death or disband and fill by befriending/recruiting. Keep the FL3 hook a stub.

If family setup needs POD fields, extend FL2’s **unreleased snapshot 18**, leave `CP_STAGE_VERSION` unchanged, and record the layout change and validation in `first-loop-7-result.md`. Do not edit STATUS.md; leave changes uncommitted for Claude review.

## Tracker test FL7
- **How:** new game on the grey box. Look at the nest: three siblings of your species. Walk away; two follow you. Bite something hostile; they fight beside you. Open the slots panel on the right, send one home, call it back at the nest.
- **Pass if:** three named siblings at the nest; two follow from the start and fight with you; the panel shows 3 slots (2 siblings + 1 free); disband sends a sibling home and it stays there; calling it within 15 m brings it back; a sibling that dies is gone for good.

## Design (do not widen)
- **Spawn:** when `setup.n_family` > 0 (3 for first-loop games, 0 otherwise), reset appends that many wild entries **after the island roster and before any evolve** in the `CP_STAGE_RESERVE_FAMILY` budget (`world.h` comment: the reserve exists for this), profile and lineage = the player's (made the way `cp_stage_evolve` makes a cousin, not a `CP_STAGE_SPECIES` row), home = the HOME nest, placed by the setup within 11 m of the nest (positions from `stage_setup.gd`, not the C RNG). They become the HOME nest's `members` (FL2 struct) and start with trust `CP_SOC_BOND_TRUST`. `n_family` = 0 → no entries → every hash bit-identical.
- **Start:** at tick 0 the two siblings nearest the player enter pack slots 1-2 with `cp_stage_pack_add` (event 32, target -1). The third stays home (its roam is the nest's 11 m circle).
- **Input `CP_STAGE_RECRUIT`** (append after `CP_STAGE_QUEST`; target = wild index, must be within 15 m): a bonded creature not in a slot → first free slot (32); refused with new `CP_STAGE_ERR_PACK_FULL` when all 3 are taken, `-2` out of range, `CP_STAGE_ERR_REFUSES` if not bonded. A slotted companion → leaves (33, `CP_PACK_LEFT_DISBAND` = 7, appended to the enum), walks to its own nest (siblings HOME, grazers their nest) and stays bonded. Not during a fight (`CP_STAGE_ERR_IN_FIGHT`).
- **Grazer bonds** made by FL4 when the slots are full are bonded and waiting; this brief only gives the order that brings them (FL4 writes the waiting rule; until then a full pack refuses as today).
- **Death:** unchanged A108 path (33/3); a dead sibling leaves the HOME mask and never respawns.
- **Godot:** C-backed siblings replace `family.gd`'s visual ones when `first_loop` (keep `family.gd` for the old loop); names from a seeded list in GDScript; right-side slots panel (3 portraits, hp, a disband button per slot; a click, keys picked so they do not clash with FL5's gift keys; the recruit verb on a bonded target in the verb bar). UI motion per AGENTS.md (ease-out, ≤ 250 ms, press scale 0.97, nothing on keyboard actions, never from scale 0).

## Ids and formats
No snapshot change expected (HOME members live in FL2's `CpStageNests`; slots are A108's). If a field turns out to be needed, take the next free snapshot from STATUS.md and say so. Events 32/33 reused. Input kind appended; check STATUS.md that no other branch appended one meanwhile. `CP_STAGE_VERSION` unchanged.

## Tests first (C, `tests/test_pack.c` + `tests/test_nest.c`; each fails before)
1. `n_family` 0 → hashes, goldens and the 10 k tick fuzz identical to main.
2. `n_family` 3 → 3 entries of the player's species after the roster, HOME mask = them, trust = bond; an evolve afterwards still finds a cousin slot.
3. Tick 0: slots 1-2 = the two nearest siblings; the first raider fight is joined by both (A108 join delay unchanged).
4. Recruit: bonded in range joins; full → `ERR_PACK_FULL`; disband → 33/7, walks home within 600 ticks, stays bonded; recruit again at home works; in a fight refused.
5. A dead sibling never returns (run 20 000 ticks).
6. Save/restore every 50th tick through a disband-recruit run → hashes equal.

## Gates
**FL7 must restore the nest gate (A187):** FL2's e2e nest step in `godot/game/tests/first_loop_e2e.gd` (`_loop_break_nest`, marked `TODO(FL7)`) only prints its result because a lone bot cannot beat the five raiders. With the two siblings it must again fail unless the mound breaks (50-75 % band per the FL2 brief), `pua` is found, DNA is +25 and the survivors are gone; turn the printed values back into `check(...)` calls.

`make test`, `godot-test`, `devtools`, `actions`, `play-test`, soak 5 min, e2e first quest (`first_loop=false`) and first loop 1/7/42 printing `sibs=2` at tick 0 and `sibs_lost`. Godot: software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid only. Evidence: `docs/evidence/first-loop/fl7-slots.jpg` (panel + siblings). Commit WIP before stopping.
