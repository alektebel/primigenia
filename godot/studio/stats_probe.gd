extends RefCounted
## Live stats of a creator genome, read from the C core and nothing else (brief stats-tile, DESIGN A115).
##
## measure(doc) spawns the genome in a scratch CporeWorld exactly the way the game does it when the player evolves at the nest
## (nest_edit: C validates the genome and derives the profile), then asks the world what it reports:
##   hp / stamina / radius / slope grip   state().entities[0]            (C: cp_stage_genome_form -> cp_stage_evolve, cp_stage_grip_deg)
##   walk and run speed                   entities[0].speed while a heading order runs   (C: stage_world.c gait_speed, steer.c)
##   run endurance                        observe().player.running under set_run, counted in ticks  (C: run_stamina, 10 per tick)
##   jump height                          CporeWorld.jump_height()       (C: cp_stage_jump_height)
##   jump cost                            stamina before and after jump()  (C: CP_JUMP_STAMINA_PCT)
##   strikes                              observe().attack_moves         (C: cp_combat_move_stamina, the move table)
## There is no formula in this file. Anything the core does not report is simply not a row (see ROWS_LEFT_OUT).
##
## THREADS. The tile runs measure() on a worker thread while the game world may exist. The core has process-wide mutable statics:
## the navigation cache (stage_world.c 300-307 nav_mask, nav_gr, nav_g, nav_stamp, nav_dir, nav_heap, nav_cells, nav; 425 heap_n; 456
## nav_expanded_last), the shard grid (stage_secrets.c 41-45 g_cell, g_ok, g_seen, g_queue) and cb_cd_override (combat.c 220).
## None of them is reachable from here, by construction, and spawn() checks it:
##  - every nav access goes through nav_ready() (stage_world.c 325), which returns 0 at line 326 before it reads or writes any of
##    them unless setup.terrain == CP_STAGE_FIELD; its callers are plan_path (519: GO at 1155, step at 1524 and 1622, and
##    cp_stage_route_from_nest 633 from stage_recipes.c 63 during reset), cp_stage_nav_warm (645) and cp_stage_nav_cell (366);
##  - the shard grid is only written by place_shards (stage_secrets.c 176), called from cp_stage_secrets_reset line 277, which returns at
##    line 261 unless terrain == FIELD;
##  - cb_cd_override exists only under #ifdef CP_COMBAT_TEST (combat.c 219), which the library the extension links never defines.
## The probe world is always CP_STAGE_FLAT (terrain 1) and the probe only issues heading orders, never GO, so it neither reads nor
## writes those statics, and the game world's island entry (nav_warm on a worker, stage paused) cannot race with it.
## test_stats_tile.gd proves it: a game world's hash over 200 ticks, with a GO order and an island entry, is identical with the probe
## looping on another thread and without it.
##
## The probe is deterministic: the same genome always gives the same numbers, in any order of calls.

const TICK_S := 0.1               # the sim runs at 10 Hz (observe world.tick_hz)
const SETTLE_MIN := 8             # ticks of a heading order before the speed is judged settled
const SETTLE_MAX := 80            # and the most it is given: steer closes .45 of the speed error per tick, so it settles in about 12
const SETTLE_EPS := .0005         # m/s: settled when two reads 2 ticks apart differ by less than this
const RUN_CAP_TICKS := 200        # the run stamina lasts 100 ticks; the cap only guards a changed core
const DNA_STEPS := 32             # quest_award steps, 1000 DNA each: the scratch world can pay any evolve

## What the owner named and the core cannot report today, with the getter that is missing. Shown in the report, never in the tile.
const ROWS_LEFT_OUT := {
	"mass": "no mass in the core: steer.c derives it from r^3 inside cp_steer_body, nothing exports it",
	"damage": "cp_combat_move_damage(profile, move) is not bound in CporeWorld; moves() has the level-1 table only",
	"diet": "profile.carnivore and social.diet are not derived from the genome in the world state; no getter",
	"food": "food per bite is the constant CP_SOC_BITE_FOOD (12); no per-body getter exists",
	"throw": "no throw velocity in the game (spit has range and a lob, no speed value is reported)",
	"metabolism": "no metabolic cost in the game (hunger has no drain rate yet, world.h: no starvation effect yet)",
}

## Debug ops applied to the scratch world after every reset (CporeWorld.debug dictionaries). Empty in the game; the tests set a
## PARAM here to prove the numbers follow the core and not a copy of its formula.
var extra_ops: Array = []
var _world: CporeWorld

func _fresh_world() -> CporeWorld:
	if _world == null:
		_world = CporeWorld.new()
	var setup := CporeWorld.default_setup(7)
	setup.terrain = 1                 # CP_STAGE_FLAT: no slope or water changes a speed reading
	setup.wild = []
	setup.obstacles = []
	_world.reset(setup)
	for op in extra_ops:
		_world.debug(op)
	return _world

## Hard guard for the thread-safety argument above: never measure on anything but the flat terrain.
func _is_flat(w: CporeWorld) -> bool:
	return int(w.get_setup().terrain) == 1

## The scratch world with `doc` spawned as the player, or null with the core's refusal in `err`.
func spawn(doc: Dictionary, err: Array = []) -> CporeWorld:
	var w := _fresh_world()
	if not _is_flat(w):
		err.append("terrain")
		return null
	w.set_edit_anywhere(true)
	w.debug({"op": 8, "id": 0, "a": -1})              # CP_STAGE_DBG_GRANT: every part discovered and owned
	for i in DNA_STEPS:
		w.quest_award(i, 1000)
	var counts: Array = []
	counts.resize(64)
	counts.fill(0)
	var json := JSON.stringify(doc)
	# Generation 1 is the same body, so nest_edit has an ancestry to evolve from; its profile is then replaced by C's own.
	if w.lineage_form(json, CporeWorld.default_profile(), counts, str(doc.get("name", "x")), false) != 0:
		err.append("lineage_form")
		return null
	var rc: int = w.nest_edit(json)
	if rc != 0:
		err.append("nest_edit %d" % rc)
		return null
	w.debug({"op": 3, "id": 1})                       # the cousin that evolve spawns is not part of the reading
	return w

## observe() is the cheap read (state() builds the whole world dictionary, about 1 ms): speed is own.speed, running is player.running.
func _observed(w: CporeWorld) -> Dictionary:
	var o = JSON.parse_string(w.observe())
	return o if typeof(o) == TYPE_DICTIONARY else {}

## The settled speed of a heading order: steps until two reads 2 ticks apart agree. Returns {speed, ticks}.
## gait: 0 = walk (Alt), 1 = the sprint (Shift, set_run); the tile's "top speed (running)" is the sprint. CP_STAGE_VERSION 5: the default gait is a run.
func _speed_after(w: CporeWorld, gait: int) -> Dictionary:
	w.set_run(gait == 1)
	w.set_walk(gait == 0)
	w.command("heading 0")
	var ticks := 0
	var prev := -1.0
	var speed := 0.0
	while ticks < SETTLE_MAX:
		w.step({})
		ticks += 1
		if ticks % 2 == 0:
			speed = float(_observed(w).own.speed)
			if ticks >= SETTLE_MIN and absf(speed - prev) < SETTLE_EPS:
				break
			prev = speed
	return {"speed": speed, "ticks": ticks}

## {ok, err} or {ok: true, hp, stamina, radius, grip_deg, walk, run, run_s, jump, jump_cost, moves: [{name, stamina, reach, windup, active, recover, cooldown}], ms}
func measure(doc: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var err: Array = []
	var w := spawn(doc, err)
	if w == null:
		return {"ok": false, "err": err[0] if not err.is_empty() else "spawn"}
	var out := {"ok": true}
	var e: Dictionary = w.state().entities[0]
	out["hp"] = float(e.hp_max)
	out["stamina"] = float(e.stamina_max)
	out["radius"] = (float(e.radius_cm) if int(e.radius_cm) > 0 else 60.0) * 0.01     # 0 means the default 0.6 m (profile.radius_cm)
	out["grip_deg"] = float(e.grip_deg)
	out["legs"] = int(e.legs)
	out["jump"] = w.jump_height()
	var before: float = float(_observed(w).own.stamina)
	if w.jump() == 0:
		out["jump_cost"] = before - float(_observed(w).own.stamina)
		for i in 40:                                   # land again; the next readings start from the ground
			w.step({})
	else:
		out["jump_cost"] = -1.0                        # the core refused a jump (no stamina, busy): no row
	w.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})  # CP_STAGE_DBG_HEAL: full hp and stamina again
	# The sprint bar only drains while the body moves. The Merodeador sprints 19.5 m/s (game speed multiplier, CP_STAGE_VERSION 5), so from the
	# origin of the 200 m flat field it reached the edge before the bar emptied and the last ticks were free (10.3 s instead of 10.0).
	w.debug({"op": 1, "id": 0, "x": 0.0, "z": -100.0})    # CP_STAGE_DBG_TELEPORT: room for 300 m of heading 0
	var wk := _speed_after(w, 0)
	out["walk"] = wk.speed
	out["walk_ticks"] = wk.ticks
	var rn := _speed_after(w, 1)      # the sprint is the top speed; its bar is the "run endurance"
	out["run"] = rn.speed
	var ticks := 0
	while ticks < RUN_CAP_TICKS and w.observe().contains("\"running\":true"):
		w.step({})
		ticks += 1
	out["run_s"] = (int(rn.ticks) + ticks) * TICK_S      # the run began rn.ticks ago
	var moves: Array = []
	var obs := _observed(w)
	if not obs.is_empty():
		for m in obs.get("attack_moves", []):
			moves.append({"name": str(m.name), "role": str(m.get("role", "")), "stamina": float(m.stamina_cost), "reach": float(m.range_m),
				"windup": int(m.windup_ticks), "active": int(m.active_ticks), "recover": int(m.recover_ticks), "cooldown": int(m.get("cooldown_ticks", 0))})
	out["moves"] = moves
	out["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	return out
