extends "res://lab/blobs/core/rule_base.gd"
## latch: a bite that lands while you hold the bite key latches you onto the foe (a friend's bite always does, `latch.friends` = 1). The biter is carried with
## the foe, sticks to its surface (a cyan line marks the hold) and deals `latch.dps` per second while the key stays held. Letting go drops you off with a
## speed burst. Meanwhile the foe thrashes: a meter (a ring around it) fills, faster for a bigger foe; when it is full the foe swells for `latch.telegraph_s`
## and then throws every biter still on it: damage `latch.fling_dmg`, a stun of `latch.stun_s`, flung `latch.fling_m`. Each biter slows the foe by
## `latch.slow_per` x (its radius / 0.6): a large foe with three biters is pinned. The foe's own attacks on a latched biter do x`latch.foe_dmg_k`.
## A latched small foe can be shaken (X: mash `latch.shake_n` presses, or hold X, `latch.shake_hold` = 1) for a finisher.

var latch_s := 0.0
var latches := 0
var throws := 0
var safe_drops := 0
var finishers := 0
var pinned_s := 0.0
var latch_dmg := 0.0

func title() -> String:
	return "latch: a bite that lands holds on; release before the throw"

func help() -> Array:
	return ["Hold 1 (the bite) through the bite to latch on; keep holding to chew; let go before the throw (ring full + foe swells)", "X shakes a latched small foe: mash it for a finisher"]

func reset(_sim) -> void:
	latch_s = 0.0
	latches = 0
	throws = 0
	safe_drops = 0
	finishers = 0
	pinned_s = 0.0
	latch_dmg = 0.0

func counters() -> Dictionary:
	return {"latch_s": snappedf(latch_s, 0.1), "latches": latches, "throws_taken": throws, "safe_drops": safe_drops, "finishers": finishers, "pinned_s": snappedf(pinned_s, 0.1), "latch_dmg": snappedf(latch_dmg, 0.1)}

func biters_on(sim, foe) -> Array:
	var out: Array = []
	for b in sim.blobs:
		if b.alive and int(b.rs.get("latch", -1)) == foe.id:
			out.append(b)
	return out

func is_latched(b) -> bool:
	return b.alive and int(b.rs.get("latch", -1)) >= 0

func slow_of(sim, foe) -> float:
	return clampf(float(biters_on(sim, foe).size()) * sim.tuning.get_f("latch.slow_per") * (foe.r / 0.6), 0.0, 1.0)

func pinned(sim, foe) -> bool:
	return foe.team == "foe" and foe.alive and slow_of(sim, foe) >= 0.999

func bite_slot(b) -> int:
	return b.kit.find("bite")

func hud_lines(sim) -> Array:
	var p = sim.player
	if p == null:
		return []
	var foe = sim.blob_by_id(int(p.rs.get("latch", -1)))
	if foe != null and foe.alive:
		var held: bool = bool(p.rs.get("hold", false))
		var extra := ""
		if foe.size == "small":
			extra = "   X shakes it (%d/%d)" % [int(p.rs.get("shake", 0.0)), int(sim.tuning.get_f("latch.shake_n"))]
		return ["LATCHED on %s: %s.  thrash %d%%%s%s" % [foe.name, "chewing (%d hp/s)" % int(sim.tuning.get_f("latch.dps")) if held else "letting go", int(float(foe.rs.get("thrash", 0.0)) * 100.0), "   THROW COMING: let go!" if float(foe.rs.get("throw_t", -1.0)) >= 0.0 else "", extra]]
	return ["JAWS: HOLD the bite key (1) while it lands to latch on, keep holding to chew, LET GO before the ring fills and the foe swells"]

func adjust_intent(sim, b, ctrl: Dictionary, it: Dictionary) -> void:
	if ours(b) and b == sim.player:
		var held = ctrl.get("slot_held", [])
		var s := bite_slot(b)
		b.rs["hold"] = s >= 0 and held is Array and s < held.size() and bool(held[s])
		if bool(ctrl.get("act", false)):
			b.rs["shake"] = float(b.rs.get("shake", 0.0)) + (0.0 if sim.tuning.get_i("latch.shake_hold") == 1 else 1.0)
		b.rs["shake_down"] = bool(ctrl.get("down", false))
	if is_latched(b):
		var foe = sim.blob_by_id(int(b.rs.latch))
		it.move = Vector2.ZERO
		it.fire = -1
		it.fire_move = ""
		it.dash = Vector2.ZERO
		it.move_k = 0.0
		if foe != null:
			var to: Vector2 = foe.pos - b.pos
			it.face = atan2(to.x, to.y)
	elif float(b.rs.get("burst_t", 0.0)) > 0.0:
		it.move_k = float(it.move_k) * sim.tuning.get_f("latch.burst_k")
	if b.team == "foe" and b.alive:
		var sl := slow_of(sim, b)
		if sl > 0.0:
			var mk: float = (1.0 - sl) * (1.0 + float(b.rs.get("thrash", 0.0)) * sim.tuning.get_f("latch.thrash_speed"))
			it.move_k = float(it.move_k) * mk
			if sl >= 0.999:
				it.move = Vector2.ZERO

func can_start(_sim, b, _move_id: String) -> String:
	return "latched: let go of the bite key first" if ours(b) and is_latched(b) else ""

func damage_k(sim, att, d, _m: Dictionary) -> float:
	if att.team == "foe" and int(d.rs.get("latch", -1)) == att.id:
		return sim.tuning.get_f("latch.foe_dmg_k")
	return 1.0

func on_hit(sim, att, d, dmg: float, m: Dictionary) -> void:
	if dmg <= 0.0 or str(m.id) != "bite" or not ours(att) or d.team != "foe" or not d.alive or d.wild or is_latched(att):
		return
	var yes: bool = bool(att.rs.get("hold", false)) if att == sim.player else (att.team == "friend" and sim.tuning.get_i("latch.friends") == 1)
	if not yes:
		return
	att.rs["latch"] = d.id
	att.rs["latch_ang"] = Shapes.angle_diff(d.yaw, atan2(att.pos.x - d.pos.x, att.pos.y - d.pos.y))
	att.rs["latch_t"] = 0.0
	att.rs["shake"] = 0.0
	sim.cancel_move(att)
	att.vel = Vector2.ZERO
	if att == sim.player:
		latches += 1
	sim.hit_tags.append("latched")

func _unlatch(sim, b, burst: bool) -> void:
	b.rs["latch"] = -1
	b.rs["burst_t"] = sim.tuning.get_f("latch.burst_s") if burst else 0.0

func _hurt(sim, foe, b, dmg: float, effect: String) -> void:
	b.hp -= dmg
	b.hits_taken += 1
	b.last_hit_age = 0.0
	b.flash = sim.tuning.get_f("global.flash_s")
	sim.events.append({"type": "hit", "att": foe.id, "def": b.id, "dmg": dmg, "effect": effect, "move": "throw", "pos": b.pos, "t": sim.time})
	sim.stats.on_hit(sim, foe, b, dmg, effect)
	if b.hp <= 0.0 and b.alive:
		sim._die(b, foe.id)

func step(sim, dt: float) -> void:
	for b in sim.blobs:
		b.rs["burst_t"] = maxf(0.0, float(b.rs.get("burst_t", 0.0)) - dt)
	# the latched biters
	for b in sim.blobs:
		if not is_latched(b):
			continue
		var foe = sim.blob_by_id(int(b.rs.latch))
		if foe == null or not foe.alive:
			_unlatch(sim, b, true)
			continue
		b.rs["latch_t"] = float(b.rs.get("latch_t", 0.0)) + dt
		var held := true
		if b == sim.player:
			held = bool(b.rs.get("hold", false))
		elif b.team == "friend":
			held = float(foe.rs.get("thrash", 0.0)) < sim.tuning.get_f("latch.friend_release") and float(b.rs.latch_t) < sim.tuning.get_f("latch.friend_s")
		if not held:
			if b == sim.player:
				safe_drops += 1
			_unlatch(sim, b, true)
			continue
		var dmg: float = sim.tuning.get_f("latch.dps") * dt
		foe.hp -= dmg
		b.dmg_dealt += dmg
		if b == sim.player:
			latch_s += dt
			latch_dmg += dmg
			sim.stats.dmg_given += dmg
		if foe.hp <= 0.0 and foe.alive:
			sim._die(foe, b.id)
			_unlatch(sim, b, false)
			continue
		var pos: Vector2 = foe.pos + Shapes.dir_of(foe.yaw + float(b.rs.latch_ang)) * (foe.r + b.r * 0.45)
		b.pos = pos
		b.vel = Vector2.ZERO
		b.yaw = Shapes.yaw_of(foe.pos - pos)
	# the foes: thrash, telegraph, throw, shake
	for foe in sim.blobs:
		if foe.team != "foe" or not foe.alive:
			continue
		var on := biters_on(sim, foe)
		if on.is_empty():
			foe.rs["thrash"] = maxf(0.0, float(foe.rs.get("thrash", 0.0)) - dt * 0.5)
			foe.rs["throw_t"] = -1.0
			continue
		if pinned(sim, foe):
			pinned_s += dt
		var th := float(foe.rs.get("thrash", 0.0))
		var tt := float(foe.rs.get("throw_t", -1.0))
		if tt >= 0.0:
			tt -= dt
			if tt <= 0.0:
				_throw(sim, foe, on)
				th = 0.0
				tt = -1.0
		else:
			th += sim.tuning.get_f("latch.thrash_s") * (foe.r / 0.6) * dt
			if th >= 1.0:
				th = 1.0
				tt = sim.tuning.get_f("latch.telegraph_s")
		foe.rs["thrash"] = th
		foe.rs["throw_t"] = tt
		_shake_check(sim, foe, on, dt)

func _throw(sim, foe, on: Array) -> void:
	for b in on:
		var away: Vector2 = b.pos - foe.pos
		away = away.normalized() if away.length() > 0.01 else foe.fwd()
		_unlatch(sim, b, false)
		b.stun = maxf(b.stun, sim.tuning.get_f("latch.stun_s"))
		b.kb = away * (sim.tuning.get_f("latch.fling_m") / 0.25)
		b.kb_t = 0.25
		if b == sim.player:
			throws += 1
		_hurt(sim, foe, b, sim.tuning.get_f("latch.fling_dmg"), "fling")

func _shake_check(sim, foe, on: Array, dt: float) -> void:
	var p = sim.player
	if foe.size != "small" or p == null or not on.has(p):
		return
	var s := float(p.rs.get("shake", 0.0))
	if sim.tuning.get_i("latch.shake_hold") == 1:
		if bool(p.rs.get("shake_down", false)):
			s += sim.tuning.get_f("latch.shake_n") / maxf(sim.tuning.get_f("latch.shake_hold_s"), 0.1) * dt
	s = maxf(0.0, s - 1.0 * dt)
	p.rs["shake"] = s
	if s >= sim.tuning.get_f("latch.shake_n"):
		foe.hp -= sim.tuning.get_f("latch.finish_dmg")
		foe.down = maxf(foe.down, 1.2)
		finishers += 1
		sim.stats.dmg_given += sim.tuning.get_f("latch.finish_dmg")
		sim.events.append({"type": "hit", "att": p.id, "def": foe.id, "dmg": sim.tuning.get_f("latch.finish_dmg"), "effect": "finisher", "move": "shake", "pos": foe.pos, "t": sim.time})
		for b in on:
			_unlatch(sim, b, true)
		if foe.hp <= 0.0:
			sim._die(foe, p.id)

func tag(sim, b) -> String:
	if is_latched(b):
		return "  LATCHED"
	if b.team == "foe" and b.alive:
		if pinned(sim, b):
			return "  PINNED"
		if float(b.rs.get("throw_t", -1.0)) >= 0.0:
			return "  THROW!"
	return ""

func body(sim, b) -> Dictionary:
	if is_latched(b):
		return {"scale": 0.8}
	if b.team == "foe" and b.alive:
		var th := float(b.rs.get("thrash", 0.0))
		var tt := float(b.rs.get("throw_t", -1.0))
		var out := {}
		if th > 0.0:
			out["shake"] = 0.05 + 0.2 * th
		if tt >= 0.0:
			out["scale"] = 1.0 + 0.5 * (1.0 - tt / maxf(sim.tuning.get_f("latch.telegraph_s"), 0.05))
			out["emit"] = Color(0.5, 0.05, 0.0)
		return out
	return {}

func draw(view, sim) -> void:
	for foe in sim.blobs:
		if foe.team != "foe" or not foe.alive:
			continue
		var on := biters_on(sim, foe)
		if on.is_empty():
			continue
		var th := float(foe.rs.get("thrash", 0.0))
		var tt := float(foe.rs.get("throw_t", -1.0))
		view._ring(foe.pos, foe.r + 0.55, Color(1, 1, 1, 0.25), 0.09)
		ring_arc(view, foe.pos, foe.r + 0.55, th, Color(1.0, 0.85 - 0.6 * th, 0.15, 0.97), 0.2)
		if tt >= 0.0:
			view._ring(foe.pos, foe.r + 1.0 + 0.5 * (1.0 - tt / maxf(sim.tuning.get_f("latch.telegraph_s"), 0.05)), Color(1.0, 0.1, 0.05, 0.95), 0.2)
		for b in on:
			line(view, b.pos, foe.pos, Color(0.2, 0.95, 1.0, 0.95), 0.2)
