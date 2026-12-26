extends Node3D
## What lies beyond the valley, seen from high over the pass: the island the creature stage will ship on (data/islands/primigenia.island.draft.json, baked coarse into far_island.bin by
## devtools/bake_far_island.gd), with the alpha's valley at its middle. Only for the closing image: nobody walks on it. The plume is the great worm of the dune sea (world-atlas.md 2a:
## "sand plumes at dusk"), which has no body yet; it goes along its own loop.
const FILE := "res://game/stage/cine/far_island.bin"
const HOLE := 260.0                  # m from the nest: the valley itself is the real one
const FLOOR := 80.0                  # m of the valley floor in that data
# Biomes of climate.h, as they look from kilometres away, before the haze. STARTING VALUES by eye.
const COLOUR := [Color(.16, .30, .36), Color(.22, .42, .44), Color(.72, .64, .46), Color(.38, .46, .20), Color(.13, .25, .12), Color(.27, .33, .16), Color(.50, .47, .27), Color(.80, .61, .36),
	Color(.66, .38, .25), Color(.42, .43, .38), Color(.50, .50, .44), Color(.90, .93, .96), Color(.40, .37, .34)]
const LOOP := [Vector2(298.0, -2790.0), Vector2(238.0, -3720.0), Vector2(835.0, -3906.0), Vector2(894.0, -2976.0)]      # Tragarenas: dune loop, x and z in metres
var plume: Array = []
var _h := PackedFloat32Array()
var _side := 0
var _cell := 0.0

func setup(ground_y: float) -> void:
	position.y = ground_y - FLOOR
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "FAR1":
		return
	_side = f.get_16()
	_cell = f.get_float()
	var raw := f.get_buffer(f.get_length() - f.get_position()).decompress(_side * _side * 3, FileAccess.COMPRESSION_ZSTD)
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	var uv := PackedVector2Array()
	var tan := PackedFloat32Array()
	_h.resize(_side * _side)
	for i in _side * _side:
		_h[i] = raw.decode_u16(i * 3) * 0.1
	for j in _side:
		for i in _side:
			var k := j * _side + i
			pos.append(Vector3((i - _side * 0.5 + 0.5) * _cell, _h[k], (j - _side * 0.5 + 0.5) * _cell))
			tan.append_array([1.0, 0.0, 0.0, 1.0])
			uv.append(Vector2(pos[k].x, pos[k].z) / GRAIN)
			nrm.append(Vector3(_h[j * _side + maxi(i - 1, 0)] - _h[j * _side + mini(i + 1, _side - 1)], 2.0 * _cell, _h[maxi(j - 1, 0) * _side + i] - _h[mini(j + 1, _side - 1) * _side + i]).normalized())
			col.append((COLOUR[mini(raw[k * 3 + 2], COLOUR.size() - 1)] as Color).srgb_to_linear())
	for j in _side - 1:
		for i in _side - 1:
			var a := j * _side + i
			if Vector2(pos[a].x, pos[a].z).length() < HOLE or maxf(maxf(_h[a], _h[a + 1]), maxf(_h[a + _side], _h[a + _side + 1])) <= 0.0:
				continue
			idx.append_array([a, a + 1, a + _side, a + 1, a + _side + 1, a + _side])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var land := _mat(Color.WHITE, 1.0)
	land.albedo_texture = _grain(false)  # woods, clearings, dunes: 40 m cells are smooth, land is not
	land.normal_enabled = true
	land.normal_texture = _grain(true)
	land.normal_scale = 1.2
	_add(mesh, land)
	var sea := PlaneMesh.new()
	sea.size = Vector2(40000, 40000)
	_add(sea, _mat(COLOUR[0], 0.35)).position.y = 0.3

const GRAIN := 900.0                 # m the pattern repeats at
func _grain(bumps: bool) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.02
	n.fractal_octaves = 5
	n.fractal_gain = 0.62
	var img := n.get_seamless_image(512, 512)
	if bumps:
		img.bump_map_to_normal_map(3.0)
	else:
		img.convert(Image.FORMAT_RGB8)
		img.adjust_bcs(1.25, 1.5, 1.0)
	img.generate_mipmaps(bumps)
	return ImageTexture.create_from_image(img)

func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.2
	return m

func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## Height of the far land, m over its sea.
func height(x: float, z: float) -> float:
	var i := clampi(int(x / _cell + _side * 0.5), 0, _side - 1)
	var j := clampi(int(z / _cell + _side * 0.5), 0, _side - 1)
	return _h[j * _side + i] if _side > 0 else 0.0

## The plume: puffs left behind something that moves under the sand, small and thick at the front, tall and thin where it has been. t seconds of the picture.
const PUFFS := 26
const SPEED := 60.0                  # m/s along the loop, S: slower, nobody sees it move from 3 km
const EVERY := 0.45                  # s between two puffs
const START := 20.0                 # m along the loop from its last corner to its first at t = 0

func _make_plume() -> void:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = Gradient.new()
	tex.gradient.set_color(0, Color(1, 1, 1, 1))
	tex.gradient.set_color(1, Color(1, 1, 1, 0))
	for i in PUFFS:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = tex
		m.render_priority = 2            # the game's sea is see-through too, and would be drawn over it
		m.albedo_color = Color(.60, .40, .24)
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		plume.append(_add(q, m))

func plume_at(t: float) -> void:
	if plume.is_empty():
		_make_plume()
	for i in plume.size():
		var old := i * EVERY + fposmod(t, EVERY)      # s since this puff was thrown up
		var s := START + (t - old) * SPEED
		var p := (LOOP[3] as Vector2).lerp(LOOP[0], s / LOOP[3].distance_to(LOOP[0]))
		var n := i - int(t / EVERY)                    # the same puff keeps its own shape as it ages
		var odd := fposmod(sin(n * 12.9898) * 43758.5453, 1.0)
		var grow := (34.0 + 170.0 * (1.0 - exp(-old / 4.0))) * lerpf(0.7, 1.35, odd)
		var mi: MeshInstance3D = plume[i]
		mi.position = Vector3(p.x, height(p.x, p.y) + grow * lerpf(0.3, 0.6, odd), p.y) + Vector3(9.0, 0.0, 0.0) * old
		mi.scale = Vector3(grow * 1.3, grow, 1.0)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.8 * smoothstep(0.0, 0.3, old + 0.1) * (1.0 - smoothstep(4.0, PUFFS * EVERY, old))
