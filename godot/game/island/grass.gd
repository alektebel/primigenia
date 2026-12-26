extends MultiMeshInstance3D

const FrameProfile := preload("res://devtools/frame_profile.gd")
## World-anchored grass: one MultiMesh of identity-transform blades; the vertex shader places each
# blade from its stored offset (INSTANCE_CUSTOM) wrapped around `center`. Visual only.

const WorldLight := preload("res://game/island/world_light.gd")
const GRASS_SHADER := preload("res://game/shaders/grass.gdshader")
const SEED := 8808
## valley-look: the blades live in nested square tiles centred on the player, each about 2.3 times the last: [half side in metres, share of the blades].
## Every tile is filled edge to edge. (Before, the near blades filled a circle inside an 88 m tile: its corners, 21 % of the ground, had none.)
## STARTING VALUES: ground cover from the play camera is measured by tests/valley_look_shots.gd, evenness by tests/test_grass.gd.
const RINGS := [[12.0, 0.36], [28.0, 0.26], [64.0, 0.22], [150.0, 0.16]]
const CLUMP := 5                 # blades per tuft
const CLUMP_R := [0.13, 0.22, 0.5, 1.1]
## Blades per tier (light, medium, high), times the `grass` setting (252 000). STARTING VALUES, soak_render.gd.
const TIER_BLADES := [0.5, 1.0, 1.8]
## The light tier has fewer, wider blades: the same ground covered with two thirds of the vertices it had (alpha-shell, A266.6; was 0.75 at width 1). STARTING VALUE.
const LIGHT_WIDE := 1.4
## Height of a blade in metres: H_LO..H_HI by tuft, times the slow swell of the meadow (0.8..1.15). The rule (docs/briefs/valley-look.md): beside a creature the grass
## lies down to BY_CREATURE of its height, so no blade there passes 0.6 of the starter's belly. Same numbers in grass.gdshader (test_grass.gd compares).
const H_LO := 0.20
const H_HI := 0.42
const BY_CREATURE := 0.34

var material: ShaderMaterial
var tier := 2                    # terrain tier (WorldLight): 1 = unshaded, 2/3 = receives the sun shadow map
var counts := PackedInt32Array()      # blades per ring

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

## Blades per ring for a total.
static func ring_counts(total: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r in RINGS:
		out.append(int(round(total * float(r[1]))))
	return out

# Reproducible blade table: 20 floats per instance = identity transform (12), colour (4), custom (4): offset x z, own random number, half side of its tile.
static func make_buffer(per_ring: PackedInt32Array) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var total := 0
	for n in per_ring:
		total += n
	var buf := PackedFloat32Array()
	buf.resize(total * 20)
	var i := 0
	for q in per_ring.size():
		var half: float = RINGS[q][0]
		var spread: float = CLUMP_R[q]
		var tufts := ceili(per_ring[q] / float(CLUMP))
		var side := maxi(ceili(sqrt(float(tufts))), 1)      # jittered grid: even everywhere, no holes and no heaps
		var cx := 0.0
		var cz := 0.0
		var ch := 0.0
		for local in per_ring[q]:
			if local % CLUMP == 0:
				# the grid has a few more cells than tufts: the empty ones are spread over the tile
				var cell := int(float(local / CLUMP) * float(side * side) / float(tufts))
				cx = ((cell % side) + rng.randf()) / side * 2.0 * half - half
				cz = ((cell / side) + rng.randf()) / side * 2.0 * half - half
				ch = rng.randf()
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * spread
			var k := i * 20
			buf[k] = 1.0
			buf[k + 5] = 1.0
			buf[k + 10] = 1.0
			buf[k + 12] = ch
			buf[k + 15] = 1.0
			buf[k + 16] = cx + cos(a) * r
			buf[k + 17] = cz + sin(a) * r
			buf[k + 18] = rng.randf()
			buf[k + 19] = half
			i += 1
	return buf

func build(data, total: int) -> void:
	counts = ring_counts(int(total * float(TIER_BLADES[clampi(tier - 1, 0, 2)])))
	var n := 0
	for c in counts:
		n += c
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = blade_mesh()
	mm.instance_count = n
	mm.buffer = make_buffer(counts)
	multimesh = mm
	material = ShaderMaterial.new()
	material.shader = WorldLight.shader_for(GRASS_SHADER, tier)
	material.set_shader_parameter("wide", LIGHT_WIDE if tier <= 1 else 1.0)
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

# Baked sun shadows (PLAN-rock step 9, off by default): grass in shadowed slopes goes dark like the terrain under it.
func set_sun_shadows(on: bool) -> void:
	material.set_shader_parameter("rock_shadows", 1.0 if on else 0.0)

func set_center(p: Vector3) -> void:
	material.set_shader_parameter("center", p)

## Creatures the grass lies down for: Vector4(x, z, radius of the trodden ring, 0), at most 12, the player's first.
func apply_tread(list: Array) -> void:
	while list.size() < 12:
		list.append(Vector4.ZERO)
	material.set_shader_parameter("tread", list)

## Radius of the trodden ring for a creature of this standing height: its half length (about its height) and half a metre. STARTING VALUE (valley_look_shots.gd check).
static func tread_radius(height: float) -> float:
	return height + 0.5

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
