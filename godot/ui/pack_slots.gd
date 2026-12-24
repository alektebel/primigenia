extends Control
## A174 / FL7. Three shared slots beneath the minimap. C owns membership and health.
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")
const Palette := preload("res://ui/palette.gd")
const Glyphs := preload("res://ui/glyphs.gd")
const Art := preload("res://ui/journal_art.gd")
const BODIES := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]
const NAMES := ["Luma", "Neri", "Tilo", "Sira", "Mora", "Boro", "Numa", "Tara"]
signal recruit(id: int)
signal find(id: int)               # the card of a friend that stayed at its home was clicked

const RESUME_M := 30.0             # core CP_PACK_RESUME: nearer than this it follows again by itself
const AWAY_A := 0.45               # STARTING VALUE: its portrait, faint (play_notes_test suri)
const NUDGE_S := 0.25
var rows: Array = []
var art: Node
var _state := {}
var _genome := {}
var _seed := 0
var _portrait_key := ""
var point_home := false            # the task is "send a sibling home": their buttons wear a copper edge

var column: VBoxContainer          # the cards; the camera keeps a fight clear of them (island.gd)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art = Art.new()
	add_child(art)
	art.changed.connect(_portraits)
	column = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.position = Vector2(-250, 200)
	column.size.x = 236
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	for k in 3:
		var card := PanelContainer.new()
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.05, 0.07, 0.06, 0.62)
		back.set_corner_radius_all(6)
		back.set_content_margin_all(6)
		card.add_theme_stylebox_override("panel", back)
		card.custom_minimum_size = Vector2(236, 76)
		column.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(72, 64)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(portrait)
		var way := Way.new()                 # which way it is, over the corner of its portrait
		way.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		way.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.add_child(way)
		card.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and bool(rows[k].away):
				find.emit(int(rows[k].id)))
		var details := VBoxContainer.new()
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		var label := Label.new()
		label.add_theme_font_override("font", Style.font_sans(true))
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", Palette.BONE)
		label.add_theme_color_override("font_shadow_color", Color(0.08, 0.1, 0.08))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
		details.add_child(label)
		var health := ProgressBar.new()
		health.custom_minimum_size.y = 8
		health.show_percentage = false
		var track := StyleBoxFlat.new()
		track.bg_color = Palette.INK
		health.add_theme_stylebox_override("background", track)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Palette.LICHEN
		health.add_theme_stylebox_override("fill", fill)
		health.set_meta("fill", fill)
		details.add_child(health)
		var button := Button.new()
		button.text = Strings.t("pack_home")
		button.add_theme_font_override("font", Style.font_sans())
		button.add_theme_font_size_override("font_size", 14)
		button.custom_minimum_size.y = 26
		details.add_child(button)
		button.modulate.a = 0.0
		var empty := TextureRect.new()       # a free place: the befriend glyph, faint, instead of "befriend an ally"
		empty.texture = Glyphs.tex("befriend")
		empty.custom_minimum_size = Vector2(28, 28)
		empty.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		empty.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		empty.modulate = Color(Palette.BONE, 0.4)
		empty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		empty.visible = false
		row.add_child(empty)
		row.move_child(empty, 0)
		rows.append({"id": -1, "card": card, "empty": empty, "portrait": portrait, "label": label, "health": health, "button": button, "key": "", "way": way, "away": false, "at": Vector2.ZERO})
		button.pressed.connect(func():
			if int(rows[k].id) > 0:
				recruit.emit(int(rows[k].id)))
		# Only pointer presses move; keyboard activation has no animation.
		button.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
				button.pivot_offset = button.size * 0.5
				button.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(button, "scale", Vector2.ONE * (0.97 if event.pressed else 1.0), 0.12))

static func sibling_name(seed: int, id: int, generation: int = 0) -> String:
	return NAMES[posmod(seed + id + 3 * generation, NAMES.size())]

## A friend's own name (review-feel F5): both recruited friends were called by their species, "Rondo". From the seed and the creature's id, so a save keeps it with no new
## data; from its own list, so it is never a sibling's name, now or after the next hatch (sibling names move with the generation). Two ids less than 16 apart never share one.
const FRIEND_NAMES := ["Rumo", "Tika", "Bruno", "Kela", "Pipo", "Yara", "Dumo", "Suri", "Olmo", "Nela", "Tambo", "Lira", "Koro", "Vera", "Musgo", "Alba"]
static func friend_name(seed: int, id: int) -> String:
	return FRIEND_NAMES[posmod(seed + 5 * id, FRIEND_NAMES.size())]

func refresh(state: Dictionary, genome: Dictionary, seed: int) -> void:
	_state = state
	_genome = genome
	_seed = seed
	_portrait_key = "family:" + str(hash(genome))
	for row in rows:
		row.id = -1
		row.away = false
	for member in state.get("pack", []):
		var k := int(member.slot)
		if k >= 0 and k < rows.size():
			rows[k].id = int(member.id)
			rows[k].away = str(member.get("mode", "")) == "home"
	for row in rows:
		var id := int(row.id)
		var occupied: bool = id > 0 and id < state.entities.size()
		row.health.visible = occupied
		row.button.visible = occupied
		row.label.text = ""
		row.empty.visible = not occupied
		row.key = ""
		if not occupied:
			row.portrait.texture = null
			row.portrait.visible = false
			row.way.visible = false
			continue
		row.portrait.visible = true
		var e: Dictionary = state.entities[id]
		var family := bool(e.get("family", false))
		row.label.text = sibling_name(seed, id, int(e.get("lineage_species_id", 0))) if family else friend_name(seed, id)
		row.health.max_value = float(e.hp_max)
		row.health.value = float(e.hp)
		row.health.get_meta("fill").bg_color = Palette.LICHEN if float(e.hp) >= 0.3 * float(e.hp_max) else Color("D9674A")
		row.health.tooltip_text = "%s  %d / %d" % [Strings.t("vital_health"), e.hp, e.hp_max]
		var distance := Vector2(float(e.x) - float(state.entities[0].x), float(e.z) - float(state.entities[0].z)).length()
		row.away = bool(row.away) and distance > RESUME_M
		row.at = Vector2(float(e.x) - float(state.entities[0].x), float(e.z) - float(state.entities[0].z))
		row.portrait.self_modulate.a = AWAY_A if row.away else 1.0
		row.way.visible = row.away
		row.card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if row.away else Control.CURSOR_ARROW
		row.button.disabled = int(state.active) >= 0 or distance > 15.0
		row.button.tooltip_text = Strings.t("pack_fight") if int(state.active) >= 0 else (Strings.t("pack_range") if distance > 15.0 else Strings.t("pack_recall"))
		_edge(row.button, point_home and family and not row.button.disabled)
		if family:
			row.key = _portrait_key
			art.request_genome(_portrait_key, genome)
		else:
			var body: String = BODIES[clampi(int(e.species), 0, BODIES.size() - 1)]
			row.key = "s:" + body
			art.request_portrait(body)
	_portraits()

## The nearest friend that stayed at its home and is too far to follow by itself, or -1.
func away_id() -> int:
	var best := -1
	var near := INF
	for row in rows:
		if int(row.id) > 0 and bool(row.away) and (row.at as Vector2).length() < near:
			near = (row.at as Vector2).length()
			best = int(row.id)
	return best

func nudge_away() -> void:
	for row in rows:
		if bool(row.away):
			row.card.modulate = Color(1.7, 1.5, 1.2)
			row.card.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(row.card, "modulate", Color.WHITE, NUDGE_S)

## A copper arrow: the way to a friend, as the camera sees it.
class Way extends Control:
	var angle := 0.0                 # 0 = up: straight ahead
	func _draw() -> void:
		var c := size - Vector2(13, 13)
		var tip := Vector2.UP.rotated(angle)
		var side := tip.orthogonal()
		var pts := PackedVector2Array([c + tip * 12.0, c - tip * 8.0 + side * 8.0, c - tip * 3.0, c - tip * 8.0 - side * 8.0])
		var ring := pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, Color(Palette.INK, 0.8), 4.0, true)
		draw_colored_polygon(pts, Palette.COPPER)

func _aim() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var f := -cam.global_transform.basis.z
	var r := cam.global_transform.basis.x
	for row in rows:
		if bool(row.away):
			var d := Vector3(row.at.x, 0.0, row.at.y)
			var a := atan2(d.dot(r), d.dot(Vector3(f.x, 0.0, f.z).normalized()))
			if absf(angle_difference(a, row.way.angle)) > 0.02:
				row.way.angle = a
				row.way.queue_redraw()

## "Send home" is written only where it can be wanted: on the card under the pointer, and on the siblings while the task asks for a free place.
func _process(dt: float) -> void:
	_aim()
	var mouse := get_viewport().get_mouse_position()
	for row in rows:
		var on: bool = row.button.visible and (row.button.has_focus() or row.card.get_global_rect().has_point(mouse) or (point_home and row.button.has_theme_stylebox_override("normal")))
		row.button.modulate.a = Style.approach(row.button.modulate.a, 1.0 if on else 0.0, dt, 0.12)

func _edge(button: Button, on: bool) -> void:
	if on == button.has_theme_stylebox_override("normal"):
		return
	if not on:
		button.remove_theme_stylebox_override("normal")
		return
	var box: StyleBox = button.get_theme_stylebox("normal").duplicate()
	if box is StyleBoxFlat:
		box.border_color = Palette.COPPER
		box.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", box)

func _portraits() -> void:
	for row in rows:
		row.portrait.texture = art.textures.get(row.key)
