extends SceneTree
## PW-1: a lineup of the painted trees (Hi, Mid, Far of each archetype) lit by the noon sun, for a look at the shader and the meshes.
## LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/paint_tree_lineup.gd -- out.jpg
func _init() -> void:
	var out := "/tmp/paint_lineup.jpg"
	for a in OS.get_cmdline_user_args():
		out = a
	root.size = Vector2i(1280, 540)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.62, 0.8)
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.812, 0.604)
	sun.light_energy = 4.4
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new(); plane.size = Vector2(60, 30)
	floor_mi.mesh = plane
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.18, 0.25, 0.08); floor_mi.material_override = fm
	root.add_child(floor_mi)
	var kit := {}
	var x := -22.0
	for arch in ["P1", "B1", "S1", "X1"]:
		for lod in PaintTree.lods(arch):
			var mi := MeshInstance3D.new()
			mi.mesh = PaintTree.mesh(arch, 0, lod, 2, kit)
			var h := 16.0 if arch == "P1" else (9.0 if arch == "B1" else 3.0)
			mi.scale = Vector3(h, h, h)
			mi.position = Vector3(x, 0, 0)
			root.add_child(mi)
			x += 4.5 if arch != "P1" else 7.0
	var cam := Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 6, 45), Vector3(0, 6, 0))
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_jpg(out, 0.9)
	print("LINEUP ", out)
	quit()
