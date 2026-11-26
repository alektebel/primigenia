extends SceneTree
## Decimates the Poly Haven (CC0) glTF models into small ArrayMesh .res files for the repo, using Godot's meshoptimizer LOD generator.
## usage: godot --headless --path godot/labs/forest_real --script res://tools/bake_models.gd -- <cache dir from tools/forest_real/fetch_models.py>
## Output: res://assets/models/<model>_<node>_<lod>.res (one surface per source surface, same order) and the 1k jpg textures.

# model -> {lod name: target triangles of the biggest surface}
# fir_sapling was tried and dropped: its needles are thousands of tiny disconnected islands, meshopt removes them first and leaves a bare skeleton.
const SPECS := {
	"shrub_03": {"hi": 0},
	"fern_02": {"hi": 0},
	"shrub_04": {"hi": 2600},
	# round 2 ground props
	"dead_tree_trunk_02": {"hi": 3500},
	"tree_stump_01": {"hi": 2500},
	"rock_moss_set_01": {"hi": 1800},
	"dry_branches_medium_01": {"hi": 1500},
}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var cache := args[0]
	for model in SPECS:
		_bake(cache, model, SPECS[model])
	quit()

func _bake(cache: String, model: String, lods: Dictionary) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file("%s/%s/%s_1k.gltf" % [cache, model, model], st)
	if err != OK:
		push_error("cannot load " + model)
		return
	var root_node := doc.generate_scene(st)
	DirAccess.make_dir_recursive_absolute("res://assets/models/" + model)
	for f in DirAccess.get_files_at("%s/%s/textures" % [cache, model]):
		DirAccess.copy_absolute("%s/%s/textures/%s" % [cache, model, f], "res://assets/models/%s/%s" % [model, f])
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		var xf: Transform3D = mi.global_transform
		var mesh: Mesh = mi.mesh
		for lod_name in lods:
			var target: int = lods[lod_name]
			var out := ArrayMesh.new()
			var info := ""
			for s in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				var tris := idx.size() / 3
				var use_idx := idx
				if target > 0 and tris > target:
					var im := ImporterMesh.new()
					im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
					im.generate_lods(25.0, 60.0, [])
					var best := idx
					for l in im.get_surface_lod_count(0):
						var li := im.get_surface_lod_indices(0, l)
						best = li
						if li.size() / 3 <= target:
							break
					use_idx = best
				# compact the vertex set to what the index buffer uses
				var remap := {}
				var nv := PackedVector3Array()
				var nn := PackedVector3Array()
				var nuv := PackedVector2Array()
				var ni := PackedInt32Array()
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
				for i in use_idx:
					if not remap.has(i):
						remap[i] = nv.size()
						nv.append(xf * verts[i])
						nn.append((xf.basis * norms[i]).normalized())
						nuv.append(uvs[i])
					ni.append(remap[i])
				var sta := SurfaceTool.new()
				sta.begin(Mesh.PRIMITIVE_TRIANGLES)
				for k in nv.size():
					sta.set_normal(nn[k])
					sta.set_uv(nuv[k])
					sta.add_vertex(nv[k])
				for i in ni:
					sta.add_index(i)
				sta.generate_tangents()
				sta.commit(out)
				info += " surf%d %d->%d tris;" % [s, tris, ni.size() / 3]
			var path := "res://assets/models/%s_%s_%s.res" % [model, n.name, lod_name]
			ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
			var mat_names := ""
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s)
				mat_names += (m.resource_name if m else "none") + ","
			print("baked ", path, info, " aabb ", out.get_aabb(), " mats ", mat_names)
