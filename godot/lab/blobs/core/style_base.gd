extends RefCounted
## The base of every fight style (styles/<id>.gd extends it). Not a plug-in itself (it lives in core/). A style turns the raw controls of a blob
## (`ctrl`, from the keys or from a foe brain) into an `intent` for the sim, and adds its own rules. Override only what differs.
##
## ctrl (input, world space):  {move: Vector2 (len 0..1), gait: 0 walk | 1 run | 2 sprint, face: float|null, fire: slot|-1, dodge: -1|0|1,
##                              dash: bool, hold: bool, hold_press: bool, pick: blob id|-1, pick_pos: Vector2|null, cycle_target: bool}
## intent (output):            {move, gait, face, turn_rate, turn_k, move_k, fire, fire_move, dir, dash: Vector2, queue_s}

const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")

var id := ""                   # set by the registry from the file name

func title() -> String:
	return id

func help() -> Array:
	return []

func allows(_move_id: String) -> bool:
	return true

## "" when `move_id` may start now, "range" / "turn" to wait a moment (the press is kept for a short time), anything else is a refusal.
func ready(_sim, _b, _move_id: String) -> String:
	return ""

## Style-specific changes of the numbers of a move that is about to start (the snapshot is a copy).
func adjust_move(_sim, _snap: Dictionary, _b) -> void:
	pass

func on_start(sim, b, move_id: String) -> void:
	aim_assist(sim, b, move_id)

func reset(_sim, b) -> void:
	b.target = -1
	b.locked = false

## The yaw the movement keys are relative to (a lock line), or null for the camera's.
func frame_yaw(_sim, _b) -> Variant:
	return null

## True when the right mouse button means "move there" (pointer): the camera drag moves to the middle button.
func right_click_moves() -> bool:
	return false

## Extra words for the status block, "" none (pointer: the ground click variant and the live switches).
func status(_sim) -> String:
	return ""

## Extra fields for the marks and the fight card ({} none).
func card_extra(_sim) -> Dictionary:
	return {}

## Shapes on the ground (view3d calls it with the view, which has _ring / _ribbon / _fill).
func draw(_view, _sim) -> void:
	pass

## What the camera should do: {fighting: bool, enemy: Vector2|null}.
func camera(_sim, _b) -> Dictionary:
	return {"fighting": false, "enemy": null}

func intent(sim, b, ctrl: Dictionary) -> Dictionary:
	return free_intent(sim, b, ctrl)

# ---- helpers the styles share -------------------------------------------------------------------------------------

func phase_k(sim, b, kw: float, ka: float, kr: float) -> float:
	if b.move == "":
		return 1.0
	match b.phase:
		Blob.PH_WINDUP: return kw
		Blob.PH_ACTIVE: return ka
	return kr

func blank(sim, ctrl: Dictionary) -> Dictionary:
	return {"move": ctrl.get("move", Vector2.ZERO), "gait": int(ctrl.get("gait", 1)), "face": ctrl.get("face", null),
			"turn_rate": sim.tuning.get_f("global.pivot_rad_s"), "turn_k": 1.0, "move_k": 1.0, "fire": int(ctrl.get("fire", -1)), "fire_move": "",
			"dir": Vector2.ZERO, "dash": Vector2.ZERO, "queue_s": 0.0}

## Full movement control (the melee rule): the blob faces where it moves (or where a brain says), moves slower while it attacks, dashes on request.
func free_intent(sim, b, ctrl: Dictionary) -> Dictionary:
	var it := blank(sim, ctrl)
	it.move_k = phase_k(sim, b, sim.tuning.get_f("melee.windup_move_k"), sim.tuning.get_f("melee.active_move_k"), sim.tuning.get_f("melee.recovery_move_k"))
	if b.phase == Blob.PH_WINDUP and b.move != "":
		it.turn_k = sim.tuning.get_f("melee.turn_windup_k")
	if bool(ctrl.get("dash", false)):
		var mv: Vector2 = it.move
		it.dash = mv.normalized() if mv.length() > 0.2 else -b.fwd()
	_dodge_slot_dir(b, it)
	return it

## A dodge fired from a kit slot goes where the movement keys point (none: backwards).
func _dodge_slot_dir(b, it: Dictionary) -> void:
	var slot := int(it.fire)
	if slot >= 0 and slot < b.kit.size() and b.kit[slot] == "dodge":
		var mv: Vector2 = it.move
		it.dir = mv.normalized() if mv.length() > 0.2 else Vector2.ZERO

## Turn up to melee.aim_turn_deg toward the nearest enemy inside a cone of melee.aim_cone_deg (half-width) around the facing. 0 = no help.
func aim_assist(sim, b, move_id: String) -> void:
	if sim.is_self_move(move_id) or sim.kind_of(move_id) == "dodge":
		return
	var n := deg_to_rad(sim.tuning.get_f("melee.aim_turn_deg"))
	if n <= 0.0:
		return
	var cone := deg_to_rad(sim.tuning.get_f("melee.aim_cone_deg"))
	var best = null
	var bd := 1e9
	for e in sim.enemies_of(b):
		var d: Vector2 = e.pos - b.pos
		var a := absf(Shapes.angle_diff(b.yaw, atan2(d.x, d.y)))
		if a <= cone and d.length() < bd and d.length() < 12.0:
			bd = d.length()
			best = e
	if best == null:
		return
	var d2: Vector2 = best.pos - b.pos
	var diff := Shapes.angle_diff(b.yaw, atan2(d2.x, d2.y))
	b.yaw = wrapf(b.yaw + clampf(diff, -n, n), -PI, PI)
