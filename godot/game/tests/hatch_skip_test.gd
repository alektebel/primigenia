extends SceneTree
## Hatch round 4 (docs/briefs/hatch-anim-4.md): any key (or a click) skips the hatch at any moment. For several moments of the peck and for
## three bodies, the skip must hand everything back at once: the camera is the chase pose again, the host is on its rest transform with
## no scale, the driver is free (no hatch meta), the island's chase camera is on again, and the shell is gone.
##   godot --headless --path godot --script res://game/tests/hatch_skip_test.gd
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

func _run() -> void:
	var sh = Sheet.new()
	sh.Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	sh.ActorHost = load("res://game/actors/actor_host.gd")
	var Seq = load("res://game/stage/hatch_sequence.gd")
	Seq.version = "peck"
	var moments := [0.1, 1.7, 2.6, 3.8, 4.5, 5.35]
	for body in ["starter", "hero4", "biped"]:
		var bad := 0
		var lastmsg := ""
		for _k in 1:
			for mi in moments.size():
				var m: float = moments[mi]
				var kind := mi % 2
				print("  %s t=%.2f" % [body, m])
				var isl = Sheet.FakeIsland.new()
				root.add_child(isl)
				var cam := Camera3D.new()
				isl.add_child(cam)
				cam.position = Vector3(2.0, 2.0, -4.0)
				cam.look_at(Vector3(0, 0.4, 0))
				isl.camera = cam
				var host = sh.make_host(isl, sh.body_genome(body))
				isl.hosts[0] = host
				var cam0 := cam.global_transform
				var rest0: Transform3D = host.global_transform
				var seq = Seq.new()
				seq.start(isl, true)
				seq.set_process(false)
				var a = seq._anim
				var t := 0.0
				while t < m:
					seq._process(1.0 / 30.0)
					t += 1.0 / 30.0
				var chase_off: bool = not isl.chase_enabled
				var ev: InputEvent
				if kind == 0:
					ev = InputEventKey.new()
					ev.pressed = true
					ev.keycode = KEY_SPACE
				else:
					ev = InputEventMouseButton.new()
					ev.pressed = true
					ev.button_index = MOUSE_BUTTON_LEFT
				seq._input(ev)
				var immediate: bool = seq.done and seq.skipped      # the skip is synchronous: no frame later
				var good: bool = immediate and chase_off and isl.chase_enabled
				good = good and cam.global_transform.origin.distance_to(cam0.origin) < 0.001 and (cam.global_transform.basis.z - cam0.basis.z).length() < 0.001
				good = good and host.global_transform.origin.distance_to(rest0.origin) < 0.001 and host.scale.is_equal_approx(Vector3.ONE)
				good = good and not host.has_meta(&"hatch_pose") and not host.has_meta(&"hatch_hold")
				good = good and (a._root == null or not is_instance_valid(a._root) or a._root.is_queued_for_deletion())
				await process_frame
				good = good and not is_instance_valid(seq)
				if not good:
					bad += 1
					lastmsg = "t=%.2f %s" % [m, "key" if kind == 0 else "click"]
				isl.queue_free()
				await process_frame
		ok(bad == 0, "%s: a key or a click (alternating) at %d moments (0.1 s to 5.35 s) skips cleanly every time%s" % [body, moments.size(), "" if bad == 0 else " (%d failed, last %s)" % [bad, lastmsg]])
	print("hatch skip: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
