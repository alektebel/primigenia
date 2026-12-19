extends RefCounted
## The chase give-up (move-dash brief, pointer layout 1): a foe that has chased the player for `pointer.giveup_chase_s` without landing a hit gives up for `pointer.giveup_s`
## and circles at about `pointer.giveup_ring_m` instead. Applied to a foe brain's controls after the brain ran (sim._step_blob). Deterministic: sim time only, no random numbers.
## Chasing = the foe wants to move toward the player and is not yet in its attack position. Time not chasing drains the counter, a hit on the player resets it.

const U := preload("res://lab/blobs/core/brain_util.gd")

static func apply(sim, b, ctrl: Dictionary) -> Dictionary:
	var lim: float = sim.tuning.get_f("pointer.giveup_chase_s")
	var p = sim.player
	if lim <= 0.0 or p == null or not p.alive or b.team != "foe" or b.wild or b.passive or b.brain_id in ["titan", "wild", "dummy"]:
		return ctrl
	var mem: Dictionary = b.brain_mem
	var dt: float = sim.dt
	var until: float = float(mem.get("giveup_until", 0.0))
	if sim.time < until:
		mem["chase_t"] = 0.0
		return _circle(sim, b, p, ctrl)
	if int(mem.get("hit_n", -1)) != b.hits_given:       # it landed a hit on someone: the counter starts again
		mem["hit_n"] = b.hits_given
		mem["chase_t"] = 0.0
	var mv: Vector2 = ctrl.get("move", Vector2.ZERO)
	var to_p: Vector2 = p.pos - b.pos
	var chasing: bool = mv.length() > 0.3 and to_p.length() > 0.01 and mv.normalized().dot(to_p.normalized()) > 0.5 and sim.cs(b, p) > U.basic_reach(sim, b) + 0.4
	var t: float = float(mem.get("chase_t", 0.0))
	t = t + dt if chasing else maxf(0.0, t - dt)
	mem["chase_t"] = t
	if t >= lim:
		mem["giveup_until"] = sim.time + sim.tuning.get_f("pointer.giveup_s")
		mem["chase_t"] = 0.0
		sim.events.append({"type": "giveup", "id": b.id, "pos": b.pos, "t": sim.time})
		return _circle(sim, b, p, ctrl)
	return ctrl

## Circle the player at the ring distance, face it, do not attack.
static func _circle(sim, b, p, ctrl: Dictionary) -> Dictionary:
	var u := U.to(b, p)
	var g: float = sim.gap(b, p)
	var ring: float = sim.tuning.get_f("pointer.giveup_ring_m")
	var side := 1.0 if (b.id % 2) == 0 else -1.0
	var tang := Vector2(u.y, -u.x) * side
	var want: Vector2 = tang
	if g < ring - 1.0:
		want = (tang * 0.7 - u * 0.7)
	elif g > ring + 1.0:
		want = (tang * 0.7 + u * 0.7)
	var out := ctrl.duplicate()
	out["move"] = U.steer_around_rocks(b.pos, want.normalized())
	out["gait"] = 1
	out["face"] = atan2(u.x, u.y)
	out["fire"] = -1
	out["dodge"] = 0
	return out
