extends SceneTree
## PW-1 step 0: do the painted-light features work on this renderer? Prints PAINT_CHECK lines.
## Compatibility (software GL):  LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/paint_check/paint_check.gd
## Forward+ (owner's RTX): the same with --rendering-method forward_plus --rendering-driver vulkan.
func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 96)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3)
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 40, 0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 0, 1)   # loud: must not show on the painted sphere
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sphere := MeshInstance3D.new()
	sphere.mesh = SphereMesh.new()
	var sh := load("res://devtools/paint_check/paint_light.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = sh
	sphere.material_override = mat
	vp.add_child(sphere)
	await process_frame
	await process_frame
	await process_frame
	var img := vp.get_texture().get_image()
	var lit := img.get_pixel(48, 48)
	var magenta := 0
	var bands := {}
	for y in 96:
		for x in 96:
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b < 0.02:
				continue
			if c.r > 0.6 and c.g < 0.2 and c.b > 0.6:
				magenta += 1
			bands[Vector3i(c.r * 8, c.g * 8, c.b * 8)] = 1
	print("PAINT_CHECK renderer=", RenderingServer.get_current_rendering_method(), " centre=", lit, " magenta_px=", magenta, " distinct_colours=", bands.size())
	# The fog() probe: set_code() prints "SHADER ERROR: Unknown identifier ... 'FOG'" on a renderer without the FOG output.
	var fog := Shader.new()
	fog.code = (load("res://devtools/paint_check/paint_fog.gdshader") as Shader).code
	var fm := ShaderMaterial.new()
	fm.shader = fog
	sphere.material_override = fm
	await process_frame
	await process_frame
	print("PAINT_CHECK fog probe drawn; any SHADER ERROR line above means FOG is unavailable on this renderer")
	quit()
