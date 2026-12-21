extends SceneTree
## Round 2: where a head-end part (romo, jaw_nipper) meets the head. Renders close-ups on three bodies (starter, thick, thin and long),
## variants A B C, in three shadings: skin (the game's look), flat (one grey material: shape only) and normals (world normals as colour: a crease
## or a jump cannot hide in the pattern).
## xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/seam_proof.gd -- <outdir> <part> [variants A,B,C] [bodies 0,1,2] [shades skin,flat,normals] [views side,quarter,top,back,front]
const DB := preload("res://studio/parts_db.gd")
const Exemplars := preload("res://creature/exemplars.gd")
var camera := Camera3D.new()

func _initialize() -> void:
	_run.call_deferred()

func genome(part: String, variant: int, body: int) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	for node in g.nodes:
		node.r *= [1.0, 1.8, .68][body]
		node.z *= [1.0, 1.0, 1.45][body]
	g.parts[0] = DB.new().defaults(part)
	while (hash(g.name) & 0x7fffffff) % 3 != variant:
		g.name += "x"
	return g

func bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var geo: CreatureGeo = mi.get_meta("geo")
		for v in geo.pos:
			var w: Vector3 = mi.global_transform * v
			box = AABB(w, Vector3.ZERO) if first else box.expand(w)
			first = false
	return box

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var part := a[1]
	var variants: Array = Array((a[2] if a.size() > 2 else "A,B,C").split(","))
	var bodies: Array = Array((a[3] if a.size() > 3 else "0,1,2").split(","))
	var shades: Array = Array((a[4] if a.size() > 4 else "skin,flat,normals").split(","))
	var want: Array = Array((a[5] if a.size() > 5 else "side,quarter,top,back").split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Exemplars.HEAD_JOIN = OS.get_environment("SEAM_OLD") == ""   # SEAM_OLD=1: the collar over the head, as before this round
	root.get_node("Game").settings.quality = OS.get_environment("SEAM_TIER") if OS.get_environment("SEAM_TIER") != "" else "high"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(480, 360)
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
	await process_frame
	for variant in variants:
		for body in bodies:
			var animal := Creature.new()
			root.add_child(animal)
			animal.build(genome(part, ["A", "B", "C"].find(variant), int(body)))
			animal.pose_legs_rest()
			var node: Node3D = null
			for e in animal.parts:
				if e.type == part:
					node = e.node
			for shade in shades:
				if shade != "skin":
					var override: Material
					if shade == "normals":
						var sh := Shader.new()
						sh.code = "shader_type spatial; render_mode unshaded; varying vec3 wn; void vertex(){ wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); } void fragment(){ ALBEDO = normalize(wn) * 0.5 + 0.5; }"
						override = ShaderMaterial.new()
						(override as ShaderMaterial).shader = sh
					else:
						override = StandardMaterial3D.new()
						(override as StandardMaterial3D).albedo_color = Color(.72, .72, .72)
						(override as StandardMaterial3D).roughness = .9
					for mi in animal.find_children("*", "MeshInstance3D", true, false):
						mi.material_override = override
				await process_frame
				var box := bounds(node)
				var mb: Basis = node.global_basis
				var views := {"side": mb.x + mb.y * .08, "quarter": mb.x * .8 + mb.z * .65 + mb.y * .3, "top": mb.y + mb.z * .05,
					"back": -mb.z * .8 + mb.y * .55 + mb.x * .45, "front": mb.z + mb.y * .1}
				for v in want:
					camera.fov = 32
					var span := box.size.length() * (1.15 if part == "romo" else 1.0)
					var dist := span * .5 / tan(deg_to_rad(16)) * 1.1
					var c := box.get_center()
					camera.position = c + (views[v] as Vector3).normalized() * dist
					camera.look_at(c, mb.y)
					await RenderingServer.frame_post_draw
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg("%s/%s-%s-%s-%s-%s.jpg" % [out, part, variant, body, shade, v], .92)
			animal.free()
			await process_frame
	quit()
