extends SceneTree
## Hatch round 2 (docs/briefs/hatch-anim-2.md), peck version on the real rig, headless:
##   * before the cap lifts, no joint of the rig is outside the shell;
##   * after it lifts, no joint crosses a wall piece that is still standing;
##   * the hatchling is never scaled (host.scale and body scale stay 1);
##   * the last frame is the exact rest pose: the rig matches a twin that never hatched, after 0.7 s of normal driving;
##   * the shell pieces end on the nest bed, not through it.
##   godot --headless --path godot --script res://game/tests/hatch_joint_test.gd
const Sheet := preload("res://game/tests/hatch_sheet.gd")
var checks := 0
var fails := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: ", m)
	print(("ok   " if c else "FAIL ") + m)

func _initialize() -> void:
	_run.call_deferred()

func bones(host) -> Array:
	var out: Array = []
	var sk: Skeleton3D = host.body.skeleton
	for i in sk.get_bone_count():
		out.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
	return out

func _run() -> void:
	var sh = Sheet.new()
	sh.Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	sh.ActorHost = load("res://game/actors/actor_host.gd")
	var Seq = load("res://game/stage/hatch_sequence.gd")
	Seq.version = "peck"
	for body in ["starter", "hero4", "hexa", "biped", "legless"]:
		var isl = Sheet.FakeIsland.new()
		root.add_child(isl)
		var cam := Camera3D.new()
		isl.add_child(cam)
		isl.camera = cam
		var host = sh.make_host(isl, sh.body_genome(body))
		var twin = sh.make_host(isl, sh.body_genome(body))
		twin.position = Vector3(40, 0, 0)               # far away, same everything else
		isl.hosts[0] = host
		var seq = Seq.new()
		seq.start(isl, true)
		seq.set_process(false)
		var a = seq._anim
		ok(a != null and a.posed, "%s: the peck drives the real rig (posed)" % body)
		var legs: int = host.driver.desc.get("legs", []).size()
		var s0 := {"pos": host.position, "yaw": host.rotation.y, "speed": 0.0, "vel": Vector3.ZERO}
		for i in a.fit_updates:
			twin.update(1.0 / 30.0, {"pos": twin.position, "yaw": host.rotation.y, "speed": 0.0, "vel": Vector3.ZERO}, {})
		var prev: Array = a.joint_points()
		var outside := 0.0
		var crossed := 0
		var scale_ok := true
		var n := 0
		var dts := [1.0 / 60.0]
		var t := 0.0
		var first := true
		while not seq.done and t < 3.7:
			var dt := 1.0 / 30.0
			seq._process(dt)
			t += dt
			twin.update(1.0 / 60.0 if first else dt, {"pos": twin.position, "yaw": host.rotation.y, "speed": 0.0, "vel": Vector3.ZERO}, {})
			first = false
			if seq.done:
				break
			var cur: Array = a.joint_points()
			for k in cur.size():
				if t < 2.1:
					outside = maxf(outside, a.egg_norm(cur[k]) - 1.0)
				if a.crosses_wall(t, prev[k], cur[k]):
					crossed += 1
					if crossed <= 3:
						print("  crossing at t=%.2f joint %d  norm %.3f -> %.3f  y %.2f (rim %.2f)" % [t, k, a.egg_norm(prev[k]), a.egg_norm(cur[k]), (cur[k] as Vector3).y, a._ay * 1.125])
			prev = cur
			scale_ok = scale_ok and host.scale.is_equal_approx(Vector3.ONE) and host.body.scale.is_equal_approx(Vector3.ONE)
			n += 1
		ok(n > 80, "%s: ran %d frames" % [body, n])
		ok(outside <= 0.0, "%s: no joint outside the shell before the cap lifts (worst %.1f cm)" % [body, outside * a._ay * 100.0])
		ok(crossed == 0, "%s: no joint crosses a standing shell wall (%d crossings)" % [body, crossed])
		ok(scale_ok, "%s: the hatchling is never scaled" % body)
		ok(seq.done and not host.has_meta(&"hatch_pose") and not host.has_meta(&"hatch_hold"), "%s: finished and the driver is free again" % body)
		for i in 21:
			host.update(1.0 / 30.0, {"pos": host.position, "yaw": host.rotation.y, "speed": 0.0, "vel": Vector3.ZERO}, {})
			twin.update(1.0 / 30.0, {"pos": twin.position, "yaw": host.rotation.y, "speed": 0.0, "vel": Vector3.ZERO}, {})
		var ba := bones(host)
		var bb := bones(twin)
		var worst := 0.0
		for k in ba.size():
			worst = maxf(worst, ((ba[k] as Vector3) - (bb[k] as Vector3) - Vector3(-40, 0, 0)).length())
		ok(worst < 0.002, "%s: back in the exact rest pose, 0.7 s after the end (worst bone %.2f mm from a creature that never hatched, %d legs)" % [body, worst * 1000.0, legs])
		# the shell lies on the bed
		var low := 1e9
		for p in a._pieces:
			if p.has("rest_pos"):
				low = minf(low, (p.rest_pos as Vector3).y)
		ok(low > -0.001, "%s: shell pieces rest on the bed (lowest rest y %.3f m above the ground)" % [body, low])
		seq.queue_free()
		isl.queue_free()
		await process_frame
	print("hatch joints: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
