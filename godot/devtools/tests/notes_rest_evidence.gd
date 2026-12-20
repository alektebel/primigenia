extends SceneTree
# ALPHA-6 evidence: the vitals bars before (no hover) and after (hover tip), on a plain backdrop with the real quiet_signs.gd. Software GL.
# LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 1280x720 --script res://devtools/tests/notes_rest_evidence.gd -- <out dir>
const Signs := preload("res://ui/quiet_signs.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/notes-rest"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.28, 0.2)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var s = Signs.new()
	root.add_child(s)
	s.set_meters(100, 10, 0, 3, 62, 100)
	s.set_player(80.0, 100.0, 40.0, 100.0)
	s.set_run(400, true)
	for _i in 30:
		s._process(0.2)
	for _i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join("bars-before.jpg"), 0.9)
	for k in ["hunger", "stamina"]:
		var ev := InputEventMouseMotion.new()
		ev.position = Vector2(Signs.LINE_X + 50.0, s.line_y(k))
		s.handle_input(ev)
		s._process(0.016)
		for _i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("bars-after-%s.jpg" % k), 0.9)
	quit(0)
