extends Control
## The pause screen (A266.5, docs/briefs/alpha-shell.md): Continue, Controls, volume, language, Quit. Nothing else, and no title: the still world behind the
## veil says "paused". Drawn like the rest of the diegetic UI: words over the veil, a copper tick at the focused row, no panel.
## Keyboard: Up/Down or W/S move, Enter/Space choose, Left/Right or A/D change volume and language, Esc continues. The pointer's hover is the focus.
## Motion: the screen comes in by opacity only (180 ms, ease-out) when a click opened it, at once when a key did; a pointer press shrinks the word to 0.97.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")
const Glyphs := preload("res://ui/glyphs.gd")

signal continue_requested
signal controls_requested
signal quit_requested
signal language_changed

const ROWS := ["continue", "controls", "volume", "language", "quit"]
const LANGS := [["en", "English"], ["es", "Español"]]      # each in its own name: whoever cannot read the other one finds it
const X := 96.0
const ROW_H := 52.0
const FONT := 28.0
const BAR_X := 146.0
const BAR_W := 220.0
const STEP := 0.05
const FADE_S := 0.18
const PRESS := 0.97

var audio
var open := false
var focus := 0
var _a := 0.0
var _press := -1                       # the row the pointer holds down
var _drag := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func open_screen(by_key := true) -> void:
	open = true
	visible = true
	focus = 0
	_press = -1
	_drag = false
	_a = 1.0 if by_key else 0.0
	queue_redraw()

func close_screen() -> void:
	open = false
	visible = false
	_drag = false

func focused_id() -> String:
	return ROWS[focus]

# --- geometry ----------------------------------------------------------------------------------------------------------

func row_y(i: int) -> float:             # the baseline of a row; the block stands in the middle of the height
	return size.y * 0.5 + (i - (ROWS.size() - 1) * 0.5) * Style.u(ROW_H) + Style.u(FONT) * 0.35

func bar_rect() -> Rect2:
	var y := row_y(2) - Style.u(FONT) * 0.35
	return Rect2(Style.u(BAR_X), y - Style.u(12.0), Style.u(BAR_W), Style.u(24.0))

func speaker_rect() -> Rect2:
	var s := Style.u(34.0)
	return Rect2(Style.u(X) - Style.u(3.0), row_y(2) - Style.u(FONT) * 0.35 - s * 0.5, s, s)

func _word_rect(i: int, x: float, word: String) -> Rect2:
	var f := Style.font_sans(true)
	var px := int(Style.u(FONT))
	return Rect2(x, row_y(i) - f.get_ascent(px), Style.text_width(f, word, px), f.get_height(px))

func lang_rect(k: int) -> Rect2:
	var x := Style.u(X)
	for j in k:
		x += _word_rect(3, x, LANGS[j][1]).size.x + Style.u(28.0)
	return _word_rect(3, x, LANGS[k][1])

## Everything drawn, for the clipping test: row id -> rectangles.
func content_rects() -> Dictionary:
	return {"continue": [_word_rect(0, Style.u(X), Strings.t("continue"))], "controls": [_word_rect(1, Style.u(X), Strings.t("controls"))],
		"volume": [speaker_rect(), bar_rect()], "language": [lang_rect(0), lang_rect(1)], "quit": [_word_rect(4, Style.u(X), Strings.t("quit"))]}

func row_at(p: Vector2) -> int:
	if p.x < Style.u(X - 40.0) or p.x > Style.u(BAR_X + BAR_W + 24.0):
		return -1
	for i in ROWS.size():
		if absf(p.y - (row_y(i) - Style.u(FONT) * 0.35)) <= Style.u(ROW_H) * 0.5:
			return i
	return -1

# --- what it does ------------------------------------------------------------------------------------------------------

func volume() -> float:
	return audio.get_volume("master") if audio else 0.5

func muted() -> bool:
	return audio.is_muted() if audio else false

func set_volume(v: float) -> void:
	v = clampf(snappedf(v, STEP), 0.0, 1.0)
	if audio and not is_equal_approx(v, volume()):
		if muted():
			audio.set_mute(false)          # moving the slider is asking to hear it
		audio.set_volume("master", v)
		audio.sample()
	queue_redraw()

func toggle_mute() -> void:
	if audio:
		audio.set_mute(not muted())
		audio.sample()
	queue_redraw()

func set_language(code: String) -> void:
	if Strings.language() == code:
		return
	var g := get_node_or_null("/root/Game")
	if g != null:
		g.settings["language"] = code
		g.save_settings()
	language_changed.emit()
	queue_redraw()

func activate(id: String) -> void:
	match id:
		"continue":
			continue_requested.emit()
		"controls":
			controls_requested.emit()
		"volume":
			toggle_mute()
		"language":
			set_language("en" if Strings.language() == "es" else "es")
		"quit":
			quit_requested.emit()

# --- input -------------------------------------------------------------------------------------------------------------

## While it is open every key and click is its own; true = taken.
func handle_input(e: InputEvent) -> bool:
	if not open:
		return false
	if e is InputEventMouseMotion:
		if _drag:
			_drag_to(e.position)
			return true
		var i := row_at(e.position)
		if i >= 0 and i != focus:
			focus = i
			queue_redraw()
		return true
	if e is InputEventMouseButton:
		if e.button_index != MOUSE_BUTTON_LEFT:
			return true
		if e.pressed:
			_press = row_at(e.position)
			if _press >= 0:
				focus = _press
			if _press == 2 and bar_rect().grow(Style.u(8.0)).has_point(e.position):
				_drag = true
				_press = -1
				_drag_to(e.position)
		else:
			var was := _press
			_press = -1
			if _drag:
				_drag = false
			elif was >= 0 and row_at(e.position) == was:
				if was == 3:
					for k in LANGS.size():
						if lang_rect(k).grow(Style.u(8.0)).has_point(e.position):
							set_language(LANGS[k][0])
				elif was != 2 or speaker_rect().grow(Style.u(8.0)).has_point(e.position):
					activate(ROWS[was])
		queue_redraw()
		return true
	if e is InputEventKey and e.pressed:
		var code: Key = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		var side := 0
		match code:
			KEY_ESCAPE:
				if not e.echo:
					continue_requested.emit()
				return true
			KEY_UP, KEY_W:
				focus = (focus - 1 + ROWS.size()) % ROWS.size()
			KEY_DOWN, KEY_S:
				focus = (focus + 1) % ROWS.size()
			KEY_LEFT, KEY_A:
				side = -1
			KEY_RIGHT, KEY_D:
				side = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if not e.echo:
					activate(ROWS[focus])
				return true
			_:
				return false
		if side != 0 and ROWS[focus] == "volume":
			set_volume(volume() + side * STEP)
		elif side != 0 and ROWS[focus] == "language":
			set_language(LANGS[0 if side < 0 else 1][0])
		queue_redraw()
		return true
	return false

func _drag_to(p: Vector2) -> void:
	var r := bar_rect()
	set_volume((p.x - r.position.x) / r.size.x)

# --- drawing -----------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if open and _a < 1.0:
		_a = Style.approach(_a, 1.0, dt, FADE_S)
		queue_redraw()

func _word(i: int, x: float, word: String, bright: bool, a: float) -> Rect2:
	var r := _word_rect(i, x, word)
	var k := PRESS if _press == i else 1.0
	var c := r.get_center()
	draw_set_transform(c - c * k, 0.0, Vector2(k, k))
	Style.text(self, Style.font_sans(true), Vector2(x, row_y(i)), word, int(Style.u(FONT)), Color(Palette.BONE, (1.0 if bright else 0.78) * a))
	draw_set_transform(Vector2.ZERO)
	return r

func _draw() -> void:
	var a := Style.ease_out(_a)
	if not open or a < 0.01:
		return
	var tick_y := row_y(focus) - Style.u(FONT) * 0.32
	Style.line(self, Vector2(Style.u(X - 34.0), tick_y), Vector2(Style.u(X - 14.0), tick_y), Color(Palette.COPPER, a), Style.u(2.4))
	_word(0, Style.u(X), Strings.t("continue"), focus == 0, a)
	_word(1, Style.u(X), Strings.t("controls"), focus == 1, a)
	_word(4, Style.u(X), Strings.t("quit"), focus == 4, a)
	# volume: the speaker is the label and the mute button
	var loud := not muted()
	var on := focus == 2
	Glyphs.draw(self, "sound" if loud and volume() > 0.0 else "mute", speaker_rect().get_center(), 34.0 * (PRESS if _press == 2 else 1.0), Color(Palette.BONE, (1.0 if on else 0.78) * a))
	var r := bar_rect()
	var cy := r.get_center().y
	var kx := r.position.x + r.size.x * volume()
	Style.line(self, Vector2(r.position.x, cy), Vector2(r.end.x, cy), Color(Palette.BONE, 0.34 * a), Style.u(2.0))
	if loud:
		draw_line(Vector2(r.position.x, cy), Vector2(kx, cy), Color(Palette.BONE, (1.0 if on else 0.78) * a), Style.u(3.0), true)
	draw_circle(Vector2(kx, cy), Style.u(8.0) + 1.5, Color(Palette.INK, 0.5 * a))
	draw_circle(Vector2(kx, cy), Style.u(8.0), Color(Palette.BONE, a if loud else 0.5 * a))
	# language: the chosen one is underlined
	for k in LANGS.size():
		var chosen: bool = Strings.language() == LANGS[k][0]
		var lr := _word(3, lang_rect(k).position.x, LANGS[k][1], chosen, a if chosen else a * 0.75)
		if chosen:
			var uy := row_y(3) + Style.u(7.0)
			Style.line(self, Vector2(lr.position.x, uy), Vector2(lr.end.x, uy), Color(Palette.COPPER, a), Style.u(2.0))
