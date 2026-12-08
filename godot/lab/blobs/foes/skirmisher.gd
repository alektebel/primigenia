extends RefCounted
## Foe brain "skirmisher": keeps medium range (about 3 to 5 m), pokes, then backs off for a moment, circles in the band.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "skirmisher: keeps medium range, pokes, backs off"

func ctrl(sim, b, _dt: float) -> Dictionary:
	return U.engage(sim, b, {"gap_min": 2.2, "gap_max": 4.2, "attack": 0.7, "guard": 0.3, "strafe": true, "retreat_s": 0.9, "ranged": true})
