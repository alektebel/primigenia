extends RefCounted
## Foe brain "friend": for a green blob. Follows the player at about 3 m and fights the nearest foe within 10 m.
## With the call rule on it obeys the player's call (sim.call_state): "focus" = fight the called foe wherever it is, "back" = run to the player and hold fire.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "friend: follows you, helps in a fight (obeys the call rule)"

func ctrl(sim, b, _dt: float) -> Dictionary:
	for r in sim.rules_on():                                                       # a rule may hold the friends back (the angry titan: do not undo its calming)
		if r.friend_hold(sim, b):
			var pl = sim.player
			if pl != null and pl.alive and sim.gap(b, pl) > 3.0:
				return {"move": U.steer_around_rocks(b.pos, U.to(b, pl)), "gait": 1, "fire": -1}
			return {"fire": -1}
	if sim.tuning.get_i("friend.fight_on") == 1:
		return _fight(sim, b)
	var p = sim.player
	var call: Dictionary = sim.call_state
	var weak: float = sim.tuning.get_f("friend.back_off_hp")
	if weak > 0.0 and b.hp < b.hp_max * weak and p != null and p.alive:          # a hurt friend backs off to you and stops fighting (scenario pack: losing all friends is no loss)
		var gp: float = sim.gap(b, p)
		var foe0 = sim.nearest_enemy(b, 6.0)
		var away: Vector2 = U.to(b, p)
		if foe0 != null:
			away = (away - U.to(b, foe0) * 0.8).normalized()
		if gp > 2.5 or foe0 != null:
			return {"move": U.steer_around_rocks(b.pos, away), "gait": 2, "face": atan2(away.x, away.y), "fire": -1}
		return {"gait": 0}
	for r in sim.rules_on():                                                       # a rule may name the foe the friends fight (the titan's legs)
		var ft = r.friend_target(sim, b)
		if ft != null:
			var reach1 := U.basic_reach(sim, b)
			return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach1 * 0.75, "attack": 0.8, "guard": 0.1, "target": ft.id})
	if call.mode == "back" and p != null and p.alive:
		var g: float = sim.gap(b, p)
		if g > 1.8:
			return {"move": U.steer_around_rocks(b.pos, U.to(b, p)), "gait": 2 if g > 4.0 else 1}
		return {"face": atan2(p.pos.x - b.pos.x, p.pos.y - b.pos.y) + PI, "gait": 0}
	if call.mode == "focus":
		var t = sim.blob_by_id(int(call.target))
		if t != null and t.alive:
			var reach0 := U.basic_reach(sim, b)
			return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach0 * 0.75, "attack": 0.8, "guard": 0.1, "target": t.id})
	var foe = sim.nearest_enemy(b, 10.0)
	if foe == null:
		if p != null and p.alive and sim.gap(b, p) > 3.0:
			return {"move": U.to(b, p), "gait": 2 if sim.gap(b, p) > 8.0 else 1}
		return {}
	var reach := U.basic_reach(sim, b)
	return U.engage(sim, b, {"gap_min": 0.0, "gap_max": reach * 0.75, "attack": 0.7, "guard": 0.2})


# ---- friends that fight (move-dash brief, part 3; friend.fight_on 1) ---------------------------------------------------------------------------------------
## An ordered friend (the call, or a rule's friend_target) runs at its target at full speed and bites on a steady rhythm: the player's auto-bite interval x friend.bite_k.
## With no order each friend picks a different foe and ties it up: that foe attacks the friend, not the player, while the friend is within friend.tie_reach_m of it (sim.nearest_enemy).
## A friend under friend.back_off_hp of its health breaks off (a "!" over it, a sound) and rests (it heals friend.rest_hps per second) until it is back at friend.return_hp.

## The kit slot of the move with the shortest reach (the bite), -1 none.
static func basic_slot(sim, b) -> int:
	var best := -1
	var br := 1e9
	for i in b.kit.size():
		var id: String = b.kit[i]
		if id == "" or sim.is_self_move(id) or sim.kind_of(id) == "dodge":
			continue
		var r: float = sim.reach_of(id)
		if r < br:
			br = r
			best = i
	return best

func _ordered(sim, b):
	for r in sim.rules_on():
		var ft = r.friend_target(sim, b)
		if ft != null:
			return ft
	var call: Dictionary = sim.call_state
	if call.mode == "focus":
		var t = sim.blob_by_id(int(call.target))
		if t != null and t.alive and not sim.hidden(t):
			return t
	return null

## The foe this friend ties up: the one it had if it is still there, else the nearest within 14 m that no other friend has taken (the nearest one if all are taken).
func _free_pick(sim, b):
	var mem: Dictionary = b.brain_mem
	var cur = sim.blob_by_id(int(mem.get("tie", -1)))
	if cur != null and cur.alive and cur.is_enemy_of(b) and not cur.passive and not sim.hidden(cur) and sim.gap(b, cur) < 16.0:
		return cur
	var taken := {}
	for o in sim.blobs:
		if o != b and o.team == "friend" and o.alive and o.id < b.id:
			taken[int(o.brain_mem.get("tie", -1))] = true
	var best = null
	var best_free = null
	for e in sim.enemies_of(b):
		if e.passive or sim.hidden(e):
			continue
		var g: float = sim.gap(b, e)
		if g > 14.0:
			continue
		if best == null or g < sim.gap(b, best):
			best = e
		if not taken.has(e.id) and (best_free == null or g < sim.gap(b, best_free)):
			best_free = e
	return best_free if best_free != null else best

func _fight(sim, b) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	var p = sim.player
	var weak: float = sim.tuning.get_f("friend.back_off_hp")
	if weak > 0.0:
		var frac: float = b.hp / maxf(b.hp_max, 1.0)
		if not bool(mem.get("resting", false)) and frac < weak:
			mem["resting"] = true
			sim.events.append({"type": "friend_weak", "id": b.id, "pos": b.pos, "t": sim.time})
		elif bool(mem.get("resting", false)) and frac >= sim.tuning.get_f("friend.return_hp"):
			mem["resting"] = false
		if bool(mem.get("resting", false)):
			b.hp = minf(b.hp + sim.tuning.get_f("friend.rest_hps") * sim.dt, b.hp_max)
	if bool(mem.get("resting", false)):
		b.rs["tie"] = -1
		mem["tie"] = -1
		var foe0 = sim.nearest_enemy(b, 6.0)
		if p != null and p.alive:
			var away: Vector2 = U.to(b, p)
			if foe0 != null:
				away = (away - U.to(b, foe0) * 0.8).normalized()
			if sim.gap(b, p) > 2.5 or foe0 != null:
				return {"move": U.steer_around_rocks(b.pos, away), "gait": 2, "face": atan2(away.x, away.y), "fire": -1}
		return {"gait": 0}
	var call: Dictionary = sim.call_state
	if call.mode == "back" and p != null and p.alive:
		b.rs["tie"] = -1
		mem["tie"] = -1
		var g0: float = sim.gap(b, p)
		if g0 > 1.8:
			return {"move": U.steer_around_rocks(b.pos, U.to(b, p)), "gait": 2 if g0 > 4.0 else 1}
		return {"face": atan2(p.pos.x - b.pos.x, p.pos.y - b.pos.y) + PI, "gait": 0}
	var tgt = _ordered(sim, b)
	var ordered: bool = tgt != null
	if not ordered:
		tgt = _free_pick(sim, b)
	if tgt == null:
		b.rs["tie"] = -1
		mem["tie"] = -1
		if p != null and p.alive and sim.gap(b, p) > 3.0:
			return {"move": U.to(b, p), "gait": 2 if sim.gap(b, p) > 8.0 else 1}
		return {}
	mem["tgt"] = tgt.id
	mem["tie"] = -1 if ordered else tgt.id
	b.rs["tie"] = mem["tie"]
	var slot := basic_slot(sim, b)
	var reach: float = sim.reach_of(b.kit[slot]) if slot >= 0 else 1.5
	var g: float = sim.cs(b, tgt)
	var u := U.to(b, tgt)
	var c := {"move": Vector2.ZERO, "gait": 1, "face": atan2(u.x, u.y), "fire": -1, "pick": tgt.id, "dodge": 0}
	if g > reach * 0.75:
		c.move = U.steer_around_rocks(b.pos, u)
		c.gait = 2 if g > 2.5 else 1                                      # full speed
	var every: float = sim.tuning.get_f("pointer.bite_s") * sim.tuning.get_f("friend.bite_k")
	if slot >= 0 and g <= reach and b.move == "" and sim.time - float(mem.get("last_bite", -9.0)) >= every and sim.can_start(b, b.kit[slot]) == "":
		c.fire = slot
		mem["last_bite"] = sim.time
	return c
