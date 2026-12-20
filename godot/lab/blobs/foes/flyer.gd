extends RefCounted
## Foe brain "flyer" (for the fly mode and the flyer kit): circles you at flyer.circle_r and flyer.alt, shoots when it can, lines up and DIVES (or swoops at a
## small foe), is then on the ground and exposed, runs, takes off and climbs away. Starting-value numbers: data/tunables/foes_modes.json.
const U := preload("res://lab/blobs/core/brain_util.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
var id := ""

func title() -> String:
	return "flyer: circles, dives, lands exposed, climbs away"

static func slot_of(b, move_id: String) -> int:
	return b.kit.find(move_id)

func ctrl(sim, b, _dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var tgt = sim.nearest_enemy(b)
	var aloft := bool(b.ms.get("fly", false))
	var out := {"move": Vector2.ZERO, "gait": 1, "fire": -1, "up": false, "down": false}
	mem["dive_t"] = float(mem.get("dive_t", 1.5)) - sim.dt
	if tgt == null:
		out.move = Shapes.dir_of(b.yaw) if aloft else Vector2.ZERO
		return out
	var d: Vector2 = tgt.pos - b.pos
	var dist := d.length()
	var u := d.normalized() if dist > 0.01 else Vector2(0, 1)
	var t = sim.tuning
	if not aloft:                                               # on the ground: exposed. Run away from you and take off
		out.move = -u
		out.gait = 2
		out.up = b.vel.length() > t.get_f("fly.takeoff_run_mps") + 0.3 and b.move == ""
		if b.move != "":
			out.move = Vector2.ZERO
		mem["dive_t"] = maxf(float(mem.dive_t), t.get_f("flyer.dive_cd_s") * 0.6)
		return out
	var circle_r: float = t.get_f("flyer.circle_r")
	var alt: float = t.get_f("flyer.alt")
	var dir_sign: float = float(mem.get("dir", 1.0))
	var want: Vector2
	var dive_slot := slot_of(b, "dive")
	var swoop_slot := slot_of(b, "swoop_grab")
	var can_dive: bool = dive_slot >= 0 and float(mem.dive_t) <= 0.0 and sim.can_start(b, "dive") == ""
	if b.move == "dive" and b.phase == 1:                          # in the wind-up: keep the line on you
		out.move = u
		return out
	# circle: tangent plus a pull toward the circle radius, and keep inside the arena
	var tan := Vector2(u.y, -u.x) * dir_sign
	var radial := u * clampf((dist - circle_r) / circle_r, -1.0, 1.0)
	want = (tan + radial).normalized()
	if b.pos.length() > 15.0:
		want = (want - b.pos.normalized() * 0.8).normalized()
	out.move = want
	out.up = b.z < alt - 0.4
	out.down = b.z > alt + 0.4
	# a dive reaches the ground about z metres ahead (slope 1) and the wind-up flies 2.7 m on: it fires when you are about z metres away and ahead of it
	if can_dive and b.move == "":
		var ang := absf(Shapes.angle_diff(b.yaw, Shapes.yaw_of(u)))
		if ang < 1.75 and absf(dist - b.z) < 1.5:
			out.fire = dive_slot
			mem["dive_t"] = t.get_f("flyer.dive_cd_s") + sim.rng.randf() * 2.0
	if sim.rng.randf() < 0.004:
		mem["dir"] = -dir_sign
	# shoot while circling, swoop at a small foe
	var spit := slot_of(b, "spit")
	if swoop_slot >= 0 and tgt.size == "small" and dist < 10.0 and sim.can_start(b, "swoop_grab") == "" and b.move == "":
		var ang2 := absf(Shapes.angle_diff(b.yaw, Shapes.yaw_of(u)))
		if ang2 < 0.25:
			out.fire = swoop_slot
	elif spit >= 0 and dist < sim.reach_of("spit") + 1.0 and b.move == "" and sim.can_start(b, "spit") == "" and sim.rng.randf() < 0.02:
		out.fire = spit
	return out
