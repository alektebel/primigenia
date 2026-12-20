extends RefCounted
## Foe brain "skirmisher": keeps medium range (about 3 to 5 m), pokes, then backs off for a moment, circles in the band.
## With `skirmisher.commit_s` above 0 it also commits: every `skirmisher.poke_s` of range play it sprints in and uses its close moves for commit_s.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "skirmisher: keeps medium range, pokes, backs off (and commits in)"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var commit: float = sim.tuning.get_f("skirmisher.commit_s")
	if commit > 0.0:
		if not mem.has("cycle_at"):
			mem["cycle_at"] = sim.time + sim.tuning.get_f("skirmisher.poke_s") * (0.5 + sim.rng.randf())
		if sim.time >= float(mem["cycle_at"]):
			var on: bool = not bool(mem.get("committing", false))
			mem["committing"] = on
			mem["cycle_at"] = sim.time + (commit if on else sim.tuning.get_f("skirmisher.poke_s"))
		if bool(mem.get("committing", false)):
			var reach := U.basic_reach(sim, b)
			return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 1.0, "guard": 0.0, "strafe": false, "sprint_gap": 0.5})
	return U.engage(sim, b, {"gap_min": 2.2, "gap_max": 4.2, "attack": 0.7, "guard": 0.3, "strafe": true, "retreat_s": 0.9, "ranged": true})
