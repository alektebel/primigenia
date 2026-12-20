extends RefCounted
## Foe brain "guard" (scenario hunt): stands between you and the prey it defends, `guard.stand_m` from the prey; when you come within `guard.engage_m` of it, it fights like a bruiser
## (sprints in, attacks, pauses) and goes back to its post when you are away again.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "guard: holds a post between you and the prey, fights when you come close"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var rc := U.repo_ctrl(sim, b)
	if not rc.is_empty():
		return rc
	var p = sim.player
	if p == null or not p.alive:
		return {}
	var prey = null
	for o in sim.blobs:
		if o.alive and o.brain_id == "prey":
			prey = o
	var d: float = sim.cs(b, p)
	if prey == null or d <= sim.tuning.get_f("guard.engage_m") or bool(mem.get("angry", false)):
		if d <= sim.tuning.get_f("guard.engage_m"):
			mem["angry"] = true
		elif mem.get("angry", false) and d > sim.tuning.get_f("guard.engage_m") * 2.0:
			mem["angry"] = false
		var ready: bool = sim.time >= float(mem.get("next_at", 0.0)) and not U.repo_busy(sim, b)
		var reach := U.basic_reach(sim, b)
		var c := U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 1.0 if ready else 0.0, "guard": 0.0, "strafe": false, "sprint_gap": 0.5})
		if int(c.get("fire", -1)) >= 0:
			U.repo_note_attack(sim, b)
			mem["next_at"] = sim.time + sim.tuning.get_f("bruiser.pause_s")
		return c
	var post: Vector2 = prey.pos + (p.pos - prey.pos).normalized() * sim.tuning.get_f("guard.stand_m")
	var to: Vector2 = post - b.pos
	var u := U.to(b, p)
	if to.length() < 0.7:
		return {"face": atan2(u.x, u.y), "gait": 0}
	return {"move": U.steer_around_rocks(b.pos, to.normalized()), "gait": 1, "face": atan2(u.x, u.y)}
