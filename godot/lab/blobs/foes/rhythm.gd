extends RefCounted
## Foe brain "rhythm": closes in, attacks, then pauses `rhythm.pause_s` before the next attack (a clear beat for a duel: attack, pause, attack, pause).
## It does not strafe and does not defend; between attacks it stays close, so the pause is the player's window.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "rhythm: attacks, pauses, attacks (a beat you can learn)"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var ready: bool = sim.time >= float(mem.get("next_at", 0.0))
	var reach := U.basic_reach(sim, b)
	var c := U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 1.0 if ready else 0.0, "guard": 0.0, "strafe": false})
	if int(c.get("fire", -1)) >= 0:
		mem["next_at"] = sim.time + sim.tuning.get_f("rhythm.pause_s")
	return c
