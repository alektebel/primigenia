extends Control
## R5 (docs/briefs/review-rules.md): the eggs left, drawn while the player is down: one egg each, and the hollow one the death has just cost. No words.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")

var want := false
var eggs := 0                        # left in the nest
var spent := false                   # this death cost one
var _a := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func _process(dt: float) -> void:
	_a = Style.approach(_a, 1.0 if want else 0.0, dt, Style.IN if want else Style.OUT)
	visible = _a > 0.003
	if visible:
		queue_redraw()

func _draw() -> void:
	var n := eggs + (1 if spent else 0)
	var a := Style.ease_out(_a)
	for i in n:
		var c := Vector2(size.x * 0.5 + (float(i) - float(n - 1) * 0.5) * Style.u(46.0), size.y * 0.85)      # just over "press a key"
		var pts := PackedVector2Array()
		for k in 33:
			var t := TAU * float(k) / 32.0
			pts.append(c + Vector2(cos(t) * Style.u(14.0) * (1.0 + 0.16 * sin(t)), sin(t) * Style.u(19.0)))      # wider below the middle
		if i < eggs:
			draw_colored_polygon(pts.slice(0, 32), Color(Palette.BONE, a))
		draw_polyline(pts, Color(Palette.INK, a if i < eggs else 0.45 * a), Style.u(2.5), true)
