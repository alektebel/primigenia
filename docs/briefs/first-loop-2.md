# Brief FL2: a raider nest you can break (tracker test FL2; plan `docs/plans/first-loop.md` §4, §6)

**A167 changes:** the struct gains kind HOME (siblings, FL7); test 4 new. Everything else as before.

**Critical C: yes** (`core/`, stage logic, snapshot). Builder: Sonnet 5.5 or Codex sol, Opus-planned (this brief). Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-2`, branch `sim/first-loop-2`, from main **after FL1 and `sim/pack-defend` are merged**.

## Tracker test FL2
- **How:** new game, walk to the raider nest, bite the mound. Fight the guards that come. Keep biting until it breaks.
- **Pass if:** (grey box) the mound has an hp bar that drops with each bite; its 2–3 defenders (the guards and the big one, A158) attack you while you bite it; when it breaks the survivors run away and do not come back, the game says you found **spines** (`pua`), DNA goes up by 25, the mound stays as remains.

## Design (do not widen)
- New file `core/src/stage_nest.c`, declarations in `world.h`. Block `CpStageNests` in `CpStageWorld`: `used`, `n` (≤ 4), `CpRng rng` (seed `setup.seed ^ 0x4e455354`), and per nest: `kind` (HOME, GRAZER, RAIDER; A167: HOME's `members` are the player's siblings, filled by FL7, zero now), `x,z`, `hp,hp_max`, `members` (bit mask of wild indices), `leader`, `state` (ALIVE, BROKEN), and the fields FL3/FL4 will use, present and zero now: `beat, beat_t, call[4], call_n, call_i, scatter_t, raid_t, raid_kind, raider, eggs_held, food_x, food_z, food_left`. **Land the whole struct now** so FL3/FL4 need no further snapshot bump.
- Setup: `CpStageSetup` gets `n_nests` and `nests[4] {kind,x,z,hp,leader,members}` filled by `stage_setup.gd` from FL1's sites (HOME at the player nest, hp 0, never targetable) (setup layout change: update `LAY(...)` lists and the binding in `godot/extension/cpore_world.cpp`). No nests in setup → block unused → every hash bit-identical.
- Target id **3200+k**. `ATTACK` on a nest target: the player walks to reach (body radius + 1.5 m), each bite order deals the bite's damage (from `CP_COMBAT_MOVES[CB_BITE]` with the player's mouth level) to `hp`, no combat world; costs the bite's stamina; respects the bite cooldown. While a living guard or the big one of that nest is within 25 m, the first bite makes the nearest one start a fight with the player (existing fight start, A108 friends join; from FL7 on those are your two siblings). Other orders as today.
- Break at `hp <= 0`: `state = BROKEN`; event **34 NEST** (move 1 broken); each living member **scatters** (A158) into a flee-for-good state: runs directly away from the player to 250 m from the nest, then `gone` (hidden and untargetable like a sleeping nocturnal, never respawns; reuse the hidden path); event 34 move 2 per member gone. Drop: `cp_stage_part_find(w, pua, CP_PART_NEST)` (new source value 5), `award` +25 DNA (`CP_DNA_DOMINATE`), `eggs_held` returned to `parts.eggs`.
- Each bite on the nest: event 34 move 0, value = hp left.
- State JSON: `nests: [{id, kind, x, z, hp, hp_max, state, members:[...], leader}]`.

## Ids and formats
Snapshot **17 → 18** (check STATUS.md first; pack-defend took 17, events 32–33). Events **34** here (35 RAID and 36 BEAT are reserved for FL3/FL4: add their enum names now with a comment, emit nothing). `CP_STAGE_VERSION` stays 4 (a world without nests must not change). Re-record every `godot/scenarios/creature/*.cpstate` once and list them.

## Tests first (C, `tests/test_nest.c`, in `make test`; each fails before)
1. No nests → world hash, goldens and the 10 k tick fuzz identical to main.
2. Bite on the nest lowers hp by the bite damage; out of reach is refused (`-2`); during a fight refused (`CP_STAGE_ERR_IN_FIGHT`).
3. A guard within 25 m starts a fight at the first bite; at 26 m it does not.
4. A HOME nest is never a target (`-2`) and never breaks.
5. hp 300 with the starter's bite breaks in N bites (print N; starting value target 25–35 bites ≈ 2 min of biting with cooldowns).
6. Break → members flee and become `gone` within 400 ticks; `gone` members never target, fight or respawn; `pua` discovered with source 5; +25 DNA exactly once.
7. Save at every 50th tick of a full break run, restore, run on: hashes equal.
GDScript: `test_first_loop.gd` gets the nest in state JSON and the hp bar model; the mound swaps to a remains mesh (existing prop) on 34/1.

## Gates
`make test`, `godot-test`, `devtools`, `actions`, `play-test`, soak 5 min, e2e first quest (`first_loop=false`) and first loop 1/7/42 with the new row **nest broken** printed (band checked in FL5). Godot rules: software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid only. Commit WIP before stopping.

## Results (2026-11-27)
See `docs/evidence/first-loop/fl2-results.md`. C and Godot suites pass; a lone bot dies to the five raiders on seeds 1/7/42, so by owner decision A187 (2026-11-27) the e2e nest step is a printed result, not a check, until FL7 adds the siblings: `first_loop nest seed= broken= break_tick= bites_ordered= nest_hp= deaths= ticks= pua= dna_gain= lineage_ended= gone=`. TODO FL7: restore the gate (break, pua, DNA +25, survivors gone). The C `tests/test_nest.c` stays a gate. Nothing else was loosened.
