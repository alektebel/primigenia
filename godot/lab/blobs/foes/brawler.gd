extends RefCounted
## Foe brain "brawler": closes in and attacks with whatever fits the gap; defends rarely.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "brawler: closes in and attacks"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var reach := U.basic_reach(sim, b)
	return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.75, "guard": 0.25, "strafe": false})
