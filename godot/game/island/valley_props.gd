extends Node3D
# FL6a grey-box stand-ins. No colliders, entity ids, ticking or gameplay state.
const Landmarks := preload("res://game/island/greybox_landmarks.gd")
const Grounding := preload("res://game/island/grounding.gd")
const Generator := preload("res://game/island/flora_mesh.gd")
var marks := {}
var guard: MeshInstance3D

func build(data, grey: bool = true) -> void:
	marks = Landmarks.read().marks
	var colour := Color("777777") if grey else Color("796d60")
	var gen := Generator.new()
	gen.begin(0)
	# Reuse the existing prop mesher's lumps and rods as a 5m quadruped silhouette.
	gen.lump(Vector3(0, 3.2, 0), Vector3(1.9, 1.3, 2.4), colour, 12)
	gen.lump(Vector3(0, 4.35, 1.8), Vector3(0.85, 0.65, 1.0), colour, 12)
	for x in [-1.1, 1.1]:
		for z in [-1.4, 1.4]:
			gen.rod(Vector3(x, 0, z), Vector3(x, 3.2, z), 0.4, 0.5, colour, 8)
	guard = _place("PassGuardSilhouette", gen.finish(), marks["Pass guard"], data)
	var sink: Vector2 = marks.Sinkhole
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 64:
		var a := k * TAU / 64.0
		var b := (k + 1) * TAU / 64.0
		for p in [sink, sink + Vector2(sin(a), cos(a)) * 3.5, sink + Vector2(sin(b), cos(b)) * 3.5]:
			st.set_color(Color("151515"))
			st.add_vertex(Vector3(p.x, data.visual_ground(p.x, p.y) + 0.04, p.y))
	st.generate_normals()
	var hollow := MeshInstance3D.new()
	hollow.name = "SinkholeHollow"
	hollow.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hollow.material_override = mat
	add_child(hollow)
	gen = Generator.new()
	gen.begin(0)
	for k in 24:
		var a := k * TAU / 24.0
		var p := sink + Vector2(sin(a), cos(a)) * 3.5
		gen.lump(Vector3(p.x, data.visual_ground(p.x, p.y) + 0.12, p.y), Vector3(0.5, 0.22, 0.5), colour.darkened(0.25), 6)
	_place("SinkholeRim", gen.finish(), Vector2.ZERO, data, false)
	for k in 8:
		gen = Generator.new()
		gen.begin(0)
		gen.lump(Vector3(0, -0.18, 0), Vector3(0.6, 1.05, 0.55), colour, 8)
		_place("LedgeBoulder%d" % k, gen.finish(), marks["Ledge lip"] + Vector2(1.4 + (k % 3) * 1.2, (k / 3 - 1) * 1.2), data)

func _place(label: String, mesh: ArrayMesh, p: Vector2, data, ground: bool = true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = Vector3(p.x, data.visual_ground(p.x, p.y) if ground else 0.0, p.y)
	if ground:
		node.position.y -= maxf(Grounding.gaps(data, node.transform, Grounding.base_of(mesh)).y - 0.8 * Grounding.HANG, 0.0)
	add_child(node)
	return node

# FL1 requires a visible food patch <=30m from home. Terrain shaping can move
# natural flora beyond it (FL6a seed 7: 37.89m). Keep existing nearby patches;
# otherwise author one existing Sweet Straw prop at 20m. Starting values: FL1
# food e2e and FL6a dry-ground check. This does not create a FL4 food pickup.
static func add_home_forage(records: Array, data, nest: Vector2) -> void:
	for item in records:
		if item.id == "paja_dulce" and Vector2(item.p.x, item.p.z).distance_to(nest) <= 30.0:
			return
	var p := nest + Vector2(20.0, 0.0)
	records.append({"id": "paja_dulce", "p": Vector3(p.x, data.visual_ground(p.x, p.y), p.y),
		"height": 0.8, "yaw": 0.0, "variant": 0, "up": data.normal(p.x, p.y)})
