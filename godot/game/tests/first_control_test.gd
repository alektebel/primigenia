extends "res://game/tests/goals_test.gd"
# A263.2: what the player meets when they can first act. The world runs from the frame the loading screen starts to fade; nobody touches anything for five seconds, and the thief's distance and
# place on the screen are written down when the screen is gone and every second after.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/first_control_test.gd -- seed=1 stills=<dir>

func _play() -> void:
	game.stage.timescale = 1.0
	var at0 := tick()
	while root.get_children().any(func(n): return n is CanvasLayer and String(n.name).begins_with("EntryVeil")):
		await process_frame
	var control := tick()
	var id: int = island.EggTask.carrier(state(), _mound())
	check(id > 0 and control <= 5, "the loading screen is gone at tick %d (the bot saw the island at %d) and the thief has the egg" % [control, at0])
	for s in 6:
		while tick() < control + s * 10:
			await process_frame
		var e: Dictionary = ent(id)
		var d := Vector2(float(e.x), float(e.z)).distance_to(_here())
		var body: Vector3 = island.hosts[id].global_position + Vector3.UP * 0.5
		var cam: Camera3D = island.camera
		var px := cam.unproject_position(body)
		var view := Rect2(320, 0, 700, 720)         # between the task card and the pack's column (1280 x 720)
		var seen := not cam.is_position_behind(body) and view.has_point(px)
		print("first_control seed=%d %d s after control (tick %d): the thief is %.1f m away, on screen at (%d, %d) of 1280x720 %s" % [seed_n, s, tick(), d, px.x, px.y, "in the clear" if seen else "HIDDEN"])
		if s <= 3:
			check(seen, "the thief is in the picture %d s after control" % s)
		if s == 0:
			check(d < 16.0, "it is still near (%.1f m)" % d)
		if stills != "" and s in [0, 2, 4]:
			RenderingServer.render_loop_enabled = true
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			DirAccess.make_dir_recursive_absolute(stills)
			im.save_jpg("%s/seed%d-%ds.jpg" % [stills, seed_n, s], 0.88)

func _report() -> void:
	pass
