extends SceneTree
## PART-1. Arguments: part, pass (before/after/blender), output directory.
const DB := preload("res://studio/parts_db.gd")
const VALLEY_A := ["pua", "tail_spike", "placa", "cresta"]
var part: String
var pass_name: String
var out: String
var camera := Camera3D.new()

func _initialize() -> void:
	run.call_deferred()

func specimen(body: int, variant: int) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	for node in g.nodes:
		node.r *= [1.0, 1.8, .68][body]
		node.z *= [1.0, 1.0, 1.45][body]
	if part in ["ojo", "cuerno"] or part in VALLEY_A:
		g.parts.append(DB.new().defaults(part))
	if part == "ojo" and variant >= 0:
		g.parts.back().pupil = ["round", "slit", "bar"][variant]
	if variant >= 0 and part != "ojo":
		while (hash(g.name) & 0x7fffffff) % 3 != variant:
			g.name += "x"
	return g

func run() -> void:
	var args := OS.get_cmdline_user_args()
	part = args[0]
	pass_name = args[1]
	out = args[2]
	CreatureParts.Exemplars.NEW_MOUTH = true   # the proof shows the exemplar mouth even while the game keeps the old one
	DirAccess.make_dir_recursive_absolute(out)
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
	if pass_name == "blender":
		var layout := []
		for id in (VALLEY_A if part == "A" else ["ojo", "pata", "fauces", "cuerno"]):
			part = id
			for variant in [-1, 0, 1, 2]:
				CreatureJoints.level = 0 if variant < 0 else 3
				layout.append(export_part(variant))
		var file := FileAccess.open(out.path_join("parts.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(layout))
		file.close()
		quit()
		return
	if pass_name == "before":
		CreatureJoints.level = 0
	for body in 3:
		await capture(body, -1)
	if pass_name == "before":
		await capture(0, 0)   # the old part framed like the variants of the sheet
	if pass_name == "after":
		for variant in 3:
			await capture(0, variant)
		for quality in ["low", "medium", "high"]:
			root.get_node("Game").settings.quality = quality
			await capture(0, -2)
	await process_frame
	quit()

func capture(body: int, variant: int) -> void:
	var animal := Creature.new()
	root.add_child(animal)
	var g := specimen(body, variant)
	if body == 0 and variant == -1:
		var file := FileAccess.open(out.path_join(part+".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(g))
		file.close()
	animal.build(g)
	animal.pose_legs_rest()
	var p: Dictionary = g.parts[2 if part == "pata" else (0 if part == "fauces" else -1)]
	var center: Vector3 = animal.anchor(p.t, p.ang).p + Vector3.UP * animal.ground_offset
	var node: Node3D
	if part == "pata":
		node = animal.legs[2].foot
		center = node.global_position + Vector3(0, .03, .075)
	else:
		for e in animal.parts:
			if e.type == part and e.side == 1:
				node = e.node
	if part == "fauces" and pass_name == "after":
		var jaw: Node3D = node.get_meta("jaw")
		var tooth: Node3D = jaw.get_node("Tooth0")
		var rest := tooth.global_position
		jaw.rotation.x = .42
		assert(tooth.global_position.distance_to(rest) > .001)
		assert(CreatureFit.measure(animal).summary.teeth_out == 0)
		jaw.rotation.x = 0
	var triangles := 0
	if part == "pata":
		var bottom := INF
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			for vertex in mi.get_meta("geo").pos:
				bottom = minf(bottom, (node.global_transform.affine_inverse() * mi.global_transform * vertex).y)
		if pass_name == "after":
			assert(absf(bottom) < .0001)
		print("sole minimum ", bottom)
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if part == "pata":
		var leg = animal.legs[2]
		for segment in [leg.upper, leg.lower, leg.hip_marker]:
			meshes.append_array(segment.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		triangles += mi.get_meta("geo").idx.size() / 3
	if pass_name == "after":
		assert(triangles > 0 and triangles <= (800 if CreatureParts.Exemplars.low_detail() else 2500))
	print(part, " ", body, " ", variant, " tris ", triangles, " draws ", meshes.size(), " center ", center)
	var span: float = {"ojo":.66, "pata":.36, "fauces":.42, "cuerno":1.22}.get(part, 1.0)
	if part == "cuerno":
		center.y += .31
	if part == "fauces":
		center.z += .05
	span *= [1.0, 1.3, 1.0][body] if part != "pata" else 1.0
	if OS.get_environment("PZOOM") != "":
		span *= float(OS.get_environment("PZOOM"))
	var angles := [Vector3.BACK, Vector3.RIGHT, Vector3(0, 1, .001), Vector3(.9, .48, 1), Vector3(.5, -1, 1)]
	if variant != -1:
		if part == "cuerno":
			center += Vector3(0, -.16, -.075)
			span = .61
		angles = [Vector3(.9, .48, 1)]
	if part in VALLEY_A:
		var scale: float = [1., 1.8, .68][body]
		if part == "tail_spike":
			center += Vector3(0, .04, -.16) * scale
			span = .49 * scale
			if variant == -1:
				angles.append(Vector3.FORWARD)
			angles[3 if variant == -1 else 0] = Vector3(.58, 1, -.9)
		else:
			span = {"pua":.75, "placa":1.19, "cresta":1.38}[part] if variant == -1 else .46
			center.y += span * .29
			if variant != -1:
				angles[0] = Vector3(1, .65, -.55)
	for i in angles.size():
		var distance := 3.2 if part in VALLEY_A and variant == -1 and i == 0 else span * 1.5
		if part == "ojo" and variant >= 0:
			distance = .2
			span = .165
			angles[i] = (node.get_node("eye/Gaze") if node.has_node("eye/Gaze") else node).global_basis.z
		camera.fov = rad_to_deg(2 * atan(span * .5 / distance))
		camera.position = center + angles[i].normalized() * distance
		camera.look_at(center)
		var file := "%s-%s-%d-%d" % [part, pass_name, body, i] if variant < 0 else "%s-v%d" % [part, variant]
		var frame: Image
		if DisplayServer.get_name() == "headless":
			frame = preload("res://creature/tools/part_cpu.gd").new().render(animal, camera)
		else:
			await RenderingServer.frame_post_draw
			frame = root.get_texture().get_image()
		if variant == -2:
			file = part + "-" + root.get_node("Game").settings.quality
		frame.save_jpg(out.path_join(file + ".jpg"), .96)
		if part == "ojo" and variant == 1:
			var lid: Node3D = node.get_meta("lid")
			if lid.has_meta("lid_segments"):
				lid.set_blend_shape_value(0, 1.0)
			else:
				lid.rotation.x = 1.2
			if DisplayServer.get_name() == "headless":
				frame = preload("res://creature/tools/part_cpu.gd").new().render(animal, camera)
			else:
				await RenderingServer.frame_post_draw
				frame = root.get_texture().get_image()
			frame.save_jpg(out.path_join("ojo-blink.jpg"), .96)
	animal.free()

## Blender inspection source. Keep every generated piece and its winding in part space.
func export_part(variant: int) -> Dictionary:
	var animal := Creature.new()
	root.add_child(animal)
	animal.build(specimen(0, variant))
	animal.pose_legs_rest()
	var node: Node3D
	if part == "pata":
		node = animal.legs[2].foot
	else:
		for e in animal.parts:
			if e.type == part and e.side == 1:
				node = e.node
	var pieces := []
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var geo: CreatureGeo = mi.get_meta("geo")
		var xf: Transform3D = node.global_transform.affine_inverse() * mi.global_transform
		if part == "ojo" and variant >= 0:
			xf = node.get_node("eye/Gaze").global_transform.affine_inverse() * mi.global_transform
		var m: Material = mi.material_override
		var color := Color(animal.genome.skin.cA)
		var tip := color
		var pupil := -1
		if m is StandardMaterial3D:
			color = m.albedo_color
			tip = color
		elif m.shader.resource_path.ends_with("keratin.gdshader"):
			color = m.get_shader_parameter("root_col")
			tip = m.get_shader_parameter("tip_col")
		elif m.shader.resource_path.ends_with("eye_iris.gdshader"):
			color = m.get_shader_parameter("col_in")
			tip = m.get_shader_parameter("col_out")
			pupil = int(m.get_shader_parameter("pupil_kind"))
		var verts := []
		for i in geo.pos.size():
			var v := xf * geo.pos[i]
			var uv := geo.uv[i] if not geo.uv.is_empty() else Vector2.ZERO
			verts.append([v.x, v.y, v.z, uv.x, uv.y])
		pieces.append({"name":str(node.get_path_to(mi)), "v":verts, "idx":Array(geo.idx),
			"base":[color.r, color.g, color.b], "tip":[tip.r, tip.g, tip.b], "pupil":pupil, "clear":m == animal.materials.cornea})
	animal.free()
	return {"id":part, "variant":variant, "pieces":pieces}
