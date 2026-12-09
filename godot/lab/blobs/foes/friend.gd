extends RefCounted
## Foe brain "friend": for a green blob. Follows the player at about 3 m and fights the nearest foe within 10 m.
## With the call rule on it obeys the player's call (sim.call_state): "focus" = fight the called foe wherever it is, "back" = run to the player and hold fire.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "friend: follows you, helps in a fight (obeys the call rule)"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var p = sim.player
	var call: Dictionary = sim.call_state
	var weak: float = sim.tuning.get_f("friend.back_off_hp")
	if weak > 0.0 and b.hp < b.hp_max * weak and p != null and p.alive:          # a hurt friend backs off to you and stops fighting (scenario pack: losing all friends is no loss)
		var gp: float = sim.gap(b, p)
		var foe0 = sim.nearest_enemy(b, 6.0)
		var away: Vector2 = U.to(b, p)
		if foe0 != null:
			away = (away - U.to(b, foe0) * 0.8).normalized()
		if gp > 2.5 or foe0 != null:
			return {"move": U.steer_around_rocks(b.pos, away), "gait": 2, "face": atan2(away.x, away.y), "fire": -1}
		return {"gait": 0}
	for r in sim.rules_on():                                                       # a rule may name the foe the friends fight (the titan's legs)
		var ft = r.friend_target(sim, b)
		if ft != null:
			var reach1 := U.basic_reach(sim, b)
			return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach1 * 0.75, "attack": 0.8, "guard": 0.1, "target": ft.id})
	if call.mode == "back" and p != null and p.alive:
		var g: float = sim.gap(b, p)
		if g > 1.8:
			return {"move": U.steer_around_rocks(b.pos, U.to(b, p)), "gait": 2 if g > 4.0 else 1}
		return {"face": atan2(p.pos.x - b.pos.x, p.pos.y - b.pos.y) + PI, "gait": 0}
	if call.mode == "focus":
		var t = sim.blob_by_id(int(call.target))
		if t != null and t.alive:
			var reach0 := U.basic_reach(sim, b)
			return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach0 * 0.75, "attack": 0.8, "guard": 0.1, "target": t.id})
	var foe = sim.nearest_enemy(b, 10.0)
	if foe == null:
		if p != null and p.alive and sim.gap(b, p) > 3.0:
			return {"move": U.to(b, p), "gait": 2 if sim.gap(b, p) > 8.0 else 1}
		return {}
	var reach := U.basic_reach(sim, b)
	return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.7, "guard": 0.2})
