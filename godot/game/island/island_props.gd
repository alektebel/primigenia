extends Node3D

const Placement := preload("res://game/island/flora_placement.gd")
const Generator := preload("res://game/island/flora_mesh.gd")
const Terrain := preload("res://game/island/terrain_chunks.gd")
const NestArt := preload("res://game/island/nest_art.gd")
const Grounding := preload("res://game/island/grounding.gd")
const Clutch := preload("res://game/island/clutch.gd")
const ROCK_SHADER := preload("res://game/shaders/prop_rock.gdshader")
const ROCKS := ["boulder","scree","outcrop"]
const DENSITY := [0.34, 0.57, 0.87]
const NEAR := [90.0, 135.0, 190.0]
const FAR := [460.0, 720.0, 1050.0]
## The start valley has several times the small plants of any other place (flora_placement.gd dress_valley): they come in smaller chunks and end sooner.
## A 0.5 m plant is 4 pixels tall at 90 m (starting values; draws and triangles in docs/briefs/valley-terrain-result.md).
const VALLEY_CHUNK := 48.0
const VALLEY_SMALL_END := 90.0
var valley := false
## PW-1: the Star massif's tree and shrub forms take the painted generators (style C). The dry shrubs (salvisca, suspiro) keep their meshes until S2 exists.
const PAINTED := {"caramillo": "B1", "nieblon": "B1", "madre_de_agua": "B1", "perlilla": "S1", "trenza_de_ribera": "S1"}

var meshes := {}
var recipe := {}
var tier := 0
var setup_signature := []
var counts := {}
var records := []
var lod_scale := 1.0
var paint_kit := {}      # PaintTree meshes of the painted routes (owned here)

func geometry(id: String, variant: int, close: bool) -> ArrayMesh:
	var woody: bool = recipe.get(id, {}).get("form", "") in ["tree", "shrub"]
	var key := [id, variant, close, tier if woody and close else 0]
	if meshes.has(key):
		return meshes[key]
	var gen := Generator.new()
	var shape_seed := hash([id, variant])
	var mesh: ArrayMesh
	if id in ROCKS:
		gen.begin(shape_seed)
		var axes := Vector3(1.7, 1, 0.78) if id == "outcrop" else Vector3(0.96, 1, 0.84)
		for i in (6 if id == "scree" else 4):
			var offset := Vector3.ZERO if i == 0 else gen.radial(i * 2.4) * (gen.rng.randf_range(0.8, 2.6) if id == "scree" else gen.rng.randf_range(0.35, 0.6))
			gen.lump(offset, axes * (gen.rng.randf_range(0.75, 1.1) if id == "scree" else (1.0 if i == 0 else gen.rng.randf_range(0.45, 0.7))), Color.WHITE, (8 if id == "scree" else 13) if close else 5)
		mesh = gen.finish()
		var material := ShaderMaterial.new()
		material.shader = ROCK_SHADER
		material.set_shader_parameter("atlas", Terrain.PHOTO_ALBEDO)
		material.set_shader_parameter("layer", 4.0 if id == "scree" else (1.0 if id == "outcrop" else float(variant * 2)))
		mesh.surface_set_material(0, material)
	elif PAINTED.has(id) and not (Game.settings.get("paint_trees", true) == false):
		var arch: String = PAINTED[id]
		mesh = PaintTree.ranged_mesh(arch, variant % int(PaintTree.VARIANTS[arch]), not close, NEAR[tier] * lod_scale, FAR[tier] * lod_scale, paint_kit)
	else:
		var r: Dictionary = recipe[id].duplicate()
		if variant == 0 and r.has("sheltered_colour"):
			r.colour = r.sheltered_colour
		mesh = gen.plant(r, shape_seed, close, tier)
	meshes[key] = mesh
	return mesh

## Where one record stands in the world, wearing `mesh`.
func placed(obj: Dictionary, mesh: ArrayMesh) -> Transform3D:
	var bounds := mesh.get_aabb()
	var form: String = recipe.get(obj.id, {}).get("form","rock")
	var h: float = obj.height / maxf(0.001, bounds.end.y)
	var footprint := h
	var up := Vector3.UP
	if form == "moss_lichen":
		footprint = 0.70 + 0.35 * obj.height / float(recipe[obj.id].height[1])
	if PAINTED.get(obj.id, "") == "S1" or form in ["rock","moss_lichen","fungus_like","rosette","herb","grass"]:
		up = obj.up
	var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, obj.yaw)
	var lift := up * 0.012 if form == "moss_lichen" else Vector3.ZERO
	return Transform3D(basis.scaled_local(Vector3(footprint, h, footprint)), obj.p + lift)

## Lowers a tall record until its base meets the ground all round (grounding.gd). False: the place is too steep for it, and it is not placed.
var _bases := {}
func seat(item: Dictionary, d) -> bool:
	var form: String = recipe.get(item.id, {}).get("form", "rock")
	if item.has("seated") or not form in ["rock", "tree", "shrub", "vine"]:
		return true
	item.seated = true
	var mesh := geometry(item.id, item.variant, true)
	if not _bases.has(mesh):
		_bases[mesh] = Grounding.base_of(mesh)
	if PAINTED.get(item.id, "") == "S1":
		item.up = Grounding.up_at(d, item.p.x, item.p.z, 0.35 * item.height)
	var gap: Vector2 = Grounding.gaps(d, placed(item, mesh), _bases[mesh])
	item.p.y -= maxf(maxf(gap.y - 0.8 * Grounding.HANG, gap.x), 0.0)
	return Grounding.shown(d, placed(item, mesh), mesh) >= Grounding.SHOW

func batch(items: Array, close: bool, tall: bool) -> void:
	var item: Dictionary = items[0]
	var mesh := geometry(item.id, item.variant, close)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = items.size()
	var origin: Vector3 = item.p
	for i in items.size():
		var at := placed(items[i], mesh)
		mm.set_instance_transform(i, Transform3D(at.basis, at.origin - origin))
	var node := MultiMeshInstance3D.new()
	node.position = origin
	node.multimesh = mm
	node.visibility_range_begin = NEAR[tier] * lod_scale * (0.8 if PAINTED.has(item.id) else 1.0) if not close else 0.0   # painted trees fade in from 85 % of NEAR (paint_foliage dither)
	node.visibility_range_end = NEAR[tier] * lod_scale if close else FAR[tier] * lod_scale
	if not tall:
		node.visibility_range_end = minf(NEAR[tier], VALLEY_SMALL_END if valley else INF) * lod_scale
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tall and close else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

## The flora records `build` would generate (pure data: safe on a worker thread). Mirrors build's tier and density.
func records_for(d, setup: Dictionary, world_seed: int, quality: int, settings: Dictionary) -> Array:
	var t := clampi(quality - 1, 0, 2)
	var density := float(settings.get("flora_density", -1.0))
	density = DENSITY[t] if density < 0 else clampf(density, 0, 1)
	return Placement.generate(d, setup, world_seed, density, Placement.recipes())

## `records_in`: the flora records when already generated off the main thread (records_for, island.gd).
func build(d, setup: Dictionary, world_seed: int, quality: int, settings: Dictionary, records_in = null, slice: Callable = Callable()) -> void:
	var signature := [setup.nest, world_seed, quality, settings.get("flora_density", -1), settings.get("flora_lod_scale", 1)]
	for w in setup.wild:
		signature.append(Vector2(w.x, w.z))
	if signature == setup_signature:
		return
	setup_signature = signature
	for child in get_children():
		remove_child(child)
		child.queue_free()
	counts.clear()
	tier = clampi(quality - 1, 0, 2)
	var rows := Placement.recipes()
	for r in rows:
		recipe[r.id] = r
	var groups := {}
	var density := float(settings.get("flora_density", -1.0))
	density = DENSITY[tier] if density < 0 else clampf(density, 0, 1)
	lod_scale = clampf(float(settings.get("flora_lod_scale", 1.0)), 0.25, 3.0)
	records = Placement.generate(d, setup, world_seed, density, rows) if records_in == null else records_in
	records = records.filter(seat.bind(d))
	valley = d.island_id == "greybox"
	for item in records:
		var point: Vector3 = item.p
		var chunk_width := minf(64 * d.cell, NEAR[tier] * lod_scale)
		if valley and not (item.id in ["outcrop", "boulder"] or recipe.get(item.id, {}).get("form", "") in ["tree", "shrub", "vine"]):
			chunk_width = VALLEY_CHUNK
		var chunk := Vector2i(floori((point.x + d.half) / chunk_width), floori((point.z + d.half) / chunk_width))
		var key := [chunk, item.id, item.variant]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(item)
		counts[item.id] = counts.get(item.id, 0) + 1
	var slice_t := Time.get_ticks_msec()
	for key in groups:
		if Game.veil != null and is_instance_valid(Game.veil) and Time.get_ticks_msec() - slice_t > 24:
			if slice.is_valid():
				await slice.call()
			else:
				await get_tree().process_frame          # a loading screen is up: one frame between batches of meshes
			slice_t = Time.get_ticks_msec()
		var tall: bool = key[1] in ["outcrop","boulder"] or recipe.get(key[1], {}).get("form","") in ["tree","shrub","vine"]
		batch(groups[key], true, tall)
		if tall:
			batch(groups[key], false, true)
	build_nest(d, setup.nest, world_seed)

## The nest was drawn for the 6 m Merodeador (body radius 3 m); a smaller body gets a proportionally smaller nest.
## Never under NEST_SCALE_MIN (it was 0.4, about the hatchling's own proportion): three eggs and a hatchling need room in the bowl, and from the game camera the
## small one read as a brown patch (owner 2026-12-23: it may be drawn bigger). It grows with the body from 192 cm up. STARTING VALUE, judged on the stills.
const NEST_RADIUS_CM := 300.0
const NEST_SCALE_MIN := 0.8
static func nest_scale_for(body_radius_cm: float) -> float:
	if body_radius_cm <= 0.0:
		return 1.0
	return clampf(sqrt(body_radius_cm / NEST_RADIUS_CM), NEST_SCALE_MIN, 1.0)

var nest_scale := 1.0              # set before `build`: the scale the nest is (to be) built at
var _nest_built_scale := -1.0

## Rebuilds only the nest when the player's body size changed (the flora batches are untouched).
func set_nest_scale(k: float, d, at: Vector2, world_seed: int) -> void:
	nest_scale = k
	if is_equal_approx(_nest_built_scale, k):
		return
	var old := get_node_or_null("Nest")
	if old != null:
		remove_child(old)
		old.queue_free()
	build_nest(d, at, world_seed)

const NEST_Q := [0.55, 0.8, 1.0]   # share of the straws drawn per tier (light, medium, high)

## The player's nest (nest_art.gd): the woven bowl, the worn earth round it, and one egg per life left (set_eggs).
func build_nest(d, at: Vector2, world_seed: int) -> void:
	_nest_built_scale = nest_scale
	var art := NestArt.new()
	art.setup(d, at, NEST_Q[tier], world_seed)
	var nest := MeshInstance3D.new()
	nest.name = "Nest"
	nest.mesh = art.home(nest_scale)
	nest.position = Vector3(at.x, d.visual_ground(at.x, at.y), at.y)
	add_child(nest)
	var worn := MeshInstance3D.new()
	worn.name = "Ground"
	worn.mesh = NestArt.ground_mesh(d, at, clear_radii().x * 0.62, clear_radii().y + 0.35, Color("5f5538"), 0.78, 0.95, true)
	worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nest.add_child(worn)
	clutch = Clutch.new()
	clutch.name = "Clutch"
	nest.add_child(clutch)
	clutch.build(NestArt.egg_spots(d, at, nest_scale), 1.3 * nest_scale, _egg_count)

## Where the grass lies flat round the nest (x none, y whole again): the bowl, its cradles, and a step more so that the low bank is seen. STARTING VALUES.
func clear_radii() -> Vector2:
	return Vector2(2.42 * nest_scale + 0.75, 2.42 * nest_scale + 1.75)

var clutch: Node3D = null         # clutch.gd: the eggs in the bowl
var _egg_count := NestArt.EGG_MAX

## The eggs of the lineage (state.parts.eggs, the lives left): what lies in the nest is the true count.
## `near`: where whoever took it stands (world): the egg nearest to it is the one that goes.
func set_eggs(n: int, near = null) -> void:
	if n == _egg_count:
		return
	_egg_count = n
	if clutch != null and is_instance_valid(clutch):
		clutch.set_count(n, near - _nest_at() if near != null else null)

func _nest_at() -> Vector2:
	var o: Vector3 = clutch.get_parent().position
	return Vector2(o.x, o.z)

## The creatures of the state that stand in or by the bowl: the eggs roll out from under them. A body is a capsule: its C radius is half its length.
func make_way(entities: Array, dt: float) -> void:
	if clutch == null or not is_instance_valid(clutch):
		return
	var at := _nest_at()
	var bodies := []
	for e in entities:
		var p := Vector2(float(e.x), float(e.z)) - at
		var r := float(e.get("radius_cm", 42)) * 0.01
		if p.length() > 2.42 * nest_scale + r or bool(e.get("hidden", false)):
			continue
		var f := Vector2(float(e.get("fx", 0.0)), float(e.get("fz", 1.0))) * r * 0.85
		bodies.append([p - f, p + f, r * BODY_WIDE])
	clutch.make_way(bodies, dt)
const BODY_WIDE := 0.3       # half the width of the legs, in body radii. STARTING VALUE, judged on the stills
