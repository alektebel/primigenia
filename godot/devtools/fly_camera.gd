extends Camera3D
## ISL-B: a free fly camera for the island flyover (dev builds only; `-- --island=draft --flyover`).
## WASD moves along the view, Q/E down/up, mouse looks (captured while the window has focus; Esc releases it), Shift is fast,
## Ctrl is slow, the wheel changes the base speed. Visual only: it never touches the sim.

const BASE_SPEED := 120.0         # metres per second (the island is 16 km across)
const FAST := 6.0
const SLOW := 0.15
const LOOK := 0.0025

var speed := BASE_SPEED
var yaw := 0.0
var pitch := 0.0
var scripted := false             # the bench and the stills drive the camera themselves: input is ignored

## Puts a fly camera into `island` (an island.gd node) and makes it the one in use. Returns it, or null in a release build.
static func install(island: Node, game: Node) -> Camera3D:       # `game` is the Game autoload (a script loaded by --script cannot name it)
	if not OS.is_debug_build():
		return null
	var cam: Camera3D = load("res://devtools/fly_camera.gd").new()
	cam.name = "FlyCamera"
	island.add_child(cam)
	cam.fov = 60.0
	cam.near = island.camera.near
	cam.far = island.camera.far
	cam.global_position = Vector3(0.0, game.visual_ground(0.0, 0.0) + 3.0, 0.0)
	cam.yaw = -PI * 0.5            # looks east, towards the pass
	cam.current = true
	island.chase_enabled = false
	island._hidden[0] = true                  # the player's body exists (the stage needs it) but is not drawn
	if island.stage_ui != null and island.stage_ui.ui != null:
		island.stage_ui.ui.visible = false       # the game's HUD layer: stills and the bench show only the world
	island.camera = cam
	island.debug_camera = cam
	game.camera = cam
	return cam

func _ready() -> void:
	_apply()

func _apply() -> void:
	rotation = Vector3(pitch, yaw, 0.0)

func look_at_point(p: Vector3) -> void:
	var d := p - global_position
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())
	_apply()

func _unhandled_input(event: InputEvent) -> void:
	if scripted:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 4000.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 2.0)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * LOOK
		pitch = clampf(pitch - event.relative.y * LOOK, -1.55, 1.55)
		_apply()

func _process(delta: float) -> void:
	if scripted:
		return
	var move := Vector3.ZERO
	var basis_yaw := Basis(Vector3.UP, yaw)
	var fwd := -global_transform.basis.z       # W follows the view (pitch included): flying, not walking
	if Input.is_physical_key_pressed(KEY_W):
		move += fwd
	if Input.is_physical_key_pressed(KEY_S):
		move -= fwd
	if Input.is_physical_key_pressed(KEY_A):
		move -= basis_yaw.x
	if Input.is_physical_key_pressed(KEY_D):
		move += basis_yaw.x
	if Input.is_physical_key_pressed(KEY_E):
		move += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q):
		move -= Vector3.UP
	if move == Vector3.ZERO:
		return
	var k := speed
	if Input.is_physical_key_pressed(KEY_SHIFT):
		k *= FAST
	elif Input.is_physical_key_pressed(KEY_CTRL):
		k *= SLOW
	global_position += move.normalized() * k * delta
