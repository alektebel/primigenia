extends MultiMeshInstance3D

const FrameProfile := preload("res://devtools/frame_profile.gd")
# World-anchored grass: one MultiMesh of identity-transform blades; the vertex shader places each
# blade from its stored offset (INSTANCE_CUSTOM) wrapped around `center`. Visual only.

const WorldLight := preload("res://game/island/world_light.gd")
const GRASS_SHADER := preload("res://game/shaders/grass.gdshader")
const PAINT_SHADER := preload("res://game/shaders/grass_paint.gdshader")   # the painted look (painted-2): tufts, RenderTier.painted()
const SEED := 8808
const LEGACY_NEAR_R := 44.0   # single blades of the self-lit and plain engine-lit grass
const LEGACY_FAR_R := 140.0
# Painted tufts (docs/plans/painted-world.md 4.1). Counts are for Game.settings.grass = 252000 (the default setting) and scale with it.
const NEAR_R := 32.0
const FAR_R := 90.0
const NEAR_TUFTS := 70000
const FAR_TUFTS := 50000
const TUFT_BLADES := 5
const BLADE_HALF_WIDTH := 0.03   # m, at the base
const LIGHT_TIER_SCALE := 0.5    # Compatibility: tufts x 0.5, far ring off
const FLOWER_SHADER := preload("res://game/shaders/flower_paint.gdshader")
const FLOWER_R := 45.0           # flowers are drawn to this distance (high tier), FLOWER_R_LIGHT on the light tier; beyond it the ground paints the drift as speckle
const FLOWER_R_LIGHT := 25.0
const FLOWER_DENSITY := 1.5      # per m2 inside a drift (the drifts cover about 12 % of the meadow)

var material: ShaderMaterial
var tier := 2                    # terrain tier (WorldLight): 1 = unshaded, 2/3 = receives the sun shadow map
var painted := false             # painted tufts and shader (RenderTier.painted())
var light_tier := false          # painted on Compatibility: tufts x 0.5, far ring off (CPORE_GRASS_TIER=high|light overrides the renderer for agents)
var near_count := 0
var far_count := 0
var flowers: MultiMeshInstance3D      # painted look: one MultiMesh of flower cards (child of this node)
var flower_material: ShaderMaterial
var flower_count := 0

# The toroidal wrap of the shader, for tests: nearest copy of offset `o` to `center`.
static func wrap_base(o: Vector2, center: Vector2, radius: float) -> Vector2:
	return o + (((center - o) / (2.0 * radius) + Vector2(0.5, 0.5)).floor()) * 2.0 * radius

static func blade_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(-0.23, 0.55, 0), Vector3(0.23, 0.55, 0), Vector3(0, 1, 0)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3, 2, 3, 4])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# A tuft: five tapered blades (3 triangles each, 15 per tuft), the tallest in the middle, the others 62-85 % of it in a ring of 5 cm. Vertex layout:
# VERTEX = tuft-local metres in xz and the height as a fraction of the tallest blade (the shader scales it to metres), UV = the blade's facing
# (its tip curves away from the root along it), UV2.x = height along its own blade 0..1.
static func tuft_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 5
	for b in TUFT_BLADES:
		var centre := Vector2.ZERO
		var hb := 1.0
		var face := Vector2(0.0, 1.0)
		if b > 0:
			var a := (float(b - 1) / float(TUFT_BLADES - 1)) * TAU + rng.randf_range(-0.25, 0.25)
			face = Vector2(cos(a), sin(a))
			centre = face * 0.05
			hb = rng.randf_range(0.62, 0.85)
		var tang := Vector2(-face.y, face.x)
		var w := BLADE_HALF_WIDTH
		var k := verts.size()
		for r in [[-1.0, 0.0, 1.0, 0.0], [1.0, 0.0, 1.0, 0.0], [-0.46, 0.55, 1.0, 0.55], [0.46, 0.55, 1.0, 0.55], [0.0, 1.0, 0.0, 1.0]]:
			var xz: Vector2 = centre + tang * (r[0] * w)
			verts.append(Vector3(xz.x, hb * r[1], xz.y))
			uv.append(face)
			uv2.append(Vector2(r[3], 0.0))
		idx.append_array(PackedInt32Array([k, k + 1, k + 2, k + 2, k + 1, k + 3, k + 2, k + 3, k + 4]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# A flower: a stem (2 triangles, y 0..1 scaled to the stem height by the shader) and a head of four petals (8 triangles) of 6.5 cm, tilted up 25 degrees.
# UV2.x = 0 on the stem, 1 on the petals.
static func flower_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.append_array(PackedVector3Array([Vector3(-0.004, 0, 0), Vector3(0.004, 0, 0), Vector3(-0.004, 1, 0), Vector3(0.004, 1, 0)]))
	for i in 4:
		uv2.append(Vector2(0, 0))
	idx.append_array(PackedInt32Array([0, 1, 2, 2, 1, 3]))
	for p in 4:
		var a := float(p) * TAU / 4.0
		var out := Vector2(cos(a), sin(a))
		var side := Vector2(-out.y, out.x)
		var k := verts.size()
		var c := Vector2.ZERO
		var mid_l := out * 0.0325 - side * 0.021
		var mid_r := out * 0.0325 + side * 0.021
		var tip := out * 0.065
		var rise := tan(deg_to_rad(25.0))
		verts.append(Vector3(c.x, 1.0, c.y))
		verts.append(Vector3(mid_l.x, 1.0 + 0.0325 * rise, mid_l.y))
		verts.append(Vector3(mid_r.x, 1.0 + 0.0325 * rise, mid_r.y))
		verts.append(Vector3(tip.x, 1.0 + 0.065 * rise, tip.y))
		for i in 4:
			uv2.append(Vector2(1, 0))
		idx.append_array(PackedInt32Array([k, k + 1, k + 2, k + 2, k + 1, k + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Flower instances for a reach: an even 1.5 per m2 over the torus square of side 2R (only those inside a drift are drawn: about 12 % of them).
static func flower_count_for(reach: float) -> int:
	return int(round(FLOWER_DENSITY * 4.0 * reach * reach))

# Flower table (20 floats each): COLOR.r height random, CUSTOM = offset xz, a density key and the colour (0 white 55 %, 1 yellow 35 %, 2 violet 10 %).
static func make_flower_buffer(count: int, reach: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var buf := PackedFloat32Array()
	buf.resize(count * 20)
	for i in count:
		var k := i * 20
		buf[k] = 1.0
		buf[k + 5] = 1.0
		buf[k + 10] = 1.0
		buf[k + 12] = rng.randf()
		buf[k + 15] = 1.0
		buf[k + 16] = rng.randf_range(-reach, reach)
		buf[k + 17] = rng.randf_range(-reach, reach)
		buf[k + 18] = rng.randf()
		var u := rng.randf()
		buf[k + 19] = 0.0 if u < 0.55 else (1.0 if u < 0.9 else 2.0)
	return buf

# Tuft table: same 20-float layout. Uniform over the torus square (side 2R) so the density stays even wherever the centre goes; the near ring
# covers radius R, the far ring is thinned out by its own fade (growing in 26-32 m, shrinking 75-90 m).
static func make_tuft_buffer(near: int, far: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var buf := PackedFloat32Array()
	buf.resize((near + far) * 20)
	for i in near + far:
		var lod := i >= near
		var R := FAR_R if lod else NEAR_R
		var k := i * 20
		buf[k] = 1.0
		buf[k + 5] = 1.0
		buf[k + 10] = 1.0
		buf[k + 12] = rng.randf()                     # COLOR.r: height random
		buf[k + 15] = 1.0
		buf[k + 16] = rng.randf_range(-R, R)
		buf[k + 17] = rng.randf_range(-R, R)
		buf[k + 18] = rng.randf()                     # density key and tuft rotation
		buf[k + 19] = 1.0 if lod else 0.0
	return buf

# Reproducible blade table: 20 floats per instance = identity transform (12), colour (4), custom (4).
static func make_buffer(near: int, far: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var buf := PackedFloat32Array()
	buf.resize((near + far) * 20)
	var cx := 0.0
	var cz := 0.0
	var ch := 0.0
	for i in near + far:
		var lod := i >= near
		var clump := 4 if lod else 8
		var local := i - near if lod else i
		if local % clump == 0:
			var a := rng.randf() * TAU
			var u := rng.randf()
			var r := sqrt(34.0 * 34.0 + u * (140.0 * 140.0 - 34.0 * 34.0)) if lod else 44.0 * pow(u, 0.72)
			cx = cos(a) * r
			cz = sin(a) * r
			ch = rng.randf()
		var a2 := rng.randf() * TAU
		var r2 := sqrt(rng.randf()) * (0.52 if lod else 0.25)
		var k := i * 20
		buf[k] = 1.0
		buf[k + 5] = 1.0
		buf[k + 10] = 1.0
		buf[k + 12] = ch
		buf[k + 13] = 0.0
		buf[k + 14] = 0.0
		buf[k + 15] = 1.0
		buf[k + 16] = cx + cos(a2) * r2
		buf[k + 17] = cz + sin(a2) * r2
		buf[k + 18] = rng.randf()
		buf[k + 19] = 1.0 if lod else 0.0
	return buf

## Painted counts for a grass setting: [near, far] tufts. The setting scales both (252,000 = 70,000 + 50,000); the light tier halves them and drops the far ring.
static func tuft_counts(total: int, light: bool) -> Array:
	var s := float(total) / 252000.0
	if light:
		return [int(round(NEAR_TUFTS * s * LIGHT_TIER_SCALE)), 0]
	return [int(round(NEAR_TUFTS * s)), int(round(FAR_TUFTS * s))]

static func flower_reach_now() -> float:
	return FLOWER_R_LIGHT if light_tier_now() else FLOWER_R

static func light_tier_now() -> bool:
	match OS.get_environment("CPORE_GRASS_TIER").to_lower():
		"high":
			return false
		"light":
			return true
	return not RenderTier.is_hq()

func build(data, total: int) -> void:
	painted = RenderTier.painted() and OS.get_environment("CPORE_PAINT_GRASS") != "0"   # CPORE_PAINT_GRASS=0: the engine-lit blades under the painted ground (frame-ratio measurements)
	light_tier = painted and light_tier_now()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	if painted:
		var c := tuft_counts(total, light_tier)
		near_count = c[0]
		far_count = c[1]
		mm.mesh = tuft_mesh()
		mm.instance_count = near_count + far_count
		mm.buffer = make_tuft_buffer(near_count, far_count)
	else:
		far_count = int(round(total * 52000.0 / 252000.0))
		near_count = total - far_count
		mm.mesh = blade_mesh()
		mm.instance_count = near_count + far_count
		mm.buffer = make_buffer(near_count, far_count)
	multimesh = mm
	material = ShaderMaterial.new()
	material.shader = _painted_shader(PAINT_SHADER) if painted else WorldLight.shader_for(GRASS_SHADER, tier)
	material.set_shader_parameter("height_tex", data.height_tex)
	material.set_shader_parameter("level_tex", data.level_tex)
	material.set_shader_parameter("surface_tex", data.surface_tex)
	material.set_shader_parameter("relief_tex", data.relief_tex)
	data.bind_visual(material)
	data.bind_climate(material)
	material.set_shader_parameter("MAP_N", data.n)
	material.set_shader_parameter("MAP_CELL", data.cell)
	material.set_shader_parameter("MAP_HALF", data.half)
	var empty := []
	for i in 12:
		empty.append(Vector4(0, -999, 0, 0))
	material.set_shader_parameter("occ", empty)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 900, 4000))
	if painted:
		_build_flowers(data)

# CPORE_PAINT_DEBUG (agents): replaces the grass's light with 1 = white, 2 = attenuation, 3 = N.L, 4 = LIGHT_COLOR / PI, to read what the light delivers.
static func _painted_shader(base: Shader) -> Shader:
	var dbg := OS.get_environment("CPORE_PAINT_DEBUG")
	if dbg == "":
		if OS.get_environment("CPORE_PAINT_FREEZE") == "":
			return base
		var fz := Shader.new()
		fz.code = WorldLight.paint_freeze(base.code)
		return fz
	var d := Shader.new()
	var body: String = {"1": "vec3(1.0)", "2": "vec3(ATTENUATION)", "3": "vec3(max(dot(NORMAL, LIGHT), 0.0))", "4": "LIGHT_COLOR / PI"}.get(dbg, "vec3(1.0)")
	var rx := RegEx.new()
	rx.compile("DIFFUSE_LIGHT \\+= paint_light_bias[^\n]*")
	d.code = WorldLight.paint_freeze(rx.sub(base.code, "DIFFUSE_LIGHT += " + body + ";"))
	return d

func _build_flowers(data) -> void:
	var reach := FLOWER_R_LIGHT if light_tier else FLOWER_R
	flower_count = flower_count_for(reach)
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_colors = true
	fm.use_custom_data = true
	fm.mesh = flower_mesh()
	fm.instance_count = flower_count
	fm.buffer = make_flower_buffer(flower_count, reach)
	flowers = MultiMeshInstance3D.new()
	flowers.name = "Flowers"
	flowers.multimesh = fm
	flower_material = ShaderMaterial.new()
	var fs := Shader.new()
	fs.code = WorldLight.paint_freeze(FLOWER_SHADER.code)
	flower_material.shader = fs if OS.get_environment("CPORE_PAINT_FREEZE") != "" else FLOWER_SHADER
	flower_material.set_shader_parameter("height_tex", data.height_tex)
	flower_material.set_shader_parameter("level_tex", data.level_tex)
	flower_material.set_shader_parameter("surface_tex", data.surface_tex)
	data.bind_visual(flower_material)
	data.bind_climate(flower_material)
	flower_material.set_shader_parameter("MAP_N", data.n)
	flower_material.set_shader_parameter("MAP_CELL", data.cell)
	flower_material.set_shader_parameter("MAP_HALF", data.half)
	flower_material.set_shader_parameter("flower_r", reach)
	flower_material.set_shader_parameter("force_all", OS.get_environment("CPORE_FLOWER_DEBUG").to_float())
	flowers.material_override = flower_material
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flowers.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 900, 4000))
	add_child(flowers)

# Baked sun shadows (PLAN-rock step 9, off by default): grass in shadowed slopes goes dark like the terrain under it.
func set_sun_shadows(on: bool) -> void:
	material.set_shader_parameter("rock_shadows", 1.0 if on else 0.0)

func set_nest(c: Vector2) -> void:
	material.set_shader_parameter("nest_center", c)
	if flower_material != null:
		flower_material.set_shader_parameter("nest_center", c)

func set_center(p: Vector3) -> void:
	material.set_shader_parameter("center", p)
	if flower_material != null:
		flower_material.set_shader_parameter("center", p)

func apply_occluders(center: Vector3, occ: Array) -> void:
	if not FrameProfile.enabled:
		_profile_apply_occluders(center, occ)
		return
	FrameProfile.begin()
	_profile_apply_occluders(center, occ)
	FrameProfile.end(&"grass uniforms")

func _profile_apply_occluders(center: Vector3, occ: Array) -> void:
	material.set_shader_parameter("occ", occ)
	material.set_shader_parameter("occ_center", center)
