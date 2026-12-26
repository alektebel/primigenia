extends Node3D
# Sea (one big plane at y = 0) and lakes (CPU mesh over pond cells at their routing water level).

const WorldLight := preload("res://game/island/world_light.gd")
const WATER_SHADER := preload("res://game/shaders/water.gdshader")
const WaterLook := preload("res://game/island/water_look.gd")

var material: ShaderMaterial
var tier := 2                    # terrain tier (WorldLight): 1 = unshaded, 2/3 = receives the sun shadow map
## Water look (water_look.gd): "d" on the lit tier (the owner's pick, A253: C on ponds and sea, flow look on rivers), "a" today's shader on the light tier; CPORE_WATER=a|b|c|d overrides.
var variant := WaterLook.game_variant()
var _data = null
var _host_last := {}             # creature id -> last position (ripple amplitude follows the speed)
var sea: MeshInstance3D
var lakes: MeshInstance3D

# Cell indices that get a lake quad: every pond cell plus a one-cell dilation, except river cells.
static func lake_cells(data) -> PackedInt32Array:
	var n: int = data.n
	var pond := PackedByteArray()
	pond.resize(n * n)
	for k in n * n:
		if data.is_pond(k) and not data.is_river(k):
			pond[k] = 1
	var out := PackedInt32Array()
	for j in n:
		for i in n:
			var found := false
			for dj in range(-1, 2):
				for di in range(-1, 2):
					var ii := i + di
					var jj := j + dj
					if ii >= 0 and jj >= 0 and ii < n and jj < n and pond[jj * n + ii] == 1:
						found = true
			# River cells are the ribbons' water (rivers.gd, at the channel's own level): a lake quad there would lie over
			# the channel as a flat slab with straight cell edges at the pond's level (a lighter chunk at a bend).
			if found and not data.is_river(j * n + i):
				out.append(j * n + i)
	return out

# Does the grid corner at the top-left of cell (i, j) touch a pond cell (the four cells around it)?
static func _touches_pond(data, i: int, j: int) -> bool:
	for dj in range(-1, 1):
		for di in range(-1, 1):
			var ii := i + di
			var jj := j + dj
			if ii >= 0 and jj >= 0 and ii < data.n and jj < data.n and data.is_pond(jj * data.n + ii) and not data.is_river(jj * data.n + ii):
				return true
	return false

# Surface level of a lake quad: the highest routing level among the pond cells around it.
static func lake_level(data, k: int) -> float:
	var n: int = data.n
	var i := k % n
	var j := k / n
	var level := -1e30
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var ii := i + di
			var jj := j + dj
			if ii >= 0 and jj >= 0 and ii < n and jj < n and data.is_pond(jj * n + ii) and not data.is_river(jj * n + ii):
				level = maxf(level, data.water_level[jj * n + ii])
	return level

## The lake quads of the island as {verts, cols, idx} ({} when there is no pond). Pure data: safe on a worker thread.
static func lake_arrays(data) -> Dictionary:
	var cells: PackedInt32Array = lake_cells(data)
	if cells.is_empty():
		return {}
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var half: float = data.cell * 0.5
	for k in cells:
		var level := lake_level(data, k)
		var cx: float = data.cell_center(k % data.n)
		var cz: float = data.cell_center(k / data.n)
		var base := verts.size()
		# COLOR.r = 1 on corners that touch a pond cell, 0 on the outer corners of the dilation ring: the shader fades the
		# water out across the ring instead of ending in the straight edge of the quad (INTEGRATION-QA bug 5).
		var ci: int = k % data.n
		var cj: int = k / data.n
		for corner in [[-1, -1], [0, -1], [0, 0], [-1, 0]]:
			cols.append(Color(1.0 if _touches_pond(data, ci + corner[0] + 1, cj + corner[1] + 1) else 0.0, 0.0, 0.0, 1.0))
		verts.append(Vector3(cx - half, level, cz - half))
		verts.append(Vector3(cx + half, level, cz - half))
		verts.append(Vector3(cx + half, level, cz + half))
		verts.append(Vector3(cx - half, level, cz + half))
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return {"verts": verts, "cols": cols, "idx": idx}

## The lake level per map cell for the grass shader (R32F, NO_POND where no lake quad lies). From the finished lake arrays: four vertices per cell.
const NO_POND := -1.0e5
static func lake_level_tex(data, la: Dictionary) -> ImageTexture:
	var n: int = data.n
	var lv := PackedFloat32Array()
	lv.resize(n * n)
	lv.fill(NO_POND)
	var verts: PackedVector3Array = la.get("verts", PackedVector3Array())
	for q in range(0, verts.size(), 4):
		var mid := (verts[q] + verts[q + 2]) * 0.5
		lv[data.cell_index(mid.x, mid.z)] = mid.y
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, lv.to_byte_array()))

var pond_tex: ImageTexture        # for the grass (island.gd); null when the island has no pond

## `lakes_in`: the lake mesh data when already computed (`lake_arrays`, on a worker thread, see island.gd); else computed here.
func build(data, lakes_in = null) -> void:
	_data = data
	if variant == "a":
		material = ShaderMaterial.new()
		material.shader = WorldLight.shader_for(WATER_SHADER, tier)
	else:
		material = WaterLook.material(variant, tier)
	material.set_shader_parameter("height_tex", data.height_tex)
	material.set_shader_parameter("level_tex", data.level_tex)
	material.set_shader_parameter("surface_tex", data.surface_tex)
	material.set_shader_parameter("MAP_N", data.n)
	material.set_shader_parameter("MAP_CELL", data.cell)
	material.set_shader_parameter("MAP_HALF", data.half)
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000.0, 40000.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	sea = MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	sea.material_override = material
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 200, 40000))
	add_child(sea)
	var la: Dictionary = lake_arrays(data) if lakes_in == null else lakes_in
	if la.is_empty():
		return
	pond_tex = lake_level_tex(data, la)
	var verts: PackedVector3Array = la.verts
	var cols: PackedColorArray = la.cols
	var idx: PackedInt32Array = la.idx
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	lakes = MeshInstance3D.new()
	lakes.name = "Lakes"
	lakes.mesh = mesh
	lakes.material_override = material
	lakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lakes.custom_aabb = AABB(Vector3(-data.half, -100, -data.half), Vector3(data.half * 2.0, 2000, data.half * 2.0))   # the whole field (the 8 km Star massif is wider than the old +-2 km)
	add_child(lakes)


## Water level at (x, z) for the ripple sources: the routing level on pond cells, NAN elsewhere.
func level_at(x: float, z: float) -> float:
	if _data == null:
		return NAN
	var k: int = _data.cell_index(x, z)
	return _data.water_level[k] if _data.is_pond(k) else NAN


## Variants c and d: ripple rings around the creatures that stand or walk in a lake, and around any node registered with WaterLook.
func _process(delta: float) -> void:
	if variant != "c" and variant != "d" or material == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var extra: Array = []
	var hosts = get_parent().get("hosts")
	if hosts is Dictionary:
		for id in hosts:
			var h = hosts[id]
			if not is_instance_valid(h):
				continue
			var p: Vector3 = h.global_position
			if is_nan(level_at(p.x, p.z)):
				_host_last.erase(id)
				continue
			var last: Vector3 = _host_last.get(id, p)
			_host_last[id] = p
			var speed := Vector2(p.x - last.x, p.z - last.z).length() / maxf(delta, 1e-3)
			extra.append({"pos": p, "strength": clampf(0.25 + speed * 0.6, 0.0, 1.0)})
	WaterLook.apply_ripples(material, WaterLook.ripple_pack(delta, cam.global_position, extra, level_at))
