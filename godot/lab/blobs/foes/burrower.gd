extends RefCounted
## Foe brain "burrower" (dig mode, digger kit): digs in on the soft ground, moves under you unseen, rises under your feet (ambush), fights on the surface a few
## seconds, then goes back to the soft ground and digs in again. Starting-value numbers: data/tunables/foes_modes.json.
const U := preload("res://lab/blobs/core/brain_util.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
var id := ""

func title() -> String:
	return "burrower: digs, ambushes from below, digs again"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var tgt = null
	var bd := 1e9
	for e in sim.enemies_of(b):                                  # the burrower itself sees a dug-in foe's mound: it does not need to (nobody digs against it)
		var dd: float = b.pos.distance_to(e.pos)
		if dd < bd:
			bd = dd
			tgt = e
	var out := {"move": Vector2.ZERO, "gait": 1, "fire": -1, "act": false}
	if tgt == null:
		return out
	var amb: int = b.kit.find("ambush")
	var d: Vector2 = tgt.pos - b.pos
	var st := str(b.ms.get("dig", ""))
	if b.under:
		out.move = d.normalized() if d.length() > 0.2 else Vector2.ZERO
		if d.length() < sim.tuning.get_f("burrower.trigger_m") and amb >= 0 and sim.can_start(b, "ambush") == "" and b.move == "":
			out.fire = amb
			mem["fight_until"] = sim.time + sim.tuning.get_f("burrower.fight_s")
		return out
	if st != "":
		return out                                               # digging in or surfacing
	var ready: bool = sim.time >= float(mem.get("fight_until", 0.0)) and float(b.cd.get("ambush", 0.0)) <= 0.0
	if ready:
		if Arena.in_soft(b.pos):
			out.act = true
		else:
			var c := Vector2(float(Arena.SOFT[0]), float(Arena.SOFT[1]))
			out.move = U.steer_around_rocks(b.pos, (c - b.pos).normalized())
			out.gait = 1
		return out
	var reach := U.basic_reach(sim, b)
	return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.75, "guard": 0.2, "strafe": false})
