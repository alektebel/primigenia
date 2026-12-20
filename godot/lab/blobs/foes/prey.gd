extends RefCounted
## Foe brain "prey" (scenario hunt): grazes until you come within `prey.alert_m` (or it is hit), then runs for the nearest arena edge away from you at `prey.speed_k` x your run speed,
## round the rocks. If it reaches the edge it is gone and the hunt is lost (rules/hunt.gd). It never fights.
const U := preload("res://lab/blobs/core/brain_util.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
var id := ""

func title() -> String:
	return "prey: grazes, then runs for the edge"

## The edge point it runs to: along the line from you through it, pulled outward from the middle.
static func exit_point(b, p) -> Vector2:
	var away: Vector2 = (b.pos - p.pos).normalized() if b.pos.distance_to(p.pos) > 0.01 else Vector2(0, 1)
	var out: Vector2 = b.pos.normalized() if b.pos.length() > 0.5 else away
	var dir: Vector2 = (away + out * 0.6).normalized()
	var hx: float = Arena.HALF - 0.3
	var hz: float = Arena.layout_half_z - 0.3
	var t := 1e9
	if absf(dir.x) > 0.001:
		t = minf(t, ((hx if dir.x > 0.0 else -hx) - b.pos.x) / dir.x)
	if absf(dir.y) > 0.001:
		t = minf(t, ((hz if dir.y > 0.0 else -hz) - b.pos.y) / dir.y)
	return b.pos + dir * maxf(t, 0.0)

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var p = sim.player
	if p == null or not p.alive:
		return {}
	var d: float = b.pos.distance_to(p.pos)
	if not bool(mem.get("alert", false)) and (d - p.r - b.r <= sim.tuning.get_f("prey.alert_m") or b.hits_taken > 0 or sim.fight.t >= sim.tuning.get_f("prey.alert_after_s")):
		mem["alert"] = true
	if not bool(mem.get("alert", false)):
		return {"face": atan2(p.pos.x - b.pos.x, p.pos.y - b.pos.y), "gait": 0}
	var goal := exit_point(b, p)
	var u: Vector2 = (goal - b.pos).normalized()
	return {"move": U.steer_around_rocks(b.pos, u) * sim.tuning.get_f("prey.speed_k"), "gait": 1, "face": atan2(u.x, u.y), "fire": -1, "hold": false, "dodge": 0}
