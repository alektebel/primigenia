extends "res://lab/blobs/core/style_base.gd"
## softlock: melee (free movement, aim help, dash) plus a hold key (F): while held the blob keeps facing the nearest foe and the movement keys turn into
## strafing around it (W toward, S away, A/D around); release gives free movement back. softlock.hold_toggle = 1 makes F a toggle.

func title() -> String:
	return "softlock: melee, hold F to face the nearest foe and strafe it"

func help() -> Array:
	return ["As melee: WASD, 1-4, Space dash", "Hold F: keep facing the nearest foe, WASD relative to it (A/D strafe around)", "Release F: free movement again"]

func _holding(sim, b, ctrl: Dictionary) -> bool:
	if sim.tuning.get_i("softlock.hold_toggle") == 1:
		if bool(ctrl.get("hold_press", false)):
			b.locked = not b.locked
		return b.locked
	b.locked = bool(ctrl.get("hold", false))
	return b.locked

func frame_yaw(sim, b) -> Variant:
	if b.locked:
		var tg = sim.nearest_enemy(b)
		if tg != null:
			var d: Vector2 = b.pos - tg.pos
			return atan2(d.x, d.y)
	return null

func camera(sim, b) -> Dictionary:
	if b.locked:
		var tg = sim.nearest_enemy(b)
		if tg != null:
			return {"fighting": true, "enemy": tg.pos}
	return {"fighting": false, "enemy": null}

func intent(sim, b, ctrl: Dictionary) -> Dictionary:
	var it := free_intent(sim, b, ctrl)
	if not _holding(sim, b, ctrl):
		return it
	var tg = sim.nearest_enemy(b)
	if tg == null:
		return it
	var d: Vector2 = tg.pos - b.pos
	it.face = atan2(d.x, d.y)
	it.turn_rate = sim.tuning.get_f("softlock.turn_rad_s")
	var m: Vector2 = ctrl.get("move", Vector2.ZERO)
	it.move = m * sim.tuning.get_f("softlock.strafe_k")
	return it
