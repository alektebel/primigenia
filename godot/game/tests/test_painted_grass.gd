extends RefCounted
# painted-2: the painted palette constants against their hex, the tuft mesh, the counts and the light tier, the tuft table.

const Grass := preload("res://game/island/grass.gd")
const PaintNoise := preload("res://game/island/paint_noise.gd")

static func srgb_lin(h: String) -> Vector3:
	var c := Color.html(h)
	return Vector3(_l(c.r), _l(c.g), _l(c.b))

static func _l(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)

# `const vec3 NAME = vec3(a, b, c);` of a shader include.
static func shader_vec3(code: String, name: String) -> Vector3:
	var rx := RegEx.new()
	rx.compile("const vec3 " + name + " = vec3\\(([-0-9.]+), ([-0-9.]+), ([-0-9.]+)\\)")
	var m := rx.search(code)
	if m == null:
		return Vector3(-99, -99, -99)
	return Vector3(m.get_string(1).to_float(), m.get_string(2).to_float(), m.get_string(3).to_float())

func run(t) -> void:
	var paint := FileAccess.get_file_as_string("res://game/shaders/painted.gdshaderinc")
	var ground := FileAccess.get_file_as_string("res://game/shaders/paint_ground.gdshaderinc")
	var sun := shader_vec3(paint, "PAINT_SUN")
	t.eq(sun, Vector3(1.12, 1.04, 0.82), "PAINT_SUN is the plan's starting value")
	# Albedos are display hex / PAINT_SUN: lit by the sun they land on screen as written.
	var hexes := {"PM_BASE_LO": "#73BE62", "PM_BASE_HI": "#8FCB63", "PM_LIGHT": "#A6DE5E", "PM_DARK": "#559861", "PM_TIP_SUN": "#C2E48A", "PM_TIP": "#8ABD7D"}
	for k in hexes:
		var want: Vector3 = srgb_lin(hexes[k]) / sun
		var got := shader_vec3(ground, k)
		t.check((got - want).length() < 0.002, "%s is %s / PAINT_SUN (%s vs %s)" % [k, hexes[k], got, want])
	# Shaded meadow grass lands on #427C53: PAINT_SHADOW = (#427C53 / #73BE62) * PAINT_SUN.
	var shadow := shader_vec3(paint, "PAINT_SHADOW")
	var shade_want := srgb_lin("#427C53") / srgb_lin("#73BE62") * sun
	t.check((shadow - shade_want).length() < 0.003, "PAINT_SHADOW lands shaded grass on #427C53 (%s vs %s)" % [shadow, shade_want])
	# Mesh: 5 blades, 15 triangles, tallest in the middle, half width 3 cm.
	var m := Grass.tuft_mesh()
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	t.eq(idx.size() / 3, 15, "a tuft is 15 triangles")
	t.eq(v.size(), 25, "a tuft has 25 vertices")
	var tips: Array = []
	var half := 0.0
	for i in v.size():
		if i % 5 == 4:
			tips.append(v[i].y)
		if i % 5 == 1:
			half = maxf(half, v[i].distance_to(v[i - 1]) * 0.5)
	t.eq(tips[0], 1.0, "the middle blade is the tallest (1.0)")
	t.check(tips.slice(1).all(func(h): return h >= 0.62 - 1e-6 and h <= 0.85 + 1e-6), "the other four are 62-85 % of it")
	t.check(absf(half - 0.03) < 1e-5, "blade half width is 3 cm at the base")
	# Counts: 252,000 (default setting) = 70,000 near + 50,000 far = 120,000 instances, 1.8 M triangles; the setting scales both; the light tier halves and drops the far ring.
	var c := Grass.tuft_counts(252000, false)
	t.eq(c, [70000, 50000], "high tier counts")
	t.eq((c[0] + c[1]) * 15, 1800000, "high tier triangles")
	t.eq(Grass.tuft_counts(126000, false), [35000, 25000], "the grass setting scales both rings")
	t.eq(Grass.tuft_counts(252000, true), [35000, 0], "light tier: tufts x 0.5, far ring off")
	# The table: deterministic, offsets uniform over the torus square of each ring, lod flag, density key in [0, 1).
	var b := Grass.make_tuft_buffer(2000, 1000)
	t.eq(Grass.make_tuft_buffer(2000, 1000), b, "same seed, same tuft table")
	var ok := true
	for i in 3000:
		var far := i >= 2000
		var R := Grass.FAR_R if far else Grass.NEAR_R
		ok = ok and absf(b[i * 20 + 16]) <= R and absf(b[i * 20 + 17]) <= R and b[i * 20 + 19] == (1.0 if far else 0.0) and b[i * 20 + 18] >= 0.0 and b[i * 20 + 18] < 1.0
	t.check(ok, "offsets inside the torus squares, lod flags and keys valid")
	var q := [0, 0, 0, 0]
	for i in 2000:
		q[(1 if b[i * 20 + 16] > 0.0 else 0) + (2 if b[i * 20 + 17] > 0.0 else 0)] += 1
	t.check(q.all(func(n): return n > 400), "near tufts fill all four quadrants (%s)" % [q])

	# The integer-hash noise: the shader and paint_noise.gd carry the same constants; the CPU twin finds drifts and patches in the stated shares.
	for c in ["1597334677u", "3812015801u", "2246822519u", "3266489917u"]:
		t.check(ground.contains(c), "paint_ground.gdshaderinc uses the hash constant " + c)
	var src := FileAccess.get_file_as_string("res://game/island/paint_noise.gd")
	for c in ["1597334677", "3812015801", "2246822519", "3266489917"]:
		t.check(src.contains(c), "paint_noise.gd uses the hash constant " + c)
	t.eq(PaintNoise.pm_hash(0, 0), PaintNoise.pm_hash(0, 0), "the hash is deterministic")
	t.check(PaintNoise.pm_hash(1, 2) != PaintNoise.pm_hash(2, 1), "the hash is not symmetric")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var drift := 0
	var light := 0
	var dark := 0
	var n := 6000
	for i in n:
		var p := Vector2(rng.randf_range(-1500, 1500), rng.randf_range(-1500, 1500))
		if PaintNoise.in_flower_drift(p):
			drift += 1
		var pn := PaintNoise.patch_noise(p, 0.0)
		if pn > 0.6575:
			light += 1
		if pn < 0.3125:
			dark += 1
	t.check(absf(float(drift) / n - 0.11) < 0.04, "flower drifts cover about 12 %% of the meadow (%.3f)" % [float(drift) / n])
	t.check(absf(float(light) / n - 0.15) < 0.05, "light patches cover about 15 %% (%.3f)" % [float(light) / n])
	t.check(absf(float(dark) / n - 0.12) < 0.05, "dark patches cover about 12 %% (%.3f)" % [float(dark) / n])
	t.eq(Grass.flower_count_for(Grass.FLOWER_R), 12150, "flower instances: 1.5 per m2 over the torus square, high tier")
	t.eq(Grass.flower_count_for(Grass.FLOWER_R_LIGHT), 3750, "flower instances, light tier (25 m)")
	var fm := Grass.flower_mesh()
	t.eq(fm.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, 10, "a flower is 10 triangles (stem 2, four petals 8)")
