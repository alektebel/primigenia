# Brief FL6: the giant guards the pass (tracker test FL6; plan `docs/plans/first-loop.md` §5, §6, §8; A165, A166, A167)

**Critical C: yes** (new stage block, combat flags, species row, snapshot). Builder: Sonnet 5.5 or Codex sol, Opus-planned (this brief). Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-6`, branch `sim/first-loop-6`, from main **after FL5 and FL6a merged**; prefers face-off-2 merged (lock turn rate, committed lunge). If face-off-2 is not merged, build the giant's charge and turn limit inside `stage_giant.c` with the same numbers and say so; face-off adopts them.

## Tracker test FL6
- **How:** after your first evolution (or before, if you dare), go to the pass. Bite the giant once to see it shrug it off. Then either dig a pit (four holes close together) or use the sinkhole, stand behind it and provoke the giant, or drop fruit into the pit; bite its sides with your pack while it is stuck. Another run: climb to the ledge and push boulders onto it. Walk out through the pass.
- **Pass if:** bites on the standing giant barely scratch it and it always turns to face you; it charges in a straight line and falls into a pit on that line; trapped, it cannot turn and side bites hurt; rocks from the ledge hit when timed; the pass is open once it is down; it took 5–8 minutes.

## Design (do not widen; all numbers starting values, checked by the tests below)
1. **Species row 8 "Coloso"** (`CP_STAGE_SPECIES_DEFINED` 8 → 9; one of the 4 reserved rows): 4 legs, radius 3.2 m, hp 1200, moves swat and charge, temperament territorial, diurnal. Spawned only when `setup.giant` is set (first-loop on grey box v1), at the `Pass guard` mark, inside the roster cap.
2. **Block `CpStageGiant`** in `core/src/stage_giant.c` (declarations in `world.h`): `used`, index, state {GUARD, ALERT, CHARGE, RECOVER, BAITED, TRAPPED, CLIMB, WAIT_BELOW, DOWN}, timers, charge line, guard point, pits[4] {x, z, r, kind NATURAL|DUG}, trap pit, boulders[8] {state, `CpLaunchBody`}, shed timer, bait pit, fruit left, `crossed`, `CpRng` seeded `setup.seed ^ 0x4749414e`. Hashed only once `used`.
3. **Towering** (combat, by size not species): if the defender's radius ≥ 3 × the attacker's and the defender is not `low`, the hit's damage × 0.1, no bleed, no stagger; applies to every move (bite, spines, spit). Combat creatures gain `low` and `turn_lock`, zero for everyone else, so `combat-*` goldens stay byte-identical.
4. **Facing:** lock turn 4 × √(0.6/3.2) = 1.73 rad/s (face-off formula). **Swat:** front 120°, reach 4.5 m, wind-up 10 ticks, 30 damage, 4 m knockback. **Charge:** on any hit or a player within 10 m in its front: roar 10 ticks, then a committed straight lunge of 19 m (6 radii) toward where the player stood at the last roar tick, no turning; recovery 30 ticks.
5. **Height leash and guard zone:** it never enters ground more than 4 m above the `Pass guard` floor; it never leaves 40 m from `Pass guard`; inside the slot it chases at its own run speed. A player standing > 4 m above its reach ends the fight (lock lost); the giant goes WAIT_BELOW at the nearest reachable point under the player, pacing 3 m sideways every 30–50 ticks (its RNG) with a 20-tick roar between steps.
6. **Pits:** the natural one at the `Sinkhole` mark, r 3.5 m; a dug one when 4 holes (`stage_dig.c`, unchanged dig verb) have centres within 2.0 m of their centroid → r 3.0 m, event 38 "pit formed". Max 4 pits. **Trap:** the giant's centre enters a pit with r ≥ 0.8 × its radius → TRAPPED 150 ticks (snaps to the pit centre, `low` = 1, `turn_lock` = 1: facing change exactly 0), then CLIMB 30 ticks (turning at half rate, still `low`), then free (GUARD or the fight goes on). Pits persist; no limit on traps.
7. **Bait:** carried food (FL4's flag; a fruit bush, target 3302, 5 fruits, 30–40 m from the pass inside the valley, eat verb picks one) given with `GIFT` to a pit target (3400+k) lies in it; a GUARD giant within 40 m walks straight to it (BAITED) and falls in. Bait or pits outside the guard zone are ignored.
8. **Fights:** provoking starts a normal fight (existing start; A108 pack joins). A bait trap starts the fight at the moment of the trap. Pack companions hold at ≥ 6 m from a standing towering foe and go for its sides (± 90° from its facing, strike band) when it is `turn_lock`ed.
9. **Boulders:** 8 at the `Ledge lip` (target 3500+k), 20 kg; one sheds every 200 ticks while fewer than 8 remain. An `ATTACK` order in reach pushes one off: `cp_launch_start` at 1.5 m/s horizontal away from the ledge, then 8 × `cp_launch_step` per tick with `cp_launch_drag_k(20000)`, ground = the terrain height under it. Hit if it lands within the giant's radius + `cp_launch_radius_mm`: damage = KE / 15 J (KE from `cp_launch_speed_mms` at landing; ≈ 200 from 15 m), × 1.5 if trapped, not reduced by towering; no damage to the player's side (A121). Events 38 pushed / hit / missed. Godot shows the landing ring from `cp_launch_fly` while a boulder is targeted.
10. **Down:** hp 0 → DOWN, carcass (food), +50 DNA (`CP_DNA_DOMINATE` × 2), event 38 down. The player within 6 m of `Pass out` after that → 38 "pass crossed" once. Quest: conditions `giant_down`, `pass_crossed`; steps 6-7 of "First loop"; "Further" offered after `pass_crossed`.
11. **Godot:** the FL6a silhouette becomes the C-backed giant (scaled existing body, no new art); trapped pose (lowered, legs splayed); roar/wind-up pose on the first wind-up tick; pit decals for dug pits; boulder props fall along the C flight.

## Ids and formats
Snapshot: **next free above main** (expected 20: FL2 took 18, face-off 19; re-check STATUS.md). Event **38 GIANT** (37 is held for face-off). Targets 3302, 3400+k, 3500+k. No new input kind. `CP_STAGE_VERSION` unchanged. Re-save every scenario once and list them. Next free after this: event 39.

## Tests first (C, `tests/test_giant.c`, in `make test`; each fails before)
1. No giant → hashes, goldens, 10 k tick fuzz identical; `combat-*` goldens byte-identical.
2. Towering: starter bite on a standing giant = exactly 0.1 × the normal damage, no bleed; on a trapped one × flank (1.25 side, 1.5 back); spines the same; boulders unreduced.
3. Facing: a companion circling at 3 m/s at 5 m is within 60° of the giant's front on ≥ 90% of standing ticks; trapped, facing change is exactly 0.
4. Charge: a pit centre within 1.0 m of the charge line traps on 200/200 seeds; 4 m off the line never.
5. Bait in a pit inside the zone traps; outside the zone ignored.
6. Dug pit: 4 holes within 2.0 m → r 3.0 and "pit formed"; 3 holes → no pit.
7. Height leash: the giant never stands > 4 m above the guard floor (full-run scan); a player on the ledge ends the fight within 10 ticks and the giant is WAIT_BELOW.
8. Boulders: landing point equals `cp_launch_fly`; damage formula exact; × 1.5 trapped; shed timing; no friendly damage.
9. Slip-past: a scripted sprint through the slot during a charge recovery is caught or swatted back on ≥ 95% of 200 seeds.
10. Balance (200 seeds, printed): you + 2 siblings + 1 grazer, pit route: median 2 traps, ≤ 3 on 90%; you alone, pit route: down within 10 traps on ≥ 50%; rocks only: down within 14 pushes on 90%; mean siblings lost ≤ 0.5; beatable before evolving.
11. Save/restore every 50th tick through a full giant run → hashes equal.

## Gates
`make test`, `godot-test`, `devtools`, `actions`, `play-test`, soak 5 min, first quest e2e (`first_loop=false`), first-loop e2e on 1/7/42 × 2 orders with the giant rotation of plan §8 (dug / rocks / sinkhole, each twice) and the rows **first trap or rock hit 6600–9000, giant down 9000–11400, pass crossed 9300–12000, giant phase 3000–4800 ticks, deaths before the pass ≤ 2**. Godot: software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid only.

## Evidence
`docs/evidence/first-loop/fl6-trapped.jpg` (trapped giant, pack on its sides), `fl6-rocks.jpg` (landing ring and a falling boulder), `fl6-map.jpg` (pits, charge lines, boulder landings from one run), the 6-run timing table in the commit message. Commit WIP before stopping.
