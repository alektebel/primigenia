extends RefCounted
## Helpers shared by the foe brains: pick a usable move of the kit, steering vectors. Brains are plug-ins (foes/<id>.gd); this is not one.

const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")

static func to(from, target) -> Vector2:
	var d: Vector2 = target.pos - from.pos
	return d.normalized() if d.length() > 0.001 else Vector2.ZERO

## The kit slot that suits the surface gap `g` best, or -1. Moves that can hit at that gap (reach + slack, or a ranged move in range) are
## candidates; self moves (guard, dodge, curl_up) are never picked here. `prefer_ranged` favours projectiles and flames over close moves.
static func pick_slot(sim, b, g: float, prefer_ranged := false) -> int:
	var best := -1
	var score := -1e9
	for i in b.kit.size():
		var id: String = b.kit[i]
		if id == "" or sim.is_self_move(id):
			continue
		if sim.can_start(b, id) != "" and sim.can_start(b, id) != "busy":
			continue
		if sim.style != null and sim.style.ready(sim, b, id) == "turn":
			continue
		var m: Dictionary = sim.tuning.move(id)
		var reach := float(m.reach)
		var kind: String = sim.kind_of(id)
		var dash: bool = kind == "dash"
		var min_gap := 0.0
		if dash:
			min_gap = 1.5                       # a run needs room
		if g > reach + 0.4 or g < min_gap:
			continue
		var s: float = float(m.damage) * 0.1 + float(sim.rng.randf()) * 0.3
		if kind == "projectile" or "ranged" in m.flags:
			s += 2.0 if prefer_ranged else -0.5
		if dash:
			s += 1.0                            # engage moves are worth the commitment
		if kind == "circle" or kind == "back_cone":
			s -= 0.2
		if g > reach * 0.9:
			s -= 0.4
		if s > score:
			score = s
			best = i
	return best

## The longest reach in the kit (the range the brain wants to keep, scaled by `k`).
static func kit_reach(sim, b, ranged_only := false) -> float:
	var best := 0.0
	for id in b.kit:
		if id == "" or sim.is_self_move(id):
			continue
		if ranged_only and sim.kind_of(id) != "projectile":
			continue
		best = maxf(best, sim.reach_of(id))
	return best

static func basic_reach(sim, b) -> float:
	var best := 0.0
	var found := false
	for id in b.kit:
		if id == "" or sim.is_self_move(id):
			continue
		var r: float = sim.reach_of(id)
		if not found or r < best:
			best = r
			found = true
	return best if found else 1.5

## The defensive slot (guard / curl_up / dodge) of the kit, or -1.
static func defence_slot(sim, b, ids: Array) -> int:
	for i in b.kit.size():
		if b.kit[i] in ids and sim.can_start(b, b.kit[i]) == "":
			return i
	return -1

## Does a hostile blob look dangerous right now: it winds up a move whose shape reaches me. Returns the move id or "".
static func threat(sim, b, since_s: float = 0.0) -> String:
	for e in sim.enemies_of(b):
		if e.move != "" and e.phase == 1 and e.mv.kind != "guard" and e.mv.kind != "dodge":
			var g: float = sim.cs(e, b)
			if g <= float(e.mv.reach) + 1.0 or e.mv.kind == "projectile":
				if e.t >= since_s:
					return e.move
	return ""

static func steer_around_rocks(pos: Vector2, want: Vector2) -> Vector2:
	if want == Vector2.ZERO:
		return want
	var ahead := pos + want.normalized() * 2.2
	for r in Arena.rocks():
		var c: Vector2 = r.pos
		if Shapes.seg_dist(c, pos, ahead) < r.r + 0.9:
			var side := Vector2(want.y, -want.x).normalized()
			if (c - pos).dot(side) > 0.0:
				side = -side
			return (want.normalized() + side * 0.9).normalized()
	return want

## One foe brain step, parametrised (the brains in foes/ are mostly a parameter set):
##   gap_min / gap_max: the surface gap the brain wants to stay in (closer: back off, farther: close in); strafe: circle while in the band;
##   attack: chance per decision to attack when a move fits; ranged: prefer projectiles; flee_hp: share of max hp under which it runs;
##   retreat_s: back off this long after each attack; guard: chance per decision to answer a seen wind-up with a defensive move.
## The brain decides every global.foe_reaction_s (jittered) - it sees a wind-up that late - and moves every frame.
static func engage(sim, b, p: Dictionary) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var tgt = sim.nearest_enemy(b)
	if p.has("target"):                            # a call (rules/call.gd): fight this one, not the nearest
		var ct = sim.blob_by_id(int(p.target))
		if ct != null and ct.alive and not sim.hidden(ct):
			tgt = ct
	if tgt == null:
		return {}
	mem["tgt"] = tgt.id                            # who this blob is fighting (the flank rule reads it)
	var dt: float = sim.dt
	mem["t_dec"] = float(mem.get("t_dec", 0.0)) - dt
	var g: float = sim.cs(b, tgt)          # centre to surface: the unit of a move's reach
	var u := to(b, tgt)
	var fire := -1
	var hold_dir := 0.0
	var fleeing: bool = b.hp < b.hp_max * float(p.get("flee_hp", 0.0)) or bool(mem.get("fled", false))
	if fleeing and float(p.get("flee_hp", 0.0)) > 0.0:
		mem["fled"] = true
	if float(mem["t_dec"]) <= 0.0:
		mem["t_dec"] = sim.tuning.get_f("global.foe_reaction_s") * sim.rng.randf_range(0.8, 1.2)
		if sim.rng.randf() < 0.3:
			mem["strafe"] = -float(mem.get("strafe", 1.0))
		var aggr: float = sim.tuning.get_f("global.foe_aggression")
		if not fleeing or float(p.get("flee_hp", 0.0)) <= 0.0:
			var thr := threat(sim, b)
			var def_slot := defence_slot(sim, b, ["guard", "curl_up", "dodge"])
			if thr != "" and def_slot >= 0 and sim.rng.randf() < float(p.get("guard", 0.0)):
				fire = def_slot
				mem["guarding"] = true
			elif sim.rng.randf() < clampf(float(p.get("attack", 0.7)) * aggr, 0.0, 1.0):
				fire = pick_slot(sim, b, g, bool(p.get("ranged", false)))
				if fire >= 0 and float(p.get("retreat_s", 0.0)) > 0.0:
					mem["retreat_until"] = sim.time + float(p.retreat_s) + sim.rng.randf() * 0.4
	var want := Vector2.ZERO
	var gait := 1
	var gmin := float(p.get("gap_min", 0.0))
	var gmax := float(p.get("gap_max", 1.0))
	if fleeing and float(p.get("flee_hp", 0.0)) > 0.0:
		want = steer_around_rocks(b.pos, -u)
		gait = 2
	elif g < gmin or sim.time < float(mem.get("retreat_until", 0.0)):
		want = steer_around_rocks(b.pos, -u + Vector2(u.y, -u.x) * 0.5 * float(mem.get("strafe", 1.0)))
	elif g > gmax:
		want = steer_around_rocks(b.pos, u)
		gait = 2 if g > float(p.get("sprint_gap", sim.tuning.get_f("global.foe_sprint_gap"))) else 1
	elif bool(p.get("strafe", false)):
		want = Vector2(u.y, -u.x) * float(mem.get("strafe", 1.0)) * 0.7
	if Arena.line_blocked(b.pos, tgt.pos) and g > 1.5 and want == Vector2.ZERO:
		want = steer_around_rocks(b.pos, u)
	var out := {"move": want, "gait": gait, "face": atan2(u.x, u.y), "fire": fire, "pick": tgt.id, "hold": g < 9.0, "dodge": 0}
	if fire >= 0 and sim.kind_of(b.kit[fire]) == "dodge":
		out.move = Vector2(u.y, -u.x) * float(mem.get("strafe", 1.0))
	return out

# ---- the impact pass (brief B9): foes move between attacks ------------------------------------------------------------------------

## True while a foe is still stepping back / circling after its last attack (or waiting for that attack to end): it must not start another one.
static func repo_busy(sim, b) -> bool:
	if sim.tuning.get_i("impact.on") == 0:
		return false
	var mem: Dictionary = b.brain_mem
	return bool(mem.get("repo_pend", false)) or sim.time < float(mem.get("repo_until", 0.0))

## The brain just started an attack: once it is over the foe steps back or circles for impact.repo_min_s .. repo_max_s.
static func repo_note_attack(sim, b) -> void:
	if sim.tuning.get_i("impact.on") == 1:
		b.brain_mem["repo_pend"] = true

## The controls of a foe that repositions after an attack, or {} when it should play its normal brain. Backs off along the line away from you with a sideways drift
## (or circles you at a close range), always facing you. Uses the sim's rng, so a seed still replays.
static func repo_ctrl(sim, b) -> Dictionary:
	if sim.tuning.get_i("impact.on") == 0:
		return {}
	var mem: Dictionary = b.brain_mem
	var tgt = sim.nearest_enemy(b)
	if tgt == null:
		return {}
	if bool(mem.get("repo_pend", false)):
		if b.move != "" or not b.controllable():
			return {}
		mem["repo_pend"] = false
		if sim.cs(b, tgt) > 4.0:                       # you ran: no time to step back, it keeps after you
			return {}
		mem["repo_until"] = sim.time + sim.rng.randf_range(sim.tuning.get_f("impact.repo_min_s"), sim.tuning.get_f("impact.repo_max_s"))
		mem["repo_circle"] = sim.rng.randf() < 0.5
		mem["repo_side"] = 1.0 if sim.rng.randf() < 0.5 else -1.0
	if sim.time >= float(mem.get("repo_until", 0.0)) or b.move != "":
		return {}
	var u := to(b, tgt)
	var tang := Vector2(u.y, -u.x) * float(mem.get("repo_side", 1.0))
	var want: Vector2 = (tang - u * 0.15) if bool(mem.get("repo_circle", false)) else (-u * 0.55 + tang * 0.85)
	return {"move": steer_around_rocks(b.pos, want.normalized()), "gait": 1, "face": atan2(u.x, u.y), "fire": -1, "pick": tgt.id, "hold": true, "dodge": 0}
