extends RefCounted
## Player stand-ins for the angry titan scenario (docs/briefs/blob-lab-angry-titan.md): `patient` (dodges, feeds, copies perfectly), `greedy` (feeds and greets at once, sees a strike only
## when it is about to land), `fighter` (only attacks), `idle` (does nothing). They send what the mouse sends (sim.player_ctrl), like tests/befriend_bots.gd.

const ExpBots := preload("res://lab/blobs/tests/exp_bots.gd")
const Bots := preload("res://lab/blobs/tests/befriend_bots.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const U := preload("res://lab/blobs/core/brain_util.gd")
const CopyBond := preload("res://lab/blobs/bonds/copy.gd")
const DT := 1.0 / 60.0

static func make(seed_value: int, friends := false) -> Dictionary:
	var made = ExpBots.make("titan_angry2" if friends else "titan_angry", seed_value)
	return made

## One whole fight. kind: patient | greedy | fighter | idle. Returns {state, bonded, dead, killed, seconds, fruit_used, copy_misses, attempts, resets, anger, hp_left, fled}.
static func run(kind: String, seed_value: int, max_s := 300.0, friends := false) -> Dictionary:
	var made := make(seed_value, friends)
	var sim = made.sim
	var mem := {}
	var misses := 0
	var attempts := 0
	while sim.fight.state == "on" and sim.fight.t < max_s:
		sim.player_ctrl = ctrl(sim, kind, mem)
		sim.step(DT)
		for e in sim.events:
			if e.type == "bond_end":
				misses += int(e.outcome.get("misses", 0))
				attempts += 1
		sim.clear_events()
	var ar = sim.rule("titan_angry")
	return {"sim": sim, "state": sim.fight.state, "bonded": ar.mode == "bonded", "dead": not sim.player.alive, "killed": ar.killed or not ar.tb(sim).alive, "seconds": sim.fight.t,
			"fruit_used": ar.fruit_used, "copy_misses": misses, "attempts": attempts, "resets": ar.resets, "anger": ar.anger, "hp_left": maxf(sim.player.hp, 0.0), "fled": ar.fled,
			"dodged": ar.dodged, "trampled": ar.trampled}

static func ctrl(sim, kind: String, mem: Dictionary) -> Dictionary:
	var c: Dictionary = _ctrl(sim, kind, mem)
	var p = sim.player
	if kind in ["patient", "greedy"] and p.alive and not c.has("move") and not c.has("click") and (absf(p.pos.x) > 15.0 or absf(p.pos.y) > Arena.layout_half_z - 5.0) and sim.bonding.att.is_empty():
		c["move"] = (Vector2.ZERO - p.pos).normalized()                        # standing at a wall is running away: walk back in
		c["gait"] = 1
	return c

static func _ctrl(sim, kind: String, mem: Dictionary) -> Dictionary:
	var p = sim.player
	if not p.alive:
		return {}
	var ar = sim.rule("titan_angry")
	var tr = sim.rule("titan")
	var t = tr.tbody(sim)
	if t == null or not t.alive or ar.mode == "bonded":
		return {}
	match kind:
		"idle":
			return {}
		"fighter":
			return ExpBots.ctrl(sim, "mash", mem)
	var danger: Vector2 = tr.danger_dir(sim, p)
	if kind == "greedy" and danger != Vector2.ZERO and not _imminent(sim, tr):
		danger = Vector2.ZERO
	if danger != Vector2.ZERO:
		if (absf(p.pos.x) > 15.0 and signf(danger.x) == signf(p.pos.x)) or (absf(p.pos.y) > Arena.layout_half_z - 5.0 and signf(danger.y) == signf(p.pos.y)):
			danger = -danger                                        # never step out of a shape into the wall: that is running away
		return {"move": danger, "gait": 2}
	if ar.mode == "wary":
		return _greet(sim, p, t, mem)
	var bc = sim.bonding
	if kind == "greedy":
		return _greedy(sim, p, t, ar, mem)
	if ar.anger <= float(ar.half(sim)):
		return _feed(sim, p, t, ar, mem)
	return _kite(sim, p, t)

## A shape that is about to land (the greedy bot only looks up then).
static func _imminent(sim, tr) -> bool:
	for s in tr.shapes(sim):
		if str(s.kind) != "ring" and float(s.left) <= 0.25:
			return true
	return false

## Stay about 14 m from its edge: far enough that its strikes are long ones (a charge, a bite) that can be stepped out of, near enough that it keeps coming.
static func _kite(sim, p, t) -> Dictionary:
	var gap: float = p.pos.distance_to(t.pos) - t.r
	if gap < 13.0:
		var v: Vector2 = (p.pos - t.pos).normalized()
		if absf(p.pos.x) > 14.0:                                     # keep off the walls (the wall is running away)
			v.x -= signf(p.pos.x) * 1.6
		if absf(p.pos.y) > Arena.layout_half_z - 6.0:
			v.y -= signf(p.pos.y) * 1.6
		return {"move": U.steer_around_rocks(p.pos, v.normalized()), "gait": 1}
	if gap > 18.0:
		return {"move": U.steer_around_rocks(p.pos, (t.pos - p.pos).normalized()), "gait": 1}
	return {}

## A unit vector away from `from`, bent off the walls.
static func _away_from(p, from: Vector2) -> Vector2:
	var v: Vector2 = (p.pos - from).normalized()
	if absf(p.pos.x) > 14.0:
		v.x -= signf(p.pos.x) * 1.6
	if absf(p.pos.y) > Arena.layout_half_z - 6.0:
		v.y -= signf(p.pos.y) * 1.6
	return U.steer_around_rocks(p.pos, v.normalized())

static func _ground_fruit(sim, p) -> int:
	var best := -1
	var bd := 1e9
	for i in sim.bonding.fruits.size():
		var f: Dictionary = sim.bonding.fruits[i]
		if str(f.state) == "ground" and p.pos.distance_to(f.pos) < bd:
			bd = p.pos.distance_to(f.pos)
			best = i
	return best

## Under half anger: fetch a fruit, walk to the titan, put it down beside it, back off while it eats.
static func _feed(sim, p, t, ar, mem: Dictionary) -> Dictionary:
	var bc = sim.bonding
	var di: int = ar._dropped(sim)
	if di >= 0 or not ar.eat.is_empty():
		var fp: Vector2 = bc.fruits[di].pos if di >= 0 else t.pos
		if di >= 0 and p.pos.distance_to(fp) < sim.tuning.get_f("gift.back_off_m") + 1.5:
			return {"move": _away_from(p, fp), "gait": 1}
		return _kite(sim, p, t) if not ar.eat.is_empty() else {}
	if bc.carried >= 0:
		return _bring(sim, p, t, mem)
	var fi := _ground_fruit(sim, p)
	if fi < 0:
		return _kite(sim, p, t)
	if sim.time - float(mem.get("click_t", -9.0)) > 0.8:
		mem["click_t"] = sim.time
		return {"click": {"pos": bc.fruits[fi].pos, "pick": -2}}
	return {}

static func _bring(sim, p, t, mem: Dictionary) -> Dictionary:
	var q: Vector2 = t.pos + (p.pos - t.pos).normalized() * (t.r + 1.8)
	if absf(q.x) > 16.0 or absf(q.y) > Arena.layout_half_z - 4.0:
		q = t.pos + (Vector2.ZERO - t.pos).normalized() * (t.r + 1.8)           # the titan is by a wall: the fruit goes down on its inner side
	if p.pos.distance_to(q) > 4.0:
		return {"move": U.steer_around_rocks(p.pos, (q - p.pos).normalized()), "gait": 1}
	if sim.time - float(mem.get("click_t", -9.0)) > 0.4:
		mem["click_t"] = sim.time
		return {"click": {"pos": q, "pick": -2}}
	return {}

## The greedy bot: feeds at once whatever its anger, clicks the titan to greet it now and then.
static func _greedy(sim, p, t, ar, mem: Dictionary) -> Dictionary:
	var bc = sim.bonding
	if sim.time - float(mem.get("greet_t", -9.0)) > 12.0 and bc.carried < 0 and ar._dropped(sim) < 0:
		mem["greet_t"] = sim.time
		return {"click": {"pos": t.pos, "pick": -2}}
	var di: int = ar._dropped(sim)
	if di >= 0:
		var fp: Vector2 = bc.fruits[di].pos
		if p.pos.distance_to(fp) < sim.tuning.get_f("gift.back_off_m") + 1.0:
			return {"move": _away_from(p, fp), "gait": 1}
		return {}
	if bc.carried >= 0:
		return _bring(sim, p, t, mem)
	var fi := _ground_fruit(sim, p)
	if fi >= 0 and sim.time - float(mem.get("click_t", -9.0)) > 0.8:
		mem["click_t"] = sim.time
		return {"click": {"pos": bc.fruits[fi].pos, "pick": -2}}
	return {}

# ---- stage 3 -------------------------------------------------------------------------------------------------------------------------

static func _greet(sim, p, t, mem: Dictionary) -> Dictionary:
	var bc = sim.bonding
	if bc.att.is_empty():
		mem["copy"] = {"last": -9.0, "i_done": -1, "busy": ""}
		if sim.time - float(mem.get("greet_t", -9.0)) > 1.5:
			mem["greet_t"] = sim.time
			return {"click": {"pos": t.pos, "pick": -2}}
		return {}
	return _copy_tick(sim, t, mem.get("copy", {"last": -9.0, "i_done": -1, "busy": ""}))

## One tick of a perfect copy bot (the same moves as tests/befriend_bots.gd copy()).
static func _copy_tick(sim, w, mem: Dictionary) -> Dictionary:
	var att: Dictionary = sim.bonding.att
	var p = sim.player
	if str(mem.busy) == "bow":
		mem.bow_t = float(mem.bow_t) + DT
		if float(mem.bow_t) >= 0.5:
			mem.busy = ""
			return {"lmb_up": {"pos": p.pos}}
		return {}
	if str(mem.busy) == "spin":
		var a: float = float(mem.spin_a) + 0.12
		mem.spin_a = a
		if a > 0.12 * 50.0:
			mem.busy = ""
		return {"cursor": p.pos + Vector2(cos(a), sin(a)) * 3.0}
	if str(att.ph) != "copy":
		mem.last = -9.0
		return {}
	if float(att.ph_t) - float(mem.last) < 0.45:
		return {}
	var g: String = att.seq[int(att.i)]
	mem.last = att.ph_t
	var c := Bots.copy_gesture(sim, w, g, mem, "")
	if g == "bow":
		mem.busy = "bow"
	elif g == "spin":
		mem.busy = "spin"
	return c
