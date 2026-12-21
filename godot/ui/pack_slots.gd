extends Control
## A174 / FL7. Three shared slots beneath the minimap. C owns membership and health.
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")
const Palette := preload("res://ui/palette.gd")
const Art := preload("res://ui/journal_art.gd")
const BODIES := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]
const NAMES := ["Luma", "Neri", "Tilo", "Sira", "Mora", "Boro", "Numa", "Tara"]
signal recruit(id: int)
var rows: Array = []
var art: Node
var _state := {}
var _genome := {}
var _seed := 0
var _portrait_key := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art = Art.new()
	add_child(art)
	art.changed.connect(_portraits)
	var column := VBoxContainer.new()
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
		var details := VBoxContainer.new()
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
		rows.append({"id": -1, "portrait": portrait, "label": label, "health": health, "button": button, "key": ""})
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

func refresh(state: Dictionary, genome: Dictionary, seed: int) -> void:
	_state = state
	_genome = genome
	_seed = seed
	_portrait_key = "family:" + str(hash(genome))
	for row in rows:
		row.id = -1
	for member in state.get("pack", []):
		var k := int(member.slot)
		if k >= 0 and k < rows.size():
			rows[k].id = int(member.id)
	for row in rows:
		var id := int(row.id)
		var occupied: bool = id > 0 and id < state.entities.size()
		row.health.visible = occupied
		row.button.visible = occupied
		row.label.text = Strings.t("pack_empty") if not occupied else ""
		row.key = ""
		if not occupied:
			row.portrait.texture = null
			continue
		var e: Dictionary = state.entities[id]
		var family := bool(e.get("family", false))
		row.label.text = sibling_name(seed, id, int(e.get("lineage_species_id", 0))) if family else BODIES[clampi(int(e.species), 0, BODIES.size() - 1)].capitalize()
		row.health.max_value = float(e.hp_max)
		row.health.value = float(e.hp)
		row.health.get_meta("fill").bg_color = Palette.LICHEN if float(e.hp) >= 0.3 * float(e.hp_max) else Color("D9674A")
		row.health.tooltip_text = "%s  %d / %d" % [Strings.t("vital_health"), e.hp, e.hp_max]
		var distance := Vector2(float(e.x) - float(state.entities[0].x), float(e.z) - float(state.entities[0].z)).length()
		row.button.disabled = int(state.active) >= 0 or distance > 15.0
		row.button.tooltip_text = Strings.t("pack_fight") if int(state.active) >= 0 else (Strings.t("pack_range") if distance > 15.0 else Strings.t("pack_recall"))
		if family:
			row.key = _portrait_key
			art.request_genome(_portrait_key, genome)
		else:
			var body: String = BODIES[clampi(int(e.species), 0, BODIES.size() - 1)]
			row.key = "s:" + body
			art.request_portrait(body)
	_portraits()

func _portraits() -> void:
	for row in rows:
		row.portrait.texture = art.textures.get(row.key)
