extends Node3D
# FL1: visual-only compositions from the existing flora prop mesher. Height is the 2.5m placement-test marker (A158).
# FL2: the C nest state (state.nests, ids 3200+k) drives a bar above a living raider mound that drops with each bite, and the mound turns to
# flat remains when it breaks (event 34, move 1). The grazers' nest and the home have no bar (hp 0 in C: never a target).
const Generator := preload("res://game/island/flora_mesh.gd")
const Strings := preload("res://ui/strings.gd")
var reeds := {}
var terrain_data
var markers := {}
var bars := {}            # kind -> MeshInstance3D (the hp bar fill)
var broken := {}          # kind -> true once the remains mesh is shown
var names := {}           # kind -> Label3D that says what the lump is (ALPHA-6, note 154955 "what is this?")
const BAR_W := 2.4

## The bar model: fill 0..1 of a nest dictionary from the C state (hp / hp_max); 0 for a nest with no hp, and "show" only while it stands.
static func bar_model(n: Dictionary) -> Dictionary:
	var hp_max := float(n.get("hp_max", 0.0))
	if hp_max <= 0.0:
		return {"show": false, "fill": 0.0}
	var fill := clampf(float(n.get("hp", 0.0)) / hp_max, 0.0, 1.0)
	return {"show": str(n.get("state", "alive")) == "alive", "fill": fill}

## The remains: the same lump pressed flat and darker (no new asset).
func remains_geometry(kind: String) -> ArrayMesh:
	var gen := Generator.new()
	gen.begin(0)
	var colour := (Color("8b9d62") if kind == "grazer" else Color("b59b85")).darkened(0.45).srgb_to_linear()
	gen.lump(Vector3(0, 0.15, 0), Vector3(2.4, 0.3, 2.4), colour, 12)
	return gen.finish()

func apply_state(nests: Array) -> void:
	for n in nests:
		if str(n.get("kind", "")) in ["grazer", "raider"] and terrain_data != null:
			var id := int(n.get("food_id", 0))
			if not reeds.has(id):
				var reed := MeshInstance3D.new()
				reed.name = "SapReeds"
				var gen := Generator.new()
				gen.begin(0)
				for j in 3:
					var base := Vector3((j - 1) * 0.4, 0, 0)
					var tip := base + Vector3.UP * (1.6 + j * 0.2)
					gen.rod(base, tip, 0.055, 0.025, Color("8b9d62").srgb_to_linear(), 5)
					gen.lump(tip, Vector3(0.12, 0.22, 0.12), Color("deb66c").srgb_to_linear(), 6)
				if str(n.kind) == "raider":
					gen.begin(0)
					gen.lump(Vector3.UP * 0.4, Vector3(0.32, 0.42, 0.32), Color("eadcb8").srgb_to_linear(), 12)
				reed.mesh = gen.finish()
				reed.position = Vector3(float(n.food_x), terrain_data.ground(float(n.food_x), float(n.food_z)), float(n.food_z))
				add_child(reed)
				var label := Label3D.new()
				label.text = Strings.t("egg_label") if str(n.kind) == "raider" else Strings.t("reeds_label")
				label.position.y = 2.5
				label.font_size = 32
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				reed.add_child(label)
				reeds[id] = reed
			reeds[id].position = Vector3(float(n.food_x), terrain_data.ground(float(n.food_x), float(n.food_z)), float(n.food_z))
			reeds[id].visible = int(n.get("food_left", 0)) > 0
		var kind := str(n.get("kind", ""))
		if not markers.has(kind):
			continue
		var model := bar_model(n)
		if bars.has(kind):
			var bar: MeshInstance3D = bars[kind]
			bar.visible = bool(model.show)
			bar.scale.x = maxf(0.001, float(model.fill))
		if names.has(kind):
			names[kind].visible = bool(model.show)
		if str(n.get("state", "alive")) == "broken" and not broken.has(kind):
			broken[kind] = true
			markers[kind].mesh = remains_geometry(kind)
			if bars.has(kind):
				bars[kind].visible = false

func geometry(kind: String) -> ArrayMesh:
	var gen := Generator.new()
	gen.begin(0)
	var colour := Color("8b9d62").srgb_to_linear() if kind == "grazer" else Color("b59b85").srgb_to_linear()
	gen.lump(Vector3(0, 0.4, 0), Vector3(2.2, 0.7, 2.2), colour, 12)
	for k in 12:
		var angle := k * TAU / 12.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		if kind == "grazer":
			var base := radial * 1.8
			gen.rod(base, base + Vector3.UP * 2.5, 0.055, 0.025, colour, 5)
			gen.rod(base + Vector3.UP * 2.1, base + Vector3.UP * 2.5, 0.13, 0.1, colour.lightened(0.15), 5)
		else:
			var a := radial * 0.6 + Vector3.UP * 0.7
			var b := radial * 2.1 + Vector3.UP * 0.25
			gen.rod(a, b, 0.12, 0.12, colour.lightened(0.2), 6)
			gen.lump(b, Vector3.ONE * 0.2, colour.lightened(0.2), 6)
			gen.rod(radial * 1.0 + Vector3.UP * 0.6, radial * 1.3 + Vector3.UP * 2.5, 0.2, 0.0, colour.darkened(0.15), 6)
	return gen.finish()

func build(data, sites: Dictionary) -> void:
	terrain_data = data
	for kind in ["grazer", "raider"]:
		if not sites.has(kind):
			continue
		var p: Vector2 = sites[kind].pos
		var node := MeshInstance3D.new()
		node.name = kind.capitalize() + "Nest"
		node.mesh = geometry(kind)
		node.position = Vector3(p.x, data.ground(p.x, p.y), p.y)
		add_child(node)
		markers[kind] = node
		if kind == "raider":
			var bar := MeshInstance3D.new()
			bar.name = "HpBar"
			var quad := QuadMesh.new()
			quad.size = Vector2(BAR_W, 0.18)
			bar.mesh = quad
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("c8523c")
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.no_depth_test = true
			bar.material_override = mat
			bar.position = Vector3(0, 3.2, 0)
			bar.visible = false
			node.add_child(bar)
			bars[kind] = bar
			var name_label := Label3D.new()
			name_label.name = "MoundName"
			name_label.text = Strings.t("mound_name")
			name_label.font_size = 48
			name_label.pixel_size = 0.009     # about 0.4 m a line: readable from the path to the mound
			name_label.outline_size = 10
			name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			name_label.no_depth_test = true
			name_label.position = Vector3(0, 3.9, 0)
			node.add_child(name_label)
			names[kind] = name_label
