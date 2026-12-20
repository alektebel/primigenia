extends "res://creature/tools/part_proof.gd"
## PART-2 B. Same arguments and export schema as the exemplar inspection.
const IDS := ["romo", "jaw_nipper", "tail_hammer", "leg_sprinter"]

func specimen(body: int, variant: int) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	for node in g.nodes:
		node.r *= [1.0, 1.8, .68][body]
		node.z *= [1.0, 1.0, 1.45][body]
	var p := DB.new().defaults(part)
	if part in ["romo", "jaw_nipper"]:
		g.parts[0] = p
	elif part == "leg_sprinter":
		g.parts[2] = p
	else:
		g.parts.append(p)
	if variant >= 0:
		while (hash(g.name) & 0x7fffffff) % 3 != variant:
			g.name += "x"
	return g

func run() -> void:
	var args := OS.get_cmdline_user_args()
	part = args[0]
	pass_name = args[1]
	out = args[2]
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
		for id in IDS:
			part = id
			for variant in [-1, 0, 1, 2]:
				CreatureJoints.level = 0 if variant < 0 else 3
				layout.append(export_part(variant))
		var file := FileAccess.open(out.path_join("parts.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(layout))
		file.close()
		quit()
		return
	if pass_name in ["before", "wide-before"]:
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
	var node := target(animal)
	var center := node.global_position
	var span := .53
	match part:
		"leg_sprinter":
			center = center.lerp(animal.legs[2].hip_marker.global_position, .5)
			span = .89
		"tail_hammer":
			center.z -= .145 * [1.0, 1.8, .68][body]
			span = .48
		_:
			center += node.global_basis.z * .065
	var triangles := 0
	if part == "leg_sprinter":
		var bottom := INF
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			for vertex in mi.get_meta("geo").pos:
				var y: float = (node.global_transform.affine_inverse() * mi.global_transform * vertex).y
				if y < -.0001:
					print("below the sole: ", mi.name, " ", y)
				bottom = minf(bottom, y)
		print("sole minimum ", bottom)
		if pass_name == "after":
			assert(absf(bottom) < .0001)
	var meshes := pieces_of(animal, node)
	for mi in meshes:
		triangles += mi.get_meta("geo").idx.size() / 3
	print(part, " ", body, " ", variant, " tris ", triangles, " draws ", meshes.size(), " center ", center)
	if pass_name == "after":
		assert(triangles > 0 and triangles <= (800 if CreatureParts.Exemplars.low_detail() else 2500))
	if pass_name.begins_with("wide-"):
		span = 1.65 if part == "romo" else 2.6
		center += node.global_basis.z * .16
	elif part != "leg_sprinter":
		span *= [1.0, 1.65, .85][body]
	var front := -1.0 if part == "tail_hammer" else 1.0
	var angles := [Vector3.BACK, Vector3.RIGHT, Vector3(0, 1, .001), Vector3(.9, .48, 1), Vector3(.5, -1, 1)]
	if variant != -1:
		angles = [Vector3(.9, .7, 1)]
		if part == "leg_sprinter":
			center = node.global_position + Vector3(0,.045,.065)
			span = .27
		else:
			span *= .79
	for i in angles.size():
		var distance := span * 1.5
		angles[i].z *= front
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
	animal.free()

func target(animal: Creature) -> Node3D:
	if part == "leg_sprinter":
		return animal.legs[2].foot
	for e in animal.parts:
		if e.type == part and e.side == 1:
			return e.node
	return null

func pieces_of(animal: Creature, node: Node3D) -> Array:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if part == "leg_sprinter":
		var leg = animal.legs[2]
		for segment in [leg.upper, leg.lower, leg.hip_marker]:
			meshes.append_array(segment.find_children("*", "MeshInstance3D", true, false))
	return meshes

func export_part(variant: int) -> Dictionary:
	var animal := Creature.new()
	root.add_child(animal)
	animal.build(specimen(0, variant))
	animal.pose_legs_rest()
	var node := target(animal)
	var pieces := []
	for mi in pieces_of(animal, node):
		var geo: CreatureGeo = mi.get_meta("geo")
		var xf: Transform3D = node.global_transform.affine_inverse() * mi.global_transform
		var m: Material = mi.material_override
		var color := Color(animal.genome.skin.cA)
		var tip := color

		if m is StandardMaterial3D:
			color = m.albedo_color
			tip = color
		elif m.shader.resource_path.ends_with("keratin.gdshader"):
			color = m.get_shader_parameter("root_col")
			tip = m.get_shader_parameter("tip_col")
		var verts := []
		for i in geo.pos.size():
			var v := xf * geo.pos[i]
			var uv := geo.uv[i] if not geo.uv.is_empty() else Vector2.ZERO
			verts.append([v.x, v.y, v.z, uv.x, uv.y])
		pieces.append({"name":str(node.get_path_to(mi)), "v":verts, "idx":Array(geo.idx),
			"base":[color.r, color.g, color.b], "tip":[tip.r, tip.g, tip.b], "pupil":-1, "clear":false})
	animal.free()
	return {"id":part, "variant":variant, "pieces":pieces}
