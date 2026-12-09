extends "res://lab/blobs/core/rule_base.gd"
## punish: a foe attack that hit nobody leaves the foe open for its recovery plus `punish.extra_s`; a hit in that window does damage x `punish.k`.
## The window shows as a green ring on the foe and the word OPEN.

var punished := 0
var windows := 0

func title() -> String:
	return "punish: a missed foe attack leaves it open"

func reset(_sim) -> void:
	punished = 0
	windows = 0

func counters() -> Dictionary:
	return {"open_windows": windows, "punish_hits": punished}

func hud_lines(sim) -> Array:
	return ["PUNISH: when a foe attack misses it is OPEN (green ring) for its recovery + %.1f s: your hit does x%.1f" % [sim.tuning.get_f("punish.extra_s"), sim.tuning.get_f("punish.k")]]

func is_open(sim, b) -> bool:
	return b.team == "foe" and b.alive and float(b.rs.get("open_until", 0.0)) > sim.time

func step(sim, _dt: float) -> void:
	for b in sim.blobs:
		if b.team != "foe" or not b.alive or b.move == "" or b.phase != Blob.PH_RECOVERY:
			continue
		if is_same(b.rs.get("opened_for", null), b.mv):
			continue
		b.rs["opened_for"] = b.mv
		if not is_same(b.rs.get("landed", null), b.mv) and float(b.mv.damage) > 0.0 and str(b.mv.kind) not in ["guard", "dodge"]:
			b.rs["open_until"] = sim.time + maxf(b.mv.rec_s - b.t, 0.0) + sim.tuning.get_f("punish.extra_s")
			windows += 1

func damage_k(sim, att, d, _m: Dictionary) -> float:
	if ours(att) and is_open(sim, d):
		sim.hit_tags.append("punish x%.1f" % sim.tuning.get_f("punish.k"))
		return sim.tuning.get_f("punish.k")
	return 1.0

func on_hit(sim, att, d, dmg: float, _m: Dictionary) -> void:
	if dmg > 0.0 and att.team == "foe":
		att.rs["landed"] = att.mv                                   # this use of the move found its mark: the foe is not open after it
	if dmg > 0.0 and ours(att) and is_open(sim, d):
		punished += 1

func tag(sim, b) -> String:
	return "  OPEN" if is_open(sim, b) else ""

func body(sim, b) -> Dictionary:
	return {"emit": Color(0.0, 0.35, 0.1)} if is_open(sim, b) else {}

func draw(view, sim) -> void:
	for b in sim.blobs:
		if is_open(sim, b):
			view._ring(b.pos, b.r + 0.55, Color(0.3, 1.0, 0.4, 0.95), 0.12)
