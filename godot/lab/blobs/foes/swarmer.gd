extends RefCounted
## Foe brain "swarmer" (scenario swarm): a small weak fast foe that takes its own place on a ring around you (six of them close the ring), bites from there, then steps back.
## Each keeps `swarmer.pause_s` between its attacks and no two start one within `swarmer.stagger_s`, so the ring bites in turn instead of all at once. Its slot is its id.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "swarmer: takes a place on a ring around you, bites in turn"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var rc := U.repo_ctrl(sim, b)
	if not rc.is_empty():
		return rc
	var tgt = sim.nearest_enemy(b)
	if tgt == null:
		return {}
	var ready: bool = sim.time >= float(mem.get("next_at", 0.0)) and not U.repo_busy(sim, b)
	var stag: float = sim.tuning.get_f("swarmer.stagger_s")
	for o in sim.blobs:
		if o != b and o.alive and o.brain_id == "swarmer" and sim.time - float(o.brain_mem.get("atk_at", -9.0)) < stag:
			ready = false
	var reach := U.basic_reach(sim, b)
	var ang: float = float(b.id) * TAU / 6.0 + sim.time * sim.tuning.get_f("swarmer.orbit")
	var spot: Vector2 = tgt.pos + Vector2(sin(ang), cos(ang)) * (reach * 0.55 + tgt.r + b.r)
	var to_spot: Vector2 = spot - b.pos
	var u := U.to(b, tgt)
	var g: float = sim.cs(b, tgt)
	var c := {"move": Vector2.ZERO, "gait": 2 if to_spot.length() > 3.0 else 1, "face": atan2(u.x, u.y), "fire": -1, "pick": tgt.id, "hold": true, "dodge": 0}
	if to_spot.length() > 0.5:
		c.move = U.steer_around_rocks(b.pos, to_spot.normalized())
	if ready and g <= reach * 0.9:
		var slot := U.pick_slot(sim, b, g)
		if slot >= 0:
			c.fire = slot
			c.move = Vector2.ZERO
			U.repo_note_attack(sim, b)
			mem["atk_at"] = sim.time
			mem["next_at"] = sim.time + sim.tuning.get_f("swarmer.pause_s")
	return c
