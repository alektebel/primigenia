extends "res://lab/blobs/core/rule_base.gd"
## titan (scenarios titan, titan_pack, titan_flee; docs/briefs/blob-lab-scenarios.md): a foe 5.5x your radius, slow, with a lot of health. Function first (A229): a flat blob with two leg circles under
## it and a head circle, big filled telegraphs on the ground, no animation.
##   Parts are blobs of their own (foes with rs.part = "leg" / "head") that follow the body: legs 0.9 m circles with their own health, the head hidden (under) until the titan is down, stunned or has
##   bitten down. Damage by part: body x titan.body_k (0.2), leg x1, head x2.5; a hit on a leg or the head also costs the titan health (leg x titan.leg_through_k). Both legs broken = it topples for titan.topple_s.
##   Attacks (telegraph 0.9 .. 1.4 s, then the effect): stomp (circle round a foot, then a shockwave ring that expands and must be left or leapt over), sweep (a wide arc in front),
##   bite_down (a circle on where you stood when it started; the head stays down titan.head_down_s after), charge (a long lane; a rock in the way stuns it titan.stun_s).
##   All parts are `ghost` (nobody collides with the titan: you can stand under it, it only hurts during an attack).
## State of the titan lives in `st` (a plain dictionary, restarted with the fight).

var st := {}
var parts := {"legs": [], "head": -1}
var titan_id := -1
var counters_d := {"titan_attacks": 0, "stomps": 0, "sweeps": 0, "bites": 0, "charges": 0, "rock_stuns": 0, "topples": 0, "legs_broken": 0}

func title() -> String:
	return "titan: break its legs, hit the head while it is down"

func reset(sim) -> void:
	st = {"atk": "", "t": 0.0, "wind": 1.0, "dir": Vector2(0, 1), "c": Vector2.ZERO, "foot": 0, "wave": null, "hit": {}, "head_until": 0.0, "head_at": Vector2.ZERO, "stun_until": 0.0,
			"topple_until": 0.0, "pause_until": sim.time + 1.5, "last": "", "step_t": 0.0, "recover_until": 0.0, "dist": 0.0, "last_state": "", "hold": false, "landed": false}
	counters_d = {"titan_attacks": 0, "stomps": 0, "sweeps": 0, "bites": 0, "charges": 0, "rock_stuns": 0, "topples": 0, "legs_broken": 0}
	parts = {"legs": [], "head": -1}
	titan_id = -1
	for b in sim.blobs:
		if b.brain_id == "titan":
			titan_id = b.id
	var t = tbody(sim)
	if t == null:
		return
	t.r = sim.radius_of("medium") * f(sim, "r_k")
	t.size_k = 1.0
	t.hp_max = f(sim, "hp")
	t.hp = t.hp_max
	t.name = "titan"
	t.rs["ghost"] = true
	t.rs["titan"] = true
	t.rs["tv"] = {"h": 0.4, "raise": 2.2, "hide": false, "col": Color(0.42, 0.22, 0.2)}
	for i in 2:
		var lg = sim.spawn_foe({"brain": "", "kit": "bite_only", "size": "small", "at": [t.pos.x, t.pos.y], "name": "leg %s" % ["L", "R"][i], "hp": f(sim, "leg_hp")})
		lg.r = f(sim, "leg_r")
		lg.size_k = 1.0
		lg.rs["ghost"] = true
		lg.rs["part"] = "leg"
		lg.rs["tv"] = {"h": 0.6, "raise": 0.0, "hide": false, "col": Color(0.6, 0.3, 0.22)}
		parts.legs.append(lg.id)
	var hd = sim.spawn_foe({"brain": "", "kit": "bite_only", "size": "small", "at": [t.pos.x, t.pos.y], "name": "head", "hp": 100000.0})
	hd.r = f(sim, "head_r")
	hd.size_k = 1.0
	hd.rs["ghost"] = true
	hd.rs["part"] = "head"
	hd.rs["tv"] = {"h": 0.7, "raise": 0.0, "hide": true, "col": Color(0.95, 0.5, 0.55)}
	hd.under = true
	parts.head = hd.id
	_place(sim)

func f(sim, k: String) -> float:
	return sim.tuning.get_f("titan." + k)

func tbody(sim):
	return sim.blob_by_id(titan_id)

func leg(sim, i: int):
	return sim.blob_by_id(int(parts.legs[i])) if i < parts.legs.size() else null

func head(sim):
	return sim.blob_by_id(int(parts.head))

func counters() -> Dictionary:
	return counters_d

func is_part(b) -> bool:
	return b.rs.has("part") or b.rs.has("titan")

func toppled(sim) -> bool:
	return sim.time < float(st.topple_until)

func stunned(sim) -> bool:
	return sim.time < float(st.stun_until)

func head_exposed(sim) -> bool:
	return toppled(sim) or stunned(sim) or sim.time < float(st.head_until)

func legs_alive(sim) -> int:
	var n := 0
	for i in parts.legs.size():
		var l = leg(sim, i)
		if l != null and l.alive:
			n += 1
	return n

# ---- the body: where it walks and what it does this tick ------------------------------------------------------------------------------------------

## The nearest living blob on your side (you or a friend): the titan's target.
func target(sim, t):
	var best = null
	var bd := 1e9
	for o in sim.blobs:
		if o.alive and o.team != "foe":
			var d: float = o.pos.distance_to(t.pos)
			if d < bd:
				bd = d
				best = o
	return best

func _steer(sim, t, want: Vector2) -> Vector2:
	var ahead: Vector2 = t.pos + want * (t.r + 3.0)
	for r in Arena.rocks():
		if Shapes.seg_dist(r.pos, t.pos, ahead) < r.r + t.r * 0.85:
			var side := Vector2(want.y, -want.x)
			if (r.pos - t.pos).dot(side) > 0.0:
				side = -side
			return (want + side * 1.1).normalized()
	return want

func brain_ctrl(sim, t) -> Dictionary:
	var tg = target(sim, t)
	if tg == null:
		return {}
	var u: Vector2 = (tg.pos - t.pos).normalized() if tg.pos.distance_to(t.pos) > 0.01 else t.fwd()
	if st.atk != "":
		var fu: Vector2 = st.dir if st.atk in ["sweep", "charge"] else u
		return {"face": atan2(fu.x, fu.y), "gait": 0}
	if toppled(sim) or stunned(sim):
		return {}
	var ar = sim.rule("titan_angry")                                                       # the angry titan scenario: it walks to a fruit, or stands and watches
	if ar != null:
		var ov = ar.brain_override(sim, t, tg)
		if ov != null:
			return ov
	var gap: float = t.pos.distance_to(tg.pos) - t.r
	var out := {"face": atan2(u.x, u.y), "gait": 1, "move": Vector2.ZERO}
	if gap > 2.0:
		out.move = _steer(sim, t, u) * minf(f(sim, "walk_mps") / 6.0, 1.0)
	return out

func adjust_intent(sim, b, _ctrl: Dictionary, it: Dictionary) -> void:
	if b.rs.has("titan"):
		it.turn_rate = f(sim, "turn_rad_s")

func _snap(sim, base: String, id: String, dmg: float, status := "none", ticks := 0) -> Dictionary:
	var m: Dictionary = sim._snapshot(sim.tuning.move(base))
	m["id"] = id
	m["damage"] = dmg
	m["status"] = status
	m["status_ticks"] = ticks
	m["flags"] = []
	return m

## One hit of the titan on `v` (resolve_hit: counters, hit-stop, knockback, the number and the sound all work as for any foe).
func _hit(sim, t, v, base: String, id: String, dmg: float, status := "none", ticks := 0) -> void:
	if v.alive and v.invuln <= 0.0:
		var res: Dictionary = sim.resolve_hit(t, v, _snap(sim, base, id, dmg, status, ticks), 1.0, false)
		if float(res.get("dmg", 0.0)) > 0.0:
			st["landed"] = true                                                              # a strike that hurt someone (the angry titan counts the ones that missed)

## A strike is over (its shape and shockwave are gone): the angry titan rule learns whether it hit anyone.
func _strike_end(sim) -> void:
	var ar = sim.rule("titan_angry")
	if ar != null:
		ar.strike_end(sim, bool(st.get("landed", false)))
	st["landed"] = false

func _victims(sim) -> Array:
	return sim.blobs.filter(func(o): return o.alive and o.team != "foe" and o.carried_by < 0)

func _begin(sim, t, tg) -> void:
	var gap: float = t.pos.distance_to(tg.pos) - t.r
	var opts: Array = []
	if gap < 7.0:
		opts += ["stomp", "stomp", "bite_down"]
	if gap < 10.0:
		opts += ["sweep", "sweep"]
	if gap >= 5.0:
		opts += ["charge"] if gap >= 9.0 else []
		opts += ["bite_down"]
	if gap >= 9.0:
		opts += ["charge", "charge"]
	if opts.is_empty():
		opts = ["stomp"]
	var pick: String = opts[sim.rng.randi() % opts.size()]
	if str(st.get("force", "")) != "":                                                   # the angry titan was provoked: it charges at once
		pick = str(st.force)
		st["force"] = ""
	if pick == str(st.last) and opts.size() > 1:
		pick = opts[(opts.find(pick) + 1 + sim.rng.randi() % (opts.size() - 1)) % opts.size()] if false else opts[sim.rng.randi() % opts.size()]
	var u: Vector2 = (tg.pos - t.pos).normalized() if tg.pos.distance_to(t.pos) > 0.01 else t.fwd()
	st.atk = pick
	st["landed"] = false
	st.t = 0.0
	st.hit = {}
	st.dir = u
	st.wave = null
	st.last = pick
	counters_d.titan_attacks += 1
	match pick:
		"stomp":
			st.wind = f(sim, "stomp_wind_s")
			var bi := 0
			var bd := 1e9
			for i in parts.legs.size():
				var l = leg(sim, i)
				if l != null and l.alive and l.pos.distance_to(tg.pos) < bd:
					bd = l.pos.distance_to(tg.pos)
					bi = i
			st.foot = bi
			var lg = leg(sim, bi)
			st.c = lg.pos if lg != null else t.pos
		"sweep":
			st.wind = f(sim, "sweep_wind_s")
		"bite_down":
			st.wind = f(sim, "bite_wind_s")
			st.c = tg.pos
		_:
			st.wind = f(sim, "charge_wind_s")
	sim.events.append({"type": "titan_attack", "atk": pick, "t": sim.time})

func sweep_origin(t) -> Vector2:
	return t.pos + (st.dir as Vector2) * t.r * 0.6

func _resolve(sim, t) -> void:
	match str(st.atk):
		"stomp":
			counters_d.stomps += 1
			var c: Vector2 = st.c
			for v in _victims(sim):
				if v.pos.distance_to(c) - v.r <= f(sim, "stomp_r") and v.lift < 0.5:
					_hit(sim, t, v, "stomp", "stomp", f(sim, "stomp_dmg"), "knockdown", 6)
			st.wave = {"r": f(sim, "stomp_r"), "hit": {}}
			sim.events.append({"type": "quake", "k": 1.0, "pos": c, "t": sim.time})
			st.recover_until = sim.time + f(sim, "recover_s")
			st.atk = ""
		"sweep":
			counters_d.sweeps += 1
			var o := sweep_origin(t)
			for v in _victims(sim):
				if Shapes.in_cone(o, Shapes.yaw_of(st.dir), f(sim, "sweep_reach"), deg_to_rad(f(sim, "sweep_arc_deg")), v.pos, v.r, 0.0):
					_hit(sim, t, v, "tail_strike", "sweep", f(sim, "sweep_dmg"), "slow", 15)
			sim.events.append({"type": "quake", "k": 0.5, "pos": o, "t": sim.time})
			st.recover_until = sim.time + f(sim, "recover_s")
			st.atk = ""
			_strike_end(sim)
		"bite_down":
			counters_d.bites += 1
			var c2: Vector2 = st.c
			for v in _victims(sim):
				if v.pos.distance_to(c2) - v.r <= f(sim, "bite_r"):
					_hit(sim, t, v, "bite", "bite_down", f(sim, "bite_dmg"))
			st.head_until = sim.time + f(sim, "head_down_s")
			st.head_at = c2
			sim.events.append({"type": "quake", "k": 0.7, "pos": c2, "t": sim.time})
			st.recover_until = sim.time + f(sim, "recover_s")
			st.atk = ""
			_strike_end(sim)
		"charge":
			counters_d.charges += 1
			st.atk = "charging"
			st.dist = 0.0
			st.hit = {}

func _charge_step(sim, t, dt: float) -> void:
	var step := minf(f(sim, "charge_speed") * dt, f(sim, "charge_len") - float(st.dist))
	t.pos += (st.dir as Vector2) * step
	st.dist = float(st.dist) + step
	t.yaw = Shapes.yaw_of(st.dir)
	for v in _victims(sim):
		if not st.hit.has(v.id) and Shapes.seg_dist(v.pos, t.pos - (st.dir as Vector2) * step, t.pos) < t.r * 0.7 + v.r and v.lift < 0.5:
			st.hit[v.id] = true
			_hit(sim, t, v, "charge", "charge", f(sim, "charge_dmg"), "stun", 4)
	var rock_hit := false
	for r in Arena.rocks():
		if t.pos.distance_to(r.pos) <= r.r + t.r + 0.25:
			rock_hit = true
	if rock_hit:
		counters_d.rock_stuns += 1
		st.stun_until = sim.time + f(sim, "stun_s")
		st.head_at = t.pos + (st.dir as Vector2) * (t.r + 0.6)
		sim.events.append({"type": "quake", "k": 1.0, "pos": t.pos, "t": sim.time})
		st.atk = ""
		st.recover_until = sim.time
		_strike_end(sim)
	elif float(st.dist) >= f(sim, "charge_len") - 0.001 or absf(t.pos.x) > Arena.HALF - t.r - 0.3 or absf(t.pos.y) > Arena.layout_half_z - t.r - 0.3:
		st.atk = ""
		st.recover_until = sim.time + f(sim, "recover_s")
		_strike_end(sim)

func step(sim, dt: float) -> void:
	var t = tbody(sim)
	if t == null:
		return
	for b in [t, leg(sim, 0), leg(sim, 1), head(sim)]:                                   # none of these is ever stunned, slowed, burning, pushed ... by a hit
		if b != null:
			b.stun = 0.0
			b.stagger = 0.0
			b.down = 0.0
			b.slow = 0.0
			b.bleed = 0.0
			b.burn = 0.0
			b.fear = 0.0
			b.kb = Vector2.ZERO
			b.rs.erase("ikb")
	if not t.alive:
		_titan_dead(sim)
		return
	if t.team == "friend":                                                                 # bonded (angry titan scenario): it is yours, the shapes are gone
		_place(sim)
		return
	_mirror_damage(sim, t)
	if t.hp <= 0.0 and t.alive:
		sim._die(t, sim.player.id if sim.player != null else -1)
		_titan_dead(sim)
		return
	# legs: broken legs topple it
	var l0 = leg(sim, 0)
	var l1 = leg(sim, 1)
	if st.last_state != "toppled" and not toppled(sim) and l0 != null and l1 != null and not l0.alive and not l1.alive:
		st.topple_until = sim.time + f(sim, "topple_s")
		st.atk = ""
		st.wave = null
		counters_d.topples += 1
		sim.events.append({"type": "quake", "k": 1.0, "pos": t.pos, "t": sim.time})
		st.last_state = "toppled"
	if st.last_state == "toppled" and not toppled(sim):                                   # it gets up: the legs are whole again
		st.last_state = ""
		for lg in [l0, l1]:
			if lg != null:
				lg.alive = true
				lg.hp = lg.hp_max
				lg.died_at = -1.0
		st.pause_until = sim.time + f(sim, "pause_s")
	counters_d.legs_broken = counters_d.legs_broken
	# the attack in progress
	if st.atk != "" and st.atk != "charging":
		var tg0 = target(sim, t)
		if st.atk in ["stomp", "bite_down"] and tg0 == null:
			st.atk = ""
		st.t = float(st.t) + dt
		if float(st.t) >= float(st.wind):
			_resolve(sim, t)
	elif st.atk == "charging":
		_charge_step(sim, t, dt)
	elif not toppled(sim) and not stunned(sim) and sim.time >= float(st.pause_until) and sim.time >= float(st.recover_until) and not bool(st.get("hold", false)):
		var tg = target(sim, t)
		if tg != null:
			_begin(sim, t, tg)
			st.pause_until = sim.time + f(sim, "pause_s") + float(st.wind)                   # the pause counts from the effect, not the start
	# the shockwave ring
	if st.wave != null:
		var w: Dictionary = st.wave
		var r0: float = w.r
		w.r = r0 + f(sim, "wave_speed") * dt
		for v in _victims(sim):
			var d: float = v.pos.distance_to(st.c)
			if not w.hit.has(v.id) and d >= r0 - v.r - 0.2 and d <= float(w.r) + v.r + 0.2 and d > f(sim, "stomp_r") - 0.1 and v.lift < 0.5:
				w.hit[v.id] = true
				_hit(sim, t, v, "stomp", "shockwave", f(sim, "wave_dmg"))
		if float(w.r) >= f(sim, "wave_max"):
			st.wave = null
			_strike_end(sim)
	# steps shake the camera
	if t.vel.length() > 0.3 and st.atk == "":
		st.step_t = float(st.step_t) + dt
		if float(st.step_t) >= f(sim, "step_s"):
			st.step_t = 0.0
			sim.events.append({"type": "step", "pos": t.pos, "t": sim.time})
	_place(sim)

func _mirror_damage(sim, t) -> void:
	for pid in [parts.head] + parts.legs:                              # what a leg or the head lost since last tick also costs the titan
		var p = sim.blob_by_id(int(pid))
		if p == null:
			continue
		var last: float = float(p.rs.get("lasthp", p.hp))
		var lost: float = last - p.hp
		if lost > 0.0:
			t.hp -= lost * (f(sim, "leg_through_k") if p.rs.get("part") == "leg" else 1.0)
		p.rs["lasthp"] = p.hp
		if p.rs.get("part") == "head":
			p.hp = p.hp_max
			p.rs["lasthp"] = p.hp

## Positions and looks of the parts (every tick, after the sim's collisions).
func _place(sim) -> void:
	var t = tbody(sim)
	if t == null:
		return
	var fw: Vector2 = t.fwd()
	var rt := Vector2(fw.y, -fw.x)
	var stomping: bool = st.atk == "stomp"
	var prog: float = clampf(float(st.t) / maxf(float(st.wind), 0.01), 0.0, 1.0) if st.atk != "" else 0.0
	for i in parts.legs.size():
		var lg = leg(sim, i)
		if lg == null:
			continue
		lg.pos = t.pos + fw * (t.r * 0.45) + rt * (t.r * 0.55) * (1.0 if i == 0 else -1.0)
		lg.prev_pos = lg.pos
		lg.draw_pos = lg.pos
		lg.yaw = t.yaw
		var tv: Dictionary = lg.rs.tv
		tv.raise = 1.6 * prog if stomping and int(st.foot) == i else 0.0               # the foot lifts before it comes down
		tv.col = Color(0.35, 0.3, 0.3) if not lg.alive else Color(0.6, 0.3, 0.22)
		if stomping and int(st.foot) == i:
			lg.pos = st.c
	var hd = head(sim)
	if hd != null:
		var exp: bool = head_exposed(sim)
		hd.under = not exp
		hd.rs.tv.hide = not exp
		if toppled(sim):
			hd.pos = t.pos + fw * (t.r + 1.2)
		elif st.head_until > sim.time or stunned(sim):
			hd.pos = st.head_at
		else:
			hd.pos = t.pos + fw * (t.r * 0.9)
		hd.prev_pos = hd.pos
		hd.draw_pos = hd.pos
		hd.yaw = t.yaw
		hd.alive = true
	var tv0: Dictionary = t.rs.tv
	tv0.raise = 2.2 if not toppled(sim) else 0.3
	tv0.h = 0.4 if not toppled(sim) else 0.28
	for b in [t, leg(sim, 0), leg(sim, 1), head(sim)]:
		if b != null:
			b.prev_pos = b.pos
			b.draw_pos = b.pos
			b.ground_y = Arena.ground_y(b.pos.x, b.pos.y)

func _titan_dead(sim) -> void:
	for pid in [parts.head] + parts.legs:
		var p = sim.blob_by_id(int(pid))
		if p != null and p.alive:
			p.alive = false
			p.hp = 0.0
			p.under = false
	var hd = head(sim)
	if hd != null:
		hd.rs.tv.hide = false

# ---- damage by part ----------------------------------------------------------------------------------------------------------------------

func damage_k(sim, att, d, _m: Dictionary) -> float:
	if att.team == "foe" or not is_part(d):
		return 1.0
	if sim.tuning.get_i("titan.invuln") == 1:
		return 0.0
	if d.rs.has("titan"):
		return f(sim, "body_k")
	if d.rs.get("part") == "head":
		return f(sim, "head_k")
	return f(sim, "leg_k")

func verdict(sim) -> String:
	var t = tbody(sim)
	if t == null:
		return ""
	if sim.tuning.get_i("titan.invuln") == 1:                                              # titan_flee: reach the far side
		var gz := float(sim.scenario.get("goal_z", Arena.layout_half_z - 3.0))
		return "won" if sim.player != null and sim.player.alive and sim.player.pos.y >= gz else ""
	return "won" if not t.alive else "hold"

func goal_line(_sim) -> String:
	return ""

func hud_lines(sim) -> Array:
	var t = tbody(sim)
	if t == null:
		return []
	var lines: Array = []
	var l0 = leg(sim, 0)
	var l1 = leg(sim, 1)
	if sim.tuning.get_i("titan.invuln") == 1:
		var gz := float(sim.scenario.get("goal_z", Arena.layout_half_z - 3.0))
		lines.append("TITAN: it cannot be hurt. Reach the far side (%.0f m to go): leave every telegraphed shape, leap the shockwave." % maxf(gz - sim.player.pos.y, 0.0))
	else:
		lines.append("TITAN %d / %d   legs %s / %s   %s" % [int(maxf(t.hp, 0.0)), int(t.hp_max), "BROKEN" if l0 != null and not l0.alive else "%d" % int(l0.hp), "BROKEN" if l1 != null and not l1.alive else "%d" % int(l1.hp),
				("TOPPLED %.1f s: hit the head (x%.1f)" % [float(st.topple_until) - sim.time, f(sim, "head_k")]) if toppled(sim) else (("STUNNED %.1f s: hit the head" % (float(st.stun_until) - sim.time)) if stunned(sim) else (("HEAD DOWN %.1f s: hit it" % (float(st.head_until) - sim.time)) if sim.time < float(st.head_until) else "break the legs (x1), the body does little (x%.1f)" % f(sim, "body_k")))])
	lines.append("It is %s." % (("winding up a %s" % str(st.atk).replace("_", " ")) if st.atk != "" and st.atk != "charging" else ("charging" if st.atk == "charging" else "walking")))
	return lines

# ---- what the bots and the friends need ----------------------------------------------------------------------------------------------------

## The telegraphed and active shapes: [{kind: circle | arc | lane | ring, ...}] (also what is drawn).
func shapes(sim) -> Array:
	var t = tbody(sim)
	var out: Array = []
	if t == null or not t.alive:
		return out
	var prog: float = clampf(float(st.t) / maxf(float(st.wind), 0.01), 0.0, 1.0)
	match str(st.atk):
		"stomp":
			out.append({"kind": "circle", "c": st.c, "r": f(sim, "stomp_r"), "prog": prog, "left": float(st.wind) - float(st.t), "wave": f(sim, "wave_max")})
		"sweep":
			out.append({"kind": "arc", "o": sweep_origin(t), "yaw": Shapes.yaw_of(st.dir), "reach": f(sim, "sweep_reach"), "arc": deg_to_rad(f(sim, "sweep_arc_deg")), "prog": prog, "left": float(st.wind) - float(st.t)})
		"bite_down":
			out.append({"kind": "circle", "c": st.c, "r": f(sim, "bite_r"), "prog": prog, "left": float(st.wind) - float(st.t), "wave": 0.0})
		"charge", "charging":
			out.append({"kind": "lane", "o": t.pos if st.atk == "charge" else t.pos - (st.dir as Vector2) * float(st.dist), "dir": st.dir, "len": f(sim, "charge_len"), "hw": t.r * 0.7, "prog": prog if st.atk == "charge" else 1.0,
					"left": (float(st.wind) - float(st.t)) if st.atk == "charge" else 0.0})
	if st.wave != null:
		out.append({"kind": "ring", "c": st.c, "r": float(st.wave.r), "prog": 1.0, "left": 0.0, "max": f(sim, "wave_max")})
	return out

## The way a bot leaves the shapes that cover (or will cover) it: a unit vector, ZERO when it is clear.
func danger_dir(sim, p) -> Vector2:
	var t = tbody(sim)
	if t == null or not t.alive:
		return Vector2.ZERO
	var best := Vector2.ZERO
	for s in shapes(sim):
		match str(s.kind):
			"circle":
				var reach: float = maxf(float(s.r), float(s.wave)) + 1.5
				if p.pos.distance_to(s.c) < reach + p.r and (float(s.left) < 1.5 or float(s.wave) > 0.0):
					best = (p.pos - s.c).normalized() if p.pos.distance_to(s.c) > 0.05 else Vector2(1, 0)
			"arc":
				var o: Vector2 = s.o
				var d: float = p.pos.distance_to(o)
				if d < float(s.reach) + p.r + 1.0 and absf(Shapes.angle_diff(float(s.yaw), atan2(p.pos.x - o.x, p.pos.y - o.y))) < float(s.arc) * 0.5 + 0.35:
					best = (p.pos - o).normalized() if d > 0.05 else Vector2(1, 0)
			"lane":
				var ax: Vector2 = s.dir
				var o2: Vector2 = s.o
				var along: float = (p.pos - o2).dot(ax)
				var side: Vector2 = Vector2(ax.y, -ax.x)
				var off: float = (p.pos - o2).dot(side)
				if along > -float(s.hw) - 2.0 and along < float(s.len) + 2.0 and absf(off) < float(s.hw) + p.r + 1.0:
					best = side * (1.0 if off >= 0.0 else -1.0)
			"ring":
				var d3: float = p.pos.distance_to(s.c)
				if d3 < float(s.max) + 1.0 and p.lift < 0.5:
					best = (p.pos - s.c).normalized() if d3 > 0.05 else Vector2(1, 0)
	return best

func bot_pick(sim, p, foes: Array, kind: String):
	if kind == "mash":
		return null
	var t = tbody(sim)
	if t == null or not t.alive:
		return null
	var hd = head(sim)
	if hd != null and hd in foes and head_exposed(sim):
		return hd
	var best = null
	var bd := 1e9
	for i in parts.legs.size():
		var lg = leg(sim, i)
		if lg != null and lg.alive and lg in foes and p.pos.distance_to(lg.pos) < bd:
			bd = p.pos.distance_to(lg.pos)
			best = lg
	if best != null:
		return best
	return t if t in foes else null

func bot_goal(sim, p, kind: String):
	if kind == "mash" or sim.tuning.get_i("titan.invuln") != 1:
		return null
	var gz := float(sim.scenario.get("goal_z", Arena.layout_half_z - 3.0))
	var t = tbody(sim)
	var x := 0.0                                                      # round the titan: keep to the side it is not on
	if t != null:
		x = -sign(t.pos.x - p.pos.x) * 9.0 if absf(t.pos.x - p.pos.x) < 9.0 and t.pos.y > p.pos.y - 2.0 else p.pos.x
	return Vector2(clampf(x, -16.0, 16.0), gz + 2.0)

func friend_target(sim, b):
	var t = tbody(sim)
	if t == null or not t.alive:
		return null
	var pl = sim.player
	var pt = sim.blob_by_id(pl.target) if pl != null and pl.target >= 0 else null
	if pt != null and pt.alive and not sim.hidden(pt) and is_part(pt):
		return pt                                                     # the friends attack the part you target
	var hd = head(sim)
	if hd != null and head_exposed(sim) and not sim.hidden(hd):
		return hd
	var best = null
	var bd := 1e9
	for i in parts.legs.size():
		var lg = leg(sim, i)
		if lg != null and lg.alive and lg.pos.distance_to(b.pos) < bd:
			bd = lg.pos.distance_to(b.pos)
			best = lg
	return best if best != null else t

func tag(sim, b) -> String:
	if b.rs.get("part") == "head" and head_exposed(sim):
		return "  HEAD x%.1f" % f(sim, "head_k")
	if b.rs.get("part") == "leg":
		return "  LEG" if b.alive else "  BROKEN"
	return ""

func draw(view, sim) -> void:
	if sim.tuning.get_i("titan.invuln") == 1:                                                   # the goal line
		var gz := float(sim.scenario.get("goal_z", Arena.layout_half_z - 3.0))
		view._ribbon(PackedVector2Array([Vector2(-Arena.HALF, gz), Vector2(Arena.HALF, gz)]), Color(0.3, 1.0, 0.45, 0.95), 0.25, false)
	var t = tbody(sim)
	if t == null or not t.alive:
		return
	for s in shapes(sim):
		var prog: float = float(s.prog)
		var wind_col := Color(1.0, 0.82, 0.15, 0.95)
		var fill := Color(1.0, 0.55, 0.15, 0.18 + 0.3 * prog)
		var left: float = float(s.left)
		if left <= 0.15 and str(s.kind) != "ring":
			fill = Color(1.0, 0.2, 0.1, 0.6)
			wind_col = Color(1, 1, 1, 1)
		match str(s.kind):
			"circle":
				var c: Vector2 = s.c
				var pts := PackedVector2Array()
				for i in 40:
					pts.append(c + Vector2(sin(TAU * float(i) / 40.0), cos(TAU * float(i) / 40.0)) * float(s.r) * maxf(prog, 0.05))
				view._fill(pts, fill)
				view._ring(c, float(s.r), wind_col, 0.14)
				if float(s.wave) > 0.0:
					view._ring(c, float(s.wave), Color(1.0, 0.5, 0.2, 0.35), 0.1)               # how far the ring will go
			"arc":
				view._fill(Shapes.outline("cone", s.o, float(s.yaw), float(s.reach), float(s.arc), 0.0, maxf(prog, 0.05)), fill)
				view._ribbon(Shapes.outline("cone", s.o, float(s.yaw), float(s.reach), float(s.arc), 0.0), wind_col, 0.14)
			"lane":
				var yaw := Shapes.yaw_of(s.dir)
				view._fill(Shapes.outline("dash", s.o, yaw, float(s.len) * maxf(prog, 0.05), 0.0, float(s.hw)), fill)
				view._ribbon(Shapes.outline("dash", s.o, yaw, float(s.len), 0.0, float(s.hw)), wind_col, 0.14)
			"ring":
				view._ring(s.c, float(s.r), Color(1.0, 0.45, 0.2, 0.95), 0.4)
				view._ring(s.c, maxf(float(s.r) - 0.5, 0.1), Color(1.0, 0.9, 0.5, 0.5), 0.15)
	for i in parts.legs.size():                                                                 # the weak points
		var lg = leg(sim, i)
		if lg != null and lg.alive:
			view._ring(lg.pos, lg.r + 0.35, Color(0.4, 1.0, 0.5, 0.9), 0.12)
	var hd = head(sim)
	if hd != null and head_exposed(sim):
		view._ring(hd.pos, hd.r + 0.45, Color(1.0, 0.45, 0.8, 0.95), 0.16)
		view._ring(hd.pos, hd.r + 0.95 + 0.2 * sin(sim.time * 8.0), Color(1.0, 0.45, 0.8, 0.5), 0.1)
