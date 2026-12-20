extends SceneTree
## Exports the game's generated species bodies (rest pose) for the Blender review file (tools/blender-mcp/parts_all.py).
## godot --headless --path godot --script res://creature/tools/species_export.gd -- <out.json> <before|after>
## Body vertices come from the skinned ArrayMesh in rest pose; parts and legs from each MeshInstance3D's CreatureGeo.
const SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0, "acechalunas": .8, "babosa": .85, "brujula": .6, "corona": .55, "hatchling": 1.0, "merodeador": 1.0}
const K := .5   # metres to Blender units

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var tag := a[1]
	var items := []
	var x := 0.0
	for id in SCALE:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(g)
		c.scale = Vector3.ONE * float(SCALE[id])
		c.pose_legs_rest()
		var box: AABB = c.rest_aabb()
		var width := box.size.z * float(SCALE[id])
		var pieces := []
		var skin := Color(c.genome.skin.cA)
		var inv := c.global_transform.affine_inverse()
		var arrays := c.body_mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var bv := []
		for v in verts:
			var w: Vector3 = c.global_transform * (c.body_mesh.global_transform * v) * K
			bv.append([w.x, w.y, w.z, 0, 0])
		pieces.append({"name": "Body", "v": bv, "idx": Array(idx), "base": [skin.r, skin.g, skin.b], "tip": [skin.r, skin.g, skin.b], "pupil": -1, "clear": false})
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			if mi == c.body_mesh or not mi.has_meta("geo"):
				continue
			var geo: CreatureGeo = mi.get_meta("geo")
			var m: Material = mi.material_override
			var col := skin
			var tip := skin
			if m is StandardMaterial3D:
				col = m.albedo_color
				tip = col
			elif m is ShaderMaterial and m.shader.resource_path.ends_with("keratin.gdshader"):
				col = m.get_shader_parameter("root_col")
				tip = m.get_shader_parameter("tip_col")
			elif m is ShaderMaterial and m.shader.resource_path.contains("iris"):
				col = Color(.5, .45, .2)
				tip = col
			var pv := []
			for i in geo.pos.size():
				var w: Vector3 = mi.global_transform * geo.pos[i] * K
				pv.append([w.x, w.y, w.z, 0, 0])
			pieces.append({"name": str(c.get_path_to(mi)), "v": pv, "idx": Array(geo.idx), "base": [col.r, col.g, col.b], "tip": [tip.r, tip.g, tip.b], "pupil": -1, "clear": false})
		# Centre on the ground at x, side by side.
		for p in pieces:
			for v in p.v:
				v[0] += 0.0
		items.append({"id": id, "pass": tag, "x": x + width * K * .5, "pieces": pieces})
		x += width * K + .6
		c.free()
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(items))
	f.close()
	quit()
