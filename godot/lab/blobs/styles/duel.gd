extends "res://lab/blobs/core/style_base.gd"
## duel: today's rule (A164 face-off) re-made in blobs. Inside melee range of each other the two lock: both face each other, W closes in, A/D circle
## (half the run speed), S holds ground (you do not back off, except a short hurt retreat right after a hit, or a dodge). Attacks are committed
## (wind-up, a lunge, recovery; CP_FACEOFF_MOVES overrides in moves.json "duel"). Q / E dodge left / right of the foe line.
## Numbers: data/tunables/duel.json (each with its C source).

const DEAD := 0.3                  # CB_FO_DEAD: heading components under this are not an order
const GAP_K := 1.0                 # CB_FO_GAP_K: radial correction of a strafe, m/s per metre off its gap
const HURT_S := 0.5                # CB_FO_HURT_TICKS 5: S within this long of a hit is a hurt retreat

func title() -> String:
	return "duel: lock-on face-off, circle, committed attacks, sidestep"

func help() -> Array:
	return ["WASD relative to the foe: W closes in, A/D circle, S holds ground (hurt retreat right after a hit)", "1-4 attack: committed (wind-up, lunge, recovery)",
			"Q / E dodge left / right of the foe line", "Lock when a foe is within duel.lock_range; it breaks beyond 24 m"]

func reset(_sim, b) -> void:
	super.reset(_sim, b)
	b.brain_mem["circle_gap"] = -1.0

func _tangent(u: Vector2) -> Vector2:
	return Vector2(u.y, -u.x)          # the blob's left when it faces along u

func _update_lock(sim, b) -> void:
	var cur = sim.blob_by_id(b.target)
	if cur != null and cur.alive and cur.is_enemy_of(b):
		if sim.gap(b, cur) > sim.tuning.get_f("duel.lost_range"):
			b.lock_lost += sim.dt
			if b.lock_lost > sim.tuning.get_f("duel.lost_s"):
				cur = null
		else:
			b.lock_lost = 0.0
	else:
		cur = null
	if cur == null:
		b.target = -1
		b.locked = false
		b.lock_lost = 0.0
		var e = sim.nearest_enemy(b, sim.tuning.get_f("duel.lock_range"))
		if e != null:
			b.target = e.id
			b.locked = true

func frame_yaw(sim, b) -> Variant:
	var tg = sim.blob_by_id(b.target)
	if b.locked and tg != null and tg.alive:
		var d: Vector2 = b.pos - tg.pos
		if d.length() > 0.001:
			return atan2(d.x, d.y)
	return null

func camera(sim, b) -> Dictionary:
	var tg = sim.blob_by_id(b.target)
	if b.locked and tg != null and tg.alive:
		return {"fighting": true, "enemy": tg.pos}
	return {"fighting": false, "enemy": null}

func adjust_move(sim, snap: Dictionary, _b) -> void:
	var row: Dictionary = sim.tuning.move(snap.id)
	var d: Dictionary = row.get("duel", {})
	if d.is_empty():
		return
	snap.rec_s = float(d.recovery) * sim.TICK
	if float(d.windup) > 0.0:
		snap.windup_s = float(d.windup) * sim.TICK
	if snap.kind != "dash":
		snap.lunge = float(d.lunge)

## A directional move waits (up to 0.2 s) until the blob faces the foe it is locked on.
func ready(sim, b, move_id: String) -> String:
	if not b.locked or sim.is_self_move(move_id) or sim.kind_of(move_id) == "circle":
		return ""
	var tg = sim.blob_by_id(b.target)
	if tg == null:
		return ""
	var d: Vector2 = tg.pos - b.pos
	if absf(Shapes.angle_diff(b.yaw, atan2(d.x, d.y))) > 0.6:
		return "turn"
	return ""

func intent(sim, b, ctrl: Dictionary) -> Dictionary:
	_update_lock(sim, b)
	var tg = sim.blob_by_id(b.target)
	if not b.locked or tg == null:
		var f := free_intent(sim, b, ctrl)
		f.dash = Vector2.ZERO
		return f
	var t = sim.tuning
	var it := blank(sim, ctrl)
	var d: Vector2 = tg.pos - b.pos
	var u = d.normalized() if d.length() > 0.001 else b.fwd()
	var tn := _tangent(u)
	var m: Vector2 = ctrl.get("move", Vector2.ZERO)
	var a := m.dot(u)
	var s := m.dot(tn)
	if absf(a) < DEAD:
		a = 0.0
	if absf(s) < DEAD:
		s = 0.0
	if a < 0.0 and b.last_hit_age < HURT_S and b.retreat_t <= 0.0 and t.get_f("duel.retreat_m") > 0.0:
		b.retreat_t = 0.4                  # a hurt retreat: CB_FO_RETREAT_M over CB_FO_RETREAT_TICKS
		b.retreat_dir = -u
	var v = u * maxf(a, 0.0)
	var g = sim.gap(b, tg)
	if s != 0.0:
		v += tn * s * t.get_f("duel.circle_k")
		var mem = b.brain_mem
		if float(mem.get("circle_gap", -1.0)) < 0.0:
			mem["circle_gap"] = g
		v += u * ((g - float(mem["circle_gap"])) * GAP_K / maxf(t.get_f("global.run_mps"), 0.1))
	else:
		b.brain_mem["circle_gap"] = -1.0
	it.move = v
	it.face = atan2(u.x, u.y)
	it.turn_rate = t.get_f("duel.turn_rad_s") * sqrt(0.6 / b.r)
	if b.move != "" and b.phase == Blob.PH_WINDUP:
		it.turn_rate = t.get_f("duel.windup_turn_rad_s")
	if t.get_i("duel.committed") == 1 and b.move != "":
		it.move_k = 0.0
	var dg := int(ctrl.get("dodge", 0))
	if dg != 0 and (t.get_i("duel.dodge_key_moves") == 1 or "dodge" in b.kit):
		it.fire_move = "dodge"
		it.dir = tn * float(dg)
	var slot := int(it.fire)
	if slot >= 0 and slot < b.kit.size() and b.kit[slot] == "dodge":
		it.dir = tn * (1.0 if s >= 0.0 else -1.0) if s != 0.0 else -tn
	it.dash = Vector2.ZERO
	return it
