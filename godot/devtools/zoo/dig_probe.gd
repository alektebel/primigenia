extends RefCounted
## Dig probe (docs/briefs/dig-look.md): one zoo body digs for a while, flat or on a zoo ramp, and the rig is measured every frame.
##   var r := DigProbe.run(parent_node, "startB", "A rake", -1)      # ramp -1 flat, 1 = 20 degrees, 2 = 30 degrees
## Returns {frames, joint_above_cm (the worst knee or ankle above the spine line at its attachment), cross_cm (the worst knee on the wrong
## side of the spine plane), flips (frames where a knee left its resting side of the hip-ankle line, or jumped across it), foot_min_cm,
## head_min_cm (head bone height above the visual ground, over the dig), rest_head_cm, legs}.

const Zoo := preload("res://devtools/zoo/zoo.gd")
const Course := preload("res://devtools/zoo/zoo_course.gd")
const DigAnim := preload("res://actions/dig_anim.gd")
const DT := 1.0 / 30.0

static func run(parent: Node, body: String, ver: String, ramp: int, secs := 2.8) -> Dictionary:
	DigAnim.version = ver
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [body]
	z.course_name = "figure8"
	parent.add_child(z)
	z.build()
	z.set_process(false)
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	r.steps = [Course.wait(1000000)]
	r.si = 0
	var deg := 0.0
	if ramp >= 0:
		deg = Course.RAMP_DEG[ramp]
		r.sw.debug_now({"op": 1, "id": 0, "x": Course.ramp_x(ramp), "z": Course.RAMP_Z0 + Course.ramp_len(ramp) * 0.5})
		r.sw.queue_order({"verb": 3, "hx": 0, "hz": 32767, "walk": 1})     # the approach to the ramp is a walk (the pre-version-5 default gait)
		z.step_ticks(int(round(30.0 / r.sw.world.param(0))))     # the same distance up the ramp as before the speed multiplier M (30 ticks of the old walk)
	r.sw.queue_order({"verb": 1})
	z.step_ticks(40)
	var host = r.host
	var drv = host.driver
	var ground: Callable = r.ground
	var out := {"body": body, "ver": ver, "deg": deg, "frames": 0, "joint_above_cm": -1e9, "cross_cm": -1e9, "flips": 0, "foot_min_cm": 1e9, "head_min_cm": 1e9,
		"rest_head_cm": 1e9, "rest_joint_cm": -1e9, "rest_foot_cm": 1e9, "worst_leg": -1, "legs": 0}
	var rest_dir := {}
	var last_dir := {}
	var legs: Array = []
	for j in drv.desc.leg_ids.size():
		legs.append(drv.body.legs[drv.desc.leg_ids[j]])
	out.legs = legs.size()
	for f in int(secs / DT):
		var tsec := f * DT
		var on := tsec >= 0.3 and tsec < 2.3
		var s: Dictionary = r.sw.sample(0)
		host.update(DT, s, {"dig": {"on": on, "t": f, "ticks": 24}})
		var body_node = drv.body
		var sk: Skeleton3D = body_node.skeleton
		var hb: int = int(body_node.get("head_bone"))
		var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(hb).origin
		var hh: float = hp.y - float(ground.call(hp.x, hp.z))
		if tsec < 0.3:
			out.rest_head_cm = minf(out.rest_head_cm, hh * 100.0)
		for l in legs:
			var T: Transform3D = body_node.global_transform
			var hip: Vector3 = T * l.hip
			var knee: Vector3 = T * l.knee
			var ankle: Vector3 = T * l.ankle
			var spine: Vector3 = sk.global_transform * sk.get_bone_global_pose(l.hip_bone).origin
			var sole: Vector3 = l.foot_target
			if tsec < 0.3:
				out.rest_joint_cm = maxf(out.rest_joint_cm, maxf(knee.y - spine.y, ankle.y - spine.y) * 100.0)
			if tsec < 0.3:
				out.rest_foot_cm = minf(out.rest_foot_cm, (sole.y - float(ground.call(sole.x, sole.z))) * 100.0)
			if on:
				var ja: float = maxf(knee.y - spine.y, ankle.y - spine.y) * 100.0
				if ja > out.joint_above_cm:
					out.worst_leg = legs.find(l)
					var Lw: float = l.upper_length + l.lower_length
					out["detail"] = "t=%.2f d/L=%.2f below/L=%.2f knee-hip y=%.1f cm L=%.0f cm side=%d hip.z=%.2f" % [tsec, (ankle - hip).length() / Lw, (hip.y - ankle.y) / Lw, (knee.y - hip.y) * 100.0, Lw * 100.0, l.side, l.hip_local().z]
				out.joint_above_cm = maxf(out.joint_above_cm, ja)
				var lat: float = float(l.side) * (T.basis.inverse() * (knee - spine)).x
				out.cross_cm = maxf(out.cross_cm, -lat * 100.0)
				out.foot_min_cm = minf(out.foot_min_cm, (sole.y - float(ground.call(sole.x, sole.z))) * 100.0)
			var ad: Vector3 = ankle - hip
			var kd: Vector3 = (knee - hip) - ad * ((knee - hip).dot(ad) / maxf(ad.length_squared(), 1e-6))
			kd = kd.normalized()
			if tsec < 0.3:
				rest_dir[l] = kd
			elif on:
				if rest_dir.has(l) and kd.dot(rest_dir[l]) < 0.0:
					out.flips += 1
				elif last_dir.has(l) and kd.dot(last_dir[l]) < 0.0:
					out.flips += 1
			last_dir[l] = kd
		if on:
			out.head_min_cm = minf(out.head_min_cm, hh * 100.0)
			out.frames += 1
	parent.remove_child(z)
	z.free()
	return out
