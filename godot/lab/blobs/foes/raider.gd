extends RefCounted
## Foe brain "raider" (scenario nest): goes for the nearest egg of your nest, grabs it and runs back the way it came with it (slower: `nest.carry_k`); a hit makes it drop the egg.
## It does not fight while it carries; when you are within `raider.fight_m` and it carries nothing it fights you like a bruiser.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "raider: steals an egg and runs; fights you if you stand in its way"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var nest = sim.rule("nest")
	var p = sim.player
	if nest == null or p == null:
		return {}
	if not mem.has("home"):
		mem["home"] = b.pos                                    # the way in is the way out
	if nest.carrying(b):
		var u: Vector2 = (nest.exit_point(b) - b.pos).normalized()
		return {"move": U.steer_around_rocks(b.pos, u) * sim.tuning.get_f("nest.carry_k"), "gait": 2, "face": atan2(u.x, u.y), "fire": -1, "hold": false, "dodge": 0}
	var rc := U.repo_ctrl(sim, b)
	if not rc.is_empty():
		return rc
	var egg = nest.free_egg_for(b)
	if p.alive and (sim.cs(b, p) <= sim.tuning.get_f("raider.fight_m") or egg == null):
		var ready: bool = sim.time >= float(mem.get("next_at", 0.0)) and not U.repo_busy(sim, b)
		var reach := U.basic_reach(sim, b)
		var c := U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 1.0 if ready else 0.0, "guard": 0.0, "strafe": false, "sprint_gap": 0.5})
		if int(c.get("fire", -1)) >= 0:
			U.repo_note_attack(sim, b)
			mem["next_at"] = sim.time + sim.tuning.get_f("bruiser.pause_s")
		return c
	var d: Vector2 = (egg.pos as Vector2) - b.pos
	var u2: Vector2 = d.normalized() if d.length() > 0.01 else b.fwd()
	return {"move": U.steer_around_rocks(b.pos, u2), "gait": 2 if d.length() > 4.0 else 1, "face": atan2(u2.x, u2.y), "fire": -1, "hold": false, "dodge": 0}
