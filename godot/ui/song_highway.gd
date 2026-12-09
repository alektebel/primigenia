extends Control
## The note highway of the song duel (owner 2026-11-30: "it should feel like Guitar Hero / Synthesia"). Notes fall in lanes toward a hit line, the creature's phrase
## lights each lane first, a press flashes the pad and a judged note bursts; Perfect / Good / Miss pop at the hit line and a combo counts the run.
## It only draws what `ui/song_duel.gd` hands it from the C observation's `song` block; every number it shows is the world's.
## Motion (AGENTS.md, Emil): ease-out, nothing longer than 250 ms for a movement, the pad presses to scale 0.97, nothing animates on the Tab key, nothing grows from 0.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")

## lane 0..2 the voice (do, mi, sol), 3 the dance step, 4 the show-off
const LANE_COLORS := [Color("F2735B"), Color("F2D35B"), Color("5BB8F2"), Color("6FE0A0"), Color("C98CF2")]
const LANE_KEYS := ["1", "2", "3", "4", "5"]
const LANE_NAMES := ["do", "mi", "sol", "step", "show"]
const J_TEXT := ["", "Perfect", "Good", "Miss"]
const J_COLOR := [Color.WHITE, Color("8CFFA0"), Color("F2E87A"), Color("FF7366")]
const WINDOW_MS := 2400.0
const BOND_TRUST := 60.0
const PRESS_MS := 130.0
const BURST_MS := 250.0
const POP_MS := 620.0

var song: Dictionary = {}              # the observation's song block
var now_ms := 0.0                      # sim time with the tick's fraction
var lanes_shown: Array = [0, 1, 2]     # which lanes this species' song uses
var creature_name := ""
var trust := 0.0
var bonded := false
var combo := 0
var best_combo := 0
var combo_t := -9999                   # msec of the last combo change (the counter settles over 160 ms)
var flash_t: Array = [-9999, -9999, -9999, -9999, -9999]    # the player's presses
var lit_t: Array = [-9999, -9999, -9999, -9999, -9999]      # the creature's sung notes
var pops: Array = []                   # {t, j, lane}
var bursts: Array = []                 # {t, lane, j}
var active := false:
	set(v):
		active = v
		visible = v
		queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _process(_dt: float) -> void:
	if active:
		queue_redraw()

static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

# --- geometry -----------------------------------------------------------------------------------------------------

func _lane_w() -> float:
	return minf(Style.u(62.0), size.x * 0.05)

func _centre_x() -> float:
	return clampf(size.x * 0.745, _lane_w() * float(lanes_shown.size()) * 0.5 + Style.u(30.0), size.x - _lane_w() * float(lanes_shown.size()) * 0.5 - Style.u(30.0))

func _hit_y() -> float:
	return size.y * 0.80

func _top_y() -> float:
	return size.y * 0.24

## Perspective: 1 at the hit line, 0.36 at the top of the window.
func _pers(t: float) -> float:
	return 1.0 / (1.0 + 1.8 * clampf(t, 0.0, 1.3))

func _y_of(t: float) -> float:
	var hy := _hit_y()
	var span := hy - _top_y()
	var pmax := _pers(1.0)
	return hy - span * (1.0 - _pers(t)) / (1.0 - pmax)

func _x_of(slot: float, t: float) -> float:
	return _centre_x() + (slot - float(lanes_shown.size() - 1) * 0.5) * _lane_w() * _pers(t)

func _slot(lane: int) -> int:
	return lanes_shown.find(lane)

func _font() -> Font:
	return Style.font_sans(true)

func _text(p: Vector2, t: String, sz: float, col: Color, centre := true) -> void:
	var f := _font()
	var s := int(Style.u(sz))
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var at := p - Vector2(w * 0.5 if centre else 0.0, 0.0)
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, int(Style.u(5.0)), Color(0, 0, 0, 0.85 * col.a))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

# --- drawing ------------------------------------------------------------------------------------------------------

func _draw() -> void:
	if not active:
		return
	var n := lanes_shown.size()
	var hy := _hit_y()
	var ty := _top_y()
	var wall := Time.get_ticks_msec()
	var phase := str(song.get("phase", "idle"))
	# the road
	var road := PackedVector2Array([Vector2(_x_of(-0.5, 0.0), hy + 6.0), Vector2(_x_of(-0.5, 1.0), ty), Vector2(_x_of(float(n) - 0.5, 1.0), ty), Vector2(_x_of(float(n) - 0.5, 0.0), hy + 6.0)])
	draw_colored_polygon(road, Color(0.02, 0.03, 0.05, 0.62))
	var edge := Color(1, 1, 1, 0.16)
	for k in n + 1:
		draw_line(Vector2(_x_of(float(k) - 0.5, 0.0), hy + 6.0), Vector2(_x_of(float(k) - 0.5, 1.0), ty), edge, 2.0)
	# the beat lines scroll down the road
	var beat := float(song.get("beat_ms", 600))
	var start := float(song.get("start_ms", 0))
	if phase != "idle" and beat > 0.0:
		var k0 := ceili((now_ms - start) / beat)
		for k in range(k0, k0 + int(WINDOW_MS / beat) + 2):
			var dt := start + float(k) * beat - now_ms
			if dt < 0.0 or dt > WINDOW_MS:
				continue
			var tt := dt / WINDOW_MS
			var y := _y_of(tt)
			draw_line(Vector2(_x_of(-0.5, tt), y), Vector2(_x_of(float(n) - 0.5, tt), y), Color(1, 1, 1, 0.14 * (1.0 - tt * 0.7)), 1.5)
	# the notes
	var ln: Array = song.get("lanes", [])
	var at: Array = song.get("at_ms", [])
	var judge: Array = song.get("judge", [])
	for k in ln.size():
		var lane := int(ln[k])
		var sl := _slot(lane)
		if sl < 0:
			continue
		var dt := float(at[k]) - now_ms
		var j := int(judge[k]) if k < judge.size() else 0
		if dt > WINDOW_MS or dt < -450.0 or (j > 0 and j < 3):
			continue                                  # hit notes burst and are gone; missed ones fall on past the line
		var tt := clampf(dt / WINDOW_MS, -0.2, 1.0)
		var p := Vector2(_x_of(float(sl), maxf(tt, -0.2)), _y_of(maxf(tt, -0.2)) if tt >= 0.0 else hy - tt * (hy - ty) * 0.55)
		var col: Color = LANE_COLORS[lane]
		var a := 1.0
		if j == 3:
			col = Color(0.5, 0.5, 0.5)
			a = clampf(1.0 + dt / 450.0, 0.0, 1.0)
		_draw_gem(lane, p, Style.u(17.0) * _pers(maxf(tt, 0.0)), col, a)
	# the pads
	for s in n:
		_draw_pad(s, int(lanes_shown[s]), wall)
	# hit flashes
	var keep: Array = []
	for b in bursts:
		var u := float(wall - int(b.t)) / BURST_MS
		if u >= 1.0:
			continue
		keep.append(b)
		_draw_burst(b, ease_out(u))
	bursts = keep
	_draw_pops(wall)
	_draw_header(phase, hy, ty)
	_draw_trust(hy, n)
	_draw_combo(wall, ty)

func _draw_gem(lane: int, p: Vector2, r: float, col: Color, a: float) -> void:
	var fill := Color(col.r, col.g, col.b, a)
	var rim := Color(0, 0, 0, 0.8 * a)
	if lane == 3:        # the dance step: a diamond
		var pts := PackedVector2Array([p + Vector2(0, -r * 1.25), p + Vector2(r * 1.15, 0), p + Vector2(0, r * 1.25), p + Vector2(-r * 1.15, 0)])
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, rim, 2.0)
	elif lane == 4:      # the show-off: a star
		var pts := PackedVector2Array()
		for k in 10:
			var rr := r * (1.35 if k % 2 == 0 else 0.62)
			var ang := -PI * 0.5 + float(k) * PI / 5.0
			pts.append(p + Vector2(cos(ang), sin(ang)) * rr)
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, rim, 2.0)
	else:                # a sung note: a round gem with a highlight
		draw_circle(p, r, fill)
		draw_arc(p, r, 0.0, TAU, 28, rim, 2.0)
		draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.5 * a))

func _draw_pad(s: int, lane: int, wall: int) -> void:
	var hy := _hit_y()
	var w := _lane_w()
	var col: Color = LANE_COLORS[lane]
	var press := 1.0 - ease_out(float(wall - int(flash_t[lane])) / Style.dur(PRESS_MS / 1000.0) / 1000.0)
	var lit := 1.0 - ease_out(float(wall - int(lit_t[lane])) / 1000.0 / Style.dur(0.25))
	var k := 1.0 - 0.03 * press                       # press scale 0.97, ease-out back to 1
	var c := Vector2(_x_of(float(s), 0.0), hy + Style.u(24.0))
	var r := Rect2(c - Vector2(w * 0.5 - 4.0, Style.u(19.0)) * k, Vector2(w - 8.0, Style.u(38.0)) * k)
	# the beam of a press
	if press > 0.01:
		var top := hy - Style.u(120.0)
		var cl := Color(col.r, col.g, col.b, 0.5 * press)
		var cz := Color(col.r, col.g, col.b, 0.0)
		draw_polygon(PackedVector2Array([Vector2(r.position.x, hy + 4.0), Vector2(r.end.x, hy + 4.0), Vector2(r.end.x, top), Vector2(r.position.x, top)]), PackedColorArray([cl, cl, cz, cz]))
	draw_rect(r, Color(col.r, col.g, col.b, 0.28 + 0.5 * maxf(press, lit)))
	draw_rect(r, Color(1, 1, 1, 0.55 + 0.4 * maxf(press, lit)), false, 2.0)
	_text(c + Vector2(0, Style.u(7.0)), "%s  %s" % [LANE_KEYS[lane], LANE_NAMES[lane]], 15.0, Color.WHITE)
	if lit > 0.01:                                    # the creature's sung note: a ring that opens over the pad, and a ghost gem
		draw_arc(Vector2(c.x, hy), Style.u(30.0) * (1.0 + 0.4 * (1.0 - lit)), 0.0, TAU, 32, Color(1, 1, 1, 0.8 * lit), 3.0)
		_draw_gem(lane, Vector2(c.x, hy - Style.u(22.0) * (1.0 - lit)), Style.u(14.0), Color(1, 1, 1), 0.55 * lit)

func _draw_burst(b: Dictionary, u: float) -> void:
	var s := _slot(int(b.lane))
	if s < 0:
		return
	var j := clampi(int(b.j), 1, 3)
	var col: Color = LANE_COLORS[int(b.lane)] if j < 3 else Color(0.6, 0.6, 0.6)
	var p := Vector2(_x_of(float(s), 0.0), _hit_y())
	var a := 1.0 - u
	draw_arc(p, Style.u(18.0 + 36.0 * u), 0.0, TAU, 32, Color(col.r, col.g, col.b, a), 4.0 * a + 1.0)
	if j < 3:
		for k in 8:
			var ang := float(k) * TAU / 8.0 + 0.3
			var d := Vector2(cos(ang), sin(ang))
			draw_line(p + d * Style.u(16.0 + 22.0 * u), p + d * Style.u(24.0 + 40.0 * u), Color(1, 1, 1, a), 2.0)
		draw_circle(p, Style.u(16.0) * (1.0 - u), Color(1, 1, 1, 0.6 * a))

func _draw_pops(wall: int) -> void:
	var keep: Array = []
	for p in pops:
		var u := float(wall - int(p.t)) / POP_MS
		if u >= 1.0:
			continue
		keep.append(p)
		var s := _slot(int(p.lane))
		if s < 0:
			continue
		var j := clampi(int(p.j), 1, 3)
		var c: Color = J_COLOR[j]
		c.a = 1.0 if u < 0.55 else 1.0 - (u - 0.55) / 0.45
		var rise := ease_out(minf(u / 0.4, 1.0))          # the rise is done inside 250 ms
		_text(Vector2(_x_of(float(s), 0.0), _hit_y() - Style.u(34.0) - Style.u(30.0) * rise), J_TEXT[j].to_upper(), 22.0, c)
	pops = keep

func _draw_header(phase: String, hy: float, ty: float) -> void:
	var fleeing := int(song.get("fleeing", 0))
	var s := ""
	var col := Color(1, 1, 0.8)
	var beat := float(song.get("beat_ms", 600))
	match phase:
		"sing":
			s = Strings.t("song_listen", [creature_name])
		"countin":
			var one: bool = now_ms < float(song.get("answer_ms", 0)) - beat
			s = Strings.t("song_count") + ("  1" if one else "  1 2")
		"answer":
			s = Strings.t("song_answer")
			col = Color(0.7, 1.0, 0.75)
		"rest":
			s = "..."
		_:
			if fleeing == 2:
				s = Strings.t("song_walked_off", [creature_name])
				col = Color(1.0, 0.7, 0.6)
			elif fleeing == 3:
				s = Strings.t("song_scared", [creature_name])
				col = Color(1.0, 0.7, 0.6)
			elif bonded:
				s = Strings.t("song_bonded", [creature_name])
				col = Color(0.7, 1.0, 0.75)
			elif int(song.get("singer", 0)) > 0:
				s = Strings.t("song_wait", [creature_name])
			else:
				s = Strings.t("song_come")
	_text(Vector2(_centre_x(), ty - Style.u(14.0)), s, 22.0, col)

func _draw_trust(hy: float, n: int) -> void:
	var w := _lane_w() * float(n)
	var x0 := _centre_x() - w * 0.5
	var y := hy + Style.u(54.0)
	draw_rect(Rect2(x0, y, w, Style.u(10.0)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(x0, y, w * clampf(trust / BOND_TRUST, 0.0, 1.0), Style.u(10.0)), Palette.LICHEN)
	draw_rect(Rect2(x0, y, w, Style.u(10.0)), Color(1, 1, 1, 0.75), false, 1.5)
	var label := Strings.t("song_trust", [int(trust), int(BOND_TRUST)])
	if bonded or trust >= BOND_TRUST:
		label = Strings.t("song_press_u")
	_text(Vector2(_centre_x(), y + Style.u(30.0)), label, 15.0, Color(1, 1, 0.9))
	# three misses and it walks off: three pips
	var misses := int(song.get("misses", 0))
	for k in 3:
		var p := Vector2(x0 + w + Style.u(14.0), y + Style.u(5.0) - Style.u(14.0) * float(k - 1))
		draw_circle(p, Style.u(5.0), Color(1.0, 0.4, 0.35, 0.95) if k < misses else Color(1, 1, 1, 0.18))
	_text(Vector2(_centre_x(), y + Style.u(50.0)), Strings.t("song_keys"), 13.0, Color(1, 1, 1, 0.6))

func _draw_combo(wall: int, ty: float) -> void:
	if combo < 2:
		return
	var u := ease_out(float(wall - combo_t) / 1000.0 / Style.dur(0.16))
	var sz := 30.0 * (1.0 + 0.12 * (1.0 - u))         # settles from 1.12 to 1.0
	_text(Vector2(_centre_x(), ty + Style.u(44.0)), "x%d" % combo, sz, Color(1, 0.95, 0.6))
	_text(Vector2(_centre_x(), ty + Style.u(62.0)), Strings.t("song_combo"), 13.0, Color(1, 1, 1, 0.7))
