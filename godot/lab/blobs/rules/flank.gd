extends "res://lab/blobs/core/rule_base.gd"
## flank: damage x `flank.k` for you and your friends when the hit comes from behind the foe (its rear `flank.arc_deg` arc) or while the foe is busy with
## someone else (its current target is not the attacker). Once, not twice. Use it with global.flank_on = 0 so the game's own flank bonus is not added on top.

var flank_hits := 0
var behind_hits := 0
var busy_hits := 0

func title() -> String:
	return "flank: x2 from behind or when the foe is looking at someone else"

func reset(_sim) -> void:
	flank_hits = 0
	behind_hits = 0
	busy_hits = 0

func counters() -> Dictionary:
	return {"flank_hits": flank_hits, "flank_behind": behind_hits, "flank_busy": busy_hits}

func foe_target(sim, d):
	var id := int(d.brain_mem.get("tgt", -1))
	var t = sim.blob_by_id(id) if id >= 0 else null
	return t if t != null and t.alive else null

func why(sim, att, d) -> String:
	if not ours(att) or d.team != "foe" or d.wild:
		return ""
	if off_axis(d, att.pos) > PI - deg_to_rad(sim.tuning.get_f("flank.arc_deg")) * 0.5:
		return "behind"
	var t = foe_target(sim, d)
	if t != null and t != att:
		return "busy"
	return ""

func hud_lines(sim) -> Array:
	return ["FLANK: x%.0f damage from behind the foe (green wedge) or while it is fighting someone else (red line). Friends count" % sim.tuning.get_f("flank.k")]

func damage_k(sim, att, d, _m: Dictionary) -> float:
	var w := why(sim, att, d)
	if w == "":
		return 1.0
	sim.hit_tags.append("flank x%.0f (%s)" % [sim.tuning.get_f("flank.k"), w])
	return sim.tuning.get_f("flank.k")

func on_hit(sim, att, d, dmg: float, _m: Dictionary) -> void:
	if dmg <= 0.0:
		return
	var w := why(sim, att, d)
	if w != "":
		flank_hits += 1
		if w == "behind":
			behind_hits += 1
		else:
			busy_hits += 1

func draw(view, sim) -> void:
	for b in sim.blobs:
		if b.team != "foe" or not b.alive or b.wild:
			continue
		var half := deg_to_rad(sim.tuning.get_f("flank.arc_deg")) * 0.5
		var pts := PackedVector2Array([b.pos])
		for i in 9:
			var a: float = b.yaw + PI - half + 2.0 * half * float(i) / 8.0
			pts.append(b.pos + Vector2(sin(a), cos(a)) * (b.r + 1.5))
		view._fill(pts, Color(0.3, 1.0, 0.4, 0.16))
		view._ribbon(pts, Color(0.3, 1.0, 0.4, 0.6), 0.06)
		var t = foe_target(sim, b)
		if t != null and t != sim.player:
			line(view, b.pos, t.pos, Color(1.0, 0.3, 0.2, 0.8), 0.1)
