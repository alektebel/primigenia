extends SceneTree
## Eye guard: per creature and tier, the geometry hash of the body, of every non-eye part, of the eyes; the material hash of the eyes;
## triangles; draw calls (mesh surfaces after the game's draw merge). Run on two trees and compare.
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/tools/eye_guard.gd -- <out.json> [new_mouth 0|1]
const Exemplars := preload("res://creature/exemplars.gd")
const IDS := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "merodeador", "hatchling",
	"starters/a_grazer", "starters/b_runner", "starters/c_sprawler", "starters/d_knuckle", "starters/e_first"]
const EYES := ["ojo", "tallo", "eye_stalk"]

func _initialize() -> void:
	_run.call_deferred()

func _geo_hash(m: Mesh) -> int:
	var h := 17
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			if a[k] != null:
				h = hash([h, a[k]])
	return h

func _mat_hash(mi: MeshInstance3D) -> int:
	var m: Material = mi.material_override
	if m == null and mi.mesh and mi.mesh.get_surface_count() > 0:
		m = mi.mesh.surface_get_material(0)
	if m == null:
		return 0
	var h := hash(m.get_class())
	if m is ShaderMaterial:
		h = hash([h, m.shader.code])
		for p in m.shader.get_shader_uniform_list():
			h = hash([h, str(p.name), str(m.get_shader_parameter(p.name))])
	elif m is StandardMaterial3D:
		h = hash([h, m.albedo_color, m.roughness, m.metallic, m.emission_enabled])
	return h

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Exemplars.NEW_MOUTH = args.size() > 1 and args[1] == "1"
	var rows := []
	for tier in ["high", "low"]:
		root.get_node("Game").settings.quality = tier
		for id in IDS:
			var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
			if id == "starters/e_first":   # ships without eyes: the review pair, as in eye_review.gd
				doc.parts.append({"type": "ojo", "t": .90, "ang": 1.0, "size": .3})
			var c := Creature.new()
			root.add_child(c)
			assert(c.load_genome(doc).ok)
			var centres := []
			for p in c.parts:
				if str(p.type) in EYES:
					var globe: MeshInstance3D = null
					for m in (p.node as Node3D).find_children("*", "MeshInstance3D", true, false):
						if m.mesh == null:
							continue
						if m.name == "Globe" or m.material_override == c.materials.eye_white:
							globe = m
							break
					if globe == null:   # the old eye_stalk is a glb: its eyeball is the mesh with the iris shader
						for m in (p.node as Node3D).find_children("*", "MeshInstance3D", true, false):
							if m.mesh != null and m.material_override is ShaderMaterial and m.material_override.shader.resource_path.ends_with("eye_iris.gdshader"):
								globe = m
								break
					if globe != null:
						var box: AABB = globe.mesh.get_aabb()
						var ctr: Vector3 = globe.global_transform * box.get_center()
						var rad: float = minf(box.size.x, box.size.y) * .5 * globe.global_basis.x.length()
						var ex: Vector3 = preload("res://creature/part_proportions.gd").extents(p.node)
						var d: float = float(p.mount_radius) * 2.0
						centres.append({"type": str(p.type), "c": [ctr.x, ctr.y, ctr.z], "r": rad, "wid": maxf(ex.x, ex.y) / d, "globe_d": rad * 2.0 / d})
			var eye_meshes := {}
			for p in c.parts:
				if str(p.type) in EYES:
					for m in (p.node as Node3D).find_children("*", "MeshInstance3D", true, false):
						eye_meshes[m] = true
			var row := {"id": id, "tier": tier, "body": 0, "parts": 0, "eye_geo": 0, "eye_mat": 0, "tris": 0, "eye_tris": 0, "meshes": 0, "eye_meshes": eye_meshes.size()}
			for m in c.find_children("*", "MeshInstance3D", true, false):
				if m.mesh == null:
					continue
				var tris: int = m.mesh.get_faces().size() / 3
				row.tris += tris
				row.meshes += 1
				if eye_meshes.has(m):
					row.eye_tris += tris
					row.eye_geo = hash([row.eye_geo, _geo_hash(m.mesh)])
					row.eye_mat = hash([row.eye_mat, _mat_hash(m)])
				elif m == c.body_mesh:
					row.body = _geo_hash(m.mesh)
				else:
					row.parts = hash([row.parts, _geo_hash(m.mesh)])
			preload("res://creature/draw_merge.gd").merge(c)
			var draws := 0
			for m in c.find_children("*", "MeshInstance3D", true, false):
				if m.mesh and m.visible:
					draws += m.mesh.get_surface_count()
			row.draws = draws
			row.centres = centres
			rows.append(row)
			c.free()
	FileAccess.open(args[0], FileAccess.WRITE).store_string(JSON.stringify(rows, "  "))
	quit()
