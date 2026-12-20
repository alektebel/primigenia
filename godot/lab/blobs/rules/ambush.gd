extends "res://lab/blobs/core/rule_base.gd"
## ambush (scenario ambush): you start hurt and surrounded; an exit is marked on the field. Win: you reach the exit, or kill them all (the default). Lose: you fall.

func title() -> String:
	return "ambush: get to the exit or kill them"

func exit_pos(sim) -> Vector2:
	var e: Dictionary = sim.scenario.get("exit", {})
	var p: Array = e.get("pos", [10, 10])
	return Vector2(float(p[0]), float(p[1]))

func exit_r(sim) -> float:
	return float(sim.scenario.get("exit", {}).get("r", 1.8))

func hud_lines(sim) -> Array:
	var p = sim.player
	return ["AMBUSH: the green circle is the exit (%.0f m away). Reach it, or kill all three." % maxf(p.pos.distance_to(exit_pos(sim)) - exit_r(sim), 0.0)]

func verdict(sim) -> String:
	var p = sim.player
	if p != null and p.alive and p.pos.distance_to(exit_pos(sim)) <= exit_r(sim) + p.r * 0.5:
		return "won"
	return ""

func bot_goal(sim, _p, kind: String):
	return null if kind == "mash" else exit_pos(sim)

func draw(view, sim) -> void:
	var c := exit_pos(sim)
	var r := exit_r(sim)
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		pts.append(c + Vector2(sin(a), cos(a)) * r)
	view._fill(pts, Color(0.3, 1.0, 0.45, 0.28))
	view._ring(c, r, Color(0.3, 1.0, 0.45, 0.95), 0.18)
	view._ring(c, r * 0.5 + 0.25 * sin(sim.time * 4.0), Color(0.3, 1.0, 0.45, 0.6), 0.1)
