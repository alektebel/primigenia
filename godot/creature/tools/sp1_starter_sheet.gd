extends SceneTree
## SP-1 round 2: decision sheet for the starter's size. Black silhouettes, side and front, orthographic, a 1 m bar: Rondo, Zanco, Espinodo, Garfio
## (each at its game scale) and the first-loop starter (e_first) at 100, 90, 80 and 70 % (preview-only scale; the genome is not touched).
## Also prints the starter's real numbers (size of the built body, sim radius from Profile.body_radius_cm).
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/sp1_starter_sheet.gd -- <outdir> [width]
const SLOT := 2.6
func _initialize() -> void:
	_run.call_deferred()

func _genome(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color.BLACK
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _aabb(c: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb: AABB = m.global_transform * m.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var w := int(a[1]) if a.size() > 1 else 1800
	DirAccess.make_dir_recursive_absolute(out)
	var Profile = load("res://game/stage/profile.gd")
	var cast := [
		{"n": "Rondo", "f": "rondo", "k": .8}, {"n": "Zanco", "f": "zanco", "k": .75}, {"n": "Espinodo", "f": "espinodo", "k": .65},
		{"n": "Garfio", "f": "garfio", "k": 1.0},
		{"n": "Inicial 100 %", "f": "starters/e_first", "k": 1.0}, {"n": "Inicial 90 %", "f": "starters/e_first", "k": .9},
		{"n": "Inicial 80 %", "f": "starters/e_first", "k": .8}, {"n": "Inicial 70 %", "f": "starters/e_first", "k": .7}]
	var g0 := _genome("res://game/data/starters/e_first.json")
	print("STARTER nodes=", g0.nodes.size(), " body_radius_cm=", Profile.body_radius_cm(g0.nodes))
	for view in ["side", "front"]:
		var n := cast.size()
		var width_m := n * SLOT + 1.6
		var height_m := 3.6
		var h := int(round(w * height_m / width_m))
		var vp := SubViewport.new()
		vp.size = Vector2i(w, h)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_4X
		vp.own_world_3d = true
		root.add_child(vp)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.WHITE
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var world := Node3D.new()
		vp.add_child(world)
		var black := _black()
		var x0 := -width_m * .5 + 1.2 + SLOT * .5
		var labels := []
		for i in n:
			var e: Dictionary = cast[i]
			var c := Creature.new()
			world.add_child(c)
			c.load_genome(_genome("res://game/data/%s.json" % e.f))
			c.scale = Vector3.ONE * float(e.k)
			c.position = Vector3(x0 + i * SLOT + (0.25 if i >= 4 else 0.0), 0, 0)
			c.rotation.y = PI * .5 if view == "side" else 0.0
			for mi in c.find_children("*", "GeometryInstance3D", true, false):
				(mi as GeometryInstance3D).material_override = black
				(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await process_frame
			var bb := _aabb(c)
			if view == "side":
				print("SIZE ", e.n, " length_m=", snappedf(bb.size.z if bb.size.z > bb.size.x else bb.size.x, 0.01), " height_m=", snappedf(bb.size.y, 0.01), " width_m=", snappedf(minf(bb.size.x, bb.size.z), 0.01))
			labels.append({"x": x0 + i * SLOT + (0.25 if i >= 4 else 0.0), "text": e.n})
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width_m - .4, .03, .05)
		line.mesh = bm
		line.material_override = black
		line.position = Vector3(0, -.015, -1)
		world.add_child(line)
		var bar := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(1.0, .06, .05)
		bar.mesh = bmesh
		bar.material_override = black
		bar.position = Vector3(-width_m * .5 + 1.0, -.4, -1)
		world.add_child(bar)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = height_m
		cam.near = .1
		cam.far = 100
		world.add_child(cam)
		var cy := height_m * .5 - .65
		cam.look_at_from_position(Vector3(0, cy, 30), Vector3(0, cy, 0))
		cam.current = true
		var layer := CanvasLayer.new()
		vp.add_child(layer)
		var font_px := int(clampf(float(h) / height_m * .2, 14, 40))
		var add_label := func(text: String, wx: float, wy: float) -> void:
			var l := Label.new()
			l.text = text
			l.add_theme_color_override("font_color", Color.BLACK)
			l.add_theme_font_size_override("font_size", font_px)
			var p: Vector2 = cam.unproject_position(Vector3(wx, wy, 0))
			layer.add_child(l)
			l.position = Vector2(p.x - l.get_minimum_size().x * .5, p.y)
		for lb in labels:
			add_label.call(lb.text, lb.x, -.08)
		add_label.call("1 m", -width_m * .5 + 1.0, -.4)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg("%s/starter-sizes-%s.jpg" % [out, view], .92)
		vp.queue_free()
	quit()
