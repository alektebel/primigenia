extends "res://lab/blobs/core/rule_base.gd"
## flee: a foe under `flee.hp_k` of its health runs from you at its own sprint speed for `flee.s` seconds (once), curving away from the walls. A hit from
## behind (the rear 120 degrees) on a fleeing foe knocks it down for `flee.knockdown_s`: a run-up chase pays.

var fled := 0
var knockdowns := 0
var returned := 0

func title() -> String:
	return "flee: a hurt foe runs; catching it from behind knocks it down"

func reset(_sim) -> void:
	fled = 0
	knockdowns = 0
	returned = 0

func counters() -> Dictionary:
	return {"foes_fled": fled, "flee_knockdowns": knockdowns, "flee_returns": returned}

func is_fleeing(sim, b) -> bool:
	return b.team == "foe" and b.alive and sim.time < float(b.rs.get("flee_until", 0.0))

func hud_lines(sim) -> Array:
	var n := 0
	for b in sim.blobs:
		if is_fleeing(sim, b):
			n += 1
	return ["FLEE: a foe under %d%% health runs (%d running now). Catch it and hit it from behind: knockdown %.1f s" % [int(sim.tuning.get_f("flee.hp_k") * 100.0), n, sim.tuning.get_f("flee.knockdown_s")]]

func step(sim, _dt: float) -> void:
	for b in sim.blobs:
		if b.team == "foe" and b.alive and bool(b.rs.get("flee_done", false)) and not bool(b.rs.get("regained", false)) and sim.time >= float(b.rs.get("flee_until", 0.0)):
			b.rs["regained"] = true                    # it stops running, recovers a little and comes back to the fight
			b.hp = minf(b.hp_max, b.hp + b.hp_max * sim.tuning.get_f("flee.regain_k"))
			returned += 1
		if b.team == "foe" and b.alive and not b.wild and not bool(b.rs.get("flee_done", false)) and b.hp < b.hp_max * sim.tuning.get_f("flee.hp_k"):
			b.rs["flee_done"] = true
			b.rs["flee_until"] = sim.time + sim.tuning.get_f("flee.s")
			sim.cancel_move(b)
			fled += 1

func adjust_intent(sim, b, _ctrl: Dictionary, it: Dictionary) -> void:
	if not is_fleeing(sim, b):
		return
	var e = sim.nearest_enemy(b)
	if e == null:
		return
	var away: Vector2 = (b.pos - e.pos).normalized() if b.pos.distance_to(e.pos) > 0.01 else b.fwd()
	var edge := maxf(absf(b.pos.x), absf(b.pos.y))
	var wall := clampf((edge - (Arena.HALF - 7.0)) / 6.0, 0.0, 1.0)      # the nearer the wall, the more it curves back inside
	var inward: Vector2 = -b.pos.normalized() if b.pos.length() > 0.5 else Vector2.ZERO
	var side := Vector2(away.y, -away.x)
	if side.dot(inward) < 0.0:
		side = -side
	var dir: Vector2 = (away * (1.0 - 0.7 * wall) + inward * wall + side * wall * 0.8).normalized()
	it.move = dir
	it.gait = 2
	it.fire = -1
	it.fire_move = ""
	it.dash = Vector2.ZERO
	it.face = null
	it.move_k = 1.0

func on_hit(sim, att, d, dmg: float, _m: Dictionary) -> void:
	if dmg <= 0.0 or not ours(att) or not is_fleeing(sim, d):
		return
	if off_axis(d, att.pos) > PI - deg_to_rad(60.0):          # the rear 120 degree arc
		d.down = maxf(d.down, sim.tuning.get_f("flee.knockdown_s"))
		sim.cancel_move(d)
		knockdowns += 1
		sim.hit_tags.append("knockdown")

func tag(sim, b) -> String:
	return "  FLEEING" if is_fleeing(sim, b) else ""

func draw(view, sim) -> void:
	for b in sim.blobs:
		if is_fleeing(sim, b):                    # a short arrow behind the runner: the rear arc a hit must come from
			var back: Vector2 = -b.fwd()
			line(view, b.pos + back * (b.r + 0.3), b.pos + back * (b.r + 1.8), Color(1.0, 0.6, 0.1, 0.9), 0.2)
