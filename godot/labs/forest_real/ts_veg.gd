class_name TSVeg
extends FRVeg
## Reuses every A scatter buffer, chunk, visibility range and LOD distance.
var style := 0
var replacements := {}
var styled_materials: Array[ShaderMaterial] = []
var tree_materials: Array[ShaderMaterial] = []
var grass_b := false
var grass_original := {}

func _make_tree_meshes() -> void:
	super._make_tree_meshes()
	for species in ["conifer", "broadleaf"]:
		var pine: bool = species == "conifer"
		var ts: Dictionary = _tree_meshes[species]
		for lod in ["hi", "mid", "far"]:
			var originals: Array = [ts[lod]] if lod == "far" else ts[lod]
			for k in originals.size():
				var old: Mesh = originals[k]
				var detail := 0 if lod == "far" else (2 if lod == "hi" else 1)
				var mesh := TSMeshes.tree((200 if pine else 100) + k, detail, pine)
				var mat := ShaderMaterial.new()
				mat.shader = load("res://shaders/ts_foliage.gdshader")
				mat.set_shader_parameter("leaf_tex", TSMeshes.far_texture(pine) if detail == 0 else TSMeshes.texture(pine))
				mat.set_shader_parameter("pine", pine)
				mat.set_shader_parameter("bark_normal", load("res://assets/pbr/bark_%s_nr.webp" % ("pine" if pine else "broad")))
				mat.set_shader_parameter("bark_tex", load("res://assets/pbr/bark_%s_ah.webp" % ("pine" if pine else "broad")))
				for param in ["lod_in_start", "lod_in_end", "lod_out_start", "lod_out_end"]:
					mat.set_shader_parameter(param, old.surface_get_material(0).get_shader_parameter(param))
				mesh.surface_set_material(0, mat)
				styled_materials.append(mat)
				tree_materials.append(mat)
				replacements[old] = mesh
				print("TS_MESH %s %s %d A=%d B=%d" % [species,lod,k,old.surface_get_array_index_len(0)/3,mesh.surface_get_array_index_len(0)/3])

func _mmi(mesh: Mesh, buf: PackedFloat32Array, aabb: AABB, shadows: bool, vis_begin: float, vis_end: float, gi: bool = false) -> MultiMeshInstance3D:
	var mi := super._mmi(mesh, buf, aabb, shadows, vis_begin, vis_end, gi)
	if replacements.has(mesh):
		mi.set_meta("ts_original",mesh)
		if style > 0: mi.multimesh.mesh = replacements[mesh]
	return mi

func set_style(value: int) -> void:
	style = value
	for mat in styled_materials: mat.set_shader_parameter("natural",style == 2)
	for mat in tree_materials: mat.set_shader_parameter("thin",1.0 if style > 0 else 0.0)
	for holder in get_children():
		_swap(holder)
		for mi in holder.get_children(): _swap(mi)

func _swap(mi: Node) -> void:
	if mi.has_meta("ts_original"):
		var old: Mesh = mi.get_meta("ts_original")
		mi.multimesh.mesh = old if style == 0 else replacements[old]

func set_grass(value: bool) -> void:
	grass_b = value
	_set_clutter(value)
	_set_flowers(value)
	for key in ["g_hi", "g_mid", "g_edge", "g_cards", "g_seed"]:
		if not _mat_cache.has(key): continue
		var mat: ShaderMaterial = _mat_cache[key]
		if not grass_original.has(key): grass_original[key] = mat.shader
		if value and _grass_shader == null: _grass_shader = load("res://shaders/ts_grass.gdshader")
		mat.shader = _grass_shader if value else grass_original[key]
		if value:
			# the painted shader ignores the base/tip colours (they come from the carpet); heads keep their own
			mat.set_shader_parameter("head_color", Color(0.78, 0.72, 0.38))

var _grass_shader: Shader
var _clutter_alt := {}
var _flower_shader: Shader
var _flower_original := {}

## B: flowers sparse and small (3-5 %), not a purple band.
func _set_flowers(value: bool) -> void:
	if _flower_shader == null: _flower_shader = load("res://shaders/ts_flower.gdshader")
	for key in ["fireweed", "daisy"]:
		if not _mat_cache.has(key): continue
		var mat: ShaderMaterial = _mat_cache[key]
		if not _flower_original.has(key): _flower_original[key] = mat.shader
		mat.shader = _flower_shader if value else _flower_original[key]


## Painted carpet: pebbles, sticks and cones are PBR props that read as black specks on it, so B hides that layer.
func _set_clutter(hidden: bool) -> void:
	for L in _layers:
		if L["name"] != "clutter": continue
		if not _clutter_alt.has("v"): _clutter_alt["v"] = L["max_alt"]
		L["max_alt"] = -1.0 if hidden else _clutter_alt["v"]

func _make_layers() -> void:
	super._make_layers()
	# Preserve the round-2 shrub placements and scales; ferns stay as A.
	for layer in _layers:
		if layer["mode"] != "under": continue
		for k in 5:
			var old: Mesh = layer["meshes"][k]
			var mesh := TSMeshes.tree(800+k,1,false,true)
			var arr := mesh.surface_get_arrays(0)
			var ab := old.get_aabb()
			var bb := mesh.get_aabb()
			var scale_ := ab.size / bb.size
			var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in vertices.size():
				vertices[i] = (vertices[i]-Vector3(0,bb.position.y,0))*scale_ + Vector3(0,ab.position.y,0)
				normals[i] = (normals[i]/scale_).normalized()
			arr[Mesh.ARRAY_VERTEX] = vertices
			arr[Mesh.ARRAY_NORMAL] = normals
			var fitted := ArrayMesh.new()
			fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			var mat := styled_materials[styled_materials.size()-1].duplicate() as ShaderMaterial
			mat.set_shader_parameter("lod_in_start",2.5)
			mat.set_shader_parameter("lod_in_end",4.5)
			mat.set_shader_parameter("lod_out_start",100000.0)
			mat.set_shader_parameter("lod_out_end",100001.0)
			mat.set_shader_parameter("leaf_tex",TSMeshes.texture(false))
			fitted.surface_set_material(0,mat)
			styled_materials.append(mat)
			replacements[old] = fitted
	_painted_extras()

## B/C only: no photo-textured ferns, rocks, logs or stumps. Ferns vanish, props get a painted three-value material.
func _painted_extras() -> void:
	var empty := ArrayMesh.new()
	var rock_shader: Shader = load("res://shaders/ts_rock.gdshader")
	for layer in _layers:
		if layer["mode"] == "under":
			for k in range(5, layer["meshes"].size()):
				replacements[layer["meshes"][k]] = empty
		elif layer["mode"] == "props":
			for k in layer["meshes"].size():
				var old: Mesh = layer["meshes"][k]
				var dup: ArrayMesh = old.duplicate()
				var mat := ShaderMaterial.new()
				mat.shader = rock_shader
				mat.set_shader_parameter("wood", k >= 6)
				dup.surface_set_material(0, mat)
				replacements[old] = dup
