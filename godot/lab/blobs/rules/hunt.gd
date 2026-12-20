extends "res://lab/blobs/core/rule_base.gd"
## hunt (scenario hunt): one fast prey (brain prey) that runs for the arena edge and two guards that stand in your way. Win: the prey is dead. Lose: it reaches the edge.

var prey_id := -1

func title() -> String:
	return "hunt: kill the prey before it reaches the edge"

func reset(sim) -> void:
	prey_id = -1
	for b in sim.blobs:
		if b.brain_id == "prey":
			prey_id = b.id

func prey(sim):
	var b = sim.blob_by_id(prey_id)
	return b if b != null else null

func edge_gap(b) -> float:
	return minf(Arena.HALF - absf(b.pos.x), Arena.layout_half_z - absf(b.pos.y)) - b.r

func counters() -> Dictionary:
	return {}

func hud_lines(sim) -> Array:
	var b = prey(sim)
	if b == null or not b.alive:
		return ["HUNT: the prey is down"]
	return ["HUNT: the prey is %.0f m from the edge%s. Lunge to close the gap; F switches the ground click to a spit." % [edge_gap(b), "" if bool(b.brain_mem.get("alert", false)) else " (grazing: it has not seen you yet)"]]

func verdict(sim) -> String:
	var b = prey(sim)
	if b == null:
		return ""
	if not b.alive:
		return "won"
	if edge_gap(b) <= sim.tuning.get_f("hunt.edge_m"):
		return "lost"
	return ""

func bot_pick(sim, p, foes: Array, kind: String):
	if kind == "mash":
		return null
	var b = prey(sim)
	return b if b != null and b.alive and b in foes else null

func tag(_sim, b) -> String:
	return "  PREY" if b.id == prey_id else ""

func draw(view, sim) -> void:
	var b = prey(sim)
	if b == null or not b.alive:
		return
	view._ring(b.pos, b.r + 0.5, Color(1.0, 0.85, 0.2, 0.95), 0.14)
	if bool(b.brain_mem.get("alert", false)):
		var Prey := preload("res://lab/blobs/foes/prey.gd")
		view._ribbon(PackedVector2Array([b.pos, Prey.exit_point(b, sim.player)]), Color(1.0, 0.4, 0.2, 0.4), 0.1, false)
