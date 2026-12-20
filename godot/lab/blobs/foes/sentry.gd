extends RefCounted
## Foe brain "sentry" (scenario loop): stands at its post and watches. When you come within `sentry.engage_m` (or something hurts it) it fights like a bruiser
## (sprints in, attacks, pauses) and goes on until the fight ends; it never goes back. A sentry has no prey to defend (the guard brain needs one).
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "sentry: holds a post, wakes when you come close, then fights like a bruiser"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	if not mem.has("post"):
		mem["post"] = b.pos
	var rc := U.repo_ctrl(sim, b)
	if not rc.is_empty():
		return rc
	var p = sim.player
	if p == null or not p.alive:
		return {}
	var d: float = sim.cs(b, p)
	if d <= sim.tuning.get_f("sentry.engage_m") or b.hp < b.hp_max - 0.01:
		mem["angry"] = true
	if not bool(mem.get("angry", false)):
		var u0 := U.to(b, p)
		return {"face": atan2(u0.x, u0.y), "gait": 0}
	var stag: float = sim.tuning.get_f("bruiser.stagger_s")
	var ready: bool = sim.time >= float(mem.get("next_at", 0.0)) and not U.repo_busy(sim, b)
	for o in sim.blobs:
		if o != b and o.team == b.team and o.alive and o.brain_id in ["bruiser", "sentry"] and sim.time - float(o.brain_mem.get("atk_at", -9.0)) < stag:
			ready = false
	var reach := U.basic_reach(sim, b)
	var c := U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 1.0 if ready else 0.0, "guard": 0.0, "strafe": false, "sprint_gap": sim.tuning.get_f("bruiser.sprint_gap")})
	if int(c.get("fire", -1)) >= 0:
		U.repo_note_attack(sim, b)
		mem["atk_at"] = sim.time
		mem["next_at"] = sim.time + sim.tuning.get_f("bruiser.pause_s")
	return c
