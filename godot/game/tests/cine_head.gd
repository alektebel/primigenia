extends SceneTree
# Head stills on plain ground, big: one picture per yaw and jaw opening (docs/briefs/cinematics.md, round 3). Software GL + xvfb.
#   godot ... --script res://game/tests/cine_head.gd -- out=<dir> body=<genome.json> [yaws=90,35] [jaws=0,0.45,1] [lids=0] [alert=0] [gaze=x,y] [dist=1.0] [eyes=0]
const ActorHost := preload("res://game/actors/actor_host.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const EyeLooks := preload("res://creature/eye_looks.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := {"yaws": "90,35", "jaws": "0", "lids": "0", "alert": "0", "gaze": "0,0", "dist": "1", "quality": "high", "name": "", "high": "0.1", "species": "", "inflate": "0", "side": "0", "eyes": "1"}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	root.size = Vector2i(960, 720)
	root.get_node("Game").settings.quality = a.quality
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.79, 0.84)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.9)
	env.environment.ambient_light_energy = 0.55
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a.body))
	if a.species != "":
		g.species = a.species
	var res = root.get_node("Game").creature_cache.instantiate(g)
	w.add_child(res)
	if a.eyes == "0":
		for e in res.native:
			e.node.visible = false
	if res.has_method("pose_legs_rest"):
		res.pose_legs_rest()
	var tag: String = a.name if a.name != "" else String(a.body).get_file().get_basename()
	var box := AABB(res.anchor(1.0, 0.0).p + Vector3.UP * res.ground_offset, Vector3.ZERO)
	for e in res.parts:
		if float(e.t) > 0.88:
			for m in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
				if m.mesh != null and m.mesh.get_surface_count() > 0:
					box = box.merge(m.global_transform * m.mesh.get_aabb())
	print("head %s: box %.2v size %.2v, native eyes %d, parts %s" % [tag, box.position, box.size, res.native.size(), str(res.parts.map(func(e): return e.type))])
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 28
	cam.current = true
	var at := box.get_center()
	var r := maxf(box.size.length() * 0.5, 3.0 * res.rad[res.NC + res.NSP - 1]) * float(a.dist)
	var gz: PackedFloat64Array = String(a.gaze).split_floats(",")
	for jaw in String(a.jaws).split_floats(","):
		ActionRig.apply_parts(res, {"parts": {"jaw": jaw, "tremble": 0.0, "lids": float(a.lids), "alert": float(a.alert), "gaze": Vector2(gz[0], gz[1]), "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": float(a.inflate), "jaw_side": float(a.side), "time": 0.0, "still": 1.0}})
		for yaw in String(a.yaws).split_floats(","):
			var d := Vector3(sin(deg_to_rad(yaw)), float(a.high), cos(deg_to_rad(yaw))).normalized()
			cam.position = at + d * r / tan(deg_to_rad(14))
			cam.look_at(at)
			for k in 5:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s-j%d-y%d.jpg" % [a.out, tag, roundi(jaw * 100), roundi(yaw)], 0.93)
	quit()
