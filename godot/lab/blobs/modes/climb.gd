extends "res://lab/blobs/modes/ground.gd"
## Movement mode "climb": a wall at the Cliff anchor (south-west, 8 m high). Walk to it and hold Space: the blob sticks. On the wall WASD moves it (W up, S down,
## A / D along it) at climb.speed_mps; X lets go (a fall over 2 m hurts, flight_test SAFE_DROP); a hit that knocks you down knocks you off. The attack is `leap_off`:
## a pounce away from the wall that loses height as it goes, ends on contact, damage grows with the height. Cones along the wall reach only blobs at your height.

func title() -> String:
	return "climb (hold Space at the wall, leap off)"

func kit_id() -> String:
	return "climber"

func foe_brain() -> String:
	return "climber"

func on_wall(b) -> bool:
	return bool(b.ms.get("wall", false))

func dash_ok(_sim, b) -> bool:
	return not on_wall(b)

## The keys this mode's panel line names in some state: they are the mode's, not the fight style's (Space dash, Q / E dodge), in every state of the mode.
func keys() -> Array:
	return ["Space","X"]

func line(sim, b) -> String:
	if on_wall(b):
		return "CLIMB  on the wall, %.1f m up: W up, S down, A / D along, X lets go. 1 leap_off pounces away from the wall (more damage from higher)" % b.z
	if b.z > 0.0:
		return "CLIMB  falling..."
	return "CLIMB  walk to the wall (south-west, the grey cliff) and hold Space to stick to it (within %.1f m)" % sim.tuning.get_f("climb.reach_m")

func status(_sim, b) -> String:
	return ("on the wall %.1f m" % b.z) if on_wall(b) else ""

func enter(_sim, b) -> void:
	b.ms["wall"] = false
	if b.team == "foe":
		var slot := int(b.ms.get("slot", 0))
		b.pos = Vector2(-14.0 + 3.0 * (float(slot) - 1.0), Arena.WALL_Z - b.r - 0.05)
		b.z = 3.0
		b.ms["wall"] = true
		b.yaw = 0.0
	else:
		b.pos = Vector2(-14.0, 13.0)
		b.yaw = 0.0
	b.vel = Vector2.ZERO

func exit(_sim, b) -> void:
	b.ms["wall"] = false

func can_start(sim, b, m: Dictionary) -> String:
	if on_wall(b) and "dash" in m.flags and str(m.get("lab", {}).get("state", "")) != "wall":
		return "no run moves on the wall"
	return super.can_start(sim, b, m)

func on_start(_sim, b, id: String, _snap: Dictionary) -> void:
	if id == "leap_off":
		b.dir = Vector2(0, -1)                              # away from the wall
		b.yaw = PI

func move(sim, b, it: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var c: Dictionary = it.get("ctrl", {})
	if on_wall(b):
		if not b.controllable() or (bool(c.get("act", false)) and b.move == ""):
			b.ms["wall"] = false                            # knocked off, or let go
			b.ms["peak"] = b.z
			b.vz = 0.0
			return
		var want: Vector2 = it.get("move", Vector2.ZERO)
		var sp: float = t.get_f("climb.speed_mps") * b.size_k * float(it.get("move_k", 1.0))
		var vx: float = want.x * sp
		var vz: float = want.y * sp
		if bool(c.get("up", false)):
			vz = sp
		elif bool(c.get("down", false)):
			vz = -sp
		b.pos.x = clampf(b.pos.x + vx * dt, Arena.WALL_X0 + b.r, Arena.WALL_X1 - b.r)
		b.pos.y = Arena.WALL_Z - b.r - 0.05
		b.z = clampf(b.z + vz * dt, 0.0, Arena.WALL_H)
		b.vel = Vector2(vx, 0.0)
		if b.z <= 0.0 and vz < 0.0:
			b.ms["wall"] = false                            # back on the ground
		return
	if b.z > 0.0:                                           # falling (let go, knocked off, a leap that ended in the air)
		b.ms["peak"] = maxf(float(b.ms.get("peak", b.z)), b.z)
		b.vz -= t.get_f("global.gravity") * dt
		b.z += b.vz * dt
		b.pos += b.vel * dt
		if b.z <= 0.0:
			var h := float(b.ms.get("peak", 0.0))
			b.z = 0.0
			b.vz = 0.0
			b.ms.erase("peak")
			sim.land_hurt(b, h, false)
		return
	if bool(c.get("up", false)) and b.controllable() and b.move == "" and Arena.on_wall_zone(b.pos) and b.pos.y >= Arena.WALL_Z - b.r - t.get_f("climb.reach_m"):
		b.ms["wall"] = true
		b.pos.y = Arena.WALL_Z - b.r - 0.05
		b.yaw = 0.0
		b.vel = Vector2.ZERO
		return
	walk(sim, b, it, dt, 1.0)
