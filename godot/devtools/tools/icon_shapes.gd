extends SceneTree
## Shapes for the icon (A266.7): the creature a new game starts with (Game.STARTER), from the side, once black on white and once lit, on nothing. tools/ship/icon.sh reads them.
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/icon_shapes.gd -- <outdir>
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for mode in ["black", "lit"]:
		var vp := SubViewport.new()
		vp.size = Vector2i(1024, 1024)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var c = load("res://creature/creature.gd").new()
		vp.add_child(c)
		c.load_genome(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json")))
		c.rotation.y = PI * 0.5
		if mode == "black":
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color.BLACK
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			for g in c.find_children("*", "GeometryInstance3D", true, false):
				g.material_override = m
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 30, 0)
		vp.add_child(sun)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 2.4
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0, 0.6, 20), Vector3(0, 0.6, 0))
		cam.current = true
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out.path_join("starter-%s.png" % mode))
		vp.queue_free()
	quit()
