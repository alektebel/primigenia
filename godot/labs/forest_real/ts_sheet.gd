extends SceneTree
## Fast single-frame tree sheet (software GL, ~seconds). args: out.jpg [view] ; view = far|near|bush|pine ; env TS_NATURAL=1 for C colours.
func _initialize() -> void:
	_run()

func _mat(pine: bool, far: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ts_foliage.gdshader")
	mat.set_shader_parameter("leaf_tex", TSMeshes.far_texture(pine) if far else TSMeshes.texture(pine))
	mat.set_shader_parameter("pine", pine)
	mat.set_shader_parameter("natural", OS.get_environment("TS_NATURAL") == "1")
	mat.set_shader_parameter("bark_normal", load("res://assets/pbr/bark_%s_nr.webp" % ("pine" if pine else "broad")))
	mat.set_shader_parameter("bark_tex", load("res://assets/pbr/bark_%s_ah.webp" % ("pine" if pine else "broad")))
	return mat

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var view := args[1] if args.size() > 1 else "far"
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.78, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.6, 0.7)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.85
	env.tonemap_white = 6.0
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.62, 0.2)
	ground.material_override = gm
	root.add_child(ground)
	var layout: Array = []
	var cam := Camera3D.new()
	var target := Vector3.ZERO
	cam.fov = 55
	match view:
		"far":
			layout = [["p", -14, -6, 18], ["p", -6, -12, 15], ["b", 3, -4, 9], ["b", 12, -9, 11], ["b", 20, -14, 8], ["u", -2, 4, 1.6], ["u", 6, 6, 1.2]]
			cam.position = Vector3(2, 3, 26)
			target = Vector3(2, 6, 0)
		"near":
			layout = [["b", 0, 0, 10], ["b", 9, -6, 9], ["p", -9, -8, 18], ["u", 3, 8, 1.6]]
			cam.position = Vector3(1, 1.6, 12)
			target = Vector3(1, 6, 0)
		"pine":
			layout = [["p", 0, 0, 16], ["p", 8, -5, 20], ["p", -8, -3, 14]]
			cam.position = Vector3(0, 1.5, 10)
			target = Vector3(0, 8, 0)
		"bush":
			layout = [["u", 0, 0, 1.6], ["u", 2.5, -1, 1.2], ["b", -4, -6, 7]]
			cam.position = Vector3(0, 1.0, 5)
			target = Vector3(0, 1, 0)
	root.add_child(cam)
	cam.look_at_from_position(cam.position, target)
	var cache := {}
	for e in layout:
		var kind: String = e[0]
		var pine := kind == "p"
		var bush := kind == "u"
		var key := kind
		if not cache.has(key):
			var m := TSMeshes.tree(300 if pine else 100, 2, pine, bush)
			m.surface_set_material(0, _mat(pine, false))
			cache[key] = m
		var mi := MeshInstance3D.new()
		mi.mesh = cache[key]
		var h: float = e[3]
		mi.scale = Vector3(h, h, h)
		mi.position = Vector3(e[1], 0, e[2])
		root.add_child(mi)
		print("TS_TRIS ", kind, " ", (cache[key] as Mesh).surface_get_array_index_len(0) / 3)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(out, 0.93)
	quit()
