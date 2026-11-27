extends RefCounted
# Player intent -> CpStageInput, sampled once per C tick (port of web/stage action()/input()).
# Combat keys are NOT handled here (the UI module reads raw keys); only movement.

const VERB_WAIT := 1
const VERB_GO := 2
const VERB_HEADING := 3
var limit := 194.9             # destinations are clamped to +-limit (the island sets it to the C world's bound - 0.1)

var view_yaw := 0.0          # camera yaw, set by the chase camera each frame
var destination = null       # Vector2 (x, z) or null
var blocked: Callable = Callable()   # () -> bool, e.g. Game.movement_blocked
var keys_override: Variant = null    # tests: {forward, back, left, right, sprint, run?}
# Controls (settings controls/strafe_latch and controls/tank, see Game.settings):
#  strafe_latch (default): the key frame is the camera yaw at the moment the key combination changed, so
#    holding S or A runs in a straight line instead of circling with the auto-following camera.
#  strafe_latch off: the live camera yaw is used every tick (the old behaviour, a held S circles).
#  tank: A/D turn the heading at TANK_TURN rad/s, W goes along it, S reverses; no camera involved.
var strafe_latch := true
var tank := false
var frame_yaw = null         # latched view yaw (null: nothing held)
# Face-off (faceoff-4, A164): in a fight the keys are relative to the line to the foe, live every tick (no latch): W closes in, A/D circle, S holds
# ground, and S + Shift (held for 0.5 s) turns and runs (C reads the heading split along the lock line). The world gives it as a Callable
# returning the bearing atan2(player - foe) or null (see `lock_bearing`); the input log keeps its format, only the headings differ.
var lock_frame_fn: Callable = Callable()
var facing_yaw := 0.0        # the creature's heading, set by the island (tank mode, intent)
var position := Vector2.INF  # the creature's world x, z, set by the island (intent towards a destination)
var _last_keys := 0
var suspended := false       # flight test: the creature flies, C is told to wait (the island teleports it each tick)
var _tank_yaw = null
var run_locked := false       # exhausted while Shift was held: Shift must be released before running starts again
var _was_running := false
# Jump (Space on the ground, every creature): the key press latches a request for JUMP_BUFFER ticks (a tap between two 10 Hz ticks is
# not lost, and a press just before landing still jumps); the C world accepts or refuses it (cp_stage_jump) and the latch clears once
# the player is airborne by a jump.
const JUMP_BUFFER := 2
var jump_buf := 0
const TANK_TURN := 2.2       # rad/s
const K_FWD := 1
const K_BACK := 2
const K_LEFT := 4
const K_RIGHT := 8

## The bearing from the locked foe to the player (atan2(dx, dz)) when the player is in a face-off lock, else null. `state` is the C stage state.
## camera_relative(x, z, bearing) then makes W (0, -1) point at the foe, S away from it and A/D along the circle.
static func lock_bearing(state: Dictionary) -> Variant:
	var l = lock_target(state)
	if l == null:
		return null
	var p: Dictionary = state.entities[0]
	var e: Dictionary = state.entities[int(l)]
	var dx: float = float(p.x) - float(e.x)
	var dz: float = float(p.z) - float(e.z)
	if dx * dx + dz * dz < 1e-6:
		return null
	return atan2(dx, dz)

## The world id of the foe the player's fighter is locked on (C: lock, only with the face-off rules on), or null.
static func lock_target(state: Dictionary) -> Variant:
	if state.is_empty() or int(state.get("active", -1)) < 0 or state.entities.size() < 2:
		return null
	for f in state.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0:
			var l := int(f.get("lock", -1))
			if bool(f.get("fo_on", false)) and l > 0 and l < state.entities.size():
				return l
			return null
	return null

# JS Math.round(v / s * 32767) with floor(+.5), so negative halves round like JavaScript.
static func heading(v: Vector2) -> Vector2i:
	var s := maxf(absf(v.x), absf(v.y))
	if s <= 0.0:
		return Vector2i.ZERO
	return Vector2i(int(floor(v.x / s * 32767.0 + 0.5)), int(floor(v.y / s * 32767.0 + 0.5)))

static func camera_relative(x: float, z: float, yaw: float) -> Vector2:
	return Vector2(x * cos(yaw) + z * sin(yaw), -x * sin(yaw) + z * cos(yaw))

func _read_keys() -> Dictionary:
	if keys_override != null:
		return keys_override
	return {
		"forward": Input.is_action_pressed("move_forward"), "back": Input.is_action_pressed("move_back"),
		"left": Input.is_action_pressed("move_left"), "right": Input.is_action_pressed("move_right"),
		"sprint": Input.is_action_pressed("sprint"), "run": Input.is_action_pressed("run"), "walk": Input.is_action_pressed("walk"),
	}

func request_jump() -> void:
	jump_buf = JUMP_BUFFER

func _jump_want(k: Dictionary, is_blocked: bool) -> int:
	if bool(k.get("jump", false)):
		jump_buf = JUMP_BUFFER
		if keys_override != null:
			k["jump"] = false              # a test's jump is one press, not a held key
	if is_blocked or jump_buf <= 0:
		jump_buf = 0 if is_blocked else jump_buf
		return 0
	jump_buf -= 1
	return 1

func set_destination(p: Vector2) -> void:
	destination = Vector2(clampf(p.x, -limit, limit), clampf(p.y, -limit, limit))

# Hold to follow: the mouse target is re-sent while the button is held; a move of less than `min_move` metres is ignored,
# so a still mouse does not replan the path every tick.
func follow_to(p: Vector2, min_move: float = 0.6) -> void:
	var q := Vector2(clampf(p.x, -limit, limit), clampf(p.y, -limit, limit))
	if destination != null and (destination as Vector2).distance_to(q) < min_move:
		return
	destination = q

func clear_destination() -> void:
	destination = null

func _mask(k: Dictionary) -> int:
	return (K_FWD if k.forward else 0) | (K_BACK if k.back else 0) | (K_LEFT if k.left else 0) | (K_RIGHT if k.right else 0)

func _axes(k: Dictionary, is_blocked: bool) -> Vector2:
	if is_blocked:
		return Vector2.ZERO
	return Vector2(float(bool(k.right)) - float(bool(k.left)), float(bool(k.back)) - float(bool(k.forward)))

# The view yaw the current keys are relative to (pure: no latch update).
func _effective_yaw(mask: int) -> float:
	var lb = _lock_bearing()
	if lb != null and not tank:
		return float(lb)
	if not strafe_latch or tank:
		return view_yaw
	if frame_yaw == null or mask != _last_keys:
		return view_yaw
	return frame_yaw

func _lock_bearing() -> Variant:
	return lock_frame_fn.call() if lock_frame_fn.is_valid() else null

# The world yaw (radians, atan2(x, z) bearing) the player is asking for right now, or null. Pure.
func intent_yaw() -> Variant:
	if suspended:
		return null
	var k := _read_keys()
	var is_blocked: bool = blocked.is_valid() and blocked.call()
	var a := _axes(k, is_blocked)
	if a != Vector2.ZERO:
		if tank:
			var y: float = facing_yaw if _tank_yaw == null else _tank_yaw
			y -= a.x * TANK_TURN * 0.1      # A (left) turns toward +X when facing +Z
			return y + PI if a.y > 0.0 else y
		var h := camera_relative(a.x, a.y, _effective_yaw(_mask(k)))
		return atan2(h.x, h.y)
	if destination != null and position.x < 1e8:
		var d: Vector2 = (destination as Vector2) - position
		if d.length() > 0.5:
			return atan2(d.x, d.y)
	return null

# Sprint intent for this tick (CP_STAGE_VERSION 5: running is the default gait, Shift sprints; Ctrl, the old sprint key, is an alias):
# held, not blocked, not locked out by exhaustion. The world latches it (C: cp_stage_set_run).
func _run_want(k: Dictionary, is_blocked: bool) -> int:
	var held := (bool(k.get("run", false)) or bool(k.get("sprint", false))) and not is_blocked
	if not held:
		run_locked = false
	return 1 if (held and not run_locked) else 0

# Walk intent (Alt held, not blocked): the slow gait. Sprint wins over it in C.
func _walk_want(k: Dictionary, is_blocked: bool) -> int:
	return 1 if (bool(k.get("walk", false)) and not is_blocked) else 0

func walk_held() -> bool:
	if suspended:
		return false
	var is_blocked: bool = blocked.is_valid() and blocked.call()
	return bool(_read_keys().get("walk", false)) and not is_blocked

# The sprint key is held and movement is not blocked: approach orders (attack, befriend...) carry it, the C order keeps it.
func sprint_held() -> bool:
	if suspended:
		return false
	var is_blocked: bool = blocked.is_valid() and blocked.call()
	return bool(_read_keys().get("sprint", false)) and not is_blocked

func sample() -> Dictionary:
	if suspended:
		return {"verb": VERB_WAIT}
	var k := _read_keys()
	var is_blocked: bool = blocked.is_valid() and blocked.call()
	var run := _run_want(k, is_blocked)
	var walk := _walk_want(k, is_blocked)
	var jump := _jump_want(k, is_blocked)
	var a := _axes(k, is_blocked)
	var sprint := 0     # the order's sprint flag is retired (CP_STAGE_VERSION 5): Shift and Ctrl send the sprint latch in `run`
	var mask := 0 if is_blocked else _mask(k)
	if mask == 0:
		frame_yaw = null
		_tank_yaw = null
	if a != Vector2.ZERO:
		destination = null
		var dir: Vector2
		if tank:
			if _tank_yaw == null:
				_tank_yaw = facing_yaw
			_tank_yaw = wrapf(_tank_yaw - a.x * TANK_TURN * 0.1, -PI, PI)
			var ty: float = _tank_yaw if a.y <= 0.0 else _tank_yaw + PI    # S reverses
			dir = Vector2(sin(ty), cos(ty))
		else:
			var lb = _lock_bearing()
			if lb != null:
				frame_yaw = null          # the lock line is the frame, live; the latch starts again from the camera when the fight ends
				dir = camera_relative(a.x, a.y, float(lb))
				if bool(k.get("run", false)) or bool(k.get("sprint", false)):
					sprint = 1            # a face-off heading carries the sprint with it (C: stage_world.c, a.hold = in->sprint): S + Shift held 0.5 s is the turn and run
			else:
				if strafe_latch and (frame_yaw == null or mask != _last_keys):
					frame_yaw = view_yaw
				dir = camera_relative(a.x, a.y, frame_yaw if (strafe_latch and frame_yaw != null) else view_yaw)
		_last_keys = mask
		var h := heading(dir)
		return _with_jump({"verb": VERB_HEADING, "hx": h.x, "hz": h.y, "sprint": sprint, "run": run}, jump, walk)
	_last_keys = mask
	if destination != null:
		var d: Vector2 = destination
		return _with_jump({"verb": VERB_GO, "x": d.x, "z": d.y, "sprint": 0, "run": run}, jump, walk)
	return _with_jump({"verb": VERB_WAIT, "run": run}, jump, walk)

# The jump column exists only on the ticks that ask for one, so inputs (and the log) of a game without jumps are unchanged.
static func _with_jump(o: Dictionary, jump: int, walk := 0) -> Dictionary:
	if jump != 0:
		o["jump"] = 1
	if walk != 0:
		o["walk"] = 1          # likewise: Alt held (the walk gait); absent means released
	return o

# Web: the destination is cleared once the world's standing order is no longer GO.
func after_tick(state: Dictionary) -> void:
	var running := bool(state.get("player", {}).get("running", false))     # true = sprinting
	var k := _read_keys()
	if _was_running and not running and (bool(k.get("run", false)) or bool(k.get("sprint", false))) and int(state.get("player", {}).get("stamina", 1000)) < 150:
		run_locked = true         # ran out: no stuttering restart while Shift stays down
	_was_running = running
	if bool(state.get("player", {}).get("jumping", false)):
		jump_buf = 0
	if state.order.verb != VERB_GO:
		destination = null
