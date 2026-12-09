extends RefCounted
## Blob lab stage 2 tests: the movement modes (fly, canopy, dig, swim, climb), the attacks that come from them, the foe brains that use them.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_modes

const Factory := preload("res://lab/blobs/core/factory.gd")
const Bot := preload("res://lab/blobs/core/bot.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")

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

func run(t) -> void:
	_fly(t)
	_canopy(t)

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
	run_ticks(s5, 5, func(_s, _p): return {"act": true})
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
		fo.mode = null
		fo.pos = d.pos + off
		fo.z = 0.0
		fo.hp = fo.hp_max
		var slot: int = d.kit.find("drop_attack")
		run_ticks(s6, 3, func(_s, _p): return {"fire": slot})
		run_ticks(s6, 120, func(_s, _p): return {})
		res.append(fo.hp_max - fo.hp)
	print("  [modes] drop_attack from 4 m: %.1f damage below, %.1f 4 m away" % [res[0], res[1]])
	t.check(res[0] > 14.0 and res[1] == 0.0, "canopy: drop_attack hits the foe below (more than its base 14: %.1f) and not one 4 m off (%.1f)" % [res[0], res[1]])
