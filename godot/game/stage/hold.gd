extends Node
## A275.2: a continued game stands still until the player's first key, click or pad button (docs/briefs/save-resume-result.md). Nothing says so: the picture is the game.
## The world does not tick from the load on; when the loading screen has left and the camera has come to rest, everything else (creatures, water, sound) stops too.
## The first press starts it all. A movement key also walks; Esc opens the menu at once (in a fight it would first drop the target, and the fight would run on);
## any other press only starts the world, so a click meant as "go on" bites nobody and sends nobody home.

const Gate := preload("res://ui/skip_gate.gd")
const PASS := ["move_forward", "move_back", "move_left", "move_right", "run", "sprint"]
const REST_M := 0.005                # STARTING VALUE: the camera moves less than this in a frame: it is at rest (hold_test)
const REST_MIN_S := 0.3               # the interface's fades (250 ms at most, AGENTS.md) end first: no bar stands half faded in
const REST_MAX_S := 1.0              # STARTING VALUE: it is not waited for longer than this
const WHEEL := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]

static var in_tests := false         # hold_test and the kill-and-resume cases: hold as for a player

var island: Node3D
var seen := false                    # the loading screen has left: the first press counts
var still := false                   # the picture stands
var over := false
var gate := Gate.new()
var _veil: Node
var _rest_s := 0.0
var _last := Vector3.INF
var _button := 0                     # the swallowed press's button: its release is swallowed too (the game acts on the release)

## Nobody is at the keyboard of a bot, a test or a headless run.
static func wanted() -> bool:
	return in_tests or not (preload("res://devtools/test_isolation.gd").active() or DisplayServer.get_name() == "headless")

func setup(isl: Node3D, veil: Node) -> void:
	name = "Hold"
	process_mode = Node.PROCESS_MODE_ALWAYS
	island = isl
	_veil = veil
	island.stage.held = true

func _process(dt: float) -> void:
	if still or over or island._building or (is_instance_valid(_veil) and not _veil.is_queued_for_deletion()):
		return
	if not seen:
		seen = true
		gate.begin()                 # a key held since the start screen is no first key
	_rest_s += dt
	var at: Vector3 = island.camera.global_position
	var rest := at.distance_to(_last) < REST_M
	_last = at
	if (rest and _rest_s >= REST_MIN_S) or _rest_s >= REST_MAX_S:
		still = true
		get_tree().paused = true

func _input(e: InputEvent) -> void:
	if over:
		if e is InputEventMouseButton and not e.pressed and e.button_index == _button:
			get_viewport().set_input_as_handled()
			queue_free()
		return
	if not seen:
		if Gate.is_press(e):
			get_viewport().set_input_as_handled()      # behind the loading screen: nobody has seen the world yet
		return
	if not counts(e):
		return
	release()
	if PASS.any(func(a): return e.is_action_pressed(a)):
		queue_free()
		return
	get_viewport().set_input_as_handled()
	if e.is_action_pressed("pause_menu"):
		island.stage_ui.ui.set_paused(true)
	if e is InputEventMouseButton:
		_button = e.button_index
	else:
		queue_free()

## The wheel, Alt and the system key are not "go on" (Alt+Tab, Alt+F4).
func counts(e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.button_index in WHEEL:
		return false
	if e is InputEventKey and (e.alt_pressed or e.keycode in [KEY_ALT, KEY_META] or e.physical_keycode in [KEY_ALT, KEY_META]):
		return false
	return gate.wants_skip(e)

func release() -> void:
	over = true
	island.stage.held = false
	get_tree().paused = false

func _exit_tree() -> void:
	if not over:
		over = true
		get_tree().paused = false
