extends "res://lab/blobs/core/rule_base.gd"
## run_up: an attack that starts above `run_up.min_mps` does damage x (1 + k * speed share) and lunges `run_up.lunge_m` x share further (a dash move gets
## the extra reach). speed share = (speed - walk) / (sprint - walk). Pounce and charge only start from a run (speed >= min). Only you and your friends.

var run_hits := 0
var best_k := 1.0

func title() -> String:
	return "run_up: speed makes the hit bigger; pounce and charge need a run"

func reset(_sim) -> void:
	run_hits = 0
	best_k = 1.0

func counters() -> Dictionary:
	return {"run_up_hits": run_hits, "best_run_up_k": snappedf(best_k, 0.01)}

func share_of(sim, b) -> float:
	var walk: float = sim.tuning.get_f("global.walk_mps") * b.size_k
	var sprint: float = sim.tuning.get_f("global.sprint_mps") * b.size_k
	return clampf((b.vel.length() - walk) / maxf(sprint - walk, 0.1), 0.0, 1.0)

func k_of(sim, b) -> float:
	if b.vel.length() < sim.tuning.get_f("run_up.min_mps") * b.size_k:
		return 1.0
	return 1.0 + sim.tuning.get_f("run_up.k") * share_of(sim, b)

func hud_lines(sim) -> Array:
	var p = sim.player
	if p == null:
		return []
	var k := k_of(sim, p)
	return ["RUN-UP: speed %.1f m/s, your next attack x%.2f (needs %.0f m/s; sprint is more). Pounce and charge only start from a run" % [p.vel.length(), k, sim.tuning.get_f("run_up.min_mps") * p.size_k]]

func can_start(sim, b, move_id: String) -> String:
	if ours(b) and move_id in ["pounce", "charge"] and b.vel.length() < sim.tuning.get_f("run_up.min_mps") * b.size_k:
		return "run first (move, then %s)" % move_id
	return ""

func adjust_move(sim, snap: Dictionary, b) -> void:
	if not ours(b):
		return
	var k := k_of(sim, b)
	if k <= 1.0:
		return
	var share := share_of(sim, b)
	snap.damage *= k
	snap["run_up"] = k
	var extra: float = sim.tuning.get_f("run_up.lunge_m") * share
	if str(snap.kind) in ["cone", "back_cone", "circle"]:
		snap.lunge += extra
	elif str(snap.kind) == "dash":
		snap.reach += extra

func on_hit(_sim, att, _d, dmg: float, m: Dictionary) -> void:
	if dmg > 0.0 and ours(att) and float(m.get("run_up", 1.0)) > 1.0:
		run_hits += 1
		best_k = maxf(best_k, float(m.run_up))

func body(sim, b) -> Dictionary:
	if b == sim.player and b.alive and k_of(sim, b) > 1.0 and b.move == "":
		return {"emit": Color(0.25, 0.3, 0.0) * share_of(sim, b)}
	return {}

func draw(view, sim) -> void:
	var p = sim.player
	if p == null or not p.alive or p.move != "":
		return
	var k := k_of(sim, p)
	if k > 1.0:                                  # a line ahead of you as long as the speed share: the bigger, the more run-up
		var f: Vector2 = p.fwd()
		line(view, p.pos + f * (p.r + 0.2), p.pos + f * (p.r + 0.4 + 2.2 * share_of(sim, p)), Color(1.0, 0.85, 0.2, 0.9), 0.18)

func blob_hud(h, sim, b, sp: Vector2) -> void:
	if b == sim.player and b.alive:
		var k := k_of(sim, b)
		h._text(sp + Vector2(40, -12), "x%.2f" % k, h.GOOD if k > 1.0 else h.DIM, h.FS_SMALL + 1)
