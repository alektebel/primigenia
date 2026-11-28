extends RefCounted
# PW-1: the painted tree generators (paint_tree.gd), their budgets (plan docs/plans/painted-world.md 3.5) and the numbers they share
# with other files (look.gd sun energy, the grass's gust expression).
const Look := preload("res://game/island/look.gd")
const CAPS := {"P1": [2400, 600], "B1": [3000, 700], "S1": [600, 600], "X1": [600, 600]}   # Hi, Mid triangles (plan 3.5; bushes and snags have no Mid)

func run(t) -> void:
	for arch in PaintTree.ARCHETYPES:
		for v in PaintTree.VARIANTS[arch]:
			var hi := PaintTree.build(arch, v, 1 if arch == "S1" else 2)
			var mid := PaintTree.build(arch, v, 1)
			var hi2 := PaintTree.build(arch, v, 1 if arch == "S1" else 2)
			var tri_hi := PaintTree.triangles(hi)
			var tri_mid := PaintTree.triangles(mid)
			t.check(tri_hi <= CAPS[arch][0] and tri_hi > 0, "%s v%d Hi triangles %d within cap %d" % [arch, v, tri_hi, CAPS[arch][0]])
			t.check(tri_mid <= CAPS[arch][1] and tri_mid > 0, "%s v%d Mid triangles %d within cap %d" % [arch, v, tri_mid, CAPS[arch][1]])
			t.check(tri_hi >= tri_mid, "%s v%d Hi has at least the Mid triangles" % [arch, v])
			var a: PackedVector3Array = hi.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var b: PackedVector3Array = hi2.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			t.check(a == b, "%s v%d is seeded: the same seed builds the same mesh" % [arch, v])
			var aabb := hi.get_aabb()
			t.check(aabb.size.y > 0.3 and aabb.size.y < 1.25 and aabb.position.y > -0.05, "%s v%d is unit height (%.2f)" % [arch, v, aabb.size.y])
			var nrm: PackedVector3Array = hi.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var bad := 0
			for n in nrm:
				if not n.is_finite() or absf(n.length() - 1.0) > 0.01:
					bad += 1
			t.eq(bad, 0, "%s v%d normals are finite unit vectors" % [arch, v])
	# a variant is a different tree
	t.check(PaintTree.build("P1", 0, 2).get_aabb() != PaintTree.build("P1", 1, 2).get_aabb(), "pine variants differ")
	# far quads
	for arch in ["P1", "B1"]:
		t.eq(PaintTree.triangles(PaintTree.build(arch, 0, 0)), 6, "%s far is three crossed quads" % arch)
	# texture sizes: one 128 px RGBA mip chain each (4 textures), well inside the 5 MB budget
	var kit := {}
	for pine in [true, false]:
		PaintTree.leaf_texture(pine, kit)
		PaintTree.far_texture(pine, kit)
	t.check(PaintTree.generated_texture_bytes(kit) < 1_000_000, "generated tree textures %d bytes" % PaintTree.generated_texture_bytes(kit))
	# LOD cross-fades: the outgoing end of one LOD is the incoming end of the next
	for tier in 3:
		var hi_rg := PaintTree.lod_ranges("P1", PaintTree.HI, tier)
		var mid_rg := PaintTree.lod_ranges("P1", PaintTree.MID, tier)
		var far_rg := PaintTree.lod_ranges("P1", PaintTree.FAR, tier)
		t.eq(hi_rg[1], mid_rg[0], "tier %d Hi out is Mid in" % tier)
		t.eq(PaintTree.lods("S1"), [PaintTree.HI], "bushes have one LOD")
		t.eq(mid_rg[1], far_rg[0], "tier %d Mid out is Far in" % tier)
	# shared numbers
	var src := FileAccess.get_file_as_string("res://game/shaders/paint_foliage.gdshader")
	var re := RegEx.new()
	re.compile("const float SUN_REF = ([0-9.]+);")
	var m := re.search(src)
	t.check(m != null and absf(m.get_string(1).to_float() - Look.CREATURE_SUN_ENERGY) < 1e-6, "paint_foliage SUN_REF is look.gd CREATURE_SUN_ENERGY")
	var re2 := RegEx.new()
	re2.compile("const vec3 SUN_NOON = vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\);")
	var m2 := re2.search(src)
	t.check(m2 != null and absf(m2.get_string(1).to_float() - Look.CREATURE_SUN_COLOR.r) < 1e-6 and absf(m2.get_string(2).to_float() - Look.CREATURE_SUN_COLOR.g) < 1e-6 and absf(m2.get_string(3).to_float() - Look.CREATURE_SUN_COLOR.b) < 1e-6, "paint_foliage SUN_NOON is look.gd CREATURE_SUN_COLOR")
	var land := FileAccess.get_file_as_string("res://game/shaders/land.gdshaderinc")
	var wave := "smoothstep(0.45, 0.98, sin(dot(p, vec2(0.8, 0.6)) * 0.085 - t * 1.1))"
	t.check(land.contains(wave) and src.contains(wave), "paint_gust is the grass's meadowWave")
	for tag in ["focus_keep", "ambient_color", "FOCUS_RADIUS = 2.2", "LEAF_FLOOR = 0.25", "WOOD_FLOOR = 0.7"]:
		t.check(src.contains(tag), "paint_foliage keeps %s" % tag)
	var flora := FileAccess.get_file_as_string("res://game/shaders/flora.gdshader")
	t.check(flora.contains("EMISSION = ALBEDO * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0;") and src.contains("mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0;"), "the night fill is flora.gdshader's")
	# the Star massif: tree and shrub forms route to the painted generators, dry shrubs and herbs do not
	var Props := load("res://game/island/island_props.gd")
	var props = Props.new()
	for r in load("res://game/island/flora_placement.gd").recipes():
		props.recipe[r.id] = r
	for id in ["caramillo", "nieblon", "madre_de_agua"]:
		var near: ArrayMesh = props.geometry(id, 1, true)
		var far: ArrayMesh = props.geometry(id, 1, false)
		var near_mat := near.surface_get_material(0) as ShaderMaterial
		t.check(near_mat != null and near_mat.shader == PaintTree.SHADER, "%s (close) is painted" % id)
		t.check((far.surface_get_material(0) as ShaderMaterial).shader == PaintTree.SHADER, "%s (far) is painted" % id)
	for id in ["perlilla", "trenza_de_ribera"]:   # the owner's note 056786: shrubs keep the earlier flora_mesh look
		var shrub: ArrayMesh = props.geometry(id, 1, true)
		t.check((shrub.surface_get_material(0) as ShaderMaterial).shader != PaintTree.SHADER, "%s keeps its earlier shrub mesh" % id)
	var dry: ArrayMesh = props.geometry("salvisca", 0, true)
	t.check((dry.surface_get_material(0) as ShaderMaterial).shader != PaintTree.SHADER, "salvisca keeps its own mesh")
	props.free()
