extends SceneTree
## PART-2 C archetypes. Arguments after `--`: out_dir, mode, looks (comma list or "all"), body, tier.
## mode: "stats" (triangles and draws, headless is fine), "views" (side, three-quarter, front, open),
## "side" (side only), "one" (one look, many angles). Needs xvfb + software GL for the picture modes.
const DB := preload("res://studio/parts_db.gd")
const Fauces := preload("res://creature/fauces.gd")
const Looks := preload("res://creature/mouth_looks.gd")
const Exemplars := preload("res://creature/exemplars.gd")
var out: String
var camera := Camera3D.new()

func _initialize() -> void:
	if OS.get_environment("MOUTH_SHADE") == "wire":
		RenderingServer.set_debug_generate_wireframes(true)
	run.call_deferred()

## Starter body (0), thick (1) or thin and long (2).
func specimen(body: int) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	for node in g.nodes:
		node.r *= [1.0, 1.8, .68][body]
		node.z *= [1.0, 1.0, 1.45][body]
	return g

func mouth_of(animal: Creature) -> Node3D:
	for e in animal.parts:
		if e.type == "fauces" and e.side == 1:
			return e.node
	return null

func bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var geo: CreatureGeo = mi.get_meta("geo")
		for v in geo.pos:
			var w: Vector3 = mi.global_transform * v
			if first:
				box = AABB(w, Vector3.ZERO)
				first = false
			else:
				box = box.expand(w)
	return box

func snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if root.size.x > 1000:
		var w := 150
		var h := 100
		img = img.get_region(Rect2i(root.size.x / 2 - w / 2, root.size.y / 2 - h / 2, w, h))
		img.resize(w * 4, h * 4, Image.INTERPOLATE_NEAREST)
	img.save_jpg(out.path_join(file + ".jpg"), .94)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var mode := args[1]
	var names: Array = Looks.ORDER if args[2] == "all" else Array(args[2].split(","))
	var body := int(args[3]) if args.size() > 3 else 0
	var tier := args[4] if args.size() > 4 else "high"
	DirAccess.make_dir_recursive_absolute(out)
	Exemplars.NEW_MOUTH = true
	Exemplars.WELD = OS.get_environment("MOUTH_NOWELD") == ""
	root.get_node("Game").settings.quality = tier
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080) if mode == "game" else Vector2i(480, 360)
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(camera)
	camera.near = .002
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("374652")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("fff5eb")
	camera.environment.ambient_light_energy = .65
	for rot in [Vector3(-42, 34, 0), Vector3(-15, -140, 0)]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.rotation_degrees = rot
		light.light_energy = 1.15 if rot.y > 0 else .7
	if OS.get_environment("MOUTH_SHADE") == "wire":
		root.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
	await process_frame
	for name in names:
		Fauces.look_override = name
		var animal := Creature.new()
		root.add_child(animal)
		animal.build(specimen(body))
		animal.pose_legs_rest()
		# Proof renders: one flat grey material, or the world-space normals as colour (a break cannot hide in the pattern).
		var shade := OS.get_environment("MOUTH_SHADE")
		if shade != "":
			var override: Material
			if shade == "wire":
				override = null
			elif shade == "normals":
				var sh := Shader.new()
				sh.code = "shader_type spatial; render_mode unshaded; varying vec3 wn; void vertex(){ wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); } void fragment(){ ALBEDO = normalize(wn) * 0.5 + 0.5; }"
				override = ShaderMaterial.new()
				(override as ShaderMaterial).shader = sh
			else:
				override = StandardMaterial3D.new()
				(override as StandardMaterial3D).albedo_color = Color(.72, .72, .72)
				(override as StandardMaterial3D).roughness = .9
			for mi in animal.find_children("*", "MeshInstance3D", true, false):
				if not mi.has_meta("tooth") and override != null:
					mi.material_override = override
		if OS.get_environment("WELD_DEBUG") != "":
			var sk: Skeleton3D = animal.skeleton
			for b in sk.get_bone_count():
				if not sk.get_bone_pose(b).is_equal_approx(sk.get_bone_rest(b)):
					print("POSED bone ", b)
			var arr: Array = animal.body_mesh.mesh.surface_get_arrays(0)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ymax := -1e9
			var zmax := -1e9
			for v in vs:
				if v.z > .5:
					ymax = maxf(ymax, v.y)
					zmax = maxf(zmax, v.z)
			print("mesh verts ", vs.size(), " ymax(z>.5) ", ymax, " zmax ", zmax, " aabb ", animal.body_mesh.mesh.get_aabb())
			for nm in ["MaxillaSkin", "NosePad", "Lip", "MandibleSkin"]:
				var nd := mouth_of(animal).find_child(nm, true, false) as MeshInstance3D
				var gg: CreatureGeo = nd.get_meta("geo")
				var bb := AABB()
				var first := true
				for v in gg.pos:
					var wv: Vector3 = nd.global_transform * v
					bb = AABB(wv, Vector3.ZERO) if first else bb.expand(wv)
					first = false
				print("DBG ", nm, " y ", bb.position.y, "..", bb.end.y, " z ", bb.position.z, "..", bb.end.z)
			print("bones ", sk.get_bone_count(), " body_mesh global ", animal.body_mesh.global_transform, " node global ", mouth_of(animal).global_transform)
		var node := mouth_of(animal)
		var jaw: Node3D = node.get_meta("jaw")
		var muzzle: Node3D = node.find_child("Muzzle", true, false)
		var tris := 0
		var draws := 0
		var teeth := 0
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			tris += mi.get_meta("geo").idx.size() / 3
			draws += 1
			if str(mi.name).begins_with("Tooth"):
				teeth += 1
		var by := {}
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			var key := str(mi.name).rstrip("0123456789")
			by[key] = int(by.get(key, 0)) + mi.get_meta("geo").idx.size() / 3
		print("   ", by)
		print("LOOK ", name, " tier ", tier, " tris ", tris, " draws ", draws, " teeth ", teeth, " budgeted_total(with welded strip) ", node.get_meta("tris", -1))
		if mode == "stats":
			var fit := CreatureFit.measure(animal)
			print("   fit teeth ", fit.summary.teeth, " out ", fit.summary.teeth_out)
			animal.free()
			continue
		var box := bounds(node)
		var center := box.get_center()
		var span := box.size.length()
		var open: float = float(node.get_meta("open"))
		var mb: Basis = muzzle.global_basis
		if OS.get_environment("MOUTH_WORLD") != "":
			mb = Basis.IDENTITY.rotated(Vector3.RIGHT, -float(OS.get_environment("MOUTH_WORLD")))
		var views := {"side": [mb.x, 0.0], "quarter": [(mb.x * .8 + mb.z * .65 + mb.y * .3), 0.0],
			"front": [mb.z + mb.y * .08, 0.0], "open": [(mb.x + mb.z * .38 + mb.y * .12), open]}
		if mode == "game":
			views = {"side": views.side, "quarter": views.quarter}
		if mode == "side":
			views = {"side": views.side}
		elif mode == "one":
			views = {"side": views.side, "quarter": views.quarter, "front": views.front, "open": views.open,
				"top": [mb.y + mb.z * .05, 0.0], "below": [-mb.y + mb.z * .2 + mb.x * .2, 0.0],
				"openq": [(mb.x * .8 + mb.z * .65 + mb.y * .3), open]}
		for v in views:
			jaw.rotation.x = views[v][1]
			var b2 := bounds(node)
			camera.fov = 48 if mode == "game" else 32
			var dist := maxf(span, b2.size.length()) * .5 / tan(deg_to_rad(16)) * 1.12 * (float(OS.get_environment("MOUTH_ZOOM")) if OS.get_environment("MOUTH_ZOOM") != "" else 1.0)
			if mode == "game":
				dist = 11.87
			if OS.get_environment("MOUTH_FIXED") != "":
				dist = float(OS.get_environment("MOUTH_FIXED"))
			var c2 := b2.get_center()
			if OS.get_environment("MOUTH_JOIN") != "":
				c2 = node.global_position + mb.z * float(OS.get_environment("MOUTH_JOIN"))
			camera.position = c2 + (views[v][0] as Vector3).normalized() * dist
			camera.look_at(c2, mb.y)
			await snap("%s-%d-%s" % [name, body, v])
		animal.free()
		await process_frame
	quit()
