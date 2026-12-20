extends "res://lab/blobs/core/rule_base.gd"
## telegraph: every foe attack's wind-up is scaled so the shortest attack of that foe's kit lasts `telegraph.windup_s` (A222: 600 ms for the duel).
## The longer moves keep their ratio. Only foes; your own wind-ups are the move table's (or your own tunables).

func title() -> String:
	return "telegraph: foe wind-ups scaled to a readable length"

func hud_lines(sim) -> Array:
	return ["TELEGRAPH: every foe attack winds up %d ms or more (shortest = %d ms); watch the yellow shape fill, step out before it turns red" % [int(sim.tuning.get_f("telegraph.windup_s") * 1000.0), int(sim.tuning.get_f("telegraph.windup_s") * 1000.0)]]

func shortest_s(sim, b) -> float:
	var best := 0.0
	for mid in b.kit:
		if mid == "" or sim.is_self_move(mid) or sim.kind_of(mid) == "dodge":
			continue
		var row: Dictionary = sim.tuning.move(mid)
		var w: float = float(row.windup) * sim.TICK
		if w > 0.0 and (best == 0.0 or w < best):
			best = w
	return best

func adjust_move(sim, snap: Dictionary, b) -> void:
	if b.team != "foe" or float(snap.damage) <= 0.0 or str(snap.kind) in ["guard", "dodge"]:
		return
	var s := shortest_s(sim, b)
	if s > 0.0:
		snap.windup_s *= sim.tuning.get_f("telegraph.windup_s") / s
