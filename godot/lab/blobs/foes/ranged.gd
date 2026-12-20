extends RefCounted
## Foe brain "ranged": keeps far (about 5 to 7 m), fires projectiles and flames, runs when you close in.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "ranged: keeps far, shoots"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var far := maxf(U.kit_reach(sim, b, true), 4.0)
	return U.engage(sim, b, {"gap_min": far * 0.5, "gap_max": far * 0.85, "attack": 0.8, "guard": 0.2, "strafe": true, "ranged": true})
