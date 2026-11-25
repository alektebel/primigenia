extends RefCounted
## Slope probe (docs/briefs/slope-leg.md): one zoo body walks or runs up, down or across a zoo ramp and the rig is measured every
## frame it is on the slope. Max, not p95: the worst frame of the whole run is what the owner sees.
##   var r := SlopeProbe.run(parent_node, "startB", 2, "up", false)     # ramp 0..4 = 10, 20, 30, 40, 50 degrees; dir up | down | across
## Returns (all cm below ground are depths, positive = under the visual ground, for a sphere of the ring radius for belly/tail/snout):
##   frames, speed (mean m/s on the slope), foot_deep, knee_deep, ankle_deep, belly_deep, tail_deep, snout_deep (worst depth),
##   joint_above (worst knee or ankle above the spine line at its attachment, along the body's up axis), cross (worst knee past the spine plane), flips (pole flips),
##   pitch_err_deg (worst signed body pitch minus slope, deg, + = nose too high), pitch_err_abs_deg, stretch (max |hip-ankle| / leg length),
##   stretch_min, slid (frames C reports sliding), legs, detail (the worst joint frame).

const Zoo := preload("res://devtools/zoo/zoo.gd")
const Course := preload("res://devtools/zoo/zoo_course.gd")
const DT := 1.0 / 30.0
const NO_FLAT := -1

static func _grad(ground: Callable, x: float, z: float) -> Vector2:
	var e := 0.15
	return Vector2((float(ground.call(x + e, z)) - float(ground.call(x - e, z))) / (2.0 * e), (float(ground.call(x, z + e)) - float(ground.call(x, z - e))) / (2.0 * e))

## clearance of a sphere of radius `rad` centred at p over the local ground plane (negative = under the ground)
static func _sphere_clear(ground: Callable, p: Vector3, rad: float) -> float:
	var g: Vector2 = _grad(ground, p.x, p.z)
	return (p.y - float(ground.call(p.x, p.z))) / sqrt(1.0 + g.length_squared()) - rad

static func run(parent: Node, body: String, ramp: int, dir: String, sprint: bool, secs := 6.0) -> Dictionary:
	Course.plane_deg = Course.RAMP_DEG[ramp] if dir == "across" and ramp >= 0 else 0.0     # a side slope needs a field wider than the 4 m ramps
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [body]
	z.course_name = "figure8"
	parent.add_child(z)
	z.build()
	Course.plane_deg = 0.0
	z.set_process(false)
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	r.steps = [Course.wait(1000000)]
	r.si = 0
	var flat := ramp < 0                  # ramp -1: level ground, the baseline of every measure
	var deg: float = 0.0 if flat else Course.RAMP_DEG[ramp]
	var len: float = 0.0 if flat else Course.ramp_len(ramp)
	var xc: float = 0.0 if flat else Course.ramp_x(ramp)
	var sx := xc
	var sz: float = Course.RAMP_Z0 - 3.0
	var hx := 0
	var hz := 32767
	match dir:
		"down":
			sz = Course.RAMP_Z0 + len - 1.0
			hz = -32767
		"across":
			sx = 0.0
			sz = -60.0
	if flat:
		sx = 0.0
		sz = -60.0
		hz = 32767
	r.sw.debug_now({"op": 1, "id": 0, "x": sx, "z": sz})
	r.sw.queue_order({"verb": 1})
	z.step_ticks(20)
	var sp := 1 if sprint else 0
	r.sw.queue_order({"verb": 3, "hx": hx, "hz": hz, "sprint": sp})
	var host = r.host
	var drv = host.driver
	var ground: Callable = r.ground
	var out := new_acc(body, dir, sprint, deg, drv)
	for f in int(secs / DT):
		r.sw.advance(DT)
		var s: Dictionary = r.sw.sample(0)
		host.update(DT, s, {})
		if bool(s.get("sliding", false)):
			out.slid += 1
		frame(out, drv, ground, s, f * DT)
	finish(out)
	parent.remove_child(z)
	z.free()
	return out

static func new_acc(body: String, dir: String, sprint: bool, deg: float, drv) -> Dictionary:
	var legs: Array = []
	for j in drv.desc.leg_ids.size():
		legs.append(drv.body.legs[drv.desc.leg_ids[j]])
	return {"body": body, "dir": dir, "run": sprint, "deg": deg, "frames": 0, "speed": 0.0, "foot_deep": -1e9, "knee_deep": -1e9, "ankle_deep": -1e9,
		"belly_deep": -1e9, "tail_deep": -1e9, "snout_deep": -1e9, "joint_above": -1e9, "cross": -1e9, "flips": 0, "pitch_err_deg": -1e9,
		"pitch_err_min_deg": 1e9, "pitch_err_abs_deg": 0.0, "stretch": 0.0, "stretch_min": 1e9, "stance_stretch": 0.0, "slid": 0, "legs": legs.size(), "detail": "", "worst_leg": -1,
		"_legs": legs, "_last_dir": {}, "_speed_sum": 0.0}

static func finish(out: Dictionary) -> void:
	out.speed = float(out._speed_sum) / maxf(float(out.frames), 1.0)
	out.erase("_legs")
	out.erase("_last_dir")
	out.erase("_speed_sum")

## One rendered frame of a creature (drv = its ActorDriver, s = the StageWorld sample it was just updated with); adds to `out` when it is moving on a slope.
static func frame(out: Dictionary, drv, ground: Callable, s: Dictionary, tsec: float) -> void:
	var legs: Array = out._legs
	var last_dir: Dictionary = out._last_dir
	var pos: Vector3 = s.pos
	var gr: Vector2 = _grad(ground, pos.x, pos.z)
	if float(s.speed) < float(out.get("min_speed", 0.4)):
		return
	var deg: float = out.deg
	if deg > 0.0:
		# only frames fully on the slope: the ground under the body and 0.6 m ahead and behind has this slope (not the foot or the crest of a ramp,
		# where the zoo's ground drops away in a cliff and a running creature takes off)
		var tn := tan(deg_to_rad(deg))
		var hd: Vector3 = s.vel
		hd.y = 0.0
		hd = hd.normalized() if hd.length() > 1e-3 else Vector3(0, 0, 1)
		for k in [-0.6, 0.0, 0.6]:
			var gk: float = _grad(ground, pos.x + hd.x * k, pos.z + hd.z * k).length()
			if gk < 0.75 * tn or gk > 1.35 * tn:
				return
	var bn = drv.body
	var sk: Skeleton3D = bn.skeleton
	var T: Transform3D = bn.global_transform
	out.frames += 1
	out._speed_sum += float(s.speed)
	var fwd: Vector3 = T.basis.z
	var fh := Vector2(fwd.x, fwd.z)
	var fl := fh.length()
	var body_pitch := atan2(fwd.y, fl)
	var slope_pitch := atan(gr.dot(fh / maxf(fl, 1e-5)))
	var pe := rad_to_deg(body_pitch - slope_pitch)
	out.pitch_err_deg = maxf(out.pitch_err_deg, pe)
	out.pitch_err_min_deg = minf(out.pitch_err_min_deg, pe)
	out.pitch_err_abs_deg = maxf(out.pitch_err_abs_deg, absf(pe))
	var bone_world := func(b: int) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(b).origin
	var ring_rad := func(b: int) -> float:
		var ri: int = bn.bone_ring[b] if b < bn.bone_ring.size() else -1
		return float(bn.rad[ri]) if ri >= 0 and ri < bn.rad.size() else 0.0
	for b in bn.torso_bones:
		out.belly_deep = maxf(out.belly_deep, -_sphere_clear(ground, bone_world.call(b), ring_rad.call(b)) * 100.0)
	for b in bn.tail_bones:
		out.tail_deep = maxf(out.tail_deep, -_sphere_clear(ground, bone_world.call(b), ring_rad.call(b)) * 100.0)
	for b in [bn.head_bone, bn.spine_bones[bn.spine_bones.size() - 1]]:
		out.snout_deep = maxf(out.snout_deep, -_sphere_clear(ground, bone_world.call(b), ring_rad.call(b)) * 100.0)
	for l in legs:
		var hip: Vector3 = T * l.hip
		var knee: Vector3 = T * l.knee
		var ankle: Vector3 = T * l.ankle
		var spine: Vector3 = bone_world.call(l.hip_bone)
		var sole: Vector3 = l.foot_target
		var Lw: float = l.upper_length + l.lower_length
		var kd: float = float(ground.call(knee.x, knee.z)) - (knee.y - l.width * 0.5)
		out.knee_deep = maxf(out.knee_deep, kd * 100.0)
		out.ankle_deep = maxf(out.ankle_deep, (float(ground.call(ankle.x, ankle.z)) - ankle.y + l.width * 0.5) * 100.0)
		out.foot_deep = maxf(out.foot_deep, (float(ground.call(sole.x, sole.z)) - sole.y) * 100.0)
		var up: Vector3 = T.basis.y                  # above the spine along the body's own up axis (a body rolled into a slope is not level)
		var ja: float = maxf((knee - spine).dot(up), (ankle - spine).dot(up)) * 100.0
		if ja > out.joint_above:
			out.joint_above = ja
			out.worst_leg = legs.find(l)
			var pose: Dictionary = drv.controller.pose if drv.controller != null else {}
			var li: int = legs.find(l)
			out.detail = "t=%.2f d/L=%.2f knee-hip y=%.1f cm L=%.0f cm side=%d swing_u=%.2f st=%d" % [tsec, (ankle - hip).length() / Lw, (knee.y - hip.y) * 100.0, Lw * 100.0, l.side,
				float(pose.get("swing_u", [0.0])[li]) if pose.has("swing_u") else -1.0, int(l.part_index)]
		var lat: float = float(l.side) * (T.basis.inverse() * (knee - spine)).x
		out.cross = maxf(out.cross, -lat * 100.0)
		var st: float = (ankle - hip).length() / Lw
		out.stretch = maxf(out.stretch, st)
		var ctl = drv.controller
		if ctl != null and ctl.pose.has("contact") and bool(ctl.pose.contact[legs.find(l)]):
			out.stance_stretch = maxf(out.stance_stretch, st)
		out.stretch_min = minf(out.stretch_min, st)
		var ad: Vector3 = ankle - hip
		var kv: Vector3 = (knee - hip) - ad * ((knee - hip).dot(ad) / maxf(ad.length_squared(), 1e-6))
		# a nearly straight leg has no knee side to speak of: the direction is only counted once the knee stands off the hip-ankle line by 4 % of the leg
		if kv.length() > 0.04 * Lw:
			kv = kv.normalized()
			if last_dir.has(l) and kv.dot(last_dir[l]) < 0.0:
				out.flips += 1
			last_dir[l] = kv
