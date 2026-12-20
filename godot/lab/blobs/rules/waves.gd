extends "res://lab/blobs/core/rule_base.gd"
## waves: foes that arrive during the fight (scenarios brief). The preset lists them: "waves": [{"t": 10, "foe": {brain, kit, size, at: [x, z], name}}, ...]; `t` is seconds
## into the fight. A pointer `pair` fight gets its third foe at 10 s this way (fix 2: pressure, not raw damage); the nest scenario sends its raiders in waves.
## While a wave is still to come the default win (all foes dead) is held back.

var spawned := 0
var seen: Array = []           # indexes of the waves already sent

func title() -> String:
	return "waves: more foes arrive on a timer"

func reset(_sim) -> void:
	spawned = 0
	seen = []

func counters() -> Dictionary:
	return {"waves": spawned}

func _list(sim) -> Array:
	return sim.scenario.get("waves", [])

func pending(sim) -> int:
	return _list(sim).size() - seen.size()

func next_in(sim) -> float:
	var best := -1.0
	var l: Array = _list(sim)
	for i in l.size():
		if i not in seen:
			var d: float = float(l[i].t) - sim.fight.t
			if best < 0.0 or d < best:
				best = d
	return best

func hud_lines(sim) -> Array:
	var n := next_in(sim)
	return ["WAVES: %s" % (("the next foe arrives in %.0f s" % maxf(n, 0.0)) if n >= 0.0 else "no more foes are coming")]

func step(sim, _dt: float) -> void:
	var l: Array = _list(sim)
	for i in l.size():
		if i in seen or sim.fight.t < float(l[i].t):
			continue
		seen.append(i)
		var f = sim.spawn_foe(l[i].foe)
		spawned += 1
		sim.events.append({"type": "wave", "id": f.id, "pos": f.pos, "t": sim.time})

func verdict(sim) -> String:
	return "hold" if pending(sim) > 0 else ""
