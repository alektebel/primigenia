extends Control
## The end of the alpha (A240): one calm card when the prologue's last task is done. Thanks, "this is the end of the alpha",
## how to send notes, two buttons (keep playing, main menu). Opens by an event, not a key: it fades in over 200 ms
## ease-out (instant with reduced motion); the buttons press at 0.97. Esc or Enter keeps playing, with no animation.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")

signal keep_playing
signal main_menu_requested

const FADE_S := 0.2
const PRESS_SCALE := 0.97

var open := false
var keep_button: Button
var menu_button: Button
var title: Label
var body: Label
var done_list: Label
var notes: Label
var _panel: PanelContainer
var _tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Palette.make_theme()
	visible = false
	var veil := ColorRect.new()
	veil.color = Color(Palette.INK, 0.62)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(Style.u(560.0), 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(Style.u(28.0)))
	_panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(Style.u(14.0)))
	margin.add_child(col)
	title = _label("", 30, Palette.GOLD)
	body = _label("", 18, Palette.BONE)
	notes = _label("", 15, Palette.FOG)
	col.add_child(title)
	col.add_child(body)
	done_list = _label("", 17, Palette.LICHEN)
	col.add_child(done_list)
	col.add_child(notes)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(Style.u(14.0)))
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	menu_button = _button(row, "end_menu", func() -> void: main_menu_requested.emit())
	keep_button = _button(row, "end_keep", keep)
	_texts()

func _game() -> Node:
	return get_node("/root/Game")

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(Style.u(size)))
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(row: Control, key: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = key
	b.text = Strings.t(key)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(Style.u(150.0), Style.u(40.0))
	b.pressed.connect(cb)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func() -> void: b.scale = Vector2(PRESS_SCALE, PRESS_SCALE))
	b.button_up.connect(func() -> void: b.scale = Vector2.ONE)
	row.add_child(b)
	return b

func _texts() -> void:
	title.text = Strings.t("end_title")
	body.text = Strings.t("end_body")
	var lines: PackedStringArray = []
	for id in ["egg_back", "friend", "recruit", "nest", "evolve", "giant"]:
		lines.append("✓\u00a0" + Strings.t("end_did_" + id))
	done_list.text = "   ".join(lines)
	notes.text = Strings.t("end_notes")
	keep_button.text = Strings.t("end_keep")
	menu_button.text = Strings.t("end_menu")

## `minutes` of play (0 = not said): the card lists what the prologue was, all of it done.
func show_card(minutes := 0) -> void:
	if open:
		return
	_texts()
	if minutes > 0:
		done_list.text += "   " + Strings.t("end_time", [minutes])
	open = true
	visible = true
	_game().modal_open = true
	if _tween != null:
		_tween.kill()
	if Style.reduced_motion():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, FADE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	keep_button.grab_focus.call_deferred()

func keep() -> void:
	if not open:
		return
	open = false
	visible = false
	_game().modal_open = false
	keep_playing.emit()

## Esc, Enter or Space (or a gamepad A / B) with the card open keeps playing (a key press: no animation). It is a decision card with two visible buttons, so a stray key does not dismiss it.
func handle_input(e: InputEvent) -> bool:
	if not open:
		return false
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ESCAPE or e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER or e.keycode == KEY_SPACE):
		keep()
	elif e is InputEventJoypadButton and e.pressed and (e.button_index == JOY_BUTTON_A or e.button_index == JOY_BUTTON_B):
		keep()
	return true
