extends Control
## The ability petals (docs/godot/UI-DIEGETIC.md 7.4): the moves on keys 1-4 as small glyph discs, left to right, with
## their key under them; in Befriend a smaller gift petal (G, H cycles the item). In Befriend they sit on an arc above the
## target; in Attack (A142, A143) they are the attack bar, a row at the bottom centre of the screen in slot order.
## A petal is a smoke disc, an outline in the mode colour (the role shape in Attack), the glyph in bone and the key.
## Attack bar states: a move with a cooldown shows its charge as a colour fill that rises from the bottom of the icon to the
## top (1 - the fraction left), with a clear bone edge at the top of the fill and a short soft flash when it is ready;
## a move without a cooldown has no fill. Too little stamina: dashed outline and a bolt badge. Out of range: solid dim
## outline and a double chevron badge. Empty slot: a dashed circle. An early press shakes the slot. Pure drawing and
## hit testing; the UI feeds it.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Glyphs := preload("res://ui/glyphs.gd")
const Strings := preload("res://ui/strings.gd")
const Modes := preload("res://ui/modes.gd")

signal petal_pressed(index: int)
signal gift_pressed
signal gift_cycled

const R_PETAL := 20.0
const R_GIFT := 15.0
const SPACING := 28.0
# The attack bar (starting values; the 4-resolution layout test checks them).
const R_BAR := 24.0                    # slot radius (u)
const STEP_BAR := 60.0                 # distance between slot centres (u)
const BAR_LIFT := 140.0                # slot centre above the bottom edge (u): clear of the whisper and hint lines
const FILL_ALPHA := 0.5
const FLASH_S := 0.22

const CallNotes := preload("res://audio/call_notes.gd")
var call_notes: Array = []
var call_results: Array = []
var call_clock := 0.0
const MISS_S := 0.6                  # STARTING VALUE: the missed note stays red this long while the call is said again
var _missed := -1
var _phrase := 0
var _missed_t := 0.0

func call_event(ev: Dictionary, nest: Dictionary) -> void:
	if int(ev.get("type", 0)) != 36:
		return
	match int(ev.move):
		4:
			call_notes = []
			call_results = []
			call_clock = 0.0
			for j in int(nest.get("call_n", 3)):
				call_notes.append((int(ev.value) >> (2 * j)) & 3)
				call_results.append(0)
		3, 6:
			call_results.fill(1)
		7:
			_missed = int(ev.value)
			_missed_t = MISS_S
	queue_redraw()

func call_progress(nest: Dictionary) -> void:
	if int(nest.get("phrase", 0)) > _phrase:
		call_results.fill(1)                 # the whole phrase is answered; the next one comes in a moment
	_phrase = int(nest.get("phrase", 0))
	for j in mini(int(nest.get("call_i", 0)), call_results.size()):
		call_results[j] = 1

var centre := Vector2.ZERO
var body_half_height := 90.0
var mode: StringName = Modes.NONE
var items: Array = []                  # [{id, name, role, enabled, empty, stamina}]
var cooldowns: Array = []
var conditions: Array = []             # per slot: "" | "stamina" | "range" (what keeps a ready move from firing)
var view_size := Vector2.ZERO          # tests: the screen size to lay out for (0 = the viewport)
var draw_glyphs := true                # tests switch the glyph off to measure the fill
var likes: Array = []
var dislikes: Array = []
var gift_item := -1                    # Modes.ITEMS index; -1 hides the gift petal
var gift_count := 0
var shown := false
var fight := false
var hover := -1
var _alpha := 0.0
var _rise_t := 0.0
var _pressed_t: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _shake: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _was_cooling: Array[bool] = [false, false, false, false]
var _gift_glyph_t := 1.0
var _press_consumed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

# --- model (what the tests read) -------------------------------------------------------------------------------------

func count() -> int:
	return items.size() if shown else 0

func id_at(i: int) -> String:
	return String(items[i].get("id", "")) if i >= 0 and i < items.size() else ""

func glyph_at(i: int) -> String:
	if i < 0 or i >= items.size() or bool(items[i].get("empty", false)):
		return ""
	return Glyphs.for_move(String(items[i].id))

## ready / cooling / off / empty / active / tired (no stamina) / far (out of range)
func state_at(i: int) -> StringName:
	if i < 0 or i >= items.size():
		return &"empty"
	var it: Dictionary = items[i]
	if bool(it.get("empty", false)):
		return &"empty"
	if _pressed_t[i] > 0.0:
		return &"active"
	if not bool(it.get("enabled", true)):
		return &"off"
	if cooldown_at(i) > 0.001:
		return &"cooling"
	match condition_at(i):
		"stamina":
			return &"tired"
		"range":
			return &"far"
	return &"ready"

func condition_at(i: int) -> String:
	return String(conditions[i]) if i >= 0 and i < conditions.size() else ""

## True when the move has a cooldown at all (a move without one never shows a fill).
func has_cooldown(i: int) -> bool:
	return i >= 0 and i < items.size() and int(items[i].get("cooldown", 0)) > 0 and not bool(items[i].get("empty", false))

## How much of the icon is coloured: 1 - the fraction still to wait. -1 for a move without a cooldown.
func charge_at(i: int) -> float:
	return 1.0 - cooldown_at(i) if bar_mode() and has_cooldown(i) else -1.0

func bar_mode() -> bool:
	return mode in [Modes.ATTACK, Modes.BEFRIEND]

func cooldown_at(i: int) -> float:
	if mode == Modes.BEFRIEND and not has_cooldown(i):
		return 0.0
	return clampf(float(cooldowns[i]), 0.0, 1.0) if i >= 0 and i < cooldowns.size() else 0.0

func shape_at(i: int) -> StringName:
	if mode != Modes.ATTACK or i < 0 or i >= items.size():
		return &"circle"
	var role := String(items[i].get("role", ""))
	return Palette.ROLE_SHAPES.get(role, &"circle")

func gift_visible() -> bool:
	return shown and mode == Modes.BEFRIEND and gift_item >= 0

func set_items(list: Array, new_mode: StringName) -> void:
	var was_shown := shown
	items = list
	mode = new_mode
	shown = new_mode != Modes.NONE and not list.is_empty()
	if shown and not was_shown:
		_rise_t = 0.0
	visible = shown or _alpha > 0.01
	queue_redraw()

func set_cooldowns(fracs: Array) -> void:
	cooldowns = fracs
	for i in 4:
		var now := cooldown_at(i) > 0.001
		if _was_cooling[i] and not now and has_cooldown(i):
			_flash[i] = FLASH_S
		_was_cooling[i] = now

## What keeps each slot from firing although it is not cooling: "stamina", "range" or "".
func set_conditions(list: Array) -> void:
	conditions = list

func set_gift(item: int, n: int) -> void:
	if item != gift_item:
		_gift_glyph_t = 0.0
	gift_item = item
	gift_count = n

func press(i: int) -> void:
	if i < 0 or i >= 4:
		return
	if bar_mode() and (cooldown_at(i) > 0.001 or condition_at(i) != ""):
		refuse(i)                      # an early press is refused: the slot shakes, nothing lights up
	else:
		_pressed_t[i] = 0.18

func refuse(i: int) -> void:
	if i >= 0 and i < 4:
		_shake[i] = 0.2

# --- geometry --------------------------------------------------------------------------------------------------------

func petal_radius() -> float:
	return clampf(body_half_height + Style.u(62.0), Style.u(84.0), Style.u(150.0))

func _view() -> Vector2:
	if view_size != Vector2.ZERO:
		return view_size
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)

func _bar_step() -> float:
	return minf(Style.u(STEP_BAR), _view().x * 0.2)

## Centre of slot i in the attack bar: bottom centre, in slot order (slot 1 on the left).
func bar_pos(i: int) -> Vector2:
	var v := _view()
	var n := maxi(items.size(), 4)
	return Vector2(v.x * 0.5 + (float(i) - (n - 1) * 0.5) * _bar_step(), v.y - Style.u(BAR_LIFT))

## The rectangle the bar occupies: slot discs with their badges above and their keys below.
func bar_rect() -> Rect2:
	var n := maxi(items.size(), 4)
	var r := Style.u(R_BAR) * 1.2
	var a := bar_pos(0)
	var b := bar_pos(n - 1)
	return Rect2(Vector2(a.x - r, a.y - r - Style.u(6.0)), Vector2(b.x - a.x + 2.0 * r, 2.0 * r + Style.u(6.0) + Style.u(24.0)))

func petal_pos(i: int) -> Vector2:
	if bar_mode():
		return bar_pos(i)
	var n := maxi(items.size(), 1)
	var a := (float(i) - (n - 1) * 0.5) * SPACING
	return _clamp_margin(Style.on_circle(centre, petal_radius(), a))

func gift_pos() -> Vector2:
	return Vector2(_view().x * 0.5, bar_pos(0).y + Style.u(70.0)) if bar_mode() else _clamp_margin(Style.on_circle(centre, petal_radius(), 74.0))

func _clamp_margin(p: Vector2) -> Vector2:
	var vp := _view()
	var m := Style.u(24.0 + R_PETAL)
	return Vector2(clampf(p.x, m, vp.x - m), clampf(p.y, m, vp.y - m - Style.u(14.0)))

func petal_at(pos: Vector2) -> int:
	if not shown:
		return -1
	for i in items.size():
		if bool(items[i].get("empty", false)) and false:
			continue
		if pos.distance_to(petal_pos(i)) <= Style.u(R_BAR + 2.0 if bar_mode() else 22.0):
			return i
	if gift_visible() and pos.distance_to(gift_pos()) <= Style.u(R_GIFT + 6.0):
		return 100
	return -1

# --- input -----------------------------------------------------------------------------------------------------------

func handle_input(e: InputEvent) -> bool:
	if e is InputEventMouseMotion:
		var h := petal_at(e.position)
		if h != hover:
			hover = h
		return false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var i := petal_at(e.position)
			if i == 100:
				_press_consumed = true
				gift_pressed.emit()
				return true
			if i >= 0:
				_press_consumed = true
				petal_pressed.emit(i)
				return true
		elif _press_consumed:
			_press_consumed = false
			return true
	return false

# --- drawing ---------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	call_clock += dt
	_missed_t = maxf(_missed_t - dt, 0.0)
	_alpha = Style.approach(_alpha, 1.0 if shown else 0.0, dt, Style.IN if shown else Style.OUT)
	if shown:
		_rise_t += dt
	for i in 4:
		_pressed_t[i] = maxf(_pressed_t[i] - dt, 0.0)
		_shake[i] = maxf(_shake[i] - dt, 0.0)
		_flash[i] = maxf(_flash[i] - dt, 0.0)
	_gift_glyph_t = minf(_gift_glyph_t + dt / maxf(Style.dur(Style.SWAP), 0.001), 1.0)
	if _alpha <= 0.003 and not shown:
		visible = false
		return
	visible = true
	queue_redraw()

func _draw() -> void:
	if _alpha <= 0.003:
		return
	var col: Color = Palette.MODE_COLORS.get(mode, Palette.BONE)
	for i in items.size():
		if bar_mode():
			_draw_slot(i, col)
		else:
			_draw_petal(i, col)
	if gift_visible():
		_draw_gift(col)
	if mode == Modes.BEFRIEND:
		for j in call_notes.size():
			var p := Vector2(_view().x * 0.5 + (j - (call_notes.size() - 1) * 0.5) * Style.u(36), bar_pos(0).y - Style.u(70))
			var c := Palette.DANGER if j == _missed and _missed_t > 0.0 else (Palette.LICHEN if int(call_results[j]) > 0 else Palette.BONE)
			var lit := call_clock >= j * CallNotes.STEP_S or (j == _missed and _missed_t > 0.0)      # in step with the sung note
			var ink := Color(c, _alpha * (1.0 if lit else 0.25))
			Glyphs.draw(self, ["sing", "dance", "charm", "pose"][int(call_notes[j])], p - Vector2(0, Style.u(10)), 18.0, ink)
			Style.key_cap(self, str(int(call_notes[j]) + 1), p + Vector2(0, Style.u(12)), Style.u(14), ink)

func _rise_of(i: int) -> float:
	return clampf((_rise_t - i * 0.04) / maxf(Style.dur(Style.IN), 0.001), 0.0, 1.0)

func _petal_alpha(i: int) -> float:
	return _alpha * Style.ease_out(_rise_of(i))

# --- the attack bar ----------------------------------------------------------------------------------------------------

## The part of a shape's outline polygon at or below the horizontal line y (Sutherland-Hodgman against one half-plane).
static func clip_below(pts: PackedVector2Array, y: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	if n > 1 and pts[0].is_equal_approx(pts[n - 1]):
		n -= 1
	for k in n:
		var a := pts[k]
		var b := pts[(k + 1) % n]
		var ain := a.y >= y
		var bin := b.y >= y
		if ain:
			out.append(a)
		if ain != bin:
			var t := (y - a.y) / (b.y - a.y)
			out.append(a + (b - a) * t)
	return out

## Vertical extent of the shape of slot i around p: [top, bottom].
func shape_span(i: int, p: Vector2, r: float) -> Vector2:
	var pts := Style.shape_points(shape_at(i), p, r)
	var lo := INF
	var hi := -INF
	for q in pts:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	return Vector2(lo, hi)

## y of the top edge of the fill of slot i around p (bottom of the shape when empty, top when full).
func fill_level(i: int, p: Vector2, r: float) -> float:
	var sp := shape_span(i, p, r)
	return lerpf(sp.y, sp.x, clampf(charge_at(i), 0.0, 1.0))

func _draw_glyph_part(name: String, p: Vector2, size_u: float, color: Color, from_y: float) -> void:
	var t = Glyphs.tex(name)
	if t == null:
		return
	var s := Style.u(size_u)
	var rect := Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s))
	if from_y >= rect.end.y:
		return
	var top := clampf(from_y, rect.position.y, rect.end.y)
	var f := (top - rect.position.y) / s
	var tsz: Vector2 = t.get_size()
	draw_texture_rect_region(t, Rect2(Vector2(rect.position.x, top), Vector2(s, rect.end.y - top)), Rect2(Vector2(0, tsz.y * f), Vector2(tsz.x, tsz.y * (1.0 - f))), color)

func _draw_slot(i: int, col: Color) -> void:
	var it: Dictionary = items[i]
	var a := _petal_alpha(i)
	var st := state_at(i)
	var cond := condition_at(i)
	var p := bar_pos(i)
	p.y += (1.0 - Style.ease_out(_rise_of(i))) * Style.u(8.0)
	if _shake[i] > 0.0:
		p.x += sin(_shake[i] / 0.2 * TAU * 2.0) * Style.u(3.0) * (_shake[i] / 0.2)
	var r := Style.u(R_BAR) * (0.97 if _pressed_t[i] > 0.0 else 1.0)
	var shape := shape_at(i)
	var signature := String(it.get("role", "")) == "signature"
	var w := Style.u(1.6)
	var flash := Style.ease_out(_flash[i] / FLASH_S) if _flash[i] > 0.0 else 0.0
	var empty := st == &"empty"
	var charge := charge_at(i)
	var cooling := st == &"cooling"
	var disc := 0.5 if cooling else (0.34 if st != &"active" else 0.5)
	draw_circle(p, r, Color(Palette.INK, disc * a))
	var level := 0.0
	var glyph_bright := a
	if charge >= 0.0 and not empty:
		level = fill_level(i, p, r)
		var poly := clip_below(Style.shape_points(shape, p, r), level)
		if poly.size() >= 3 and charge > 0.0:
			draw_colored_polygon(poly, Color(col, FILL_ALPHA * a))
		glyph_bright = a
	var glyph_dim := a * (0.36 if cooling else 1.0)
	match st:
		&"empty":
			Style.shape_outline(self, &"circle", p, r, Color(col, 0.3 * a), w, true)
		&"off":
			Style.shape_outline(self, shape, p, r, Color(col, 0.35 * a), w, true)
			glyph_dim = a * 0.38
		&"tired":
			Style.shape_outline(self, shape, p, r, Color(col, 0.55 * a), w, true)
			draw_circle(p, r, Color(Palette.INK, 0.25 * a))
			glyph_dim = a * 0.3
		&"far":
			Style.shape_outline(self, shape, p, r, Color(col, 0.8 * a), Style.u(1.1))
			glyph_dim = a * 0.7
		&"cooling":
			Style.shape_outline(self, shape, p, r, Color(col, 0.3 * a), w)
		&"active":
			Style.shape_outline(self, shape, p, r, Color(col, a), Style.u(2.8), false, signature)
		_:
			Style.shape_outline(self, shape, p, r, Color(col, (0.85 + 0.15 * flash) * a), w + Style.u(1.2) * flash, false, signature)
	if flash > 0.0:
		draw_circle(p, r * (1.0 + 0.18 * (1.0 - flash)), Color(Palette.BONE, 0.22 * flash * a))
	if charge >= 0.0 and charge > 0.0 and charge < 1.0 and not empty:
		# the clear top edge of the fill
		var sp := shape_span(i, p, r)
		var ys := clampf(level, sp.x, sp.y)
		var row := clip_below(Style.shape_points(shape, p, r), ys + 0.01)
		var x0 := INF
		var x1 := -INF
		for q in row:
			if absf(q.y - ys) < 0.05:
				x0 = minf(x0, q.x)
				x1 = maxf(x1, q.x)
		if x0 < x1:
			draw_line(Vector2(x0, ys), Vector2(x1, ys), Color(Palette.BONE, 0.95 * a), Style.u(1.5))
	if not empty and draw_glyphs:
		var g := glyph_at(i)
		if cooling and charge >= 0.0:
			Glyphs.draw(self, g, p, 26.0, Color(Palette.BONE, glyph_dim))
			_draw_glyph_part(g, p, 26.0, Color(Palette.BONE, glyph_bright), level)
		else:
			Glyphs.draw(self, g, p, 26.0, Color(Palette.BONE, glyph_dim))
	match cond:
		"stamina":
			_draw_bolt(p + Vector2(r * 0.78, -r * 0.78), Style.u(7.0), Color(Palette.BONE, 0.95 * a))
		"range":
			_draw_chevrons(p + Vector2(r * 0.78, -r * 0.78), Style.u(7.0), Color(Palette.BONE, 0.95 * a))
	var key := str(i + 1)
	Style.key_cap(self, key, p + Vector2(0, r + Style.u(16.0)), Style.u(14.5), Color(Palette.BONE, a * (0.5 if st == &"off" or empty else 0.9)))
	if hover == i or Style.names_always():
		var nm := String(it.get("name", it.get("id", "")))
		if cond != "":
			nm += "  " + Strings.t("bar_" + cond)
		if not empty and nm != "":
			Style.key_cap(self, nm, p + Vector2(0, -r - Style.u(14.0)), Style.u(14.5), Color(Palette.BONE, a))

## A small lightning bolt: not enough stamina.
func _draw_bolt(c: Vector2, s: float, color: Color) -> void:
	draw_circle(c, s * 1.25, Color(Palette.INK, 0.8 * color.a))
	var pts := PackedVector2Array([c + Vector2(0.25, -1.0) * s, c + Vector2(-0.55, 0.1) * s, c + Vector2(-0.05, 0.1) * s, c + Vector2(-0.3, 1.0) * s, c + Vector2(0.6, -0.15) * s, c + Vector2(0.1, -0.15) * s])
	draw_colored_polygon(pts, color)

## Two chevrons pointing away from each other: the target is too far.
func _draw_chevrons(c: Vector2, s: float, color: Color) -> void:
	draw_circle(c, s * 1.25, Color(Palette.INK, 0.8 * color.a))
	var w := Style.u(1.5)
	draw_polyline(PackedVector2Array([c + Vector2(-0.1, -0.6) * s, c + Vector2(0.5, 0.0) * s, c + Vector2(-0.1, 0.6) * s]), color, w, true)
	draw_polyline(PackedVector2Array([c + Vector2(-0.7, -0.6) * s, c + Vector2(-0.1, 0.0) * s, c + Vector2(-0.7, 0.6) * s]), Color(color, color.a * 0.6), w, true)

func _draw_petal(i: int, col: Color) -> void:
	var it: Dictionary = items[i]
	var a := _petal_alpha(i)
	var st := state_at(i)
	var p := petal_pos(i)
	p.y += (1.0 - Style.ease_out(_rise_of(i))) * Style.u(8.0)
	if _shake[i] > 0.0:
		p.x += sin(_shake[i] / 0.2 * TAU * 2.0) * Style.u(3.0)
	var r := Style.u(R_PETAL)
	var shape := shape_at(i)
	var signature := String(it.get("role", "")) == "signature"
	var disc := 0.24 if st != &"active" else 0.42
	draw_circle(p, r, Color(Palette.INK, disc * a))
	var oc := Color(col, 0.8 * a)
	var w := Style.u(1.4)
	var glyph_a := a
	match st:
		&"empty":
			Style.shape_outline(self, &"circle", p, r, Color(col, 0.3 * a), w, true)
		&"off":
			Style.shape_outline(self, shape, p, r, Color(col, 0.35 * a), w, true)
			glyph_a = a * 0.38
		&"cooling":
			Style.shape_outline(self, shape, p, r, Color(col, 0.2 * a), w)
			Style.arc(self, p, r, 0.0, 360.0 * (1.0 - cooldown_at(i)), Color(col, 0.9 * a), w, false)
			glyph_a = a * 0.45
		&"active":
			Style.shape_outline(self, shape, p, r, Color(col, a), Style.u(2.6), false, signature)
		_:
			Style.shape_outline(self, shape, p, r, oc, w, false, signature)
	if st != &"empty":
		Glyphs.draw(self, glyph_at(i), p, 24.0, Color(Palette.BONE, glyph_a))
	var key := str(i + 1)
	Style.key_cap(self, key, p + Vector2(0, r + Style.u(15.0)), Style.u(14.5), Color(Palette.BONE, a * (0.5 if st == &"off" or st == &"empty" else 0.9)))
	if hover == i or Style.names_always():
		var nm := String(it.get("name", it.get("id", "")))
		if st != &"empty" and nm != "":
			Style.key_cap(self, nm, p + Vector2(0, -r - Style.u(8.0)), Style.u(14.5), Color(Palette.BONE, a))
	var id := String(it.get("id", ""))
	if mode == Modes.BEFRIEND and id != "":
		if likes.has(id):
			draw_circle(p + Vector2(0, -r - Style.u(6.0)), Style.u(3.0), Color(Palette.LICHEN, a))
		elif dislikes.has(id):
			Style.line(self, p + Vector2(-Style.u(5), -r - Style.u(6.0)), p + Vector2(Style.u(5), -r - Style.u(6.0)), Color(Palette.BONE, a), Style.u(2.0))

func _draw_gift(col: Color) -> void:
	var a := _alpha * Style.ease_out(_rise_of(4))
	var p := gift_pos()
	var r := Style.u(R_GIFT)
	var empty := gift_count <= 0
	draw_circle(p, r, Color(Palette.INK, 0.24 * a))
	Style.shape_outline(self, &"circle", p, r, Color(col, (0.3 if empty else 0.8) * a), Style.u(1.4), empty)
	var ga := a * (0.4 if empty else 1.0) * (0.35 + 0.65 * _gift_glyph_t)
	Glyphs.draw(self, Glyphs.for_item(gift_item), p, 18.0, Color(Palette.BONE, ga))
	Style.text(self, Style.font_sans(true), p + Vector2(r * 0.55, -r * 0.45), str(gift_count), Style.u(11.5), Color(Palette.BONE, a * (0.5 if empty else 1.0)))
	Style.key_cap(self, "5 · G", p + Vector2(0, r + Style.u(13.0)), Style.u(13.5), Color(Palette.BONE, a * 0.8))
