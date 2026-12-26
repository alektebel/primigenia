extends Control
## The goal mark (docs/briefs/goals-obvious.md): a small copper diamond over the place of the current goal, and how far it is (the card says what it is); off screen,
## or under the cards at the sides, it is an arrow on an oval in the free middle that points the way. Only the goal on the card is marked (the map shows the other). The stolen
## and the dropped egg already have a "!" mark (interact_mark.gd) and get none here. It never takes the mouse, hides in a fight, a menu and the big map, and fades
## 180 ms ease-out; nothing grows from nothing.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")

const Strip := preload("res://ui/tutorial_strip.gd")

const FADE_S := 0.18
const LABEL_M := 6.0                 # STARTING VALUE: nearer than this the distance is not written (goals_mark_test)
const OVAL := Vector2(0.25, 0.27)    # STARTING VALUE: half axes of the oval, as a share of the screen: clear of the cards at both sides and of the lines at the bottom
const SIDE_L := 110.0                # u: the verb bar
const CARD := Vector2(350.0, 190.0)  # u: the Tasks card
const SIDE_R_PX := 262.0             # px: the pack cards (pack_slots.gd, laid out in pixels)
const BOTTOM := 130.0                # u: hint and whisper lines
const NUDGE_S := 1.6                 # the brightening of a reminder

var camera: Camera3D
var project := Callable()            # tests: (Vector3) -> Vector2 or null
var want := true
var items: Array = []                # {key, world: Vector3, label ("" = only the diamond), dist, click (a mouse with its left button lit hangs under the mark: click here)}
var _alpha := {}
var _last := {}
var _nudge := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_items(list: Array) -> void:
	items = list

## A reminder: the marks brighten once.
func nudge() -> void:
	_nudge = 1.0

func alpha_of(key: String) -> float:
	return float(_alpha.get(key, 0.0))

## {pos: Vector2, dir: Vector2 (zero on screen, else the way to go), off: bool}, or {} with nothing to project through.
func place(world: Vector3) -> Dictionary:
	var sp: Variant = null
	var behind := false
	if project.is_valid():
		sp = project.call(world)
		behind = sp == null
		if behind:
			sp = Vector2(size.x * 0.5, size.y)
	elif camera != null:
		behind = camera.is_position_behind(world)
		sp = camera.unproject_position(world)
	else:
		return {}
	var p: Vector2 = sp
	if not behind and is_free(p):
		return {"pos": p, "dir": Vector2.ZERO, "off": false}
	var d := p - size * 0.5
	if behind and not project.is_valid():
		d = -d                            # what is behind the camera projects mirrored
		d.y = absf(d.y)                   # and is always the lower half: turn round
	if d.length() < 1.0:
		d = Vector2.DOWN
	d = d.normalized()
	var axes := size * OVAL
	var k := 1.0 / sqrt(pow(d.x / axes.x, 2.0) + pow(d.y / axes.y, 2.0))
	return {"pos": size * 0.5 + d * k, "dir": d, "off": true}

## The part of the screen no card stands on.
func is_free(p: Vector2) -> bool:
	return p.x > Style.u(SIDE_L) and p.x < size.x - SIDE_R_PX and p.y > Style.u(28.0) and p.y < size.y - Style.u(BOTTOM) \
		and not Rect2(Vector2.ZERO, CARD * Style.u(1.0)).has_point(p)

func _process(dt: float) -> void:
	var live := {}
	for it in items:
		live[str(it.key)] = true
		_last[str(it.key)] = it
	for k in _last.keys():
		var a := Style.approach(alpha_of(k), 1.0 if (want and live.has(k)) else 0.0, dt, FADE_S)
		_alpha[k] = a
		if a <= 0.0 and not live.has(k):
			_alpha.erase(k)
			_last.erase(k)
	_nudge = maxf(_nudge - dt / NUDGE_S, 0.0)
	visible = _alpha.values().any(func(a): return float(a) > 0.01)
	if visible:
		queue_redraw()

func text_of(it: Dictionary) -> String:
	var far := "" if float(it.dist) < LABEL_M else "%d m" % int(round(float(it.dist)))
	return far if str(it.label) == "" else (str(it.label) if far == "" else "%s · %s" % [it.label, far])

## Where the first mark and its words are on screen (the tutorial's frame goes round both), or an empty Rect2.
func first_rect() -> Rect2:
	for it in items:
		var pl := place(it.world)
		if pl.is_empty():
			continue
		var w := Style.text_width(Style.font_sans(true), text_of(it), Style.u(17.0))
		var left := clampf(pl.pos.x - w * 0.5, Style.u(SIDE_L), maxf(Style.u(SIDE_L), size.x - SIDE_R_PX - w))
		var r := Rect2(pl.pos, Vector2.ZERO).grow(Style.u(16.0))
		return r if w <= 0.0 else r.merge(Rect2(left, pl.pos.y, w, Style.u(35.0)).grow_individual(Style.u(8.0), 0, Style.u(8.0), 0))
	return Rect2()

func _draw() -> void:
	for k in _last:
		var it: Dictionary = _last[k]
		var pl := place(it.world)
		if pl.is_empty():
			continue
		var a := Style.ease_out(alpha_of(k))
		if a <= 0.01:
			continue
		var c: Vector2 = pl.pos
		var s := Style.u(9.0)
		var col: Color = Palette.COPPER.lerp(Palette.BONE, 0.7 * _nudge)
		var fs := Style.u(17.0)
		var f := Style.font_sans(true)
		var words := text_of(it)
		var w := Style.text_width(f, words, fs)
		var below := c + Vector2(-w * 0.5, s + Style.u(20.0))
		below.x = clampf(below.x, Style.u(SIDE_L), maxf(Style.u(SIDE_L), size.x - SIDE_R_PX - w))
		if bool(pl.off):
			var d: Vector2 = pl.dir
			var n := Vector2(-d.y, d.x)
			var tip := c + d * s * 1.5
			_shape(PackedVector2Array([tip, c - d * s * 0.7 + n * s, c - d * s * 0.2, c - d * s * 0.7 - n * s]), Color(col, a))
		else:
			_shape(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.8, 0), c + Vector2(0, s), c + Vector2(-s * 0.8, 0)]), Color(col, a))
		if bool(it.get("click", false)) and not bool(pl.off):
			Strip.draw_mouse(self, c + Vector2(0, s + Style.u(24.0 + 3.0 * _nudge)), "left", a)
		else:
			Style.text(self, f, below, words, fs, Color(Palette.BONE, a))

func _shape(pts: PackedVector2Array, col: Color) -> void:
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, Color(Palette.INK, 0.6 * col.a), Style.u(4.0), true)
	draw_colored_polygon(pts, col)
