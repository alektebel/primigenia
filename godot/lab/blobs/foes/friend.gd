extends RefCounted
## Foe brain "friend": for a green blob. Follows the player at about 3 m and fights the nearest foe within 10 m.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "friend: follows you, helps in a fight"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var foe = sim.nearest_enemy(b, 10.0)
	if foe == null:
		var p = sim.player
		if p != null and p.alive and sim.gap(b, p) > 3.0:
			return {"move": U.to(b, p), "gait": 2 if sim.gap(b, p) > 8.0 else 1}
		return {}
	var reach := U.basic_reach(sim, b)
	return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.7, "guard": 0.2})
