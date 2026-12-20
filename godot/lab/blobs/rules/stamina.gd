extends "res://lab/blobs/core/rule_base.gd"
## stamina: your sprint (Shift) drains a bar at `stamina.drain_s` per second; standing or walking (Alt) refills it at `stamina.refill_s`. Empty: no sprint
## (you run) until the bar is back over `stamina.resume`, and your attacks are slower (wind-up x `stamina.slow_k`, recovery x `stamina.slow_k`).
## Only your blob.

var empty_s := 0.0
var empties := 0

func title() -> String:
	return "stamina: sprint drains a bar; empty means no sprint and slow attacks"

func reset(_sim) -> void:
	empty_s = 0.0
	empties = 0

func counters() -> Dictionary:
	return {"stamina_empty_s": snappedf(empty_s, 0.1), "stamina_empties": empties}

func bar(b) -> float:
	return float(b.rs.get("sprint", 100.0))

func is_empty(b) -> bool:
	return bool(b.rs.get("empty", false))

func hud_lines(sim) -> Array:
	var p = sim.player
	if p == null:
		return []
	return ["SPRINT BAR %d%%%s: Shift drains it (%d/s), standing or Alt-walking refills it (%d/s). Empty = no sprint and slow attacks" % [int(bar(p)), "  EMPTY" if is_empty(p) else "", int(sim.tuning.get_f("stamina.drain_s")), int(sim.tuning.get_f("stamina.refill_s"))]]

func adjust_intent(sim, b, _ctrl: Dictionary, it: Dictionary) -> void:
	if b != sim.player:
		return
	var v: float = bar(b)
	var moving: bool = (it.move as Vector2).length() > 0.1
	var gait := int(it.gait)
	if is_empty(b):
		empty_s += sim.dt
		if gait >= 2:
			it.gait = 1
	elif gait >= 2 and moving and b.dash_t <= 0.0:
		v = maxf(0.0, v - sim.tuning.get_f("stamina.drain_s") * sim.dt)
		if v <= 0.0:
			b.rs["empty"] = true
			empties += 1
			it.gait = 1
	if gait == 0 or not moving:
		v = minf(100.0, v + sim.tuning.get_f("stamina.refill_s") * sim.dt)
	if is_empty(b) and v >= sim.tuning.get_f("stamina.resume"):
		b.rs["empty"] = false
	b.rs["sprint"] = v

func adjust_move(sim, snap: Dictionary, b) -> void:
	if b == sim.player and is_empty(b):
		var k: float = sim.tuning.get_f("stamina.slow_k")
		snap.windup_s *= k
		snap.rec_s *= k

func tag(sim, b) -> String:
	return "  OUT OF BREATH" if b == sim.player and is_empty(b) and b.alive else ""

func blob_hud(h, sim, b, sp: Vector2) -> void:
	if b != sim.player:
		return
	var w := 70.0
	h.draw_rect(Rect2(sp.x - w * 0.5, sp.y + 0, w, 3), Color(0, 0, 0, 0.7))
	h.draw_rect(Rect2(sp.x - w * 0.5, sp.y + 0, w * clampf(bar(b) / 100.0, 0.0, 1.0), 3), Color(1.0, 0.4, 0.3) if is_empty(b) else Color(0.35, 0.9, 1.0))

func body(sim, b) -> Dictionary:
	if b == sim.player and is_empty(b) and b.alive:
		return {"scale": 0.92, "shake": 0.04}
	return {}
