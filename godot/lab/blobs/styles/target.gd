extends "res://lab/blobs/core/style_base.gd"
## target (Spore-like): T or a click picks a target; the blob keeps facing it and, with no key held, closes on it by itself. Abilities fire on press
## when off cooldown and in range (a press out of range waits target.queue_s for the blob to close in). No dodge. WASD still moves you by hand.
## Damage trade is decided by kit and timing; there is no dash.

func title() -> String:
	return "target: pick a target, auto-face and close in, fire abilities in range"

func help() -> Array:
	return ["T picks the nearest foe (again: the next); click a foe to pick it", "1-4 fire the ability when in range (a press out of range waits for you to close in)",
			"No keys held: the blob runs to its target by itself; WASD moves you by hand (still facing the target)", "No dodge, no dash in this style"]

func allows(move_id: String) -> bool:
	return move_id != "dodge"

func reset(_sim, b) -> void:
	super.reset(_sim, b)
	b.target = -1

func _pick(sim, b, ctrl: Dictionary) -> void:
	var pk := int(ctrl.get("pick", -1))
	if pk > 0 and sim.blob_by_id(pk) != null:
		b.target = pk
	var pos = ctrl.get("pick_pos", null)
	if pos != null:
		var best = null
		var bd: float = sim.tuning.get_f("target.pick_m")
		for e in sim.enemies_of(b):
			var dd: float = (e.pos - pos).length() - e.r
			if dd < bd:
				bd = dd
				best = e
		if best != null:
			b.target = best.id
	if bool(ctrl.get("cycle_target", false)):
		var list: Array = sim.enemies_of(b)
		list.sort_custom(func(x, y): return b.pos.distance_to(x.pos) < b.pos.distance_to(y.pos))
		if not list.is_empty():
			var i := -1
			for k in list.size():
				if list[k].id == b.target:
					i = k
			b.target = list[(i + 1) % list.size()].id
	var tg = sim.blob_by_id(b.target)
	if tg == null or not tg.alive:
		b.target = -1
		if int(ctrl.get("fire", -1)) >= 0:        # a press with nothing picked takes the nearest foe
			var e = sim.nearest_enemy(b)
			if e != null:
				b.target = e.id

func camera(sim, b) -> Dictionary:
	var tg = sim.blob_by_id(b.target)
	if tg != null and tg.alive:
		return {"fighting": true, "enemy": tg.pos}
	return {"fighting": false, "enemy": null}

func _slot_reach(sim, b) -> float:
	for id in b.kit:
		if id != "" and not sim.is_self_move(id):
			return sim.reach_of(id)
	return 1.5

func ready(sim, b, move_id: String) -> String:
	var tg = sim.blob_by_id(b.target)
	if tg == null or sim.is_self_move(move_id):
		return ""
	var d: Vector2 = tg.pos - b.pos
	if absf(Shapes.angle_diff(b.yaw, atan2(d.x, d.y))) > 0.5:
		return "turn"
	var reach = sim.reach_of(move_id)
	var kind: String = sim.kind_of(move_id)
	if kind in ["circle", "cone", "back_cone"]:
		if sim.cs(b, tg) > reach:
			return "range"
	elif sim.cs(b, tg) > reach + 0.5:
		return "range"
	return ""

func intent(sim, b, ctrl: Dictionary) -> Dictionary:
	_pick(sim, b, ctrl)
	var it := blank(sim, ctrl)
	var tg = sim.blob_by_id(b.target)
	it.queue_s = sim.tuning.get_f("target.queue_s")
	it.move_k = phase_k(sim, b, 0.5, 0.0, 0.4)
	if tg == null:
		it.face = null
		return it
	var d: Vector2 = tg.pos - b.pos
	var u = d.normalized() if d.length() > 0.001 else b.fwd()
	it.face = atan2(u.x, u.y)
	it.turn_rate = 6.0                                           # starting value
	var m: Vector2 = ctrl.get("move", Vector2.ZERO)
	if m.length() < 0.2 and sim.tuning.get_i("target.auto_close") == 1:
		var want = _slot_reach(sim, b) * sim.tuning.get_f("target.close_k")
		it.move = u if sim.cs(b, tg) > want else Vector2.ZERO
		it.gait = 1
	return it
