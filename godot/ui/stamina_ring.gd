extends Control
## The run stamina as a thin round bar beside the player's creature (playtest note 870702: "stamina next to the creature, a circular
## bar"). Original mark in the diegetic language of docs/godot/UI-DIEGETIC.md: a faint bone track and a MIST arc that empties clockwise
## from the top (EMBER when nearly spent), no panel, no text. It follows the creature in screen space (so it holds at every zoom), stays
## inside the screen at the edges, shows only while the body runs or the bar is not full, fades out in OUT_S (ease-out, shortened by
## reduced_motion) and is hidden in the map view. The corner bars of QuietSigns stay until the owner decides.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")

const R := 15.0                     # u: radius of the ring
const IN_S := 0.15
const OUT_S := 0.2                  # s: <= 250 ms
const FULL := 0.995
const LOW := 0.15
const MARGIN := 26.0                # u: keeps the ring this far inside the screen

var camera: Camera3D
var anchor_fn := Callable()         # (id) -> {pos: Vector3 feet, height: float}, the stage's rendered position
var frac := 1.0                     # run stamina 0..1
var running := false
var calm := true                    # false while paused, in a book or dying
var map_fade := 0.0                 # 1 = the strategic map is on: the ring is gone
var alpha := 0.0
var _shown := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_run(stamina_1000: int, is_running: bool) -> void:
	frac = clampf(float(stamina_1000) / 1000.0, 0.0, 1.0)
	running = is_running

## Whether the ring wants to be on: draining (running) or refilling (below full).
func wanted() -> bool:
	return calm and map_fade < 0.5 and (running or frac < FULL)

## Screen centre of the ring for a viewport of `vp`: right of the body, left of it when the right edge is near. Vector2.INF = no body.
func place(vp: Vector2) -> Vector2:
	if camera == null or not anchor_fn.is_valid():
		return Vector2.INF
	var a: Dictionary = anchor_fn.call(0)
	if a.is_empty() or camera.is_position_behind(a.pos):
		return Vector2.INF
	var h := float(a.height)
	var mid3: Vector3 = a.pos + Vector3(0, h * 0.5, 0)
	var mid := camera.unproject_position(mid3)
	# the half width of the body's projected outline at its middle: the radius of the body along the camera's right axis
	var half_w := absf(camera.unproject_position(mid3 + camera.global_transform.basis.x * minf(float(a.get("radius", h * 0.2)) / 1.25, h * 0.14)).x - mid.x)
	var off := clampf(half_w, Style.u(10.0), Style.u(150.0)) + Style.u(R + 4.0)
	var m := Style.u(MARGIN)
	var x := mid.x + off
	if x > vp.x - m:
		x = mid.x - off
	return Vector2(clampf(x, m, vp.x - m), clampf(mid.y, m, vp.y - m))

func _process(dt: float) -> void:
	var on := wanted()
	alpha = Style.approach(alpha, 1.0 if on else 0.0, dt, IN_S if on else OUT_S)
	_shown = Style.follow(_shown, frac, dt)
	visible = alpha > 0.002
	if visible:
		queue_redraw()

func _draw() -> void:
	var c := place(get_viewport_rect().size)
	if c == Vector2.INF or alpha <= 0.002:
		return
	var a := Style.ease_out(alpha)
	var r := Style.u(R)
	var w := Style.u(3.0)
	Style.arc(self, c, r, 0.0, 360.0, Color(Palette.BONE, 0.22 * a), Style.u(1.6), false)
	if _shown > 0.003:
		var col := Palette.EMBER_HOT if frac <= LOW else Palette.MIST
		Style.arc(self, c, r, 0.0, 360.0 * _shown, Color(col, 0.95 * a), w, true)
