extends "res://lab/blobs/core/rule_base.gd"
## call: you command your friends. Key 5 = all on my target (your picked target, else the foe nearest your facing), key 6 = back to me (they run to you
## and hold their fire for `call.back_s`). The friend brain (foes/friend.gd) reads sim.call. A called target that dies ends the call.

var focus_calls := 0
var back_calls := 0
var focus_hits := 0

func title() -> String:
	return "call: 5 all on my target, 6 back to me"

func help() -> Array:
	return ["5 all friends on my target   6 back to me (they hold fire %d s)" % 5]

func reset(sim) -> void:
	focus_calls = 0
	back_calls = 0
	focus_hits = 0
	sim.call_state = {"mode": "free", "target": -1, "until": 0.0}

func counters() -> Dictionary:
	return {"focus_calls": focus_calls, "back_calls": back_calls, "focus_hits": focus_hits}

func hud_lines(sim) -> Array:
	var c: Dictionary = sim.call_state
	var now := "friends fight as they like"
	if c.mode == "focus":
		var t = sim.blob_by_id(int(c.target))
		now = "ALL ON %s" % (t.name if t != null else "?")
	elif c.mode == "back":
		now = "BACK TO YOU (%.0f s)" % maxf(0.0, float(c.until) - sim.time)
	return ["CALL: 5 all on my target, 6 back to me.  Now: %s" % now]

func _pick_target(sim, p):
	var t = sim.blob_by_id(p.target) if p.target >= 0 else null
	if t != null and t.alive and t.is_enemy_of(p) and not t.passive:
		return t
	var best = null
	var ba := 1e9
	for e in sim.enemies_of(p):
		if e.passive:
			continue
		var to: Vector2 = e.pos - p.pos
		var a := absf(Shapes.angle_diff(p.yaw, atan2(to.x, to.y))) + to.length() * 0.02
		if a < ba:
			ba = a
			best = e
	return best

func adjust_intent(sim, b, ctrl: Dictionary, _it: Dictionary) -> void:
	if b != sim.player:
		return
	match str(ctrl.get("call", "")):
		"focus":
			var t = _pick_target(sim, b)
			if t != null:
				sim.call_state = {"mode": "focus", "target": t.id, "until": 0.0}
				focus_calls += 1
				sim.events.append({"type": "call", "mode": "focus", "pos": t.pos, "t": sim.time})
		"back":
			sim.call_state = {"mode": "back", "target": -1, "until": sim.time + sim.tuning.get_f("call.back_s")}
			back_calls += 1
			sim.events.append({"type": "call", "mode": "back", "pos": b.pos, "t": sim.time})

func step(sim, _dt: float) -> void:
	var pl = sim.player
	if sim.tuning.get_i("call.follow_target") == 1 and pl != null and pl.alive:       # the pointer's click on a foe is the call: the friends focus the foe you target (scenario pack)
		var tg = sim.blob_by_id(pl.target) if pl.target >= 0 else null
		if tg != null and tg.alive and tg.is_enemy_of(pl) and not tg.passive and (sim.call_state.mode != "focus" or int(sim.call_state.target) != tg.id) and sim.call_state.mode != "back":
			sim.call_state = {"mode": "focus", "target": tg.id, "until": 0.0}
			focus_calls += 1
			sim.events.append({"type": "call", "mode": "focus", "pos": tg.pos, "t": sim.time})
	var c: Dictionary = sim.call_state
	if c.mode == "focus":
		var t = sim.blob_by_id(int(c.target))
		if t == null or not t.alive:
			sim.call_state = {"mode": "free", "target": -1, "until": 0.0}
	elif c.mode == "back" and sim.time >= float(c.until):
		sim.call_state = {"mode": "free", "target": -1, "until": 0.0}

func on_hit(sim, att, d, dmg: float, _m: Dictionary) -> void:
	if dmg > 0.0 and att.team == "friend" and sim.call_state.mode == "focus" and int(sim.call_state.target) == d.id:
		focus_hits += 1

func draw(view, sim) -> void:
	var c: Dictionary = sim.call_state
	var p = sim.player
	if p == null or not p.alive:
		return
	if c.mode == "focus":
		var t = sim.blob_by_id(int(c.target))
		if t != null:
			view._ring(t.pos, t.r + 0.7, Color(1.0, 0.55, 0.1, 0.95), 0.16)
			for f in sim.blobs:
				if f.team == "friend" and f.alive:
					line(view, f.pos, t.pos, Color(1.0, 0.55, 0.1, 0.75), 0.12)
	elif c.mode == "back":
		view._ring(p.pos, p.r + 1.3, Color(0.4, 1.0, 0.5, 0.9), 0.14)
		for f in sim.blobs:
			if f.team == "friend" and f.alive:
				line(view, f.pos, p.pos, Color(0.4, 1.0, 0.5, 0.75), 0.12)

func tag(sim, b) -> String:
	if b.team == "foe" and sim.call_state.mode == "focus" and int(sim.call_state.target) == b.id:
		return "  CALLED"
	return ""
