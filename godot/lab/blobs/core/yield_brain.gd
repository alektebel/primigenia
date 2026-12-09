extends RefCounted
## The brain of a foe that yielded (health under bond.yield_hp): it stops fighting, backs off to a distance and waits. Not a plug-in (it lives in core/):
## the controller puts it on the blob and puts the old brain back when the yield ends. brain_mem: {prev_brain, prev_id, prev_mem, until}.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := "yield"

func title() -> String:
	return "yield: stopped fighting, waits"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var o = sim.bonding.wild_ctrl(b, _dt)
	if o != null:
		return o
	if sim.time > float(mem.get("until", 0.0)) and sim.bonding.attempt_for(b) == null:
		sim.bonding.resume(b)
		return {}
	var p = sim.player
	if p == null or not p.alive:
		return {}
	var u := U.to(b, p)
	var d: float = sim.gap(b, p)
	var out := {"face": atan2(u.x, u.y), "gait": 0}
	if d < 4.5:
		out["move"] = U.steer_around_rocks(b.pos, -u)
	return out
