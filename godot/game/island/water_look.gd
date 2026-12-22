extends RefCounted
## Water look variants (docs/briefs/water-look.md): A = today's water.gdshader / river.gdshader, B = still pond with absorption, Fresnel and
## refraction, C = B + wind, caustics, ripple rings and a short screen-space reflection, D = C + flow-mapped streams.
## The game picks one with CPORE_WATER=a|b|c|d. Default (owner, A253, 2026-12-22: "I like 4 more", after "I like 3"): D (C on ponds and sea, the flow-following look on rivers) on the engine-lit tier (Forward+), and
## today's water (A, cheap, never black or pink) on the light tier / Compatibility, where nobody has judged the real shader. The A/B scene sets it per side.
##
## Ripple sources: any node may call `WaterLook.add_source(node)` (a creature wading, the pond octopus) or `WaterLook.splash(pos, strength)`
## (something surfacing). The water node packs the 8 nearest to the camera into the shader each frame (`ripple_uniforms`).

const WorldLight := preload("res://game/island/world_light.gd")
const OLD_WATER := preload("res://game/shaders/water.gdshader")
const OLD_RIVER := preload("res://game/shaders/river.gdshader")
const REAL := preload("res://game/shaders/water_real.gdshader")

const VARIANTS := ["a", "b", "c", "d"]
const MAX_RIPPLES := 8
const NORMAL_N := 256
const CAUSTIC_N := 256

## Spanish names for the A/B labels and the page.
const NAMES := {
	"a": "A · el agua de hoy",
	"b": "B · charca física (absorción, Fresnel, refracción)",
	"c": "C · B + viento, cáusticas, ondas, reflejo de orillas",
	"d": "D · C + corriente (arroyo con flujo)",
}

static var _normal_tex: ImageTexture = null
static var _caustic_tex: ImageTexture = null
static var _sources: Array = []        # [{node: WeakRef, strength: float}]
static var _splashes: Array = []       # [{pos: Vector3, strength: float, age: float}]

## The variant the game uses: CPORE_WATER if set, else D on the lit tier (RenderTier.lit()) and A elsewhere.
static func game_variant() -> String:
	var v := OS.get_environment("CPORE_WATER").strip_edges().to_lower()
	if v in VARIANTS:
		return v
	return "d" if RenderTier.lit() else "a"


## Shader for a variant and terrain tier. `flow`: the river ribbons (UV.x along the flow, as rivers.gd lays them out).
static func shader(variant: String, tier: int, flow := false) -> Shader:
	if variant == "a" or not variant in VARIANTS:
		return WorldLight.shader_for(OLD_RIVER if flow else OLD_WATER, tier)
	var level: int = {"b": 2, "c": 3, "d": 4}[variant]
	var s := Shader.new()
	var code := REAL.code.replace("#define WATER_LEVEL 2", "#define WATER_LEVEL %d" % level)
	if flow and level >= 4:
		code = code.replace("// #define WATER_FLOW", "#define WATER_FLOW")
	s.code = code
	return WorldLight.shader_for(s, tier)


## Material for a variant: the shader plus the generated textures. Terrain maps (height_tex, MAP_*) are set by the caller.
static func material(variant: String, tier: int, flow := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(variant, tier, flow)
	if variant != "a":
		m.set_shader_parameter("wave_tex", normal_texture())
		m.set_shader_parameter("caustic_tex", caustic_texture())
	return m


# ------------------------------------------------------------------ generated textures (no downloads)

## Tileable wave texture: RGB = normal of a seamless fBm height field (two octave bands mixed, wavelength 1 tile), A = a low-frequency
## height used for gust patches and foam breakup. Made once per run (~0.2 s).
static func normal_texture() -> ImageTexture:
	if _normal_tex != null:
		return _normal_tex
	var h := _seamless(NORMAL_N, 11, 4.0, 5)
	var low := _seamless(NORMAL_N, 23, 1.0, 2)
	var img := Image.create(NORMAL_N, NORMAL_N, false, Image.FORMAT_RGBA8)
	var s := 3.2   # slope scale: height units per texel -> normal tilt
	for y in NORMAL_N:
		for x in NORMAL_N:
			var dx: float = h[y * NORMAL_N + (x + 1) % NORMAL_N] - h[y * NORMAL_N + (x - 1 + NORMAL_N) % NORMAL_N]
			var dy: float = h[((y + 1) % NORMAL_N) * NORMAL_N + x] - h[((y - 1 + NORMAL_N) % NORMAL_N) * NORMAL_N + x]
			var n := Vector3(-dx * s, 1.0, -dy * s).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.z * 0.5 + 0.5, n.y, low[y * NORMAL_N + x]))
	img.generate_mipmaps()
	_normal_tex = ImageTexture.create_from_image(img)
	return _normal_tex


## Tileable caustics: light refracted through the same wave field (n = 1.33) onto a bed 0.6 tile below, splatted bilinearly and normalised
## so the mean is 0.5. Real focusing, not a pattern drawn by hand.
static func caustic_texture() -> ImageTexture:
	if _caustic_tex != null:
		return _caustic_tex
	var n := CAUSTIC_N
	var h := _seamless(n, 11, 4.0, 4)
	var acc := PackedFloat32Array()
	acc.resize(n * n)
	var depth := 0.6 * n
	var tilt := 2.4
	for y in n:
		for x in n:
			var dx: float = h[y * n + (x + 1) % n] - h[y * n + (x - 1 + n) % n]
			var dy: float = h[((y + 1) % n) * n + x] - h[((y - 1 + n) % n) * n + x]
			var nrm := Vector3(-dx * tilt, 1.0, -dy * tilt).normalized()
			var r := _refract(Vector3(0, -1, 0), nrm, 1.0 / 1.33)
			if r.y >= -0.01:
				continue
			var px := x + r.x / -r.y * depth
			var py := y + r.z / -r.y * depth
			var ix := floori(px)
			var iy := floori(py)
			var fx := px - ix
			var fy := py - iy
			for q in 4:
				var ox := q & 1
				var oy := q >> 1
				var w := (fx if ox == 1 else 1.0 - fx) * (fy if oy == 1 else 1.0 - fy)
				var k := posmod(iy + oy, n) * n + posmod(ix + ox, n)
				acc[k] += w
	# one 3x3 blur pass (wrap) so single-photon speckle does not alias, then normalise to mean 0.5
	var out := PackedFloat32Array()
	out.resize(n * n)
	var total := 0.0
	for y in n:
		for x in n:
			var v := 0.0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					v += acc[posmod(y + oy, n) * n + posmod(x + ox, n)] * (2.0 if ox == 0 and oy == 0 else 1.0)
			out[y * n + x] = v / 10.0
			total += v / 10.0
	var mean := total / float(n * n)
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	for y in n:
		for x in n:
			img.set_pixel(x, y, Color(clampf(out[y * n + x] / mean * 0.5 * 0.8, 0.0, 1.0), 0, 0))
	img.generate_mipmaps()
	_caustic_tex = ImageTexture.create_from_image(img)
	return _caustic_tex


## GLSL refract(): incident i, surface normal n (facing against i), ratio eta.
static func _refract(i: Vector3, n: Vector3, eta: float) -> Vector3:
	var d := n.dot(i)
	var k := 1.0 - eta * eta * (1.0 - d * d)
	if k < 0.0:
		return Vector3.ZERO
	return eta * i - (eta * d + sqrt(k)) * n


## Seamless fBm in 0..1, side n: FastNoiseLite sampled on a 4D torus would be ideal; its seamless image does the same job.
static func _seamless(n: int, seed_n: int, freq_tiles: float, octaves: int) -> PackedFloat32Array:
	var fn := FastNoiseLite.new()
	fn.seed = seed_n
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = freq_tiles / float(n)
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = octaves
	fn.fractal_gain = 0.5
	var img: Image = fn.get_seamless_image(n, n, false, false, 0.15, true)
	var out := PackedFloat32Array()
	out.resize(n * n)
	for y in n:
		for x in n:
			out[y * n + x] = img.get_pixel(x, y).r
	return out


# ------------------------------------------------------------------ ripple sources

## Register a node that makes ripples while it is in the water (strength 0..1; a creature uses its speed on top).
static func add_source(node: Node3D, strength := 1.0) -> void:
	for s in _sources:
		if s.node.get_ref() == node:
			s.strength = strength
			return
	_sources.append({"node": weakref(node), "strength": strength, "last": Vector3.INF, "speed": 0.0})


static func remove_source(node: Node3D) -> void:
	_sources = _sources.filter(func(s): return s.node.get_ref() != null and s.node.get_ref() != node)


## A single expanding ring (something surfaces or lands): lives about 3 s.
static func splash(pos: Vector3, strength := 1.0) -> void:
	_splashes.append({"pos": pos, "strength": clampf(strength, 0.0, 2.0), "age": 0.0})


## Pack the ripple sources (vec4 x, z, amplitude, age: age < 0 = continuous rings, >= 0 = a splash that old). `extra`: more positions this
## frame (the island's creatures) as [{pos, strength}]. `level_at`: water level at (x, z) or NAN where there is no water; only sources
## within 1.2 m above the surface ripple. Call ONCE per frame, then `apply_ripples` on every water material.
static func ripple_pack(delta: float, cam: Vector3, extra: Array, level_at: Callable) -> Array:
	var cand: Array = []
	_sources = _sources.filter(func(s): return s.node.get_ref() != null and is_instance_valid(s.node.get_ref()))
	for s in _sources:
		var nd: Node3D = s.node.get_ref()
		if not nd.is_inside_tree():
			continue
		var p := nd.global_position
		if s.last != Vector3.INF and delta > 0.0:
			s.speed = lerpf(s.speed, Vector2(p.x - s.last.x, p.z - s.last.z).length() / delta, clampf(delta * 6.0, 0.0, 1.0))
		s.last = p
		cand.append({"pos": p, "strength": float(s.strength) * clampf(0.25 + float(s.speed) * 0.6, 0.0, 1.0), "age": -1.0})
	for e in extra:
		cand.append({"pos": e.pos, "strength": float(e.get("strength", 1.0)), "age": -1.0})
	for sp in _splashes:
		sp.age += delta
	_splashes = _splashes.filter(func(sp): return sp.age < 3.5)
	for sp in _splashes:
		cand.append({"pos": sp.pos, "strength": sp.strength, "age": sp.age})
	var packed := PackedVector4Array()
	var picked: Array = []
	for c in cand:
		var lv: float = level_at.call(c.pos.x, c.pos.z)
		if is_nan(lv) or c.pos.y > lv + 1.2 or c.pos.y < lv - 3.0:
			continue
		c["d"] = Vector2(c.pos.x - cam.x, c.pos.z - cam.z).length()
		picked.append(c)
	picked.sort_custom(func(a, b): return a.d < b.d)
	for c in picked.slice(0, MAX_RIPPLES):
		packed.append(Vector4(c.pos.x, c.pos.z, c.strength, c.age))
	var n := packed.size()
	while packed.size() < MAX_RIPPLES:
		packed.append(Vector4(0, 0, 0, -1))
	return [packed, n]


static func apply_ripples(mat: ShaderMaterial, pack: Array) -> void:
	if mat == null or pack.size() < 2:
		return
	mat.set_shader_parameter("ripple_src", pack[0])
	mat.set_shader_parameter("ripple_n", pack[1])
