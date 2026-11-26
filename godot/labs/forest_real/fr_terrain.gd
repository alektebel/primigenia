class_name FRTerrain
extends Node3D
## Builds the lab terrain at run time: Terrain3D (MIT, TokisanGames) fed from the eroded heightfield, six CC0 PBR sets,
## a far ring of hazy mountains beyond the 1 km square, and the stream surface.

const TEX := [
	# name, uv_scale (Terrain3D: 1/metres per repeat), normal_depth, roughness mod
	["grass", 0.2, 1.0, 0.0],
	["forest_floor", 0.16, 1.2, 0.0],
	["rock", 0.09, 1.6, 0.0],
	["moss", 0.14, 1.2, 0.0],
	["mud", 0.2, 1.0, 0.0],
	["pebbles", 0.25, 1.4, 0.0],
]

var data: FRData
var terrain: Terrain3D

func build(d: FRData, camera: Camera3D) -> void:
	data = d
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	var assets := Terrain3DAssets.new()
	for i in TEX.size():
		var ta := Terrain3DTextureAsset.new()
		ta.name = TEX[i][0]
		ta.id = i
		ta.albedo_texture = load("res://assets/pbr/%s_ah.webp" % TEX[i][0])
		ta.normal_texture = load("res://assets/pbr/%s_nr.webp" % TEX[i][0])
		ta.uv_scale = TEX[i][1]
		ta.normal_depth = TEX[i][2]
		ta.roughness = TEX[i][3]
		ta.detiling_rotation = 0.15
		assets.set_texture_asset(i, ta)
	terrain.assets = assets
	var mat := Terrain3DMaterial.new()
	mat.world_background = 0          # none: the far ring covers the outside
	mat.auto_shader_enabled = false   # our control map (slope, moisture, height rules) paints the textures
	mat.dual_scaling_enabled = true   # a second, larger UV scale far away breaks up tiling
	mat.macro_variation_enabled = true
	mat.projection_enabled = true     # triplanar on cliffs: no stretching
	terrain.material = mat
	terrain.vertex_spacing = 1.0
	terrain.mesh_lods = 8
	terrain.mesh_size = 64
	terrain.collision_mode = 0        # walking uses FRData.h (no physics in the lab)
	terrain.cast_shadows = 1
	terrain.set_camera(camera)
	add_child(terrain)
	var imgs: Array[Image] = []
	imgs.resize(3)
	imgs[0] = d.height_image()
	imgs[1] = d.control_image()
	imgs[2] = d.color_image()
	terrain.data.import_images(imgs, Vector3(-512.0, 0.0, -512.0), 0.0, 1.0)
	# shader knobs (names from Terrain3D's lightweight shader); a missing one only warns
	var knobs := {
		"blend_sharpness": 0.55,
		"macro_variation1": Color(0.86, 0.9, 0.8),
		"macro_variation2": Color(1.1, 1.05, 0.95),
		"macro_variation_slope": 0.8,
		"height_blending": true,
	}
	for k in knobs:
		mat.set_shader_param(k, knobs[k])
	_build_far_ring()
	_build_water()

# ---------------------------------------------------------------- far ring

func _far_height(x: float, z: float, noise: FastNoiseLite) -> float:
	var cx := clampf(x, -511.0, 511.0)
	var cz := clampf(z, -511.0, 511.0)
	var base := data.h(cx, cz)
	var dx := maxf(absf(x) - 511.0, 0.0)
	var dz := maxf(absf(z) - 511.0, 0.0)
	var dist := sqrt(dx * dx + dz * dz)
	var w := smoothstep(0.0, 450.0, dist)     # clamped edge heights would streak outwards: replace them quickly by noise hills
	var roll := 38.0 + 55.0 * (noise.get_noise_2d(x * 2.2, z * 2.2) * 0.5 + 0.5) + 14.0 * noise.get_noise_2d(x * 7.0, z * 7.0)
	var rid := 1.0 - absf(noise.get_noise_2d(x * 0.55 + 300.0, z * 0.55))
	var mount := roll + 560.0 * pow(rid, 2.4) * smoothstep(1200.0, 4800.0, dist)
	return lerpf(base, mount, w)

func _far_mesh(extent: float, step: float, hole: float, noise: FastNoiseLite) -> ArrayMesh:
	var n := int(extent * 2.0 / step)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	norms.resize(verts.size())
	cols.resize(verts.size())
	for j in n + 1:
		for i in n + 1:
			var x := -extent + i * step
			var z := -extent + j * step
			var y := _far_height(x, z, noise)
			verts[j * (n + 1) + i] = Vector3(x, y, z)
			var e := step * 0.5
			var nx := _far_height(x - e, z, noise) - _far_height(x + e, z, noise)
			var nz := _far_height(x, z - e, noise) - _far_height(x, z + e, noise)
			var nn := Vector3(nx, 2.0 * e, nz).normalized()
			norms[j * (n + 1) + i] = nn
			var steep := smoothstep(0.55, 0.8, 1.0 - nn.y)
			var alt := smoothstep(260.0, 520.0, y)
			var tint := noise.get_noise_2d(x * 2.0 + 9.0, z * 2.0) * 0.5 + 0.5
			var forest := Color(0.11, 0.2, 0.07).lerp(Color(0.2, 0.3, 0.1), tint)
			var rock := Color(0.32, 0.3, 0.28)
			cols[j * (n + 1) + i] = forest.lerp(rock, clampf(steep + alt, 0.0, 1.0))
	for j in n:
		for i in n:
			var cx := -extent + (i + 0.5) * step
			var cz := -extent + (j + 0.5) * step
			if absf(cx) < hole and absf(cz) < hole:
				continue
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _build_far_ring() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 1126
	noise.frequency = 0.0011
	noise.fractal_octaves = 5
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for spec in [[1500.0, 12.0, 506.0], [9000.0, 120.0, 1480.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _far_mesh(spec[0], spec[1], spec[2], noise)
		mi.material_override = mat
		mi.name = "FarRing%d" % int(spec[0])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------------------------------------------------------------- stream

func _build_water() -> void:
	if data.stream.size() < 2:
		return
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var along := 0.0
	for i in data.stream.size():
		var s := data.stream[i]
		var a := data.stream[maxi(i - 1, 0)]
		var b := data.stream[mini(i + 1, data.stream.size() - 1)]
		var t := Vector2(b.x - a.x, b.y - a.y).normalized()
		var nrm := Vector2(-t.y, t.x)
		if i > 0:
			along += Vector2(s.x - a.x, s.y - a.y).length()
		var hw := s.w * 1.05
		var y := minf(s.z - 0.03, minf(data.h(s.x + nrm.x * hw, s.y + nrm.y * hw), data.h(s.x - nrm.x * hw, s.y - nrm.y * hw)) + 0.35)
		verts.append(Vector3(s.x + nrm.x * hw, y, s.y + nrm.y * hw))
		verts.append(Vector3(s.x - nrm.x * hw, y, s.y - nrm.y * hw))
		uvs.append(Vector2(0.0, along))
		uvs.append(Vector2(1.0, along))
		if i < data.stream.size() - 1:
			var k := i * 2
			idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fr_water.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Stream"
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
