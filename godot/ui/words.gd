extends Control
## Words that pass (docs/godot/UI-DIEGETIC.md 7.10, 7.15): the whisper line (replaces the toasts: one line at a time, 3.5 s),
## the moment line (a few per session: Alegreya Italic 28, with its glyph, 3.5 s, queued) and the onboarding hint. No boxes.
## Floating numbers (damage, trust) exist only with Numbers: On.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Glyphs := preload("res://ui/glyphs.gd")

const HOLD := 3.5

var whisper_text := ""
var moment_text := ""
var moment_glyph := ""
var hint_text := ""
var hint_keys := ""
var _w_t := 0.0                    # seconds left of the whisper
var _w_alpha := 0.0
var base_lift := 44.0                # u: the bottom line; lower while the gift button stands there (game_ui.gd)
var hush := false                  # the tutorial strip is speaking: a passing whisper is not drawn meanwhile (its time runs on)
var _w_told := false               # the line is an answer (tell), not a passing remark
const TELL_LIFT := 205.0           # u above the bottom edge: clear of the skill bar (petals.gd BAR_LIFT 140)
var _m_t := 0.0
var _m_alpha := 0.0
var _m_queue: Array = []
var _h_alpha := 0.0
var _h_on := false
var camera: Camera3D
var _floats: Array = []            # numbers (Numbers: On): {text, pos, color, age}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## One whisper at a time; a newer one replaces it.
func whisper(text: String) -> void:
	whisper_text = text
	_w_t = HOLD
	_w_told = false

## The answer to something the player just asked for ("you can't get there"): bigger, on a dark strip and above the skill bar, so it reads over grass, a pale
## nest or the bar itself (docs/briefs/social-any.md). It is there at once: a key press may have asked, and those do not animate.
func tell(text: String) -> void:
	whisper(text)
	_w_told = true
	_w_alpha = 1.0

## An answer to the player is on screen.
func telling() -> bool:
	return _w_told and _w_t > 0.0

## The answer on screen no longer holds (the herd began to call): let it fade now.
func drop_answer() -> void:
	if telling():
		_w_t = 0.0

func moment(text: String, glyph: String = "") -> void:
	if moment_text != "" and _m_t > 0.0:
		_m_queue.append([text, glyph])
		return
	moment_text = text
	moment_glyph = glyph
	_m_t = HOLD

## A moment that must not wait behind older ones (a task was done): it takes the line now.
func moment_now(text: String, glyph: String = "") -> void:
	_m_t = 0.0
	moment(text, glyph)

func set_hint(text: String, keys: String = "") -> void:
	hint_text = text
	hint_keys = keys
	_h_on = text != ""

func number(pos, text: String, color: Color) -> void:
	_floats.append({"text": text, "pos": pos, "color": color, "age": 0.0})

## A bigger number that lands with a pop (pointer fight): `scale` x the size, starting 25 % larger and easing to it in POP_S (ease-out; never from nothing).
const POP_S := 0.15
func pop(pos, text: String, color: Color, scale: float = 1.0) -> void:
	_floats.append({"text": text, "pos": pos, "color": color, "age": 0.0, "pop": scale, "lane": _free_lane(pos)})

## review-feel F7: two pops at one place within LANE_S stood on each other ("ABIERTO" and the damage). The later one takes the next line up.
const LANE_S := 0.6                  # STARTING VALUE: a pop has risen a line by then
const LANE_M := 1.6                  # m between two places that still collide on screen
const LANE_U := 30.0                 # one line of the biggest pop (18 x 1.6)
func _free_lane(pos) -> int:
	var taken := {}
	for n in _floats:
		if n.has("pop") and float(n.age) < LANE_S and typeof(n.pos) == typeof(pos) and n.pos.distance_to(pos) < (LANE_M if pos is Vector3 else 60.0):
			taken[int(n.lane)] = true
	var k := 0
	while taken.has(k):
		k += 1
	return k

func _process(dt: float) -> void:
	_w_t = maxf(_w_t - dt, 0.0)
	_w_alpha = Style.approach(_w_alpha, 1.0 if _w_t > 0.0 else 0.0, dt, Style.IN if _w_t > 0.0 else Style.OUT)
	if _w_t <= 0.0 and _w_alpha <= 0.0:
		whisper_text = ""
	_m_t = maxf(_m_t - dt, 0.0)
	_m_alpha = Style.approach(_m_alpha, 1.0 if _m_t > 0.0 else 0.0, dt, 0.5 if _m_t > 0.0 else Style.OUT)
	if _m_t <= 0.0 and _m_alpha <= 0.0:
		moment_text = ""
		if not _m_queue.is_empty():
			var n: Array = _m_queue.pop_front()
			moment(n[0], n[1])
	_h_alpha = Style.approach(_h_alpha, 1.0 if _h_on else 0.0, dt, Style.IN if _h_on else Style.OUT)
	for i in range(_floats.size() - 1, -1, -1):
		_floats[i].age += dt
		if _floats[i].age > 1.2:
			_floats.remove_at(i)
	queue_redraw()

## Baseline of the moment line. An answer (tell) sits at almost the same height, so while one shows the moment stands above its strip.
func moment_y() -> float:
	var y := size.y * 0.72
	if whisper_text != "" and _w_told:
		y = lerpf(y, minf(y, size.y - Style.u(TELL_LIFT + 24.0 + 12.0)), clampf(_w_alpha, 0.0, 1.0))
	return y

func _draw() -> void:
	var vp := size
	if whisper_text != "" and _w_alpha > 0.01 and _w_told:
		var ft := Style.font_sans()
		var st := Style.u(20.0)
		var wt := Style.text_width(ft, whisper_text, st)
		var at := Vector2(vp.x * 0.5 - wt * 0.5, vp.y - Style.u(TELL_LIFT))
		draw_rect(Rect2(at + Vector2(-Style.u(16.0), -Style.u(24.0)), Vector2(wt + Style.u(32.0), Style.u(35.0))), Color(0.06, 0.07, 0.07, 0.72 * _w_alpha))
		Style.text(self, ft, at, whisper_text, st, Color(Palette.BONE, _w_alpha))
	elif whisper_text != "" and _w_alpha > 0.01 and not hush:
		var f := Style.font_sans()
		var s := Style.u(16.0)
		var w := Style.text_width(f, whisper_text, s)
		Style.text(self, f, Vector2(vp.x * 0.5 - w * 0.5, vp.y - Style.u(base_lift)), whisper_text, s, Color(Palette.BONE, 0.92 * _w_alpha))
	if moment_text != "" and _m_alpha > 0.01:
		var f2 := Style.font_italic()
		var s2 := Style.u(28.0)
		var w2 := Style.text_width(f2, moment_text, s2)
		var gw := Style.u(34.0) if moment_glyph != "" else 0.0
		var x := vp.x * 0.5 - (w2 + gw) * 0.5
		var y := moment_y()
		if moment_glyph != "":
			Glyphs.draw(self, moment_glyph, Vector2(x + Style.u(12.0), y - Style.u(8.0)), 26.0, Color(Palette.BONE, _m_alpha))
		Style.text(self, f2, Vector2(x + gw, y), moment_text, s2, Color(Palette.BONE, _m_alpha))
	if hint_text != "" and _h_alpha > 0.01:
		var f3 := Style.font_sans()
		var s3 := Style.u(16.5)
		var w3 := Style.text_width(f3, hint_text, s3)
		var kw := 0.0
		if hint_keys != "":
			kw = Style.text_width(Style.font_sans(true), hint_keys, Style.u(14.5)) + Style.u(22.0)
		var x3 := vp.x * 0.5 - (w3 + kw) * 0.5
		var y3 := vp.y - Style.u(base_lift) - (Style.u(28.0) * clampf(_w_alpha, 0.0, 1.0) if whisper_text != "" and not _w_told else 0.0)    # above a whisper, never over it
		if hint_keys != "":
			var kr := Rect2(Vector2(x3, y3 - Style.u(17.0)), Vector2(kw - Style.u(8.0), Style.u(23.0)))
			Style.polyline(self, PackedVector2Array([kr.position, kr.position + Vector2(kr.size.x, 0), kr.end, kr.position + Vector2(0, kr.size.y), kr.position]), Color(Palette.BONE, 0.8 * _h_alpha), Style.u(1.2))
			Style.text(self, Style.font_sans(true), Vector2(x3 + Style.u(7.0), y3), hint_keys, Style.u(14.5), Color(Palette.BONE, _h_alpha))
		Style.text(self, f3, Vector2(x3 + kw, y3), hint_text, s3, Color(Palette.BONE, 0.92 * _h_alpha))
	for n in _floats:
		var p := size * 0.5
		if n.pos is Vector2:
			p = n.pos
		elif n.pos is Vector3 and camera != null and not camera.is_position_behind(n.pos):
			p = camera.unproject_position(n.pos)
		p.y -= n.age * Style.u(40.0) + int(n.get("lane", 0)) * Style.u(LANE_U)
		var px := 18.0
		if n.has("pop"):
			var k := 1.0 - clampf(float(n.age) / POP_S, 0.0, 1.0)
			px = 18.0 * float(n.pop) * (1.0 + 0.25 * k * k)
		Style.text(self, Style.font_sans(true), p, n.text, Style.u(px), Color(n.color, clampf(1.5 - n.age * 1.5, 0.0, 1.0)))
