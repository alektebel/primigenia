extends "res://lab/blobs/core/rule_base.gd"
## sidestep: your dodge is invulnerable for its first `sidestep.invuln_s` seconds (the blob goes pale). Foes do not get it.

var steps := 0

func title() -> String:
	return "sidestep: a short invulnerable window in the dodge"

func reset(_sim) -> void:
	steps = 0

func counters() -> Dictionary:
	return {"sidesteps": steps}

func hud_lines(sim) -> Array:
	return ["SIDESTEP: dodge (Q / E) is untouchable for %d ms; time it as the shape turns red" % int(sim.tuning.get_f("sidestep.invuln_s") * 1000.0)]

func on_start(sim, b, _move_id: String, snap: Dictionary) -> void:
	if ours(b) and str(snap.kind) == "dodge":
		b.invuln = maxf(b.invuln, sim.tuning.get_f("sidestep.invuln_s"))
		steps += 1
