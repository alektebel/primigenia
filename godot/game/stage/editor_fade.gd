extends CanvasLayer
## A260: entering and leaving the creature creator fade in at most 0.2 s (docs/briefs/creator-fade-reward.md). A copy of the last picture
## eases out over whatever is now underneath, so a heavy first frame behind it is never seen half built. It takes no input: the new screen
## answers from its first frame. Calling play() again while it is up starts over from what is on the screen, so it can be interrupted.
## Headless there is no picture: a dark veil stands in (same timing).

const DUR := 0.18                  # s; starting value under A260's 0.2 (test_editor_fade.gd counts the frames)
const STEP_MAX := 1.0 / 30.0       # a long frame (the editor or the world being built) must not swallow the whole fade
const LAYER := 90                  # over the editor (30) and the hatch's own layer (45)
const NODE := "EditorFade"
const Palette := preload("res://ui/palette.gd")

var _rect: TextureRect
var _veil: ColorRect
var _t := 0.0
var _fresh := true

static func play(parent: Node) -> void:
	var picture: Texture2D = null
	if DisplayServer.get_name() != "headless" and parent.is_inside_tree():
		var img := parent.get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			picture = ImageTexture.create_from_image(img)
	var old := parent.get_node_or_null(NODE)
	if old != null and old.is_queued_for_deletion():
		parent.remove_child(old)           # frees the name
		old = null
	if old == null:
		old = load("res://game/stage/editor_fade.gd").new()
		old.name = NODE
		parent.add_child(old)
	old._start(picture)

## How much of the old picture is still there (1..0).
func alpha() -> float:
	return pow(1.0 - clampf(_t / DUR, 0.0, 1.0), 3.0)      # ease-out

func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.color = Palette.INK
	_rect = TextureRect.new()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	for c: Control in [_veil, _rect]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)

func _start(picture: Texture2D) -> void:
	_rect.texture = picture
	_rect.visible = picture != null
	_veil.visible = picture == null
	_t = 0.0
	_fresh = true
	_apply()

func _apply() -> void:
	_rect.modulate.a = alpha()
	_veil.modulate.a = alpha()

func _process(dt: float) -> void:
	if _fresh:                          # the first frame shows the picture whole
		_fresh = false
		return
	_t += minf(dt, STEP_MAX)
	if _t >= DUR:
		queue_free()
		return
	_apply()
