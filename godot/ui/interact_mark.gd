extends Control
## The mark over something E can act on (A238, pointer-calm): a small exclamation mark floating over the object instead of a text line. It shows from 8 m, dimmed until the
## creature is in reach (2.5 m, where E works); resting the cursor on a mark in reach shows the action's name beside it, and a left click on it does what E does (and, because the
## mark takes the click, orders no move). While an inspect runs a hairline arc fills around the mark. Fades 180 ms ease-out, never grows from nothing, no animation on the key.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")

signal activated(key: String)

const FADE_S := 0.18
const DIM := 0.45                    # alpha of a mark that is noticed but out of reach
const R := 13.0                      # u, the disc
const HIT_R := 20.0                  # u, the click and hover radius

var camera: Camera3D
var project := Callable()            # tests: (world Vector3) -> Vector2 or null, instead of the camera
var mouse_fn := Callable()           # tests: () -> Vector2, instead of the viewport's mouse
var want := true                     # false in a fight, a menu...: every mark fades out
var items: Array = []                # {key, world: Vector3, text, in_reach, progress}
var _alpha := {}                     # key -> current alpha
var _hover := ""
var _hover_a := 0.0
var _press_consumed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_items(list: Array) -> void:
	items = list

func goal_of(it: Dictionary) -> float:
	if not want:
		return 0.0
	return 1.0 if bool(it.in_reach) or bool(it.get("edge", false)) else DIM       # an "edge" mark (the egg task, ALPHA-3) is never dimmed

## Keys whose mark is on screen now (alpha above a hair): for tests.
func visible_keys() -> Array:
	var out: Array = []
	for k in _alpha:
		if float(_alpha[k]) > 0.02:
			out.append(k)
	return out

func alpha_of(key: String) -> float:
	return float(_alpha.get(key, 0.0))

const EDGE_INSET := 44.0             # u, how far from the screen edge an off-screen "edge" mark sits

func screen_pos(it: Dictionary) -> Variant:
	var edge := bool(it.get("edge", false))
	var sp: Variant = null
	var behind := false
	if project.is_valid():
		sp = project.call(it.world)
	elif camera != null:
		behind = camera.is_position_behind(it.world)
		if not behind or edge:
			sp = camera.unproject_position(it.world)
	if not edge:
		return null if behind else sp
	if sp == null:
		return null
	return edge_clamp(sp, behind)

## An off-screen mark of the egg task sits on the screen edge, on the line from the centre to where it is (mirrored when it is behind the camera).
func edge_clamp(sp: Vector2, behind: bool) -> Vector2:
	var centre := size * 0.5
	var d := sp - centre
	if behind:
		d = -d
		if d.length() < 1.0:
			d = Vector2(0.0, size.y)         # straight behind: the bottom edge
	var m := Style.u(EDGE_INSET)
	var half := centre - Vector2(m, m)
	if not behind and absf(d.x) <= half.x and absf(d.y) <= half.y:
		return sp
	var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	return centre + d * k

## The key of the mark under `pos` (screen), only for one in reach; "".
func hit(pos: Vector2) -> String:
	for it in items:
		if not bool(it.in_reach) or alpha_of(str(it.key)) < 0.5:
			continue
		var sp = screen_pos(it)
		if sp != null and (sp as Vector2).distance_to(pos) <= Style.u(HIT_R):
			return str(it.key)
	return ""

## The key of the mark under `pos` in reach or not (hover only): out of reach it says "come closer".
func hover_key(pos: Vector2) -> String:
	for it in items:
		if alpha_of(str(it.key)) < 0.3:
			continue
		var sp = screen_pos(it)
		if sp != null and (sp as Vector2).distance_to(pos) <= Style.u(HIT_R):
			return str(it.key)
	return ""

func handle_input(e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var k := hit(e.position)
			if k != "":
				_press_consumed = true
				activated.emit(k)
				return true
		elif _press_consumed:
			_press_consumed = false
			return true
	return false

func _process(dt: float) -> void:
	var live := {}
	for it in items:
		var k := str(it.key)
		live[k] = true
		_alpha[k] = Style.approach(alpha_of(k), goal_of(it), dt, FADE_S)
	for k in _alpha.keys():
		if not live.has(k):
			_alpha[k] = Style.approach(alpha_of(k), 0.0, dt, FADE_S)
			if alpha_of(k) <= 0.0:
				_alpha.erase(k)
	var mouse := Vector2(-1e6, -1e6)
	if mouse_fn.is_valid():
		mouse = mouse_fn.call()
	elif is_inside_tree():
		mouse = get_viewport().get_mouse_position()
	_hover = hover_key(mouse) if not _alpha.is_empty() else ""
	_hover_a = Style.approach(_hover_a, 1.0 if _hover != "" else 0.0, dt, FADE_S)
	visible = not _alpha.is_empty()
	if visible:
		queue_redraw()

func _draw() -> void:
	for it in items:
		var k := str(it.key)
		var a := Style.ease_out(alpha_of(k))
		if a <= 0.01:
			continue
		var sp = screen_pos(it)
		if sp == null:
			continue
		var c: Vector2 = sp
		var r := Style.u(R)
		var f := Style.font_sans(true)
		draw_circle(c, r, Color(Palette.INK, 0.5 * a))
		if bool(it.in_reach):
			Style.circle_outline(self, c, r, Color(Palette.BONE, 0.9 * a), Style.u(1.6))
		else:                               # out of reach: a broken ring, "not yet" (come closer)
			for q in 8:
				Style.arc(self, c, r, q * 45.0, q * 45.0 + 24.0, Color(Palette.BONE, 0.9 * a), Style.u(1.6), false)
		var w := Style.text_width(f, "!", Style.u(20.0))
		Style.text(self, f, c + Vector2(-w * 0.5, Style.u(7.0)), "!", Style.u(20.0), Color(Palette.BONE, a))
		var prog := float(it.get("progress", -1.0))
		if prog >= 0.0:
			Style.arc(self, c, r + Style.u(5.0), 0.0, maxf(prog, 0.02) * 359.0, Color(Palette.COPPER, a), Style.u(2.2), false)
		if k == _hover and _hover_a > 0.01:
			var s := str(it.text) if bool(it.in_reach) else Strings.t("come_closer")
			var sz := Style.u(16.0)
			Style.text(self, f, c + Vector2(r + Style.u(10.0), Style.u(5.0)), s, sz, Color(Palette.BONE, Style.ease_out(_hover_a)))
