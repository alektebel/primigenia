extends RefCounted
## Foe brain "climber" (climb mode, climber kit): sticks to the wall, slides along it to be across from you, LEAPS off onto you when you are the right distance
## from the wall (the leap lands z / 0.6 metres out), spits when you are far, climbs back after a leap. Starting values.
const U := preload("res://lab/blobs/core/brain_util.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
var id := ""

func title() -> String:
	return "climber: clings to the wall, leaps off onto you"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var out := {"move": Vector2.ZERO, "gait": 1, "fire": -1, "up": false}
	var tgt = sim.nearest_enemy(b)
	if tgt == null:
		return out
	var onwall := bool(b.ms.get("wall", false))
	if not onwall:
		if b.z > 0.0:
			return out                                           # falling or leaping
		var to_w: Vector2 = Vector2(clampf(tgt.pos.x, Arena.WALL_X0 + 1.0, Arena.WALL_X1 - 1.0), Arena.WALL_Z) - b.pos
		out.move = U.steer_around_rocks(b.pos, to_w.normalized())
		out.up = to_w.length() < b.r + 1.5
		return out
	var leap: int = b.kit.find("leap_off")
	var wall_dist: float = Arena.WALL_Z - tgt.pos.y
	var dx: float = tgt.pos.x - b.pos.x
	var close: bool = wall_dist < 2.8 and absf(dx) < 3.0
	out.move = Vector2(clampf(dx, -1.0, 1.0), 0.0) if absf(dx) > (0.8 if not close else 0.4) else Vector2.ZERO
	out.face = 0.0
	var z_want := 1.0 if close else 3.0                              # right at the wall's foot: come down and fight it with the close moves
	if b.z < z_want - 0.2:
		out.move.y = 1.0
		out.up = true
	elif b.z > z_want + 0.4:
		out.move.y = -1.0
	if close:
		out.face = Shapes.yaw_of(tgt.pos - b.pos)
		if b.move == "" and sim.rng.randf() < 0.1:
			out.fire = U.pick_slot(sim, b, sim.cs(b, tgt), false)
		return out
	var reach_z: float = b.z / 0.6
	if leap >= 0 and absf(dx) < 1.2 and wall_dist > 3.0 and wall_dist < reach_z + 0.8 and sim.can_start(b, "leap_off") == "" and b.move == "":
		out.fire = leap
	elif sim.rng.randf() < 0.01:
		var spit: int = b.kit.find("spit")
		if spit >= 0 and sim.can_start(b, "spit") == "" and wall_dist < 8.0:
			out.face = Shapes.yaw_of(tgt.pos - b.pos)
			out.fire = spit
	return out
