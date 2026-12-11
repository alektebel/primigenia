extends RefCounted
# A232 pointer fight (pointer-3 / T3): the mouse layout of the fight, with no verb to arm. Pure input logic: it knows nothing of the scene; the island
# gives it callables and it hands back the orders as plain CpStageInput dictionaries, so tests can drive it with fake mouse events.
#
#   left press on a hostile / fight foe  -> held until release: LOCK (24, only when the foe is not already the target) + ATTACK bite with the repeat bit,
#                                           heavy level 0..6 from the hold (pointer-1 encoding: `dir` bits 0..2 = level, bit 3 = repeat)
#   left press anywhere else             -> not consumed: the island's own gesture (click = GO, hold = follow, any other creature = select / card)
#   right press in a fight               -> consumed (it never turns the camera); release sends DASH (25): hx, hz = heading to the cursor's ground point,
#                                           dir = charge level 0..6 (pointer-2 encoding). Outside a fight the right button is the camera as before.
#   middle drag                          -> the camera, always (island.gd keeps that path)
#
# Hold timing: a tap (< HOLD_TAP s) is level 0; from HOLD_TAP the level is 1 and grows by one every (HOLD_MAX - HOLD_TAP) / 5 s to level 6 at HOLD_MAX
# (0.09 s a level: the brief's "0.1 s per level from 0.15 s, capped at 0.6 s"). Starting values (A232, lab pointer.json charge_tap_s / charge_max_s);
# game/tests/pointer_fight_test.gd checks the table.

const V_ATTACK := 5
const V_LOCK := 24
const V_DASH := 25
const MOVE_BITE := 0
const REPEAT_BIT := 8
const CHARGING_BIT := 16          # pointer-4: a bite order with this bit keeps the target and the repeat but starts no bite (the core's "charging"); the release clears it
const HOLD_TAP := 0.15
const HOLD_MAX := 0.6
const MAX_LEVEL := 6
# Dash length by level, for the cursor line only (the C core owns the real dash): pointer-2 starting values, 5 m at level 0 to 8 m at level 6.
const DASH_MIN_M := 5.0
const DASH_MAX_M := 8.0

var enabled := false
var in_fight: Callable = Callable()       # () -> bool
var pick_foe: Callable = Callable()       # (mouse: Vector2) -> int: a hostile creature, or one in the fight, under the mouse; -1 when none
var ground_at: Callable = Callable()      # (mouse: Vector2) -> Variant: Vector2 (x, z) of the ground under the mouse, or null
var player_xz: Callable = Callable()      # () -> Vector2
var kept_target: Callable = Callable()    # () -> int: the world id the fight is on now (0 none)
var send: Callable = Callable()           # (orders: Array of Dictionary, label: String)

# left button on a foe
var foe_id := -1                  # >0 while a press on a foe is down
var left_held := 0.0
var left_pos := Vector2.ZERO
var charge_sent := false          # the press sent the charging order (the foe was the kept target in a fight): the release needs no LOCK
# right button in a fight
var right_down := false
var right_held := 0.0
var right_pos := Vector2.ZERO
var right_travel := 0.0
var log: Array = []               # every order list sent: {label, orders} (tests read it)

static func level_of(held: float) -> int:
	if held < HOLD_TAP:
		return 0
	return clampi(1 + int(floor((held - HOLD_TAP) / ((HOLD_MAX - HOLD_TAP) / float(MAX_LEVEL - 1)) + 1e-6)), 1, MAX_LEVEL)

static func dash_length(level: int) -> float:
	return DASH_MIN_M + (DASH_MAX_M - DASH_MIN_M) * float(clampi(level, 0, MAX_LEVEL)) / float(MAX_LEVEL)

func _fight() -> bool:
	return in_fight.is_valid() and bool(in_fight.call())

func tick(dt: float) -> void:
	if foe_id > 0:
		left_held += dt
	if right_down:
		right_held += dt

## The left button went down. True: it is on a foe and pointer owns the gesture (the island does not start its own).
func left_press(pos: Vector2) -> bool:
	if not enabled or not pick_foe.is_valid():
		return false
	var id: int = int(pick_foe.call(pos))
	if id <= 0:
		return false
	foe_id = id
	left_held = 0.0
	left_pos = pos
	charge_sent = false
	if _fight() and kept_target.is_valid() and int(kept_target.call()) == id:
		# heavy bite hold (pointer-5 A1): the foe is the one the fight is on, so the press itself tells the core to hold the auto-bite; the release bites
		charge_sent = true
		_emit([{"verb": V_ATTACK, "target": id, "move": MOVE_BITE, "dir": REPEAT_BIT | CHARGING_BIT}], "pointer charge #%d" % id)
	return true

func left_pending() -> bool:
	return foe_id > 0

## The left button went up on a pointer press: LOCK (a different foe in a fight) + ATTACK with the repeat bit and the heavy level. Returns the orders.
func left_release() -> Array:
	if foe_id <= 0:
		return []
	var id := foe_id
	var level := level_of(left_held)
	foe_id = -1
	left_held = 0.0
	var orders: Array = []
	var fight := _fight()
	var charged := charge_sent
	charge_sent = false
	if fight and not charged and (not kept_target.is_valid() or int(kept_target.call()) != id):
		orders.append({"verb": V_LOCK, "target": id})
	orders.append({"verb": V_ATTACK, "target": id, "move": MOVE_BITE, "dir": REPEAT_BIT | level})
	_emit(orders, "pointer bite #%d heavy %d" % [id, level])
	return orders

## The right button went down. True: it is a dash charge (in a fight) and the camera must not turn for it.
func right_press(pos: Vector2) -> bool:
	if not enabled or not _fight():
		return false
	right_down = true
	right_held = 0.0
	right_pos = pos
	right_travel = 0.0
	return true

func right_pending() -> bool:
	return right_down

## The right button went up on a dash charge: DASH toward the cursor's ground point (nothing when there is no ground there or the fight is over).
func right_release(pos: Vector2) -> Array:
	if not right_down:
		return []
	var level := level_of(right_held)
	right_down = false
	right_held = 0.0
	if not _fight():
		return []
	var h := heading_to(pos)
	if h == Vector2i.ZERO:
		return []
	var orders: Array = [{"verb": V_DASH, "hx": h.x, "hz": h.y, "dir": level}]
	_emit(orders, "pointer dash level %d" % level)
	return orders

## The world heading from the player to the cursor's ground point, in the CpStageInput integer form; zero when unknown or closer than 0.3 m.
func heading_to(mouse: Vector2) -> Vector2i:
	if not ground_at.is_valid() or not player_xz.is_valid():
		return Vector2i.ZERO
	var g = ground_at.call(mouse)
	if g == null:
		return Vector2i.ZERO
	var d: Vector2 = (g as Vector2) - (player_xz.call() as Vector2)
	if d.length() < 0.3:
		return Vector2i.ZERO
	var s := maxf(absf(d.x), absf(d.y))
	return Vector2i(int(floor(d.x / s * 32767.0 + 0.5)), int(floor(d.y / s * 32767.0 + 0.5)))

## Mouse moved with a button down: the right travel is only kept for feedback (a dash charge never becomes a camera drag).
func motion(rel: Vector2) -> void:
	if right_down:
		right_travel += rel.length()

## Anything that drops the press (pause, scene exit): a charge the core is holding is released as a plain repeating bite so the auto-bite is not left switched off.
func cancel() -> void:
	if charge_sent and foe_id > 0 and _fight():
		_emit([{"verb": V_ATTACK, "target": foe_id, "move": MOVE_BITE, "dir": REPEAT_BIT}], "pointer charge cancelled #%d" % foe_id)
	charge_sent = false
	foe_id = -1
	left_held = 0.0
	right_down = false
	right_held = 0.0

func _emit(orders: Array, label: String) -> void:
	log.append({"label": label, "orders": orders})
	if send.is_valid():
		send.call(orders, label)
