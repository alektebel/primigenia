extends RefCounted
## Foe brain "bruiser": sprints at you from `bruiser.sprint_gap`, never keeps range, never defends; after each attack it pauses `bruiser.pause_s`.
## Two bruisers do not start attacks within `bruiser.stagger_s` of each other, so the fight reads as a beat, not a double hit.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "bruiser: sprints in, attacks, short pause, again (staggered)"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var rc := U.repo_ctrl(sim, b)                  # impact pass: after an attack it steps back or circles before it comes in again
	if not rc.is_empty():
		return rc
	var ready: bool = sim.time >= float(mem.get("next_at", 0.0))
	var stag: float = sim.tuning.get_f("bruiser.stagger_s")
	for o in sim.blobs:
		if o != b and o.team == b.team and o.alive and o.brain_id == "bruiser" and sim.time - float(o.brain_mem.get("atk_at", -9.0)) < stag:
			ready = false
	if U.repo_busy(sim, b):
		ready = false
	var reach := U.basic_reach(sim, b)
	var c := U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 1.0 if ready else 0.0, "guard": 0.0, "strafe": false, "sprint_gap": sim.tuning.get_f("bruiser.sprint_gap")})
	if int(c.get("fire", -1)) >= 0:
		U.repo_note_attack(sim, b)
		mem["atk_at"] = sim.time
		mem["next_at"] = sim.time + sim.tuning.get_f("bruiser.pause_s")
	return c
