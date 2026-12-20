extends "res://lab/blobs/core/rule_base.gd"
## chain: three bites within `chain.window_s` of each other make a combo; the third one pushes the foe back `chain.push_m` (instead of the usual pushback).

var chains := 0

func title() -> String:
	return "chain: three bites, the third pushes far"

func reset(_sim) -> void:
	chains = 0

func counters() -> Dictionary:
	return {"chains": chains}

func hud_lines(sim) -> Array:
	var p = sim.player
	var n := 0
	if p != null and sim.time - float(p.rs.get("chain_t", -9.0)) <= sim.tuning.get_f("chain.window_s"):
		n = int(p.rs.get("chain", 0))
	return ["CHAIN %s  bite three times in a row (within %.1f s): the third pushes the foe %.1f m" % ["o".repeat(n) + "-".repeat(3 - n), sim.tuning.get_f("chain.window_s"), sim.tuning.get_f("chain.push_m")]]

func on_hit(sim, att, d, dmg: float, m: Dictionary) -> void:
	if dmg <= 0.0 or not ours(att) or str(m.id) != "bite":
		return
	var n := 1
	if sim.time - float(att.rs.get("chain_t", -9.0)) <= sim.tuning.get_f("chain.window_s"):
		n = int(att.rs.get("chain", 0)) + 1
	att.rs["chain_t"] = sim.time
	att.rs["chain"] = n
	if n >= 3:
		att.rs["chain"] = 0
		var away: Vector2 = d.pos - att.pos
		away = away.normalized() if away.length() > 0.01 else att.fwd()
		d.kb = away * (sim.tuning.get_f("chain.push_m") / sim.KB_TIME)
		d.kb_t = sim.KB_TIME
		chains += 1
		sim.hit_tags.append("third bite")

func draw(view, sim) -> void:
	var p = sim.player
	if p == null or not p.alive:
		return
	var n := int(p.rs.get("chain", 0))
	if n > 0 and sim.time - float(p.rs.get("chain_t", -9.0)) <= sim.tuning.get_f("chain.window_s"):
		ring_arc(view, p.pos, p.r + 0.4, float(n) / 3.0, Color(1.0, 0.7, 0.2, 0.95), 0.12)
