extends SceneTree
# The acting alone (game/stage/cine/cine_acts.gd): every act on plain ground, frame by frame, and for the egg the distance between shell and jaws. Software GL + xvfb.
#   godot ... --script res://game/tests/cine_acts_film.gd -- out=<dir> [only=startle,peek] [fps=15] [size=640x360]
const ActorHost := preload("res://game/actors/actor_host.gd")
const Acts := preload("res://game/stage/cine/cine_acts.gd")
const BODY := {"starter": ["res://game/data/starters/e_first.json", 1.0], "giant": ["res://game/data/coloso.json", 1.0], "scout": ["res://game/data/garfio.json", 0.7], "rondo": ["res://game/data/rondo.json", 0.8], "thief": ["res://game/data/espinodo.json", 0.726]}
const EGG_H := 0.46

var w: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _flat(_x: float, _z: float) -> float:
	return 0.0

func _mesh(m: Mesh, col: Color, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	n.material_override = mat
	w.add_child(n)
	n.position = at
	return n

func _run() -> void:
	var out := ""
	var only := PackedStringArray()
	var fps := 15.0
	var size := Vector2i(640, 360)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("only="): only = a.substr(5).split(",")
		elif a.begins_with("fps="): fps = float(a.substr(4))
		elif a.begins_with("size="): size = Vector2i(int(a.substr(5).get_slice("x", 0)), int(a.substr(5).get_slice("x", 1)))
	root.size = size
	root.get_node("Game").settings.quality = "high"
	RenderingServer.render_loop_enabled = false
	for id in Acts.LIST:
		if only.is_empty() or id in only:
			DirAccess.make_dir_recursive_absolute(out.path_join(id))
			await _film(id, Acts.LIST[id], out.path_join(id), fps)
	quit()

func _film(id: String, act: Dictionary, dir: String, fps: float) -> void:
	w = Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.76, 0.82, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.9)
	env.environment.ambient_light_energy = 0.6
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	_mesh(pm, Color(0.45, 0.52, 0.36), Vector3.ZERO)
	var scene = load("res://game/stage/cine/cine_scene.gd").new()      # not preload: it names the autoload Game
	w.add_child(scene)
	scene.ground_fn = _flat
	var b: Array = BODY[act.who]
	var h = ActorHost.new()
	w.add_child(h)
	h.setup(JSON.parse_string(FileAccess.get_file_as_string(b[0])), 1, {"radius_cm": 60}, _flat, root.get_node("Game").creature_cache)
	h.scale = Vector3.ONE * float(b[1])
	h.set_meta(&"cine_anchor", Vector3.ZERO)
	var egg: MeshInstance3D = null
	if act.has("egg"):
		var ball := SphereMesh.new()
		ball.radius = 0.36 * EGG_H
		ball.height = EGG_H
		egg = _mesh(ball, Color(0.93, 0.86, 0.70), Vector3(0, float(act.egg), 0))
		egg.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, float(act.get("lean", PI / 2 + 0.85)))
		var bed := CylinderMesh.new()
		bed.top_radius = 0.34
		bed.bottom_radius = 0.5
		bed.height = maxf(0.05, float(act.egg) - 0.45 * EGG_H)
		_mesh(bed, Color(0.5, 0.42, 0.28), Vector3(0, bed.height * 0.5, 0))
	if act.has("rock"):
		var rock := SphereMesh.new()
		rock.radius = 0.62
		rock.height = 1.3
		_mesh(rock, Color(0.4, 0.4, 0.42), Vector3(0, 0.05, 0.85))
	var marks: Dictionary = act.get("marks", {})
	scene.mark_fn = func(n) -> Variant:
		if n is Array:
			return Vector3(-float(n[0]), float(n[1]), float(n[2]))
		if String(n) == "egg" and egg != null:
			return egg.global_position
		return scene.at(marks[n][0], marks[n][2], marks[n][1]) if marks.has(n) else Vector3.ZERO
	var p = load("res://game/stage/cine/cine_puppet.gd").new(h, scene.mark_fn, 0.36 if act.who == "giant" else 1.0)
	if egg != null:
		p.takes(egg, EGG_H)
		if p.tusks != null:
			print("  tusks: %.2f rad, gap as solved %.4f m, middle %s" % [p.tusks.ang, p.tusks.left_gap, p.tusks.centre.origin])
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	var walk: Array = act.get("walk", Acts.HERE)
	var dt := 1.0 / 60.0
	for i in 40:                                # it breathes and stands before the act begins
		p.step(dt, scene.on_path(walk, 0.0) if i < 2 or true else {})
	p.play(id)
	var n := int(float(act.dur) * 60.0)
	var every := roundi(60.0 / fps)
	var far := 0.0
	var near := 0.0
	for i in n:
		var t := i * dt
		p.step(dt, scene.on_path(walk, t))
		if p.held > 0.0:
			far = maxf(far, (egg.global_position - p.hold(p.JAWS_ON).origin).length()) if p.held > 0.2 else far
		if egg != null and i % 6 == 0:
			print("  %s t=%.2f egg %.3v jaws %.3v apart %.3f jaw %.2f reach %s" % [id + (" aside %.2f bent %.2f short %.3f" % [p.aside, p.bent, p.short] if p.tusks != null and p.held > 0.0 else " aside %.2f bent %.2f" % [p.aside, p.bent]), t, egg.global_position, p.hold(p.JAWS_ON).origin, (egg.global_position - p.hold(p.JAWS_ON).origin).length(), _jaw(h), str(p.pose.x.get("head.reach", 0.0)).left(5)])
		if i % every != 0:
			continue
		var from: Vector3 = scene.on_keys(act.get("lens", Acts.SIDE.lens), t)
		cam.global_transform = Transform3D(Basis(), from).looking_at(scene.on_keys(act.get("at", Acts.SIDE.at), t), Vector3.UP)
		cam.fov = float(act.get("fov", Acts.SIDE.fov))
		RenderingServer.render_loop_enabled = true
		await process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		if p.tusks != null:
			var q: Array = p.tusks.measure(egg.global_transform, p.size, EGG_H)
			near = maxf(near, maxf(absf(q[0]), absf(q[1]))) if p.held > 0.13 else near
			print("  tusk gaps as drawn, t %.2f: %.4f %.4f m" % [t, q[0], q[1]])
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, i], 0.9)
	print("act %s: %d frames%s" % [id, n / every, "; the jaws closed %.3f m from the shell's middle; it slips %.3f m after that" % [p.gap, far] if egg != null else ""])
	w.free()

func _jaw(h) -> float:
	for e in h.body.parts:
		if e.hooks.has("jaw"):
			return e.hooks.jaw.rotation.x
	return 0.0
