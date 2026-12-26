extends RefCounted
# Left-button gesture of the stage (docs/godot/CAMERA-ZOOM.md s1, docs/godot/FEEL.md "Hold to follow"):
#   - a press released before HOLD_WALK is a click (acted on at release, where it was pressed: walk there / pick), also when the hand slipped up to SLIP_PX;
#   - a quick swipe longer than that is ignored: the left button never moves the camera (creature-fixes 1);
#   - a press still down after HOLD_WALK is a HOLD, moved or not: the creature follows the mouse for as long as the button is down.
# review-feel F1: until 2026-12-22 a press that moved 6 px in its first 150 ms was dropped whole: the click was lost and holding on did nothing.

const DRAG_PX := 6.0
const HOLD_WALK := 0.15
const SLIP_PX := 24.0             # STARTING VALUE: four times DRAG_PX; test_camera.gd _gesture checks it

var down := false
var dragging := false
var holding := false
var double := false
var press_pos := Vector2.ZERO
var held := 0.0
var travel := 0.0                 # px: the farthest the mouse got from press_pos

func press(pos: Vector2, is_double: bool = false) -> void:
	down = true
	dragging = false
	holding = false
	double = is_double
	press_pos = pos
	held = 0.0
	travel = 0.0

# Mouse moved to `pos` with the button down: true while the gesture is a drag.
func motion(pos: Vector2) -> bool:
	if down:
		travel = maxf(travel, pos.distance_to(press_pos))
	if down and not dragging and not holding and pos.distance_to(press_pos) > DRAG_PX:
		dragging = true
		holding = false
	return dragging

func tick(dt: float) -> void:
	if down and not holding:
		held += dt
		holding = held >= HOLD_WALK
		if holding:
			dragging = false

# "click" (act at press_pos), "hold" (already steering), "drag" (a swipe, ignored) or "" (no press).
func release() -> String:
	if not down:
		return ""
	var r := "drag" if dragging and travel > SLIP_PX else ("hold" if holding else "click")
	down = false
	dragging = false
	holding = false
	return r
