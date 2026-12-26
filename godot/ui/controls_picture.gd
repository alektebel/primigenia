extends Control
## The one picture of the controls (A266.5): the part of the keyboard the prologue uses and a mouse, a glyph on every key that does something.
## It cannot lie: each key is read from the InputMap when it is drawn and lights at its physical place on the board, with the letter printed on the player's own
## keyboard. Move an action to another key and the picture moves with it. Glyphs are the ones the HUD uses for the same thing.
## No sentence. Point at a key, or press it, and its word appears under the board. Esc, Enter or a click outside closes it.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")
const Glyphs := preload("res://ui/glyphs.gd")

signal closed

## action of the InputMap -> glyph and word. Mouse actions carry two rows when the button does two things.
const SHOWN := [
	["move_forward", "up", "ctl_walk"], ["move_left", "left", "ctl_walk"], ["move_back", "down", "ctl_walk"], ["move_right", "right", "ctl_walk"],
	["sprint", "run", "ctl_run"], ["walk", "sneak", "ctl_sneak"], ["guard", "jump", "ctl_jump"], ["dodge_right", "act", "ctl_act"],
	["ability_1", "sing", "ctl_sing"], ["ability_2", "sing", "ctl_sing"], ["ability_3", "sing", "ctl_sing"],
	["gift", "leaf", "ctl_gift"], ["verb_recruit", "nest", "ctl_join"], ["verb_eat", "eat", "ctl_eat"], ["dig", "dig", "ctl_dig"],
	["journal", "journal", "journal"], ["dev_note", "note", "ctl_note"], ["pause_menu", "pause", "ctl_pause"],
	["walk_to", "paw", "ctl_walk"], ["walk_to", "bite", "ctl_bite"], ["camera_orbit", "turn", "ctl_turn"], ["camera_orbit", "dash", "ctl_dash"], ["zoom_in", "zoom", "ctl_zoom"],
]
## Player actions of the key legend that the picture leaves out, and why (pause_test fails when an action is in neither list).
const LEFT_OUT := {
	"run": "the same as sprint, on another key", "verb_attack": "a click on the foe bites", "verb_befriend": "the herd's call starts the song", "verb_observe": "shown on the verb bar, no task needs it",
	"verb_intimidate": "shown on the verb bar, no task needs it", "ability_4": "a step in the song: the song shows it", "gift_cycle": "the first gift is the right one", "loadout": "no task needs it",
	"dodge_left": "only the old duel", "radial_reopen": "only the old duel", "quest_card": "folds the task card", "family_tree": "a page of the journal's world, no task needs it", "legend_hold": "the full list of keys",
	"camera_reset": "a middle click does it", "camera_landscape": "no task needs it", "camera_view_1": "no task needs it", "camera_view_2": "no task needs it", "camera_view_3": "no task needs it",
}
const LAYOUT := [        # physical keys by row: x of the first key, then the keys (width 1); the wide ones are in WIDE
	[0.0, [KEY_QUOTELEFT, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]],
	[1.5, [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I]],
	[1.75, [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K]],
	[2.25, [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M]],
]
const WIDE := {KEY_ESCAPE: Rect2(0, -1.3, 1, 1), KEY_TAB: Rect2(0, 1, 1.5, 1), KEY_CAPSLOCK: Rect2(0, 2, 1.75, 1), KEY_SHIFT: Rect2(0, 3, 2.25, 1), KEY_CTRL: Rect2(0, 4, 1.25, 1),
	KEY_META: Rect2(1.25, 4, 1.25, 1), KEY_ALT: Rect2(2.5, 4, 1.25, 1), KEY_SPACE: Rect2(3.75, 4, 5.5, 1)}
const BOARD := Vector2(9.75, 6.3)       # in keys, with the Esc row
const MOUSE_W := 5.4                    # the mouse and its glyphs, in keys
const UNIT := 66.0                      # u per key, less when the window or the size of the signs leaves no room
const PAD := 40.0

var open := false
var pointed := ""                       # "k<physical>" or "m<button>": the key whose word is said
var _still := false                     # evidence: ignore the real pointer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func open_picture() -> void:
	open = true
	visible = true
	pointed = ""
	queue_redraw()

func close_picture() -> void:
	if not open:
		return
	open = false
	visible = false
	closed.emit()

# --- the model: what is lit, from the InputMap ---------------------------------------------------------------------------

## [{id, action, physical | button, label, marks: [[glyph, word]]}], one per lit key or button.
static func entries() -> Array:
	var by := {}
	var out: Array = []
	for row in SHOWN:
		if not InputMap.has_action(row[0]) or InputMap.action_get_events(row[0]).is_empty():
			continue
		var ev: InputEvent = InputMap.action_get_events(row[0])[0]
		var e := {"action": row[0], "marks": [[row[1], row[2]]]}
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			e.merge({"id": "k%d" % code, "physical": code, "label": key_label(code)})
		elif ev is InputEventMouseButton:
			e.merge({"id": "m%d" % ev.button_index, "button": ev.button_index, "label": ""})
		else:
			continue
		if by.has(e.id):
			by[e.id].marks.append(e.marks[0])
		else:
			by[e.id] = e
			out.append(e)
	return out

static func key_label(code: int) -> String:
	return Strings.t("key_space") if code == KEY_SPACE else load("res://devtools/legend.gd").key_text(code)      # loaded late: legend.gd names autoloads

## Place of a physical key on the board, in keys; a key the board does not have goes to a row of its own above it.
static func place(code: int, spare: int) -> Rect2:
	if WIDE.has(code):
		return WIDE[code]
	for r in LAYOUT.size():
		var i: int = LAYOUT[r][1].find(code)
		if i >= 0:
			return Rect2(float(LAYOUT[r][0]) + i, r, 1, 1)
	return Rect2(2.0 + spare * 1.8, -1.3, 1.7, 1)

func unit() -> float:
	return minf(Style.u(UNIT), minf((size.x - 2.0 * PAD) / (BOARD.x + 0.9 + MOUSE_W), (size.y - 2.0 * PAD) / (BOARD.y + 0.9)))

func origin() -> Vector2:               # screen position of the board's (0, 0) key
	var k := unit()
	var total := Vector2((BOARD.x + 0.9 + MOUSE_W) * k, (BOARD.y + 0.9) * k)
	return (size - total) * 0.5 + Vector2(0, 1.3 * k)

func key_rect(r: Rect2) -> Rect2:
	var k := unit()
	return Rect2(origin() + r.position * k, r.size * k).grow(-k * 0.045)

func mouse_rect() -> Rect2:
	var k := unit()
	return Rect2(origin() + Vector2(BOARD.x + 0.9 + 1.55, 0.15) * k, Vector2(2.3, 3.9) * k)

## Every lit thing with its rectangles on screen: {id, rect, marks, label, glyphs: [Rect2]}.
func placed() -> Array:
	var out: Array = []
	var spare := 0
	var k := unit()
	var m := mouse_rect()
	for e in entries():
		var p: Dictionary = e.duplicate()
		var g: Array = []
		if e.has("physical"):
			var at := place(int(e.physical), spare)
			if at.position.y < -1.0 and int(e.physical) != KEY_ESCAPE:
				spare += 1
			p.rect = key_rect(at)
			for i in e.marks.size():
				var s := k * 0.52
				g.append(Rect2(p.rect.get_center() + Vector2((i - (e.marks.size() - 1) * 0.5) * s * 1.1, k * 0.13) - Vector2(s, s) * 0.5, Vector2(s, s)))
		else:
			var b := int(e.button)
			var top := Rect2(m.position, Vector2(m.size.x * 0.5, m.size.y * 0.42))
			if b == MOUSE_BUTTON_RIGHT:
				top.position.x += m.size.x * 0.5
			elif b != MOUSE_BUTTON_LEFT:
				top = Rect2(m.position + Vector2(m.size.x * 0.5 - k * 0.24, k * 0.35), Vector2(k * 0.48, k * 0.95))
			p.rect = top
			var s := k * 0.8
			for i in e.marks.size():
				var c: Vector2
				if b == MOUSE_BUTTON_LEFT:
					c = Vector2(m.position.x - k * 0.85, m.position.y + k * (0.45 + i * 1.05))
				elif b == MOUSE_BUTTON_RIGHT:
					c = Vector2(m.end.x + k * 0.85, m.position.y + k * (0.45 + i * 1.05))
				else:
					c = Vector2(m.get_center().x, m.position.y - k * 0.75)
				g.append(Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)))
		p.glyphs = g
		out.append(p)
	return out

func word_at() -> Vector2:              # centre of the word line
	var k := unit()
	return origin() + Vector2(BOARD.x * 0.5, 5.5) * k

func words_of(e: Dictionary) -> String:
	var w: PackedStringArray = []
	for mk in e.marks:
		var t := Strings.t(mk[1])
		if not w.has(t):
			w.append(t)
	return "  ·  ".join(w)

# --- input -------------------------------------------------------------------------------------------------------------

func handle_input(e: InputEvent) -> bool:
	if not open:
		return false
	if e is InputEventMouseMotion:
		if not _still:
			_point(_under(e.position))
		return true
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _under(e.position) == "":
			close_picture()
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		if code == KEY_ESCAPE or code == KEY_ENTER or code == KEY_KP_ENTER:
			close_picture()
		else:
			for p in entries():
				if int(p.get("physical", -1)) == code:
					_point(p.id)
		return true
	return e is InputEventKey

func _point(id: String) -> void:
	if id != pointed:
		pointed = id
		queue_redraw()

func _under(at: Vector2) -> String:
	for p in placed():
		if p.rect.has_point(at) or p.glyphs.any(func(g: Rect2) -> bool: return g.grow(4.0).has_point(at)):
			return p.id
	return ""

# --- drawing -----------------------------------------------------------------------------------------------------------

func _box(r: Rect2, fill: float, edge: Color, width: float, radius: float) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Palette.BONE, fill)
	st.border_color = edge
	st.set_border_width_all(maxi(1, int(round(width))))
	st.set_corner_radius_all(int(radius))
	st.anti_aliasing = true
	draw_style_box(st, r)

func _draw() -> void:
	if not open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.45))      # the HUD and the world step back: only the picture is read
	var k := unit()
	var f := Style.font_sans(true)
	var faint := Color(Palette.BONE, 0.13)
	var lit := placed()
	var used := {}
	for p in lit:
		if p.has("physical"):
			used[int(p.physical)] = true
	for r in LAYOUT.size():
		for i in LAYOUT[r][1].size():
			if not used.has(LAYOUT[r][1][i]):
				_box(key_rect(Rect2(float(LAYOUT[r][0]) + i, r, 1, 1)), 0.0, faint, 1.0, k * 0.13)
	for code in WIDE:
		if not used.has(code) and code != KEY_ESCAPE:
			_box(key_rect(WIDE[code]), 0.0, faint, 1.0, k * 0.13)
	# the mouse
	var m := mouse_rect()
	_box(m, 0.05, Color(Palette.BONE, 0.75), k * 0.03, m.size.x * 0.48)
	var split := m.position.y + m.size.y * 0.42
	draw_line(Vector2(m.position.x, split), Vector2(m.end.x, split), Color(Palette.BONE, 0.45), maxf(1.0, k * 0.025), true)
	draw_line(Vector2(m.get_center().x, m.position.y), Vector2(m.get_center().x, split), Color(Palette.BONE, 0.45), maxf(1.0, k * 0.025), true)
	for p in lit:
		var hot: bool = p.id == pointed
		var ink := Palette.COPPER if hot else Palette.BONE
		if p.has("physical"):
			_box(p.rect, 0.16 if hot else 0.09, Color(ink, 0.95 if hot else 0.7), k * 0.03, k * 0.13)
			var px := int(k * 0.23)
			draw_string(f, p.rect.position + Vector2(k * 0.1, k * 0.08 + f.get_ascent(px)), p.label, HORIZONTAL_ALIGNMENT_LEFT, p.rect.size.x - k * 0.14, px, Color(Palette.FOG, 0.95))
		elif int(p.button) in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var left: bool = int(p.button) == MOUSE_BUTTON_LEFT
			var x: float = p.rect.position.x if left else p.rect.end.x
			var y: float = p.glyphs[0].get_center().y
			draw_line(Vector2(x + (k * 0.55 if left else -k * 0.55), y), Vector2(x + (-k * 0.35 if left else k * 0.35), y), Color(ink, 0.7), maxf(1.0, k * 0.025), true)
			draw_circle(Vector2(x + (k * 0.55 if left else -k * 0.55), y), k * 0.07, Color(ink, 0.95))
		else:
			_box(p.rect, 0.5 if hot else 0.3, Color(ink, 0.9), k * 0.03, k * 0.2)
			draw_line(Vector2(m.get_center().x, p.rect.position.y), Vector2(m.get_center().x, p.glyphs[0].end.y), Color(ink, 0.7), maxf(1.0, k * 0.025), true)
		for i in p.glyphs.size():
			draw_texture_rect(Glyphs.tex(p.marks[i][0]), p.glyphs[i], false, ink)
	if pointed != "":
		for p in lit:
			if p.id == pointed:
				var t := words_of(p)
				var px := int(k * 0.42)
				Style.text(self, f, word_at() + Vector2(-Style.text_width(f, t, px) * 0.5, f.get_ascent(px) * 0.5), t, px, Palette.BONE)
