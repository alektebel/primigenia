# pointer-1 (T1): pointer mode in the C core — free movement in a fight, kept target, auto-bite, heavy bite

Pillar: the core loop is playable (VISION; A227). Decision: **A232** (the fight is the pointer fight; text in main's `docs/DESIGN.md`, `/home/diego/Desarrollo/cpore/docs/DESIGN.md`), A229 (function first, naive animation). Tracker test: LAB-4 → PF-1 (owner plays the slice: click to move, click to attack, right click to dash against one foe in the real game).
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-1`, branch `combat/pointer-1`, cut from `sim/first-loop-5` f185d75f (multi-foe fights, `CP_STAGE_LOCK` 24, `friend_pick`, snapshot 24, `CP_STAGE_VERSION` 8). No merge, no push.
Plan this is the first task of: `docs/plans/pointer-fight.md` on main (seven tasks; this one reserves every field the later ones need).
Spec for behaviour: the lab on branch `lab/blobs`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab/godot/lab/blobs/` (`styles/pointer.gd`, `core/chase.gd`, `core/impact.gd`, `data/tunables/pointer.json`, `impact.json`, `friend.json`). Read only.

## Facts found by the planner (check them, do not trust them)
- The fight core runs at 10 Hz (`CB_HZ 10`, `CP_STAGE_DT .1f`).
- Under face-off rules (`fo_move()`, `plan` case `CB_V_MOVE` in `core/src/combat.c`) the player's heading is split along the line to the foe; backing away stands still unless hit in the last 0.5 s. So click-to-move does not work in a fight today.
- `CB_V_ATTACK` throws one move and `finish_move()` returns the order to idle; GDScript re-sends it.

## Scope
1. **Pointer mode flag**, off by default, set from setup (like `setup["multi"] = 1`; if `CpStageSetup` is not in the snapshot, keep the flag in world state). **Everything below is inert when it is off**: `make test`, combat goldens, replay goldens, `test_nest.c`, `test_pack.c`, `test_faceoff.c`, `test_multifight.c` results must be bit-identical with the flag off.
2. **Reserve, once, every field the plan needs** (zero now, hashed only while pointer mode is on): pointer flag; dash charges, refill ticks, invulnerable ticks, dash state; heavy level; per-foe chase ticks, give-up ticks, "target was in my wedge at wind-up start" flag, open ticks, reposition ticks; per-friend rest state. **Snapshot 25, `CP_STAGE_VERSION` 9.** Stage verb **25** reserved for DASH (enum only; rejected for now with a clear error), events **40 OPENED** and **41 GAVE_UP** reserved (enum only). Update the version pins in tests and re-save scenarios the way `first-loop-5-update-result.md` describes (`godot/devtools/tools/regen_scenario.gd`, recorded hashes must not change with the flag off).
3. **Free movement in a fight (pointer on):** GO / HEADING moves the player in the world direction asked, at run speed with the existing sprint latch, while the body keeps facing its target. Backing away works at full speed. When the player is outside every engaged foe's reach (2.5 m, tunable constant), speed is 1.1 × the fastest engaged foe's chase speed, never below the player's own sprint. No slow or root on the player when hit.
4. **Kept target and auto-bite (pointer on):** an attack order with a repeat flag keeps the target after `finish_move`; the player closes in by itself and bites every 8 ticks while in reach; a move order suspends biting but keeps the target, and biting resumes when the player is in reach and not moving. `CP_STAGE_LOCK` switches target.
5. **Heavy bite:** hold level 1..6 carried in `dir` (as spit's hold is): damage up to ×2 at level 6, recovery 3 → 5 ticks, linear between.
6. **Bridge:** `godot/extension/cpore_world.cpp` accepts the setup flag and exposes the new per-fighter fields (charges, refill, invulnerable, open ticks, repeat/target) in the fighter dictionaries. No Godot input change in this task (that is T3); do not turn pointer mode on in `stage_setup.gd`.

## Measure and report (the planner could not determine)
- Do wild fighters run in at sprint in a stage fight (`CB_CTX_FAR` × `CB_STAGE_SPRINT_K` needs `ctx_on`)? What are the chase speeds of Garfio, Espinodo and a raider, against the player's run and sprint?
- Does the input log / `cp_stage_replay_run` need a version gate for the repeat flag and heavy level? Handle it and say how.
- Whether the setup struct is in the snapshot.

## Tests: new `tests/test_pointer.c` (in `make test`)
- Pointer on: a heading straight away from the foe moves the player away at run speed from tick 1; pointer off: the old stand-still behaviour is unchanged.
- Outside reach the player's speed is ≥ 1.1 × the chaser's for Garfio, Espinodo and a raider; the gap grows over 5 s.
- Auto-bite: one attack order gives a bite every 8 ticks for 10 s while in reach; a move order suspends it; it resumes; a lock on a second foe switches target.
- Heavy bite: damage and recovery at levels 0, 3, 6.
- Verb 25 is rejected with its error; events 40/41 never fire.
- Replay: the same input log gives the same hash twice (`cp_stage_replay`), pointer on.
- Pointer off: every existing C suite and golden unchanged (state counts in the note).
Numbers are starting values from the lab (A232); mark them so in the code with the test that checks them.

## Suites (counts in the note)
`make -k test` (known: `tests/test_routes.c:79`), `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`, the six first-loop routes (expect the same 410 checks / 3 pacing failures / 0 deaths as before; nothing new may fail), `python3 tools/loco/eval_gate.py --quick` (baseline-f05a9d86; do not accept a baseline or edit protected eval files), `python3 tools/decisions/check.py check`.

## Rules
AGENTS.md. Critical code: think before editing `combat.c` / `stage_world.c`; keep floats to + − × ÷ and sqrtf as the core does. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. The owner may have a game or lab window open: do not touch it. No installs, no pushes. Commit WIP before stopping; clean tree at the end.

## Deliver
`docs/briefs/pointer-1-result.md`: what changed (functions), the field list with names (T2–T6 will use them: freeze the names), the three measured answers, counts, what is unverified. Final message the same, short.
