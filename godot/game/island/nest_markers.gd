extends Node3D
# FL1: the nests that are not the player's, drawn by nest_art.gd. Visual only. Height is the 2.5m placement-test marker (A158).
# FL2: the C nest state (state.nests, ids 3200+k) drives a bar above a living raider mound that drops with each bite; the mound wears down in
# four stages (3/4, 1/2, 1/4 of its hp) and turns to flat remains when it breaks (event 34, move 1). The grazers' nest and the home have no bar (hp 0 in C: never a target).
const NestArt := preload("res://game/island/nest_art.gd")
const Egg := preload("res://game/island/egg.gd")
const Strings := preload("res://ui/strings.gd")
const Palette := preload("res://ui/palette.gd")
var reeds := {}
var terrain_data
var markers := {}
var bars := {}            # kind -> MeshInstance3D (the hp bar fill)
var broken := {}          # kind -> true once the remains mesh is shown
var names := {}           # kind -> Label3D that says what the lump is (ALPHA-6, note 154955 "what is this?")
const BAR_W := 2.4
const BAR_MAX := 0.16     # STARTING VALUE: of the frame's width (205 of 1280): the bar never grows past this however near the camera stands; fight_camera_test.gd
const NAME_PX := 0.009
var _bar_k := 1.0         # what it is shrunk to for that
var _swell := 1.0         # the pulse, on the bar's height
const PULSE_S := 0.2      # the "not ready" pulse of the bar
const LOST_S := 0.25      # what a bite took stays pale this long while it goes: ease-out, the longest a UI motion may last (AGENTS.md)
const SHAKE_S := 0.2      # STARTING VALUE: the mound shakes this long at a bite (judged on the stills of play_notes_test)
const SHAKE_M := 0.07     # STARTING VALUE: and this far
var _pulse: Tween
var _shake: Tween
var tracks := {}          # kind -> the dark strip behind the bar: how much there was
var losses := {}          # kind -> the pale piece the last bite took
var _fills := {}          # kind -> the fill drawn

## The bar model: fill 0..1 of a nest dictionary from the C state (hp / hp_max); 0 for a nest with no hp, and "show" only while it stands.
static func bar_model(n: Dictionary) -> Dictionary:
	var hp_max := float(n.get("hp_max", 0.0))
	if hp_max <= 0.0:
		return {"show": false, "fill": 0.0}
	var fill := clampf(float(n.get("hp", 0.0)) / hp_max, 0.0, 1.0)
	return {"show": str(n.get("state", "alive")) == "alive", "fill": fill}

## The remains of a broken nest: the wall down to a low ring, its spines and bones lying where they fell. `raider` is the only one that breaks.
func remains_geometry(kind: String) -> ArrayMesh:
	return geometry(kind, null, Vector2.ZERO, NestArt.STAGES - 1)

## A bite clicked while the last one still cools: the mound's bar swells and settles (instead of a line of text, owner 2026-12-22).
func refuse() -> void:
	var bar: MeshInstance3D = bars.get("raider")
	if bar == null or not bar.visible:
		return
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_swell = 2.2
	_pulse = bar.create_tween()
	_pulse.tween_property(self, "_swell", 1.0, PULSE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## The bar goes down from its right end over a dark strip; the piece a bite took shows pale for a moment. (It used to shrink from both ends over nothing: after
## one bite of 7 % it still read as full, play note 7b8659.)
func _draw_bar(kind: String, show: bool, fill: float) -> void:
	for set in [bars, tracks]:
		set[kind].visible = show
	_strip(bars[kind], 0.0, fill)
	var was := float(_fills.get(kind, fill))
	if show:
		_fills[kind] = fill
	losses[kind].visible = show and losses[kind].visible
	if show and fill < was - 0.001:
		var lost: MeshInstance3D = losses[kind]
		lost.visible = true
		var t := lost.create_tween()
		t.tween_method(func(to: float) -> void: _strip(lost, fill, to), was, fill, LOST_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_callback(func() -> void: lost.visible = false)

## The width of a bar `d` metres before the camera, as a share of the frame's.
static func bar_share(cam: Camera3D, at: Vector3) -> float:
	var vp := cam.get_viewport().get_visible_rect().size
	var d := maxf(-cam.to_local(at).z, 0.05)
	return BAR_W / (2.0 * d * tan(deg_to_rad(cam.fov) * 0.5) * vp.x / maxf(vp.y, 1.0))

## Every frame, after apply_state: the bar keeps under BAR_MAX of the frame.
func fit_bars(cam: Camera3D) -> void:
	for kind in bars:
		if not bars[kind].visible:
			continue
		_bar_k = minf(1.0, BAR_MAX / bar_share(cam, bars[kind].global_position))
		_strip(bars[kind], 0.0, float(_fills.get(kind, 1.0)))
		_strip(tracks[kind], 0.0, 1.0)
		tracks[kind].scale.y = _bar_k
		losses[kind].scale.y = _bar_k
		bars[kind].scale.y = _bar_k * _swell
		if names.has(kind):
			names[kind].pixel_size = NAME_PX * _bar_k         # its name with it

## A strip of the bar from share `a` to share `b`. The quad is a billboard: it slides in its own plane, by the mesh's offset.
func _strip(strip: MeshInstance3D, a: float, b: float) -> void:
	var w := maxf(0.001, b - a)
	strip.scale.x = w * _bar_k
	(strip.mesh as QuadMesh).center_offset.x = BAR_W * ((a + b) * 0.5 - 0.5) / w

static func _strip_node(name_: String, size: Vector2, colour: Color, order: int) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	bar.name = name_
	var quad := QuadMesh.new()
	quad.size = size
	bar.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA      # so that render_priority orders the three strips
	mat.render_priority = order
	mat.albedo_color = colour
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true      # without it the engine drops the node's scale and the bar stays full whatever the hp
	mat.no_depth_test = true
	bar.material_override = mat
	bar.position = Vector3(0, 3.2, 0)
	bar.visible = false
	return bar

## A bite landed: the mound shakes.
func hit(kind: String) -> void:
	var node: MeshInstance3D = markers.get(kind)
	if node == null or terrain_data == null:
		return
	if _shake != null and _shake.is_valid():
		_shake.kill()
	var home := Vector3(node.position.x, node.position.y, node.position.z)
	if node.has_meta("home"):
		home = node.get_meta("home")
	node.set_meta("home", home)
	_shake = node.create_tween()
	_shake.tween_method(func(k: float) -> void: node.position = home + Vector3(sin(k * 31.0), 0.0, cos(k * 23.0)) * SHAKE_M * (1.0 - k), 0.0, 1.0, SHAKE_S)
	_shake.tween_callback(func() -> void: node.position = home)

## The mound comes down (A265.2; drawing only): its wall sinks, then what is left of it lies there. A mound that is already broken when the valley opens just is.
const FALL_S := 0.5       # STARTING VALUE (docs/briefs/combat-pass.md 2)
func _fall(kind: String) -> void:
	var node: MeshInstance3D = markers.get(kind)
	if node == null or not _fills.has(kind) or not is_inside_tree():
		_wear(kind, NestArt.STAGES - 1)
		return
	var t := node.create_tween()
	t.tween_property(node, "scale:y", 0.3, FALL_S * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: _wear(kind, NestArt.STAGES - 1))
	t.tween_property(node, "scale:y", 1.0, FALL_S * 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func apply_state(nests: Array) -> void:
	for n in nests:
		if str(n.get("kind", "")) in ["grazer", "raider"] and terrain_data != null:
			var id := int(n.get("food_id", 0))
			if not reeds.has(id):
				var reed := Node3D.new()
				if str(n.kind) == "raider":
					reed.name = "DroppedEgg"
					var egg := Egg.make()
					egg.transform = Egg.lying(Vector3.ZERO, 0.7, 1.15)
					reed.add_child(egg)
				else:
					reed.name = "SapReeds"
					var art := NestArt.new()
					art.setup(null, Vector2.ZERO, 1.0, 5)
					var bunch := MeshInstance3D.new()
					bunch.name = "Reeds"
					bunch.mesh = art.picked_reeds()
					reed.add_child(bunch)
				add_child(reed)
				reeds[id] = reed
			reeds[id].position = Vector3(float(n.food_x), terrain_data.ground(float(n.food_x), float(n.food_z)), float(n.food_z))
			reeds[id].visible = int(n.get("food_left", 0)) > 0
			if str(n.kind) == "raider":
				_clear_egg(Vector2(float(n.food_x), float(n.food_z)) if reeds[id].visible else null)
		var kind := str(n.get("kind", ""))
		if not markers.has(kind):
			continue
		var model := bar_model(n)
		if bars.has(kind):
			var bar: MeshInstance3D = bars[kind]
			_draw_bar(kind, bool(model.show), float(model.fill))
		if names.has(kind):
			names[kind].visible = bool(model.show)
		if held.has(kind):
			held[kind].visible = int(n.get("eggs_held", 0)) > 0 and str(n.get("state", "alive")) == "alive"
		if bool(model.show) and not broken.has(kind) and NestArt.stage_for(float(model.fill)) != int(stage.get(kind, 0)):
			stage[kind] = NestArt.stage_for(float(model.fill))
			_wear(kind, stage[kind])
		if str(n.get("state", "alive")) == "broken" and not broken.has(kind):
			broken[kind] = true
			_fall(kind)
			if bars.has(kind):
				_draw_bar(kind, false, 0.0)

const NEAR_M := 45.0          # beyond this the light mesh (FAR_Q of the strands, no shadow) is drawn; STARTING VALUE, judged on the stills
const FAR_Q := 0.2
const Q := [0.55, 0.8, 1.0]   # share of the strands per tier (light, medium, high)
## Grass lies flat round what must be seen: metres where no blade stands, metres where it is whole again. STARTING VALUES, judged on the stills.
const CLEAR := {"grazer": Vector2(2.7, 3.5), "raider": Vector2(2.4, 3.3), "zanco": Vector2(2.3, 3.0), "garfio": Vector2(1.9, 2.9)}
const CLEAR_EGG := Vector2(0.55, 1.5)
const EARTH_COLOUR := {"grazer": "5d5432", "raider": "5a4230", "zanco": "7a684a", "garfio": "54452f"}

var stage := {}           # kind -> the damage stage drawn (nest_art.gd STAGES)
var held := {}            # kind -> the stolen egg inside it
var gates := {}           # kind -> the bearing its open side looks to: the player's nest
var tier := 2
var grass: ShaderMaterial = null       # island.gd _place_props: told where the grass lies flat
var _made := {}           # [kind, stage] -> ArrayMesh
var _clear := []          # Vector4(x, z, bare radius, whole radius) per home
var _egg_at = null

## The mesh of a nest: `stage` 0 whole .. NestArt.STAGES - 1 the remains (-1: as it stands now). Without a terrain it takes the one it was built on.
func geometry(kind: String, d = null, at := Vector2.ZERO, at_stage := -1) -> ArrayMesh:
	if d == null and terrain_data != null and markers.has(kind):
		d = terrain_data
		at = Vector2(markers[kind].position.x, markers[kind].position.z)
	return _geometry(kind, d, at, int(stage.get(kind, 0)) if at_stage < 0 else at_stage, Q[tier])

func _geometry(kind: String, d, at: Vector2, at_stage: int, quality: float) -> ArrayMesh:
	var key := [kind, at_stage, quality, d == null]
	if _made.has(key):
		return _made[key]
	var art := NestArt.new()
	art.setup(d, at, quality, 17)
	var mesh: ArrayMesh
	match kind:
		"grazer": mesh = art.herd(float(gates.get(kind, 0.0)))
		"raider": mesh = art.mound(float(gates.get(kind, 0.0)), at_stage)
		"zanco": mesh = art.stamping_ground()
		_: mesh = art.lair()
	_made[key] = mesh
	return mesh

func _wear(kind: String, at_stage: int) -> void:
	var node: MeshInstance3D = markers[kind]
	node.mesh = geometry(kind, null, Vector2.ZERO, at_stage)
	var far := node.get_node_or_null("Far")
	if far != null:
		far.mesh = _geometry(kind, terrain_data, Vector2(node.position.x, node.position.z), at_stage, FAR_Q)

const MOUND_R := 2.0          # m: the wall's outer face (nest_art.gd mound: the crest at 1.3, the foot 2.45)
const MOUND_H := 2.4          # m: the wall and the spines on it (the mesh is 2.50 high; at 1.7 a click on the spines walked past the mound, play notes 2026-12-24)

## What the mouse can point at, as upright cylinders the size of what is drawn: {kind "mound" | "reed", foot, radius, height}.
func solids(nests: Array) -> Array:
	var out: Array = []
	for n in nests:
		var id := int(n.get("food_id", 0))
		if int(n.get("food_left", 0)) > 0 and reeds.has(id):
			var egg := str(n.kind) == "raider"
			out.append({"kind": "reed", "foot": reeds[id].position, "radius": 0.45, "height": 0.8 if egg else 1.7})
		if str(n.get("kind", "")) == "raider" and str(n.get("state", "alive")) == "alive" and markers.has("raider"):
			out.append({"kind": "mound", "id": int(n.id), "foot": markers["raider"].position, "radius": MOUND_R, "height": MOUND_H})
	return out

func _clear_egg(p) -> void:
	if p == _egg_at:
		return
	_egg_at = p
	tell_grass()

## The way the thief runs off, as stage_nest.c cp_stage_raid_open places it (CP_RAID_OPEN_SIDE_DEG 25 off its mound's bearing towards the herd's), from the nest to a little
## beyond where it is at the first step (CP_RAID_OPEN_M 14). Drawn only: the grass there is trodden low. test_first_loop.gd checks that the scout stands on it.
const TRAIL_M := 21.0
static func raid_trail(nest: Vector2, herd: Vector2, mound: Vector2) -> Array:
	var u := (mound - nest).normalized()
	var side := 1.0 if u.cross(herd - nest) >= 0.0 else -1.0
	return [nest, nest + u.rotated(side * deg_to_rad(25.0)) * TRAIL_M]

var trail: Array = []

func tell_grass() -> void:
	if grass == null:
		return
	if trail.size() == 2:
		grass.set_shader_parameter("trail", Vector4(trail[0].x, trail[0].y, trail[1].x, trail[1].y))
	var rows := _clear.duplicate()
	if _egg_at != null:
		rows.append(Vector4(_egg_at.x, _egg_at.y, CLEAR_EGG.x, CLEAR_EGG.y))
	grass.set_shader_parameter("bare_n", mini(rows.size(), 6))
	while rows.size() < 6:
		rows.append(Vector4(0, 0, -2, -1))
	grass.set_shader_parameter("bare_at", rows)

## `sites`: kind -> {pos} of the nests in the C state, plus the homes that are only drawn (zanco, garfio). `nest` is the player's: gates look at it.
func build(data, sites: Dictionary, nest = null, quality := 2) -> void:
	terrain_data = data
	tier = clampi(quality, 0, 2)
	if nest != null and sites.has("grazer") and sites.has("raider"):
		trail = raid_trail(nest, sites.grazer.pos, sites.raider.pos)
	var vis: bool = data.has_method("visual_ground")
	for kind in ["grazer", "raider", "zanco", "garfio"]:
		if not sites.has(kind) or kind in ["zanco", "garfio"] and not NestArt.EXTRA_HOMES:
			continue
		var p: Vector2 = sites[kind].pos
		gates[kind] = atan2(nest.x - p.x, nest.y - p.y) if nest != null else 0.0
		var node := MeshInstance3D.new()
		node.name = kind.capitalize() + "Nest"
		node.position = Vector3(p.x, data.visual_ground(p.x, p.y) if vis else data.ground(p.x, p.y), p.y)
		add_child(node)
		markers[kind] = node
		node.mesh = geometry(kind)
		node.visibility_range_end = NEAR_M
		var far := MeshInstance3D.new()
		far.name = "Far"
		far.mesh = _geometry(kind, data, p, 0, FAR_Q)
		far.visibility_range_begin = NEAR_M
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(far)
		if vis:
			var c: Vector2 = CLEAR[kind]
			_clear.append(Vector4(p.x, p.y, c.x, c.y))
			var worn := MeshInstance3D.new()
			worn.name = "Ground"
			worn.mesh = NestArt.ground_mesh(data, p, c.x * 0.85, c.y + 0.6, Color(EARTH_COLOUR[kind]), 0.9 if kind != "zanco" else 1.0)
			worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(worn)
		if kind == "raider":
			for k in range(1, NestArt.STAGES):       # every stage of the damage is made now: 30 to 100 ms each, which a bite would show as a hitch
				_geometry(kind, data, p, k, Q[tier])
				_geometry(kind, data, p, k, FAR_Q)
			var art := NestArt.new()
			art.setup(data, p, 1.0, 17)
			var egg := Egg.make()
			egg.name = "HeldEgg"
			egg.transform = art.held_egg(float(gates[kind]))
			egg.visible = false
			node.add_child(egg)
			held[kind] = egg
			var bar := _strip_node("HpBar", Vector2(BAR_W, 0.18), Color("c8523c"), 2)
			tracks[kind] = _strip_node("HpTrack", Vector2(BAR_W + 0.08, 0.26), Color(Palette.INK, 0.75), 0)
			losses[kind] = _strip_node("HpLost", Vector2(BAR_W, 0.18), Palette.BONE, 1)
			for strip in [tracks[kind], losses[kind], bar]:
				node.add_child(strip)
			bars[kind] = bar
			var name_label := Label3D.new()
			name_label.name = "MoundName"
			name_label.text = Strings.t("mound_name")
			name_label.font_size = 48
			name_label.pixel_size = NAME_PX     # about 0.4 m a line: readable from the path to the mound
			name_label.outline_size = 10
			name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			name_label.no_depth_test = true
			name_label.position = Vector3(0, 3.9, 0)
			node.add_child(name_label)
			names[kind] = name_label
