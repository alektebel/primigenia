extends SceneTree
# Bodies side by side with the starter, for choosing the giant (docs/briefs/cinematics.md). Software GL + xvfb.
#   godot ... --script res://game/tests/cine_bodies.gd -- out=<jpg> body=<genome.json> [body=<genome.json> ...]
const ActorHost := preload("res://game/actors/actor_host.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	var bodies: Array = ["res://game/data/starters/e_first.json"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("body="):
			bodies.append(a.substr(5))
	root.size = Vector2i(1280, 720)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.82, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.9)
	env.environment.ambient_light_energy = 0.6
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(200, 200)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.5, 0.32)
	floor_mesh.material_override = fm
	w.add_child(floor_mesh)
	var x := -11.5
	for i in bodies.size():
		var h = ActorHost.new()
		w.add_child(h)
		h.setup(JSON.parse_string(FileAccess.get_file_as_string(bodies[i])), i, {"radius_cm": 60}, func(_x, _z): return 0.0, root.get_node("Game").creature_cache)
		var at := Vector3(x, 0, 0)
		for k in 30:
			h.update(0.03, {"pos": at, "yaw": 1.2, "speed": 0.0, "speed_c": 0.0, "vel": Vector3.ZERO}, {"sig": {}, "tick": 0, "alpha": 0.0, "beat_phase": 0, "lod": 0, "mode": "", "attend": false})
		print("body %s: height %.2f m, length %.2f, ground offset %.2f, legs %s" % [bodies[i].get_file(), h.height(), h.driver.map.length, h.driver.body.ground_offset, str(h.driver.desc.legs.map(func(l): return "hip %.2f z %.2f" % [l.hip.y, l.hip.z]))])
		print("body legs ", h.driver.body.legs.map(func(l): return "hip %.2v hang %.2f w %.2f" % [l.hip, l.hang, l.width]))
		x += 8.2 if i == 0 else 11.5
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 34
	cam.position = Vector3(1.2, 1.4, 25)
	cam.look_at(Vector3(1.2, 3.9, 0))
	cam.current = true
	for k in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	if out != "":
		root.get_texture().get_image().save_jpg(out, 0.92)
	quit()
