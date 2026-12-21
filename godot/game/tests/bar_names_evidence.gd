extends SceneTree
# ED-2 evidence: the hover tip of each vital / meter sign, one JPG per sign and language.
# xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot --script res://game/tests/bar_names_evidence.gd -- <out_dir>
const Signs := preload("res://ui/quiet_signs.gd")
const Style := preload("res://ui/style.gd")

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node_or_null("Game")
	var bg := ColorRect.new()
	bg.color = Color("56734a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var s = Signs.new()
	root.add_child(s)
	s.size = Vector2(1280, 720)
	await process_frame
	s.stamina_visible = true
	s.run_visible = true
	s.recipe_seen = true
	s.calcium = 40
	s.mineral = 30
	s.dna_balance = 12
	s._dna_shown = 12
	s.pips_total = 4
	s.pips_filled = 2
	s.food = 60
	s.hp = 8
	s.hp_max = 10
	for lang in ["es", "en"]:
		if game != null:
			game.settings["language"] = lang
		for sign in ["health", "hunger", "stamina", "run", "calcium", "mineral", "dna"]:
			var pos: Vector2 = s.dna_center() + Vector2(8, 0) if sign == "dna" else Vector2(Style.u(s.LINE_X) + 20.0, s.line_y(sign))
			var e := InputEventMouseMotion.new()
			e.position = pos
			s.handle_input(e)
			for i in 8:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var crop := img.get_region(Rect2i(0, 420, 640, 300)) if sign != "dna" else img.get_region(Rect2i(0, 0, 640, 200))
			crop.save_jpg(out.path_join("hover-%s-%s.jpg" % [sign, lang]), 0.9)
	quit()
