extends RefCounted
## Blob lab stage 2 tests: the movement modes (fly, canopy, dig, swim, climb), the attacks that come from them, the foe brains that use them.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_modes

const Factory := preload("res://lab/blobs/core/factory.gd")
const Bot := preload("res://lab/blobs/core/bot.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")

## A quiet sim: no stamina, no hit pause, no pushback, no flank bonus, no aim help; your blob in `mode`, the foe (dummy, huge hp) in `foe_mode`.
static func probe(mode := "ground", foe_mode := "ground", kit := "biter", foe_kit := "bite_only", brain := "dummy", style := "melee", n_foes := 1) -> Dictionary:
	var made := Factory.make(style, kit, "ground", 7, foe_kit, brain, n_foes)
	var sim = made.sim
	var tn = made.tuning
	for k in ["global.stamina_on", "global.hit_pause_ms", "global.pushback_m", "global.flank_on", "melee.aim_turn_deg"]:
		tn.set_value(k, 0)
	sim.auto_reset = false
	sim.config.foe_mode = foe_mode
	sim.set_player_mode(mode)
	sim.reset_fight()
	for b in sim.blobs:
		if b.team == "foe":
			b.hp = 100000.0
			b.hp_max = 100000.0
	return {"made": made, "sim": sim, "tn": tn}

static func run_ticks(sim, n: int, ctrl_fn: Callable = Callable()) -> void:
	for i in n:
		if ctrl_fn.is_valid():
			sim.player_ctrl = ctrl_fn.call(sim, sim.player)
		sim.step(1.0 / 60.0)

## One tick with `ctrl` (an edge: the key is pressed for this tick only).
static func press(sim, ctrl: Dictionary) -> void:
	sim.player_ctrl = ctrl
	sim.step(1.0 / 60.0)

func run(t) -> void:
	_fly(t)
	_fly_attacks(t)
	_canopy(t)
	_dig(t)
	_swim(t)
	_climb(t)
	_bots(t)
	_scene(t)
	_marks(t)
	_plugins(t)

# ---- fly ---------------------------------------------------------------------------------------------------------------------------------

func _fly(t) -> void:
	var pr := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 0)
	var sim = pr.sim
	t.check(sim.mode.id == "fly", "fly mode loads")
	var p = sim.player
	p.pos = Vector2(0, -15)
	p.yaw = 0.0
	# take off needs a run
	run_ticks(sim, 10, func(_s, _p): return {"up": true})
	t.check(not bool(p.ms.get("fly", false)), "standing still, Space does not take off (needs a run)")
	run_ticks(sim, 90, func(_s, _p): return {"move": Vector2(0, 1), "gait": 1, "up": p.vel.length() > 3.2})
	t.check(bool(p.ms.get("fly", false)), "a run then Space takes off")
	run_ticks(sim, 60, func(_s, _p): return {"move": Vector2(0, 1), "gait": 1, "up": true})
	t.check(p.z > 2.0, "Space held climbs (z %.1f)" % p.z)
	var z1: float = p.z
	run_ticks(sim, 30, func(_s, _p): return {"move": Vector2(0, 1), "gait": 1, "down": true})
	t.check(p.z < z1 - 1.0, "X descends (%.1f -> %.1f)" % [z1, p.z])
	# no hover: no input keeps flying at the stall speed or more
	run_ticks(sim, 30, func(_s, _p): return {})
	t.check(p.vel.length() >= sim.tuning.get_f("fly.stall_mps") * p.size_k - 0.1, "no input: it keeps moving (%.1f m/s)" % p.vel.length())
	# a banked turn has a larger radius at higher speed
	var radii := []
	for gait in [0, 2]:
		var pr2 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 0)
		var s2 = pr2.sim
		var q = s2.player
		q.ms["fly"] = true
		q.ms["speed"] = 7.0 if gait == 0 else 12.0
		q.z = 5.0
		q.pos = Vector2(0, 0)
		q.yaw = 0.0
		q.vel = q.fwd() * float(q.ms.speed)
		var pts: Array = []
		run_ticks(s2, 300, func(_s, _p): return {"move": Vector2(1, 0), "gait": gait})
		# after the turn is set up, keep asking for a heading that keeps changing: a steady circle
		for i in 360:
			s2.player_ctrl = {"move": Shapes.dir_of(q.yaw + 1.0), "gait": gait}
			s2.step(1.0 / 60.0)
			pts.append(q.pos)
		var c := Vector2.ZERO
		for pt in pts:
			c += pt
		c /= float(pts.size())
		var rr := 0.0
		for pt in pts:
			rr += pt.distance_to(c)
		radii.append(rr / float(pts.size()))
	print("  [modes] fly turn radius: %.1f m at stall gait, %.1f m at max gait; climb z=%.1f" % [radii[0], radii[1], z1])
	t.check(radii[1] > radii[0] * 1.5, "a banked turn has a larger radius when faster (%.1f m at the slow gait, %.1f m at the fast one)" % [radii[0], radii[1]])

# ---- canopy ----------------------------------------------------------------------------------------------------------------------------

static func on_branch(sim, b, idx: int, tt := 0.5) -> void:
	sim.mode._place(b, idx, tt)

func _canopy(t) -> void:
	var out := {}
	for idx in [2, 0]:                                      # branch 2: 0.6 m wide; branch 0: 1.8 m wide
		var pr := probe("canopy", "ground", "percher", "bite_only", "dummy", "melee", 0)
		var sim = pr.sim
		var p = sim.player
		on_branch(sim, p, idx)
		var h0: float = p.z
		var fell_at := -1.0
		for i in 900:                                       # 15 s that ignore balance
			sim.player_ctrl = {}
			sim.step(1.0 / 60.0)
			if p.z < h0 - 0.5 and fell_at < 0.0:
				fell_at = float(i) / 60.0
		out[idx] = {"fell": fell_at, "hp": p.hp, "z": p.z}
	t.check(float(out[2].fell) >= 0.0, "canopy: ignoring balance on the 0.6 m branch it falls (after %.1f s, hp %.0f)" % [float(out[2].fell), float(out[2].hp)])
	t.check(float(out[0].fell) < 0.0 and absf(float(out[0].z) - 4.0) < 0.01, "canopy: the 1.8 m branch needs no balance (z %.1f after 15 s)" % float(out[0].z))
	t.check(float(out[2].hp) < 100.0, "canopy: the fall hurts (hp %.0f)" % float(out[2].hp))
	# a player who corrects (the lean keys) stays up on the narrow branch
	var pr2 := probe("canopy", "ground", "percher", "bite_only", "dummy", "melee", 0)
	var s2 = pr2.sim
	var q = s2.player
	on_branch(s2, q, 2)
	run_ticks(s2, 900, func(_s, p2): return {"lean": clampf(float(p2.ms.get("bal", 0.0)) * 4.0, -1.0, 1.0)})
	t.check(absf(q.z - 6.2) < 0.01, "canopy: with the lean keys it stays on the narrow branch for 15 s (bal %.2f)" % float(q.ms.get("bal", 0.0)))
	# a hit kicks the balance
	var pr3 := probe("canopy", "ground", "percher", "bite_only", "dummy", "melee", 0)
	var s3 = pr3.sim
	var r = s3.player
	on_branch(s3, r, 2)
	var foe = s3.spawn("foe", "bite_only", "medium", "", r.pos + Vector2(1.0, 0), 0.0)
	foe.z = r.z
	s3.mode.on_hit(s3, r, foe, 10.0)
	t.check(absf(float(r.ms.bal)) > 0.2, "canopy: a hit kicks the balance (%.2f)" % float(r.ms.bal))
	# jump the 2.2 m gap from the end of branch 0 to branch 4
	var pr4 := probe("canopy", "ground", "percher", "bite_only", "dummy", "melee", 0)
	var s4 = pr4.sim
	var j = s4.player
	j.pos = Vector2(-8.0, -14.0)
	j.z = 4.0
	j.ms["on"] = 0
	j.yaw = PI * 0.5
	var st := {"jumped": false, "landed_on": -1, "x": 0.0}
	run_ticks(s4, 110, func(_s, p2):
		var go: bool = p2.pos.x > -6.5 and not st.jumped and p2.z <= 4.01
		if go:
			st.jumped = true
		if st.jumped and not bool(p2.ms.get("air", false)) and p2.z > 4.3:
			st.landed_on = int(p2.ms.get("on", -1))
			st.x = p2.pos.x
		return {"move": Vector2(1, 0), "gait": 1, "jump": go})
	t.check(st.jumped and st.landed_on == 4, "canopy: a running jump crosses the 2.2 m gap and lands on branch 4 (landed on %d at x %.1f)" % [st.landed_on, st.x])
	# step off on purpose, then the trunk takes you back up
	var pr5 := probe("canopy", "ground", "percher", "bite_only", "dummy", "melee", 0)
	var s5 = pr5.sim
	var w = s5.player
	on_branch(s5, w, 0, 0.8)
	press(s5, {"act": true})
	run_ticks(s5, 120, func(_s, _p): return {})
	t.check(w.z == 0.0 and w.hp < 100.0, "canopy: X steps off, a 4 m fall lands on the ground and costs hp (%.0f)" % w.hp)
	w.pos = Vector2(-14.0, -14.0) + Vector2(1.9, 0.0)
	w.vel = Vector2.ZERO
	run_ticks(s5, 150, func(_s, _p): return {"up": true})
	t.check(absf(w.z - 4.0) < 0.1 and int(w.ms.get("on", -1)) == 0, "canopy: Space at the trunk climbs to the lowest branch (z %.1f)" % w.z)
	# drop attack: from the branch onto a foe below; the damage grows with the height; it misses a foe 4 m away
	var res := []
	for off in [Vector2(0, 0), Vector2(4.0, 0)]:
		var pr6 := probe("canopy", "ground", "percher", "bite_only", "dummy", "melee", 1)
		var s6 = pr6.sim
		var d = s6.player
		on_branch(s6, d, 0, 0.6)
		var fo = s6.blobs[1]
		fo.mode = s6.registry.get_item("modes", "ground")
		fo.pos = d.pos + off
		fo.z = 0.0
		fo.hp = fo.hp_max
		var slot: int = d.kit.find("drop_attack")
		run_ticks(s6, 3, func(_s, _p): return {"fire": slot})
		run_ticks(s6, 120, func(_s, _p): return {})
		res.append(fo.hp_max - fo.hp)
	print("  [modes] drop_attack from 4 m: %.1f damage below, %.1f 4 m away" % [res[0], res[1]])
	t.check(res[0] > 14.0 and res[1] == 0.0, "canopy: drop_attack hits the foe below (more than its base 14: %.1f) and not one 4 m off (%.1f)" % [res[0], res[1]])

# ---- dig -------------------------------------------------------------------------------------------------------------------------------

## The foe (ground) next to you, facing you; returns true if `move` started by the foe hurt `target`.
static func foe_hits(sim, target, move_id: String, foe_z := -1.0) -> bool:
	var foe = sim.blobs[1]
	foe.mode = sim.registry.get_item("modes", "ground")
	foe.vel = Vector2.ZERO
	foe.z = target.z if foe_z < 0.0 else foe_z
	foe.pos = target.pos + Vector2(0, 1.0)
	foe.yaw = PI
	foe.cd.clear()
	var hp0: float = target.hp
	sim.start_move(foe, move_id)
	run_ticks(sim, 90)
	return target.hp < hp0 - 0.5

func _dig(t) -> void:
	var pr := probe("dig", "ground", "digger", "bite_only", "dummy", "melee", 1)
	var sim = pr.sim
	var p = sim.player
	var foe = sim.blobs[1]
	foe.hp = foe.hp_max
	t.check(Arena.in_soft(p.pos), "dig: you start on the soft ground")
	p.pos = Vector2(14, -14)
	press(sim, {"act": true})
	t.check(not p.under and sim.mode.state_of(p) == "in", "dig: X starts the wind-up and you are not under yet (open to hits)")
	run_ticks(sim, 60)
	t.check(p.under and sim.mode.state_of(p) == "under", "dig: after the wind-up you are underground")
	# slow
	run_ticks(sim, 90, func(_s, _p): return {"move": Vector2(1, 0), "gait": 1})
	t.check(p.vel.length() <= 2.05, "dig: underground speed is the slow one (%.2f m/s)" % p.vel.length())
	# unseen by the foe
	foe.pos = p.pos + Vector2(0, 5)
	t.check(sim.nearest_enemy(foe) == null, "dig: a foe does not see you")
	sim.tuning.set_value("dig.foe_sees", 1)
	t.check(sim.nearest_enemy(foe) != null, "dig: ...unless dig.foe_sees = 1")
	sim.tuning.set_value("dig.foe_sees", 0)
	# cone and dash miss, a stomp hits
	var bite := foe_hits(sim, p, "bite")
	t.check(not bite, "dig: a bite (cone) does not hit you underground")
	sim.set_kit(foe, "charger")
	var charge := foe_hits(sim, p, "charge")
	t.check(not charge, "dig: a charge (dash) does not hit you underground")
	var stomp := foe_hits(sim, p, "stomp")
	t.check(stomp, "dig: a stomp (circle) hits you underground")
	# a projectile passes over you (the stomp knocked you up: dig in again by hand)
	p.hp = p.hp_max
	p.down = 0.0
	p.under = true
	p.ms["dig"] = "under"
	foe.pos = p.pos + Vector2(0, 5)
	foe.yaw = PI
	foe.cd.clear()
	sim.start_move(foe, "spit")
	run_ticks(sim, 60)
	t.check(p.hp == p.hp_max, "dig: a spit passes over you")
	# surface with X (a pop-up), no longer under
	p.under = true
	p.ms["dig"] = "under"
	press(sim, {"act": true})
	t.check(not p.under and sim.mode.state_of(p) == "out", "dig: X surfaces you")
	run_ticks(sim, 30)
	# ambush: the wind-up is a mound (still under), the eruption hits a foe above and not one 4 m away
	var res := []
	for off in [Vector2(0.5, 0.0), Vector2(4.0, 0.0)]:
		var pr2 := probe("dig", "ground", "digger", "bite_only", "dummy", "melee", 1)
		var s2 = pr2.sim
		var q = s2.player
		var f2 = s2.blobs[1]
		f2.hp = f2.hp_max
		q.pos = Vector2(14, -14)
		press(s2, {"act": true})
		run_ticks(s2, 60)
		f2.mode = s2.registry.get_item("modes", "ground")
		f2.pos = q.pos + off
		var slot: int = q.kit.find("ambush")
		run_ticks(s2, 3, func(_s, _p): return {"fire": slot})
		var was_under_in_windup: bool = q.under and q.move == "ambush"
		run_ticks(s2, 70)
		res.append({"dmg": f2.hp_max - f2.hp, "down": f2.down > 0.0 or f2.hits_taken > 0, "mound": was_under_in_windup, "under_after": q.under})
	print("  [modes] ambush: %.1f damage to a foe above, %.1f to one 4 m away" % [res[0].dmg, res[1].dmg])
	t.check(res[0].mound and not res[0].under_after, "dig: the ambush wind-up is underground (a mound) and the blob is up after it")
	t.check(res[0].dmg > 10.0 and res[0].down and res[1].dmg == 0.0, "dig: ambush hits a foe above (%.1f, knockdown) and not one 4 m off (%.1f)" % [res[0].dmg, res[1].dmg])
	# only on soft ground
	var pr3 := probe("dig", "ground", "digger", "bite_only", "dummy", "melee", 1)
	var s3 = pr3.sim
	s3.player.pos = Vector2(0, -7)
	run_ticks(s3, 60, func(_s, _p): return {"act": true})
	t.check(not s3.player.under, "dig: it cannot dig in outside the soft ground")

# ---- swim ------------------------------------------------------------------------------------------------------------------------------

func _swim(t) -> void:
	var pr := probe("swim", "ground", "swimmer", "bite_only", "dummy", "melee", 1)
	var sim = pr.sim
	var p = sim.player
	var foe = sim.blobs[1]
	t.check(Arena.in_water(p.pos), "swim: you start in the pond")
	p.pos = Vector2(-7.2, 6.0)
	run_ticks(sim, 60, func(_s, _p): return {"move": Vector2(-1, 0), "gait": 1})
	var wet: float = p.vel.length()
	p.pos = Vector2(0, -15)
	p.vel = Vector2.ZERO
	run_ticks(sim, 100, func(_s, _p): return {"move": Vector2(0, 1), "gait": 1})
	var dry: float = p.vel.length()
	print("  [modes] swim: %.2f m/s in the water, %.2f m/s on land" % [wet, dry])
	t.check(wet < dry - 1.0 and wet > 2.0, "swim: slower in the water (%.2f) than on land (%.2f)" % [wet, dry])
	p.pos = Vector2(-10, 6)
	p.vel = Vector2.ZERO
	sim.set_kit(p, "charger")
	t.check(sim.can_start(p, "charge") == "no dash moves in the water", "swim: a dash move does not start in the water (%s)" % sim.can_start(p, "charge"))
	sim.set_kit(p, "swimmer")
	# dive
	press(sim, {"act": true})
	t.check(p.under, "swim: X dives")
	foe.pos = p.pos + Vector2(0, 2.0)
	t.check(sim.nearest_enemy(foe) == null, "swim: a foe does not see you under water")
	t.check(not foe_hits(sim, p, "bite"), "swim: a bite does not hit you under water")
	p.under = true
	p.ms["dive_t"] = 3.0
	run_ticks(sim, 200)
	t.check(not p.under, "swim: the dive ends by itself (%.1f s)" % sim.tuning.get_f("swim.dive_s"))
	# lunge_from_water: from the edge onto the shore; refused in the middle
	p.pos = Vector2(-10, 6)
	t.check(sim.can_start(p, "lunge_from_water") == "go to the water's edge", "swim: lunge_from_water is refused in the middle of the pond (%s)" % sim.can_start(p, "lunge_from_water"))
	var res := []
	for foe_off in [Vector2(5.0, 0.0), Vector2(0.0, -12.0)]:
		var pr2 := probe("swim", "ground", "swimmer", "bite_only", "dummy", "melee", 1)
		var s2 = pr2.sim
		var q = s2.player
		var f2 = s2.blobs[1]
		f2.mode = s2.registry.get_item("modes", "ground")
		q.pos = Vector2(-10, 6) + Vector2(3.0, 0.0)           # 1 m inside the edge (radius 4)
		q.yaw = PI * 0.5
		f2.hp = f2.hp_max
		f2.pos = Vector2(-10, 6) + Vector2(4.0, 0.0) + foe_off.normalized() * (2.0 if foe_off.x > 0.0 else 12.0)
		f2.vel = Vector2.ZERO
		var slot: int = q.kit.find("lunge_from_water")
		run_ticks(s2, 3, func(_s, _p): return {"fire": slot})
		run_ticks(s2, 90)
		res.append(f2.hp_max - f2.hp)
	print("  [modes] lunge_from_water: %.1f damage to a foe on the shore, %.1f to one far away" % [res[0], res[1]])
	t.check(res[0] > 10.0 and res[1] == 0.0, "swim: lunge_from_water hits a foe on the shore (%.1f) and not one 12 m off (%.1f)" % [res[0], res[1]])

# ---- climb -----------------------------------------------------------------------------------------------------------------------------

func _climb(t) -> void:
	var pr := probe("climb", "ground", "climber", "bite_only", "dummy", "melee", 1)
	var sim = pr.sim
	var p = sim.player
	var foe = sim.blobs[1]
	foe.mode = sim.registry.get_item("modes", "ground")
	foe.pos = Vector2(-14, 0)
	foe.z = 0.0
	foe.ms = {}
	p.pos = Vector2(-14, 16.9)
	p.yaw = 0.0
	run_ticks(sim, 30, func(_s, _p): return {"move": Vector2(0, 1), "up": true})
	t.check(bool(p.ms.get("wall", false)), "climb: holding Space at the wall sticks to it")
	run_ticks(sim, 120, func(_s, _p): return {"move": Vector2(0, 1)})
	t.check(p.z > 4.0 and p.z < 6.0, "climb: W climbs slowly (%.1f m in 2.5 s: 2 m/s)" % p.z)
	var x0: float = p.pos.x
	run_ticks(sim, 60, func(_s, _p): return {"move": Vector2(1, 0)})
	t.check(p.pos.x > x0 + 1.0 and p.z > 3.0 and bool(p.ms.get("wall", false)), "climb: D moves along the wall")
	# a ground bite cannot reach a climber 4 m up; a spit can be aimed at it
	foe.pos = Vector2(p.pos.x, 16.2)
	foe.yaw = 0.0
	foe.cd.clear()
	var hp0: float = p.hp
	sim.start_move(foe, "bite")
	run_ticks(sim, 40)
	t.check(p.hp == hp0, "climb: a bite from the ground does not reach you 4 m up")
	# leap_off onto a foe below
	var res := []
	for dist in [4.5, 14.0]:
		var pr2 := probe("climb", "ground", "climber", "bite_only", "dummy", "melee", 1)
		var s2 = pr2.sim
		var q = s2.player
		var f2 = s2.blobs[1]
		f2.mode = s2.registry.get_item("modes", "ground")
		q.pos = Vector2(-14, 17.5)
		q.z = 4.0
		q.ms["wall"] = true
		f2.hp = f2.hp_max
		f2.pos = Vector2(-14, 17.5 - dist)
		f2.vel = Vector2.ZERO
		var slot: int = q.kit.find("leap_off")
		run_ticks(s2, 3, func(_s, _p): return {"fire": slot})
		run_ticks(s2, 100)
		res.append({"dmg": f2.hp_max - f2.hp, "z": q.z, "wall": bool(q.ms.get("wall", false))})
	print("  [modes] leap_off from 4 m: %.1f damage at 4.5 m, %.1f at 14 m" % [res[0].dmg, res[1].dmg])
	t.check(res[0].dmg > 12.0 and res[1].dmg == 0.0 and not res[0].wall and res[0].z == 0.0, "climb: leap_off hits a foe below (%.1f) and not one 14 m off (%.1f); you are off the wall and down" % [res[0].dmg, res[1].dmg])
	# let go: X drops, a fall over 2 m hurts
	var pr3 := probe("climb", "ground", "climber", "bite_only", "dummy", "melee", 1)
	var s3 = pr3.sim
	var r = s3.player
	r.pos = Vector2(-14, 17.5)
	r.z = 6.0
	r.ms["wall"] = true
	press(s3, {"act": true})
	run_ticks(s3, 120)
	t.check(r.z == 0.0 and r.hp < 100.0, "climb: X lets go and a 6 m fall costs hp (%.0f)" % r.hp)

# ---- the attacks that come from flying, and ground moves against a flyer -----------------------------------------------------------------

static func airborne(b, z: float, speed := 9.0) -> void:
	b.ms["fly"] = true
	b.ms["speed"] = speed
	b.z = z
	b.vel = b.fwd() * speed

func _fly_attacks(t) -> void:
	# dive: hits a foe on the ground ahead, damage grows with the height lost, the diver ends on the ground (exposed)
	var res := []
	for z0 in [4.0, 7.0]:
		var pr := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
		var sim = pr.sim
		var p = sim.player
		var f = sim.blobs[1]
		f.mode = sim.registry.get_item("modes", "ground")
		p.pos = Vector2(0, -3)
		p.yaw = 0.0
		airborne(p, z0)
		f.pos = Vector2(0, 6.5 if z0 > 5.0 else 4.0)
		f.hp = f.hp_max
		var slot: int = p.kit.find("dive")
		press(sim, {"fire": slot, "move": Vector2(0, 1)})
		run_ticks(sim, 90, func(_s, _p): return {"move": Vector2(0, 1)})
		res.append({"dmg": f.hp_max - f.hp, "z": p.z, "fly": bool(p.ms.get("fly", false)), "why": sim.can_start(p, "dive")})
	print("  [modes] dive: %.1f damage from 4 m, %.1f from 7 m; diver ends z=%.1f, flying=%s" % [res[0].dmg, res[1].dmg, res[1].z, str(res[1].fly)])
	t.check(res[0].dmg > 10.0 and res[1].dmg > res[0].dmg + 3.0, "fly: a dive hits a foe on the ground and hurts more from higher (%.1f from 4 m, %.1f from 7 m)" % [res[0].dmg, res[1].dmg])
	t.check(res[1].z == 0.0 and not res[1].fly, "fly: after a dive the flyer is on the ground")
	# a dive that is aimed 12 m past the foe does not hit it
	var pr2 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
	var s2 = pr2.sim
	var q = s2.player
	var f2 = s2.blobs[1]
	f2.mode = s2.registry.get_item("modes", "ground")
	q.pos = Vector2(0, -3)
	airborne(q, 5.0)
	f2.pos = Vector2(8.0, 4.0)
	f2.hp = f2.hp_max
	press(s2, {"fire": q.kit.find("dive"), "move": Vector2(0, 1)})
	run_ticks(s2, 90, func(_s, _p): return {"move": Vector2(0, 1)})
	t.check(f2.hp == f2.hp_max, "fly: a dive does not hit a foe 8 m to the side of its line")
	# the dive cannot start on the ground
	var pr3 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
	t.check(pr3.sim.can_start(pr3.sim.player, "dive").begins_with("needs height"), "fly: dive does not start on the ground (%s)" % pr3.sim.can_start(pr3.sim.player, "dive"))
	# swoop_grab drags a small foe, not a medium one
	var carried := []
	for size in ["small", "medium"]:
		var pr4 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
		var s4 = pr4.sim
		s4.config.foe_size = size
		s4.reset_fight()
		var p4 = s4.player
		var f4 = s4.blobs[1]
		f4.hp = f4.hp_max * 100.0
		f4.hp_max = f4.hp
		f4.mode = s4.registry.get_item("modes", "ground")
		p4.pos = Vector2(0, -6)
		p4.yaw = 0.0
		airborne(p4, 3.0)
		f4.pos = Vector2(0, 5.0)
		var start: Vector2 = f4.pos
		var was := false
		press(s4, {"fire": p4.kit.find("swoop_grab"), "move": Vector2(0, 1)})
		for i in 100:
			s4.player_ctrl = {"move": Vector2(0, 1)}
			s4.step(1.0 / 60.0)
			if f4.carried_by == p4.id:
				was = true
		carried.append({"was": was, "moved": f4.pos.distance_to(start), "hurt": f4.hits_taken > 0})
	print("  [modes] swoop_grab: small foe carried %s (moved %.1f m); medium carried %s (moved %.1f m)" % [str(carried[0].was), carried[0].moved, str(carried[1].was), carried[1].moved])
	t.check(carried[0].was and carried[0].moved > 2.0 and carried[0].hurt, "fly: swoop_grab drags a small foe a few metres (%.1f m)" % carried[0].moved)
	t.check(not carried[1].was and carried[1].hurt, "fly: swoop_grab does not drag a medium foe (it is only hit)")
	# ground moves against a flyer: a bite does not reach, a flyer low enough is in reach
	var pr5 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
	var s5 = pr5.sim
	var p5 = s5.player
	p5.pos = Vector2(0, 0)
	airborne(p5, 5.0, 0.0)
	s5.tuning.set_value("fly.hover", 1)
	t.check(not foe_hits(s5, p5, "bite", 0.0), "fly: a bite from the ground does not reach a flyer 5 m up")
	p5.z = 1.0
	t.check(foe_hits(s5, p5, "bite", 0.0), "fly: ...but reaches one 1 m up (global.reach_h %.1f)" % s5.tuning.get_f("global.reach_h"))
	# a spit leads a flyer that crosses its line (global.proj_lead), and misses it with the lead off
	var hits := []
	for lead in [1, 0]:
		var pr6 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
		var s6 = pr6.sim
		s6.tuning.set_value("global.proj_lead", lead)
		var p6 = s6.player
		var f6 = s6.blobs[1]
		f6.mode = s6.registry.get_item("modes", "ground")
		f6.pos = Vector2(0, 0)
		f6.yaw = 0.0
		p6.pos = Vector2(-6.0, 5.0)
		p6.yaw = PI * 0.5
		airborne(p6, 3.0, 9.0)
		s6.start_move(f6, "spit")
		for i in 90:
			s6.player_ctrl = {"move": Vector2(1, 0)}
			s6.step(1.0 / 60.0)
		hits.append(p6.hits_taken > 0)
	print("  [modes] spit at a crossing flyer: with lead %s, without %s" % [str(hits[0]), str(hits[1])])
	t.check(hits[0] and not hits[1], "fly: a spit leads a flyer crossing its line (hit %s) and misses it without the lead (%s)" % [str(hits[0]), str(hits[1])])
	# a flyer stunned in the air falls and the fall hurts
	var pr7 := probe("fly", "ground", "flyer", "bite_only", "dummy", "melee", 1)
	var s7 = pr7.sim
	var p7 = s7.player
	p7.pos = Vector2(0, -10)
	airborne(p7, 8.0)
	p7.stun = 2.5
	run_ticks(s7, 120)
	t.check(p7.z == 0.0 and p7.hp < 100.0, "fly: a flyer stunned at 8 m falls and the fall costs hp (%.0f)" % p7.hp)


# ---- bots: every mode for 10 s, and fights between the modes ------------------------------------------------------------------------------

const MODE_BRAIN := {"ground": "brawler", "fly": "flyer", "canopy": "percher", "dig": "burrower", "swim": "brawler", "climb": "climber"}
const MODE_KIT := {"ground": "biter", "fly": "flyer", "canopy": "percher", "dig": "digger", "swim": "swimmer", "climb": "climber"}

static func sane(sim) -> bool:
	for b in sim.blobs:
		if is_nan(b.pos.x) or is_nan(b.pos.y) or is_nan(b.z) or absf(b.pos.x) > 20.5 or absf(b.pos.y) > 20.5 or b.z < -0.01 or b.z > 13.0 or is_nan(b.hp):
			return false
	return true

## A fight: your blob driven by the brain of its mode, the foe in `foe_mode` with its brain; 20 s at 60 Hz. Returns {sane, you, foe, dmg_to_you, dmg_to_foe}.
static func fight(player_mode: String, foe_mode: String, seconds := 20.0, seed_v := 7) -> Dictionary:
	var made := Factory.make("melee", MODE_KIT[player_mode], "ground", seed_v, MODE_KIT[foe_mode], MODE_BRAIN[foe_mode], 1)
	var sim = made.sim
	sim.auto_reset = false
	sim.config.foe_mode = foe_mode
	sim.set_player_mode(player_mode)
	sim.reset_fight()
	var brain = sim.registry.get_item("foes", MODE_BRAIN[player_mode])
	var ok := true
	var n := int(seconds * 60.0)
	for i in n:
		sim.player_ctrl = brain.ctrl(sim, sim.player, 1.0 / 60.0) if sim.player.alive else {}
		sim.step(1.0 / 60.0)
		if i % 30 == 0 and not sane(sim):
			ok = false
			break
		if sim.fight.state != "on":
			break
	var foe = sim.blobs[1]
	return {"sane": ok, "t": sim.fight.t, "state": sim.fight.state, "you": sim.player.hp, "foe": foe.hp, "taken": sim.player.hits_taken, "dealt": foe.hits_taken, "z": [sim.player.z, foe.z]}

func _bots(t) -> void:
	for m in ["ground", "fly", "canopy", "dig", "swim", "climb"]:
		var pr := probe(m, "ground", MODE_KIT[m], "bite_only", "dummy", "melee", 1)
		var sim = pr.sim
		var brain = sim.registry.get_item("foes", MODE_BRAIN[m])
		t.check(sim.registry.get_item("modes", m) != null and sim.mode.id == m, "mode %s loads" % m)
		var ok := true
		for i in 600:
			sim.player_ctrl = brain.ctrl(sim, sim.player, 1.0 / 60.0)
			sim.step(1.0 / 60.0)
			if i % 20 == 0 and not sane(sim):
				ok = false
		t.check(ok, "a bot (%s brain) moves in %s mode for 10 s without leaving the arena or going NaN (pos %s z %.1f)" % [MODE_BRAIN[m], m, str(sim.player.pos), sim.player.z])
	var pairs := [["ground", "fly"], ["fly", "ground"], ["ground", "dig"], ["dig", "ground"], ["ground", "canopy"], ["canopy", "ground"], ["ground", "swim"], ["swim", "ground"],
		["ground", "climb"], ["climb", "ground"], ["fly", "dig"], ["dig", "fly"], ["canopy", "fly"], ["fly", "canopy"]]
	print("  [modes] bot fights (your mode vs foe mode, 20 s cap, seed 7):")
	for pa in pairs:
		var r := fight(pa[0], pa[1])
		print("    %-7s vs %-7s %s at %4.1f s   you %3.0f hp (hit %d times)  foe %3.0f hp (hit %d times)" % [pa[0], pa[1], r.state, r.t, r.you, r.taken, r.foe, r.dealt])
		if pa == ["fly", "dig"]:                       # a stalemate by design: a flyer cannot see or hit a dug-in foe, a digger cannot reach a flyer (its ambush is a ground circle)
			t.check(r.sane and r.taken + r.dealt == 0, "bot fight fly vs dig: no error; nobody is hurt (%d, %d): a flyer cannot touch a dug-in foe and an ambush cannot reach the air" % [r.taken, r.dealt])
			continue
		t.check(r.sane and (r.taken + r.dealt) > 0, "bot fight %s vs %s: no error, and somebody takes damage (you hit %d times, foe %d)" % [pa[0], pa[1], r.taken, r.dealt])

# ---- the lab scene: keys, HUD line, marks --------------------------------------------------------------------------------------------------

func _key(lab, code: int, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	lab._input(ev)

func _ticks(lab, n: int) -> void:
	for i in n:
		lab._physics_process(1.0 / 60.0)
		lab._process(1.0 / 60.0)

func _scene(t) -> void:
	var lab = LabScript.new()
	lab.args = "melee::fly:dig"
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = "user://blob_lab_test_modes"
	DirAccess.remove_absolute(lab.marks.marks_path())
	t.eq(lab.sim.mode.id, "fly", "--blob-lab=melee::fly:dig starts you in fly mode")
	t.eq(lab.sim.config.player_kit, "flyer", "...with the flyer kit")
	t.eq(str(lab.sim.config.foe_mode), "dig", "...and the foe in dig mode")
	t.eq(lab.sim.config.foe_brain, "burrower", "...with the burrower brain")
	t.check(lab.get_node_or_null("View/Anchors/Canopy/Trunk") != null and lab.get_node_or_null("View/Anchors/Canopy/Branch5") != null, "the Canopy anchor has a trunk and six branches")
	t.check(lab.get_node_or_null("View/Anchors/DigGround/SoftGround") != null and lab.get_node_or_null("View/Anchors/Cliff/Wall") != null, "the DigGround and Cliff anchors have their soft ground and wall")
	_ticks(lab, 10)
	var seen := []
	for i in 6:
		_key(lab, KEY_M)
		seen.append(lab.sim.mode.id)
	t.eq(seen, ["canopy", "dig", "swim", "climb", "ground", "fly"], "M cycles ground fly canopy dig swim climb (from fly: %s)" % str(seen))
	_key(lab, KEY_M)
	t.eq(lab.sim.config.player_kit, "percher", "M puts the mode's kit in your hands")
	var f0: String = str(lab.sim.config.foe_mode)
	_key(lab, KEY_M, true)
	t.check(str(lab.sim.config.foe_mode) != f0, "Shift+M changes the foes' mode (%s -> %s)" % [f0, str(lab.sim.config.foe_mode)])
	t.check(lab.sim.blobs[1].mode != null and lab.sim.blobs[1].mode.id == str(lab.sim.config.foe_mode), "...and the foe blob is in it")
	_key(lab, KEY_G)
	var rows: Array = lab.marks.read_all()
	t.check(rows.size() == 1 and rows[0].has("foe_mode") and rows[0].mode == "canopy", "a mark records mode and foe_mode (%s)" % str(rows[0].get("mode", "?")) + "/" + str(rows[0].get("foe_mode", "?")))
	# up to four foes of mixed modes: Shift+I adds a foe in the next mode, with that mode's kit and brain; they all fight for 10 s without error
	_key(lab, KEY_R)
	lab.sim.config.n_foes = 1
	_key(lab, KEY_M, true)
	_key(lab, KEY_I, true)
	_key(lab, KEY_I, true)
	_key(lab, KEY_I, true)
	_key(lab, KEY_I, true)
	var fm: Array = []
	for b in lab.sim.blobs:
		if b.team == "foe":
			fm.append([b.mode.id, b.brain_id])
	t.eq(lab.sim.config.n_foes, 4, "Shift+I stops at four foes")
	t.check(fm.size() == 4 and fm[0][0] != fm[1][0] and fm[1][0] != fm[2][0] and fm[2][0] != fm[3][0], "four foes of mixed modes, each in its own mode with the mode's brain: %s" % str(fm))
	_ticks(lab, 600)
	t.check(sane(lab.sim), "four foes of mixed modes fought you for 10 s without leaving the arena or going NaN")
	_key(lab, KEY_M, true)
	t.check(str(lab.sim.config.foe_mix) == "[]" or (lab.sim.config.foe_mix as Array).is_empty(), "Shift+M puts the foes back in one mode")
	# the HUD line exists for every mode and every mode has its one line of text
	for id in ["ground", "fly", "canopy", "dig", "swim", "climb"]:
		var md = lab.registry.get_item("modes", id)
		var tx: String = md.line(lab.sim, lab.sim.player)
		t.check(tx != "" and tx.length() < 260, "mode %s has its one line of on-screen text (%d characters)" % [id, tx.length()])
	# the numbers of the mode you are in can be picked with [ ]
	_key(lab, KEY_M)                                        # percher -> dig? (cycle) ; whatever it is, its tunables are listed
	var keys: Array = lab.tune_keys()
	t.check(keys.any(func(k): return str(k).begins_with(lab.sim.mode.id + ".")) or lab.sim.mode.id == "ground", "the numbers of the current mode are in the [ ] list")
	lab.queue_free()

func _marks(t) -> void:
	var dir := "user://blob_lab_test_modes"
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = ProjectSettings.globalize_path(dir) + "/fixture_marks.jsonl"
	var f := FileAccess.open(path, FileAccess.WRITE)
	for row in [{"verdict": "good", "style": "melee", "kit": "flyer", "mode": "fly", "foe_mode": "ground"}, {"verdict": "off", "style": "melee", "kit": "flyer", "mode": "fly", "foe_mode": "ground", "why": ["too fast"]},
			{"verdict": "good", "style": "duel", "kit": "digger", "mode": "dig", "foe_mode": "fly"}, {"verdict": "good", "style": "melee", "kit": "biter"}]:
		f.store_line(JSON.stringify(row))
	f.close()
	var out: Dictionary = {}
	var res := OS.execute("python3", [ProjectSettings.globalize_path("res://").path_join("../tools/lab/blob_marks.py").simplify_path(), "stats", "--marks", path, "--picks", dir + "/none"], [], true)
	var o: Array = []
	OS.execute("python3", [ProjectSettings.globalize_path("res://").path_join("../tools/lab/blob_marks.py").simplify_path(), "stats", "--marks", path, "--picks", dir + "/none"], o, true)
	var txt: String = str(o[0]) if not o.is_empty() else ""
	var rows := []
	for ln in txt.split("\n"):
		rows.append(Array(ln.split(" ", false)))
	t.check(res == 0 and ["fly", "ground", "melee", "1", "1", "0"] in rows and ["dig", "fly", "duel", "1", "0", "0"] in rows and ["ground", "ground", "melee", "1", "0", "0"] in rows,
			"blob_marks.py stats prints the mode x foe mode x style table (an old mark counts as ground vs ground)")
	DirAccess.remove_absolute(path)

## A mode, a brain, a move and a kit added as files appear in the lab and are removed again (the stage-1 promise: adding an item = adding a file).
func _plugins(t) -> void:
	var root := ProjectSettings.globalize_path("res://lab/blobs")
	var files := {"modes/zz_mode2.gd": "extends \"res://lab/blobs/modes/ground.gd\"\nfunc title() -> String:\n\treturn \"zz\"\n", "foes/zz_brain2.gd": "extends RefCounted\nvar id := \"\"\nfunc title() -> String:\n\treturn \"zz\"\nfunc ctrl(_sim, _b, _dt: float) -> Dictionary:\n\treturn {}\n"}
	for rel in files:
		var f := FileAccess.open(root + "/" + rel, FileAccess.WRITE)
		f.store_string(files[rel])
		f.close()
	var made := Factory.make("melee", "biter", "zz_mode2")
	t.check(made.registry.get_item("modes", "zz_mode2") != null and made.sim.mode.id == "zz_mode2" and made.registry.get_item("foes", "zz_brain2") != null, "a mode file (extending ground) and a brain file added to the folders are loaded by the registry")
	made.sim.step(1.0 / 60.0)
	for rel in files:
		DirAccess.remove_absolute(root + "/" + rel)
