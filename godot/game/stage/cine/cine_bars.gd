extends CanvasLayer
## The black bars of a cinematic (docs/briefs/cinematics.md). `open` 1 = no bars, LETTER = the letterbox, 0 = shut like an eyelid. The change of place and time happens
## while it is shut, so the camera is never seen to jump. No text.

const LETTER := 0.80                 # share of the height that stays visible (2.2 : 1 on a 16 : 9 screen). STARTING VALUE
var open := 1.0:
	set(v):
		open = clampf(v, 0.0, 1.0)
		_place()
var _top := ColorRect.new()
var _bottom := ColorRect.new()

func _init() -> void:
	layer = 44                       # over the HUD and the editor, under the hatch's hint (45)
	for r in [_top, _bottom]:
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(r)
	_place()

func _place() -> void:
	var half := 0.5 * (1.0 - open)
	_top.anchor_bottom = half
	_bottom.anchor_top = 1.0 - half
	visible = open < 0.999

func shut() -> bool:
	return open <= 0.001
