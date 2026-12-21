extends SceneTree
## Review fixtures shared by the headless rules and the software GL sheets.
const IDS := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "merodeador", "hatchling",
	"starters/a_grazer", "starters/b_runner", "starters/c_sprawler", "starters/d_knuckle", "starters/e_first"]
const TYPES := ["ojo", "tallo", "eye_stalk"]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var shots := args[0] in ["shots", "cpu"]
	var stage := CreaturePreview.new(self, Vector2i(640, 480)) if shots else null
	var rows := []
	for tier in (["high"] if shots else ["high", "low"]):
		root.get_node("Game").settings.quality = tier
		for id in IDS:
			var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
			if id == "starters/e_first":
				doc.parts.append({"type": "ojo", "t": .90, "ang": 1.0, "size": .3})
			var c := Creature.new()
			(stage.world_root if shots else root).add_child(c)
			assert(c.load_genome(doc).ok)
			var eyes := c.parts.filter(func(p): return p.type in TYPES)
			assert(eyes.size() == 2)
			var e: Node3D = eyes[0].node
			if shots:
				var target := e.global_position + e.global_basis.z.normalized() * .015
				var radius: float = eyes[0].mount_radius
				if eyes[0].type != "ojo":
					var box := AABB(target, Vector3.ZERO)
					for m in e.find_children("*", "MeshInstance3D", true, false):
						box = box.merge(m.global_transform * m.mesh.get_aabb())
					target = box.get_center()
					radius = box.size.length() * .44
				for yaw in [0.0, .85, PI / 2]:
					stage.orbit(target, signf(target.x) * yaw, .015, radius * 12, 9)
					var image: Image
					if args[0] == "cpu":
						image = preload("res://creature/tools/part_cpu.gd").new().render(c, stage.camera, 400, 300)
					else:
						image = await stage.capture(self, 4)
					image.save_jpg("%s/%s-%d.jpg" % [args[1], id.get_file(), roundi(yaw * 100)], .96)
			else:
				var row := {"id": id, "tier": tier, "tris": 0}
				for m in e.find_children("*", "MeshInstance3D", true, false):
					row.tris += m.mesh.get_faces().size() / 3
				measure(c, eyes, row)
				var opposite := {}
				measure(c, [eyes[1], eyes[0]], opposite)
				for key in ["front", "side", "clearance"]:
					if row.has(key):
						row[key] = minf(row[key], opposite[key])
				if row.has("leaks"):
					row.leaks = maxi(row.leaks, opposite.leaks)
				row.clean = row.clean and opposite.clean
				if row.get("kind") != opposite.get("kind"):
					row.kind = "mismatch"
				print(JSON.stringify(row))
				preload("res://creature/draw_merge.gd").merge(c)
				row.draws = draws(c)
				rows.append(row)
			c.free()
	if not shots:
		FileAccess.open(args[1], FileAccess.WRITE).store_string(JSON.stringify(rows, "  "))
	quit()

func draws(c: Creature) -> int:
	var count := 0
	for m in c.find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.visible:
			count += m.mesh.get_surface_count()
	return count

func surface(faces: PackedVector3Array) -> TriangleMesh:
	var result := TriangleMesh.new()
	result.create_from_faces(faces)
	return result

## Orthographic visible globe samples as a share of the projected disc,
## counting the nearest triangle of the entire animal (including its lids).
func visible_share(ball: TriangleMesh, other: TriangleMesh, axis: Vector3) -> float:
	var visible := 0
	var total := 0
	for x in range(-10, 11):
		for y in range(-10, 11):
			var start := axis * 100 + Vector3.UP * y * .1 + axis.cross(Vector3.UP) * x * .1
			var hit := ball.intersect_ray(start, -axis)
			if hit.is_empty():
				continue
			total += 1
			var block := other.intersect_ray(start, -axis)
			if block.is_empty() or axis.dot(hit.position - block.position) > 0:
				visible += 1
	return float(visible) / maxi(1, total)

## Distance to closest point of a triangle in globe radii.
func clearance(faces: PackedVector3Array) -> float:
	var best := 100.0
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var n := (b - a).cross(c - a).normalized()
		var q := n * n.dot(a)
		if (b - a).cross(q - a).dot(n) > 0 and (c - b).cross(q - b).dot(n) > 0 and (a - c).cross(q - c).dot(n) > 0:
			best = minf(best, q.length())
		for j in 3:
			best = minf(best, Geometry3D.get_closest_point_to_segment(Vector3.ZERO, faces[i + j], faces[i + (j + 1) % 3]).length())
	return best

func measure(c: Creature, eyes: Array, row: Dictionary) -> void:
	var e: Node3D = eyes[0].node
	var globe := e.find_child("Globe", true, false) as MeshInstance3D
	var iris: MeshInstance3D
	row.clean = true
	for m in e.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = m.material_override
		if mat == c.materials.eye_white:
			globe = m
		if mat is StandardMaterial3D:
			if mat.emission_enabled or mat.albedo_color == Color.WHITE:
				row.clean = false
		elif mat.shader.resource_path.ends_with("eye_iris.gdshader"):
			iris = m
			if "EMISSION" in mat.shader.code or mat.get_shader_parameter("col_in") == Color.WHITE:
				row.clean = false
	if not globe or not iris:
		return
	var radius := float(globe.get_meta("eye_radius", globe.mesh.get_aabb().size.x * .5))
	var r := radius * globe.global_basis.x.length()
	var centre := globe.global_position
	var meshes := e.find_children("*", "MeshInstance3D", true, false)
	var mirror: Node3D = eyes[1].node.find_children("*", "MeshInstance3D", true, false)[meshes.find(globe)]
	row.symmetry = (centre * Vector3(-1, 1, 1)).distance_to(mirror.global_position) / r
	var mat: ShaderMaterial = iris.material_override
	row.kind = ["round", "slit", "bar", "w"][int(mat.get_shader_parameter("pupil_kind"))]
	var axes = mat.get_shader_parameter("pupil_axes")
	if axes != null:
		row.pupil = maxf(axes.x, axes.y)
		var data := globe.mesh.surface_get_arrays(0)
		var sample: int = data[Mesh.ARRAY_VERTEX].size() / 3
		var pt: Vector3 = data[Mesh.ARRAY_VERTEX][sample]
		var uv: Vector2 = data[Mesh.ARRAY_TEX_UV][sample]
		row.iris = Vector2(pt.x, pt.y).length() / uv.length() / radius
	else:
		row.iris = iris.mesh.get_aabb().size.x / (2 * radius)
		# Legacy shader at its default dilation .5, long axis.
		row.pupil = .36 * .775 if row.kind=="round" else .70 * .775 + .08
		var socket := e.find_child("Socket", true, false) as MeshInstance3D
		if socket:
			# The centred ellipsoid has equal depth above and below.
			var box := socket.mesh.get_aabb()
			row.brow = absf(box.get_center().y) / radius
			row.sink = box.end.z / radius
		var lids := PackedVector3Array()
		for m in meshes:
			if m.name in ["lid", "lid_low"]:
				lids.append_array((globe.global_transform.affine_inverse() * m.global_transform) * m.mesh.get_faces())
		if not lids.is_empty():
			var caps := surface(lids)
			var covered := 0
			for i in 100:
				var y := (i + .5) * .02 - 1
				var hit := caps.intersect_ray(Vector3(0, y, 2) * radius, Vector3.FORWARD)
				if not hit.is_empty() and hit.position.z > radius * sqrt(1 - y * y):
					covered += 1
			row.cover = covered * .01
	var lid := e.find_child("Lids", true, false) as MeshInstance3D
	if lid and lid.has_meta("lid_segments"):
		var n := int(lid.get_meta("lid_segments"))
		var pos: PackedVector3Array = lid.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var upper := n / 4
		row.cover = 1.0 - (pos[n + upper].y - pos[n + 3 * upper].y) / (2 * radius)
		row.brow = (pos[4 * n + upper].z - pos[4 * n + 3 * upper].z) / radius
		row.sink = (pos[4 * n].z + pos[4 * n + n / 2].z) * .5 / radius
		if not lid.material_override.shader.resource_path.ends_with("eye_lid.gdshader"):
			row.clean = false
		var poses := lid.mesh.surface_get_blend_shape_arrays(0)
		var blink: PackedVector3Array = poses[0][Mesh.ARRAY_VERTEX]
		row.seam = blink[n + upper].distance_to(blink[n + 3 * upper]) / radius
		var wide: PackedVector3Array = poses[1][Mesh.ARRAY_VERTEX]
		row.alert = (wide[n + upper].y - wide[n + 3 * upper].y) / (2 * radius)
		# Sample the centre of the aperture through the closed mesh.
		var faces := PackedVector3Array()
		for i in lid.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
			faces.append(blink[i] / radius)
		var closed := surface(faces)
		var uncovered := 0
		for x in range(-8, 9):
			for y in range(-4, 5):
				var start := Vector3(x * .1, y * .1, 2)
				var hit := closed.intersect_ray(start, Vector3.FORWARD)
				var z := sqrt(1.0 - start.x * start.x - start.y * start.y)
				if hit.is_empty() or hit.position.z < z + .075 * smoothstep(.52, 1, z) - .01:
					uncovered += 1
		row.leaks = uncovered
	var xf := Transform3D(Basis.IDENTITY, -centre).scaled(Vector3.ONE / r)
	var ball := surface((xf * globe.global_transform) * globe.mesh.get_faces())
	var other := PackedVector3Array()
	var obstacles := {}
	for p in c.parts:
		if p.type in ["cuerno", "asta", "oreja", "fauces"]:
			for m in p.node.find_children("*", "MeshInstance3D", true, false):
				obstacles[m] = p.type
	row.clearance = 100.0
	for m in c.find_children("*", "MeshInstance3D", true, false):
		if m == globe or m.mesh == null or not m.visible or m.material_override == c.materials.cornea or m == iris:
			continue
		var faces: PackedVector3Array = (xf * m.global_transform) * m.mesh.get_faces()
		other.append_array(faces)
		if m == c.body_mesh and c._weld_half > 0:
			faces = faces.slice((Creature.NS - 1) * Creature.RN * 6)
		elif not obstacles.has(m):
			continue
		var d := clearance(faces)
		if d < row.clearance:
			row.clearance = d
			row.nearest = obstacles.get(m, "weld")
	var scene := surface(other)
	row.front = visible_share(ball, scene, Vector3.BACK)
	row.side = visible_share(ball, scene, Vector3.RIGHT * signf(centre.x))
