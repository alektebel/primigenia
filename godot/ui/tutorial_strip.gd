extends Control
## The guided first steps on screen (docs/briefs/first-steps.md): one dark strip low in the middle with a mouse or key picture, one sentence and a skip button, plus a
## copper frame round the thing the sentence talks about. When the frame says it all (a button to click) there is no sentence: only the frame and a mouse beside it. It takes no mouse except on its button and never the keyboard focus. Fades 180 ms ease-out; nothing
## scales but the button's press (0.97, pointer only). The stage has one, the nest editor another; game/stage/first_steps.gd fills both.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")

signal skipped

const FADE_S := 0.18
const HEIGHT := 50.0
const FONT := 21.0
const LOW := 64.0                    # u from the bottom edge to the strip's lower edge: over the whisper line, under the skill bar
const HIGH := 214.0                  # u from the top: under the cards; for the song and whenever the skill keys take the low place
const BUTTON_H := 32.0

var want := false
var text := ""
var icon := ""                       # "left", "right" (the lit part of a mouse), "drag" (right button and arrows), or a key's name
var strong := false                  # the step has waited: copper edge
var done := false                    # the tick mark
var first := false                   # a start step: the button says "skip"; later the cross and Y are known
var high := false
var frames: Array = []               # Rect2 on screen to put a copper frame round
var spot: Variant = null             # Vector2: a ring on the ground, "click here"
var button: Button
var _a := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button = Button.new()
	button.focus_mode = Control.FOCUS_NONE          # a focused button would hold the keyboard (Game.movement_blocked)
	button.add_theme_font_override("font", Style.font_sans())
	for st in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(Palette.BONE, {"normal": 0.08, "hover": 0.18, "pressed": 0.26}[st])
		box.set_corner_radius_all(5)
		box.content_margin_left = 10
		box.content_margin_right = 10
		button.add_theme_stylebox_override(st, box)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(c, Color(Palette.BONE, 0.86 if c == "font_color" else 1.0))
	button.pressed.connect(func() -> void: skipped.emit())
	button.gui_input.connect(func(e: InputEvent) -> void:      # as pack_slots.gd: only a pointer press moves
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			button.pivot_offset = button.size * 0.5
			button.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(button, "scale", Vector2.ONE * (0.97 if e.pressed else 1.0), 0.12))
	button.visible = false
	add_child(button)

func shown() -> bool:
	return want and _a > 0.5

## Gone at once (the skip key: keyboard actions do not animate).
func cut() -> void:
	want = false
	_a = 0.0
	visible = false
	button.visible = false

func _icon_w() -> float:
	if icon == "":
		return 0.0
	if icon in ["left", "right", "drag"]:
		return Style.u(46.0 if icon == "drag" else 34.0)
	return Style.text_width(Style.font_sans(true), icon, Style.u(18.0)) + Style.u(32.0)

func strip_rect() -> Rect2:
	var w := Style.u(20.0) + _icon_w() + Style.text_width(Style.font_sans(true), text, Style.u(FONT)) + Style.u(18.0) + button.size.x + Style.u(12.0)
	var h := Style.u(HEIGHT)
	var y := Style.u(HIGH) if high else size.y - Style.u(LOW) - h
	return Rect2(Vector2((size.x - w) * 0.5, y), Vector2(w, h))

func _process(dt: float) -> void:
	_a = Style.approach(_a, 1.0 if want else 0.0, dt, FADE_S)
	visible = _a > 0.01
	button.visible = visible and want and text != ""
	if not visible:
		return
	button.text = Strings.t("fs_skip") if first else "×"      # said in the start steps; after that the cross and Y are known
	button.tooltip_text = "" if first else Strings.t("fs_skip")
	button.add_theme_font_size_override("font_size", int(Style.u(15.0 if first else 22.0)))
	button.size = Vector2(button.get_combined_minimum_size().x, Style.u(BUTTON_H))
	button.modulate.a = Style.ease_out(_a)
	var r := strip_rect()
	button.position = Vector2(r.end.x - button.size.x - Style.u(12.0), r.position.y + (r.size.y - button.size.y) * 0.5)
	queue_redraw()

func _draw() -> void:
	var a := Style.ease_out(_a)
	if a <= 0.01:
		return
	if not done:
		if text == "" and icon == "left" and frames.size() == 1:      # the sentence has its own mouse
			var at: Rect2 = frames[0]
			var beside := at.end.x + Style.u(36.0) < size.x
			_mouse(Vector2(at.end.x + Style.u(20.0), at.get_center().y) if beside else Vector2(at.get_center().x, at.position.y - Style.u(22.0)), "left", a)
		for f: Rect2 in frames:
			draw_rect(f, Color(Palette.INK, 0.5 * a), false, Style.u(6.0))
			draw_rect(f, Color(Palette.COPPER, a), false, Style.u(3.5 if strong else 2.5))
		if spot is Vector2:
			Style.circle_outline(self, spot, Style.u(20.0), Color(Palette.COPPER, a), Style.u(3.0), Color(Palette.COPPER, 0.22 * a))
			_mouse(spot + Vector2(Style.u(36.0), -Style.u(8.0)), "left", a)
	if text == "":
		return
	var r := strip_rect()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.07, 0.06, 0.84 * a)
	box.set_corner_radius_all(int(Style.u(8.0)))
	if strong and not done:
		box.border_color = Color(Palette.COPPER, a)
		box.set_border_width_all(int(Style.u(2.0)))
	draw_style_box(box, r)
	var mid := r.position.y + r.size.y * 0.5
	var x := r.position.x + Style.u(20.0)
	var iw := _icon_w()
	if done:
		var c := Vector2(x + minf(iw, Style.u(34.0)) * 0.5 - Style.u(4.0), mid)
		draw_polyline(PackedVector2Array([c + Vector2(-Style.u(8.0), 0), c + Vector2(-Style.u(2.0), Style.u(7.0)), c + Vector2(Style.u(9.0), -Style.u(8.0))]), Color(Palette.LICHEN, a), Style.u(3.5), true)
	elif icon in ["left", "right", "drag"]:
		_mouse(Vector2(x + (Style.u(17.0) if icon == "drag" else Style.u(10.0)), mid), icon, a)
	elif icon != "":
		var k := Rect2(Vector2(x, mid - Style.u(15.0)), Vector2(iw - Style.u(12.0), Style.u(30.0)))
		var cap := StyleBoxFlat.new()
		cap.bg_color = Color(Palette.BONE, a)
		cap.set_corner_radius_all(int(Style.u(5.0)))
		draw_style_box(cap, k)
		Style.put(self, Style.font_sans(true), Vector2(k.position.x, mid + Style.u(6.0)), icon, HORIZONTAL_ALIGNMENT_CENTER, k.size.x, int(Style.u(18.0)), Color(Palette.INK, a))
	Style.text(self, Style.font_sans(true), Vector2(x + iw, mid + Style.u(7.0)), text, Style.u(FONT), Color(Palette.LICHEN if done else Palette.BONE, a))

## A mouse seen from above, `part` lit in copper.
func _mouse(c: Vector2, part: String, a: float) -> void:
	draw_mouse(self, c, part, a)

static func draw_mouse(on: Control, c: Vector2, part: String, a: float) -> void:
	var w := Style.u(20.0)
	var h := Style.u(29.0)
	var r := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	var body := StyleBoxFlat.new()
	body.bg_color = Color(Palette.BONE, a)
	body.set_corner_radius_all(int(Style.u(9.0)))
	on.draw_style_box(body, r)
	if part != "wheel":
		var lit := StyleBoxFlat.new()
		lit.bg_color = Color(Palette.COPPER, a)
		var left := part == "left"
		if left:
			lit.corner_radius_top_left = int(Style.u(9.0))
		else:
			lit.corner_radius_top_right = int(Style.u(9.0))
		on.draw_style_box(lit, Rect2(r.position + Vector2(0.0 if left else w * 0.5, 0), Vector2(w * 0.5, h * 0.45)))
	on.draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.position.y + h * 0.45), Color(Palette.INK, 0.8 * a), Style.u(1.4))
	on.draw_line(Vector2(r.position.x, r.position.y + h * 0.45), Vector2(r.end.x, r.position.y + h * 0.45), Color(Palette.INK, 0.8 * a), Style.u(1.4))
	var lit_wheel := part == "wheel"
	on.draw_line(Vector2(c.x, r.position.y + h * 0.13), Vector2(c.x, r.position.y + h * 0.34), Color(Palette.COPPER if lit_wheel else Palette.INK, a), Style.u(5.0 if lit_wheel else 3.0))
	if part == "drag":
		for s: float in [-1.0, 1.0]:
			var tip := c + Vector2(s * (w * 0.5 + Style.u(9.0)), 0)
			on.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * Style.u(6.0), -Style.u(5.0)), tip + Vector2(-s * Style.u(6.0), Style.u(5.0))]), Color(Palette.COPPER, a))
