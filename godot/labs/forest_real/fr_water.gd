class_name FRWaterBuild
extends Node3D
## Water of the lab: a bank-to-bank surface mesh built from the water map written by tools/forest_real/terrain_gen.c (stream band + pond),
## the maps as textures (surface level, bed height, flow, rock foam ring) and the shader in shaders/fr_water.gdshader.

const CHUNK := 128
var data: FRData
var material: ShaderMaterial
var stats := {"water_tris": 0, "water_chunks": 0}

func build(d: FRData) -> void:
	data = d
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/fr_water.gdshader")
	material.set_shader_parameter("level_tex", ImageTexture.create_from_image(d.level_image()))
	material.set_shader_parameter("bed_tex", ImageTexture.create_from_image(d.bed_image()))
	material.set_shader_parameter("flow_tex", ImageTexture.create_from_image(d.flow_image()))
	material.set_shader_parameter("rockfoam_tex", ImageTexture.create_from_image(_rock_foam_image()))
	material.set_shader_parameter("ripple_tex", _noise_tex(1.0, 6.0, true))
	material.set_shader_parameter("foam_tex", _noise_tex(0.045, 1.0, false))
	material.set_shader_parameter("gl_compat", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	material.set_shader_parameter("use_ssr", OS.get_environment("FR_SSR") != "0")
	_build_meshes()

## tiling noise: as a normal map (ripples) or as a grey foam texture
func _noise_tex(freq: float, bump: float, normal: bool) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = 31 if normal else 8
	n.frequency = 0.02 * freq if normal else 0.03
	n.fractal_octaves = 4 if normal else 5
	var img := n.get_seamless_image(256, 256, false, false, 0.2)
	if normal:
		img.bump_map_to_normal_map(bump)
	else:
		img.convert(Image.FORMAT_L8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## 0.5 m cells over the whole map: 1 at a rock's edge fading to 0 over 0.45 m
func _rock_foam_image() -> Image:
	var res := 2050
	var buf := PackedByteArray()
	buf.resize(res * res)
	for r in data.stream_rocks:
		var rr: float = r.z * 0.9
		var reach := rr + 0.5
		var cx := (r.x + FRData.HALF) * 2.0
		var cz := (r.y + FRData.HALF) * 2.0
		var ext := int(reach * 2.0) + 1
		for j in range(int(cz) - ext, int(cz) + ext + 1):
			for i in range(int(cx) - ext, int(cx) + ext + 1):
				if i < 0 or j < 0 or i >= res or j >= res:
					continue
				var dd := Vector2((i + 0.5) / 2.0 - FRData.HALF - r.x, (j + 0.5) / 2.0 - FRData.HALF - r.y).length() - rr
				var v := 1.0 - smoothstep(0.0, 0.5, dd)
				var idx := j * res + i
				buf[idx] = maxi(buf[idx], int(v * 255.0))
	return Image.create_from_data(res, res, false, Image.FORMAT_L8, buf)

## quads of 1 m where the water level is above the ground (plus a one-cell margin so the shader draws the soft waterline)
func _build_meshes() -> void:
	var N := FRData.N
	var chunks := {}
	for j in N - 1:
		for i in N - 1:
			var k := j * N + i
			var l0 := data.water_level[k]
			var l1 := data.water_level[k + 1]
			var l2 := data.water_level[k + N]
			var l3 := data.water_level[k + N + 1]
			var lv := maxf(maxf(l0, l1), maxf(l2, l3))
			if lv <= 0.0:
				continue
			var hmin := minf(minf(data.heights[k], data.heights[k + 1]), minf(data.heights[k + N], data.heights[k + N + 1]))
			if hmin > lv + 0.02:
				continue
			var key := Vector2i(i / CHUNK, j / CHUNK)
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(Vector3i(i, j, 0))
	for key in chunks:
		var cells: Array = chunks[key]
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var idx := PackedInt32Array()
		var vmap := {}
		for c in cells:
			var corner_ids := []
			for dz in 2:
				for dx in 2:
					var gi: int = c.x + dx
					var gj: int = c.y + dz
					var gk := gj * N + gi
					if not vmap.has(gk):
						var lv := data.water_level[gk]
						if lv <= 0.0:
							# margin vertex: take the level of a wet neighbour
							for o in [-1, 1, -N, N]:
								var nk: int = gk + o
								if nk >= 0 and nk < N * N and data.water_level[nk] > lv:
									lv = data.water_level[nk]
						vmap[gk] = verts.size()
						verts.append(Vector3(gi - FRData.HALF, lv, gj - FRData.HALF))
						norms.append(Vector3.UP)
					corner_ids.append(vmap[gk])
			idx.append_array([corner_ids[0], corner_ids[1], corner_ids[2], corner_ids[1], corner_ids[3], corner_ids[2]])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "Water_%d_%d" % [key.x, key.y]
		mi.mesh = m
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
		stats["water_tris"] += idx.size() / 3
		stats["water_chunks"] += 1

func set_sun_up(v: float) -> void:
	material.set_shader_parameter("sun_up", v)
