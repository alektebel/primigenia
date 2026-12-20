extends RefCounted
## Foe brain "coward": fights like a brawler until its health is under 35 %, then runs (sprinting) and does not come back.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "coward: flees at low health"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var reach := U.basic_reach(sim, b)
	return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.7, "guard": 0.3, "flee_hp": 0.35})
