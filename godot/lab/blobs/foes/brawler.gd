extends RefCounted
## Foe brain "brawler": closes in and attacks with whatever fits the gap; defends rarely.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "brawler: closes in and attacks"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var rc := U.repo_ctrl(sim, b)                  # impact pass: after an attack it steps back or circles before it comes in again
	if not rc.is_empty():
		return rc
	var reach := U.basic_reach(sim, b)
	var c := U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.0 if U.repo_busy(sim, b) else 0.75, "guard": 0.25, "strafe": false})
	if int(c.get("fire", -1)) >= 0:
		U.repo_note_attack(sim, b)
	return c
