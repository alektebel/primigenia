extends "res://lab/blobs/core/style_base.gd"
## pointer: the mouse fights. Left click a foe = target it (ring), the blob runs to it and bites on its own rhythm. Left click the ground = a second attack
## aimed at that point (lunge / spit / leap, key F switches). Right click = move there (no attack, drops the target). WASD still moves by hand.
## Live toggles: 7 cursor aims the blob, 8 hold to charge / release to strike, 9 drag across foes = claw swipe.
## Controls it reads (besides the keys): cursor (ground point under the mouse), lmb_down / lmb_up {pos, pick}, click {pos, pick} (down and up this tick), move_to, pick (blob id).
## All state of your blob lives in b.rs["pt"]. Everything here is function first: lines, rings and marks on the ground, no animation.

const Arena := preload("res://lab/blobs/core/arena_def.gd")
const U := preload("res://lab/blobs/core/brain_util.gd")
const VARIANTS := ["lunge", "spit", "leap"]

func title() -> String:
	return "pointer: left click moves or attacks the foe you click, right click dashes"

func help() -> Array:
	return ["Left click: move, or attack the foe you click. Right click: dash (hold right to charge it).",
			"Hold left over a foe: heavy bite. Hold left on the ground: follow the cursor. Middle drag: camera. WASD still moves by hand. F: right click = dash / spit / leap",
			"L: old layout (left click a foe = attack, left click the ground = lunge, right click = move)   7 cursor aims  8 charge  9 swipe (live toggles)   . impact on / off"]

## 1 = the new layout (left click moves or attacks, right click dashes; the escape rules of the move-dash brief are on), 0 = the old one (exactly as before the brief).
func layout(sim) -> int:
	return sim.tuning.get_i("pointer.layout")

func _l1(sim) -> bool:
	return sim.tuning.get_i("pointer.layout") == 1

func allows(move_id: String) -> bool:
	return move_id != "dodge"

func right_click_moves() -> bool:
	return true

func reset(_sim, b) -> void:
	super.reset(_sim, b)
	b.rs.erase("pt")

## What the marks and the fight card record about this style's live switches.
func card_extra(sim) -> Dictionary:
	var out := {"ground_move": variant(sim), "aim_cursor": sim.tuning.get_i("pointer.aim_cursor"), "charge": sim.tuning.get_i("pointer.charge_on"), "swipe": sim.tuning.get_i("pointer.swipe_on"), "layout": layout(sim)}
	if _l1(sim):
		var st := _st(sim.player)
		out["escapes"] = int(st.esc.n)
		out["dash_used"] = int(st.dash_used)
	return out

func variant(sim) -> String:
	return VARIANTS[clampi(sim.tuning.get_i("pointer.ground_move"), 0, 2)]

func status(sim) -> String:
	var p = sim.player
	var st := _st(p)
	var cd := maxf(float(st.cd), 0.0)
	if _l1(sim):
		return "layout 1 (L)   left click: move / attack   right click: %s   dash charges %d / %d   cursor aim %s  charge %s  swipe %s" % [variant(sim), int(st.charges), sim.tuning.get_i("pointer.dash_charges"), _onoff(sim, "aim_cursor"), _onoff(sim, "charge_on"), _onoff(sim, "swipe_on")]
	return "layout 0 (L)   ground click: %s (%s)   cursor aim %s  charge %s  swipe %s" % [variant(sim), "ready" if cd <= 0.0 else "%.1f s" % cd, _onoff(sim, "aim_cursor"), _onoff(sim, "charge_on"), _onoff(sim, "swipe_on")]

func _onoff(sim, k: String) -> String:
	return "ON" if sim.tuning.get_i("pointer." + k) == 1 else "off"

func _st(b) -> Dictionary:
	if not b.rs.has("pt"):
		b.rs["pt"] = {"act": null, "cd": 0.0, "cd_max": 1.0, "last_bite": -9.0, "dest": null, "press": null, "heavy": 0.0, "fx": [], "cursor": null, "swipe_cd": 0.0,
				"run": false, "hold": false, "rpress": null, "charges": 2, "refill": 0.0, "dash_used": 0, "esc": {"in": false, "out_t": 0.0, "n": 0}, "charges_init": false}
	return b.rs["pt"]

func camera(sim, b) -> Dictionary:
	var tg = sim.blob_by_id(b.target)
	if tg != null and tg.alive:
		return {"fighting": true, "enemy": tg.pos}
	return {"fighting": false, "enemy": null}

## The heavy bite: the next bite after a charged click does more damage and recovers longer.
func adjust_move(sim, snap: Dictionary, b) -> void:
	if b != sim.player or str(snap.id) != "bite":
		return
	var st := _st(b)
	var f: float = st.heavy
	if f > 0.0:
		snap.damage *= lerpf(1.0, sim.tuning.get_f("pointer.charge_dmg_k"), f)
		snap.rec_s *= lerpf(1.0, sim.tuning.get_f("pointer.charge_rec_k"), f)
		snap["heavy"] = f
		st.heavy = 0.0

# ---- picking ----------------------------------------------------------------------------------------------------------------

func _foe_at(sim, b, pos: Vector2):
	var best = null
	var bd: float = sim.tuning.get_f("pointer.pick_m")
	for e in sim.enemies_of(b):
		if e.passive or sim.hidden(e):
			continue
		var dd: float = (e.pos - pos).length() - e.r
		if dd < bd:
			bd = dd
			best = e
	return best

func _valid_foe(sim, b, id: int):
	var e = sim.blob_by_id(id)
	if e != null and e.alive and e.is_enemy_of(b) and not sim.hidden(e):
		return e
	return null

## The move row of an action of ours (a copy of the bite's numbers with ours on top).
func _mv(sim, id: String, dmg: float) -> Dictionary:
	var m: Dictionary = sim._snapshot(sim.tuning.move("bite"))
	m["id"] = id
	m["damage"] = dmg
	m["status"] = "none"
	m["status_ticks"] = 0
	m["flags"] = []
	return m

## Impact pass: a ground click starts (the view hears the whoosh); a lunge or leap remembers the foes whose wedge it leaves (the opening reward).
func _impact_start(sim, b, id: String, out := true) -> void:
	if not sim.impact.on():
		return
	sim.events.append({"type": "swing", "id": b.id, "move": id, "foe": false, "windup_s": 0.0, "t": sim.time})
	if out:
		sim.impact.on_lunge_out(b)

## Impact pass (brief B8): the auto-bite is a small lunge. The body hops `impact.hop_m` toward the target while the bite winds up (it arrives as the bite lands), stays
## through the active frames and eases back out to where it stood (reach distance) during recovery. The offset is applied as a delta, so the foe moving does not break it.
func _hop(sim, b, st: Dictionary, tg) -> void:
	var h = st.get("hop", null)
	if b.move != "bite" or not b.alive:
		if h != null:
			st.erase("hop")
			b.lift = 0.0
		return
	var m: Dictionary = b.mv
	if h == null:
		if b.phase != 1 or tg == null:                    # only at the start of a bite
			return
		var dv: Vector2 = tg.pos - b.pos
		var dist := clampf(minf(sim.impact.f("hop_m"), sim.gap(b, tg) - 0.15), 0.0, 3.0)
		h = {"dir": dv.normalized() if dv.length() > 0.01 else b.fwd(), "dist": dist, "off": 0.0}
		st.hop = h
	var want := 0.0
	var prog := 0.0
	match b.phase:
		1:
			prog = clampf(b.t / maxf(float(m.windup_s), 0.01), 0.0, 1.0)
			want = float(h.dist) * (1.0 - pow(1.0 - prog, 2.0))
			b.lift = 0.22 * sin(PI * 0.5 * prog)
		2:
			want = float(h.dist)
			b.lift = 0.22
		_:
			prog = clampf(b.t / maxf(float(m.rec_s), 0.01), 0.0, 1.0)
			want = float(h.dist) * pow(1.0 - prog, 2.0)
			b.lift = 0.22 * (1.0 - prog)
	b.pos += (h.dir as Vector2) * (want - float(h.off))
	h.off = want

func _fx(sim, st: Dictionary, kind: String, a: Vector2, c: Vector2, r := 0.0, pts: PackedVector2Array = PackedVector2Array()) -> void:
	st.fx.append({"kind": kind, "a": a, "b": c, "r": r, "pts": pts, "t": sim.time})

# ---- the clicks ----------------------------------------------------------------------------------------------------------------

func _down(sim, b, st: Dictionary, pos: Vector2, pick: int) -> void:
	var foe = null if pick == -2 else (_valid_foe(sim, b, pick) if pick > 0 else _foe_at(sim, b, pos))      # pick -2: a click that is the ground whatever stands there (bots)
	var path: Array = [pos]
	if foe != null:
		b.target = foe.id
		st.dest = null
		st.hold = false
		st.run = true                                      # layout 1: clicking the foe (again) sends the blob at it
		st.press = {"t0": sim.time, "foe": foe.id, "pos": pos, "path": path}
		return
	if _l1(sim):                                           # layout 1: the ground click is a move (the target stays, the run to it stops); holding follows the cursor
		st.dest = pos
		st.hold = true
		st.run = false
		st.press = null
		_fx(sim, st, "dest", b.pos, pos, 0.4)
		return
	if sim.tuning.get_i("pointer.charge_on") == 0 and sim.tuning.get_i("pointer.swipe_on") == 0:
		_ground(sim, b, st, pos, 0.0)                      # nothing to wait for: the click acts at once
		st.press = null
		return
	st.press = {"t0": sim.time, "foe": -1, "pos": pos, "path": path}

func _charge_frac(sim, held: float) -> float:
	if sim.tuning.get_i("pointer.charge_on") == 0 or held < sim.tuning.get_f("pointer.charge_tap_s"):
		return 0.0
	return clampf(held / maxf(sim.tuning.get_f("pointer.charge_max_s"), 0.05), 0.0, 1.0)

func _up(sim, b, st: Dictionary, pos: Vector2) -> void:
	st.hold = false
	var p = st.press
	if p == null:
		return
	st.press = null
	var held: float = sim.time - float(p.t0)
	var frac := _charge_frac(sim, held)
	if int(p.foe) >= 0:
		if frac > 0.0:
			st.heavy = frac                                # the next bite is the heavy one (it waits for reach and the cooldown)
			st.last_bite = -9.0
		return
	(p.path as Array).append(pos)
	if sim.tuning.get_i("pointer.swipe_on") == 1 and held <= sim.tuning.get_f("pointer.swipe_s") and float(st.swipe_cd) <= 0.0 and b.controllable() and st.act == null:
		if _swipe(sim, b, st, p.path):
			return
	_ground(sim, b, st, pos, frac)

## Layout 1, right button down: with charge on the press waits for the release (the ring grows), without it the dash goes at once.
func _rdown(sim, b, st: Dictionary, pos: Vector2) -> void:
	if sim.tuning.get_i("pointer.charge_on") == 0:
		_ground(sim, b, st, pos, 0.0)
		st.rpress = null
		return
	st.rpress = {"t0": sim.time, "pos": pos}

func _rup(sim, b, st: Dictionary, pos: Vector2) -> void:
	var p = st.rpress
	if p == null:
		return
	st.rpress = null
	_ground(sim, b, st, pos, _charge_frac(sim, sim.time - float(p.t0)))

## A stroke over the ground that crosses foes inside the blob's reach: a wide claw swipe, hits every foe it crosses. False: no foe crossed, a ground click.
func _swipe(sim, b, st: Dictionary, path: Array) -> bool:
	var pad: float = sim.tuning.get_f("pointer.swipe_pad")
	var reach: float = sim.tuning.get_f("pointer.swipe_reach")
	var hit: Array = []
	for e in sim.enemies_of(b):
		if e.under or e.passive:
			continue
		var crossed := false
		for i in range(path.size() - 1):
			if Shapes.seg_dist(e.pos, path[i], path[i + 1]) < e.r + pad:
				crossed = true
				break
		if crossed and sim.cs(b, e) <= reach:
			hit.append(e)
	if hit.is_empty():
		return false
	var mid := Vector2.ZERO
	for e in hit:
		mid += e.pos
	mid /= float(hit.size())
	if mid.distance_to(b.pos) > 0.05:
		b.yaw = Shapes.yaw_of((mid - b.pos).normalized())
	sim.cancel_move(b)
	b.pending = {}
	var mv := _mv(sim, "swipe", sim.tuning.get_f("pointer.swipe_dmg"))
	for e in hit:
		sim.resolve_hit(b, e, mv, 1.0, false)
	st.swipe_cd = sim.tuning.get_f("pointer.swipe_cd")
	st.act = {"kind": "swipe", "left": 0.2}
	_fx(sim, st, "swipe", b.pos, mid, 0.0, PackedVector2Array(path))
	return true

## The length / range multiplier and the damage multiplier of a ground click charged to `frac`.
func _ground_k(sim, frac: float) -> Array:
	return [lerpf(1.0, sim.tuning.get_f("pointer.charge_lunge_len_k"), frac), lerpf(1.0, sim.tuning.get_f("pointer.charge_lunge_dmg_k"), frac)]

func _ground(sim, b, st: Dictionary, pos: Vector2, frac: float) -> void:
	if not b.controllable():
		return
	if st.act != null:
		return
	var l1 := _l1(sim)
	if l1:
		if int(st.charges) <= 0:
			b.say("dash: %.1f s" % float(st.refill))
			return
	elif float(st.cd) > 0.0:
		b.say("%s: %.1f s" % [variant(sim), st.cd])
		return
	var k := _ground_k(sim, frac)
	var d: Vector2 = pos - b.pos
	var dist := d.length()
	var u: Vector2 = d / dist if dist > 0.05 else b.fwd()
	sim.cancel_move(b)
	b.pending = {}
	b.yaw = Shapes.yaw_of(u)
	st.dest = null
	var v := variant(sim)
	match v:
		"lunge":
			var len: float = sim.tuning.get_f("pointer.lunge_len") * k[0]
			st.act = {"kind": "lunge", "dir": u, "left": len, "speed": sim.tuning.get_f("pointer.lunge_speed"), "hit": {}, "mv": _mv(sim, "lunge", sim.tuning.get_f("pointer.lunge_dmg") * k[1])}
			st.cd = sim.impact.f("lunge_cd") if sim.impact.on() else sim.tuning.get_f("pointer.lunge_cd")          # impact on: 1.6 s (brief B12)
			b.rs["ghost"] = true
			_fx(sim, st, "lunge", b.pos, b.pos + u * minf(len, 99.0), 0.4)
			_impact_start(sim, b, "lunge")
		"spit":
			var rng := minf(sim.tuning.get_f("pointer.spit_range") * k[0], maxf(dist, 1.0))
			var mv := _mv(sim, "spit", sim.tuning.get_f("pointer.spit_dmg") * k[1])
			sim.projs.append({"pos": b.pos + u * (b.r + 0.1), "dir": u, "speed": sim.tuning.get_f("pointer.spit_speed"), "left": maxf(rng - b.r - 0.1, 0.3), "owner": b.id, "mv": mv, "dmg_k": 1.0,
					"y": b.height() * 0.45, "vy": 0.0, "age": 0.0})
			st.act = {"kind": "spit", "left": sim.tuning.get_f("pointer.spit_busy_s")}
			st.cd = sim.tuning.get_f("pointer.spit_cd")
			_fx(sim, st, "spit", b.pos, b.pos + u * rng, 0.3)
			_impact_start(sim, b, "spit", false)
		_:
			var to: Vector2 = b.pos + u * minf(dist, sim.tuning.get_f("pointer.leap_range") * k[0])
			var dur := maxf(sim.tuning.get_f("pointer.leap_s"), 0.05)
			st.act = {"kind": "leap", "from": b.pos, "to": to, "t": 0.0, "dur": dur, "mv": _mv(sim, "leap", sim.tuning.get_f("pointer.leap_dmg") * k[1])}
			st.cd = sim.tuning.get_f("pointer.leap_cd")
			b.rs["ghost"] = true
			_fx(sim, st, "leap", b.pos, to, sim.tuning.get_f("pointer.leap_radius"))
			_impact_start(sim, b, "leap")
	st.cd_max = maxf(float(st.cd), 0.01)
	if l1:                                                 # layout 1: one of the dash charges pays for it (they refill one at a time), the start cannot be hit
		st.cd = 0.0
		st.charges = int(st.charges) - 1
		if float(st.refill) <= 0.0:
			st.refill = sim.tuning.get_f("pointer.dash_refill_s")
		st.dash_used = int(st.dash_used) + 1
		b.invuln = maxf(b.invuln, sim.tuning.get_f("pointer.dash_invuln_s"))

# ---- the actions (the blob is moved here, the sim's own movement is told to stand) ------------------------------------------------

func _act_step(sim, b, st: Dictionary, dt: float) -> void:
	var a: Dictionary = st.act
	match str(a.kind):
		"lunge":
			var step_len := minf(float(a.speed) * dt, float(a.left))
			var from: Vector2 = b.pos
			var np: Vector2 = from + (a.dir as Vector2) * step_len
			for r in Arena.rocks():
				if np.distance_to(r.pos) < r.r + b.r:
					a.left = 0.0                           # a rock stops the run
					step_len = 0.0
					np = from
					break
			b.pos = np
			a.left = float(a.left) - step_len
			var cg: float = sim.tuning.get_f("global.contact_gap")
			for e in sim.enemies_of(b):
				if a.hit.has(e.id) or e.under or e.passive:
					continue
				if Shapes.seg_dist(e.pos, from, np) < e.r + b.r + cg:
					a.hit[e.id] = true
					sim.resolve_hit(b, e, a.mv, 1.0, false)
			if float(a.left) <= 0.001:
				st.act = null
				b.rs["ghost"] = false
		"leap":
			a.t = float(a.t) + dt
			var k := clampf(float(a.t) / float(a.dur), 0.0, 1.0)
			b.pos = (a.from as Vector2).lerp(a.to, k)
			b.lift = sin(PI * k) * 1.4
			if k >= 1.0:
				b.lift = 0.0
				var rad: float = sim.tuning.get_f("pointer.leap_radius")
				for e in sim.enemies_of(b):
					if e.under or e.passive:
						continue
					if e.pos.distance_to(b.pos) - e.r <= rad:
						sim.resolve_hit(b, e, a.mv, 1.0, false)
				st.act = null
				b.rs["ghost"] = false
		_:
			a.left = float(a.left) - dt
			if float(a.left) <= 0.0:
				st.act = null

# ---- the intent --------------------------------------------------------------------------------------------------------------------

func intent(sim, b, ctrl: Dictionary) -> Dictionary:
	if b != sim.player or b.brain != null:
		return free_intent(sim, b, ctrl)
	var st := _st(b)
	var dt: float = sim.dt
	var l1 := _l1(sim)
	var was_cd: float = st.cd
	st.cd = maxf(float(st.cd) - dt, 0.0)
	if was_cd > 0.0 and float(st.cd) <= 0.0:
		st["ready_at"] = sim.time                        # the cooldown ring flashes once (impact on)
	if l1:
		_charges(sim, st, dt)
	st.swipe_cd = maxf(float(st.swipe_cd) - dt, 0.0)
	st.fx = (st.fx as Array).filter(func(f): return sim.time - float(f.t) < sim.tuning.get_f("pointer.fx_s"))
	var cur = ctrl.get("cursor", null)
	st.cursor = cur
	var it := blank(sim, ctrl)
	it.queue_s = 0.0
	if not b.alive:
		return it
	# ---- clicks of this tick
	var m: Vector2 = ctrl.get("move", Vector2.ZERO)
	var manual: bool = m.length() > 0.2
	var pk := int(ctrl.get("pick", -1))
	if pk > 0 and _valid_foe(sim, b, pk) != null and b.target != pk:
		b.target = pk
		st.dest = null
		st.run = true
	var mt = ctrl.get("move_to", null)
	if mt != null:
		st.dest = mt
		b.target = -1
		st.press = null
		_fx(sim, st, "dest", b.pos, mt, 0.4)
	if st.press != null and cur != null and (st.press.path as Array).size() < 400:
		var path: Array = st.press.path
		if path[path.size() - 1].distance_to(cur) > 0.05:
			path.append(cur)
	var dn = ctrl.get("lmb_down", null)
	var up = ctrl.get("lmb_up", null)
	var cl = ctrl.get("click", null)
	if cl != null:
		dn = cl
		up = cl
	if dn != null:
		_down(sim, b, st, dn.pos, int(dn.get("pick", -1)))
	if up != null:
		_up(sim, b, st, up.pos)
	if l1:
		var rd = ctrl.get("rmb_down", null)
		var ru = ctrl.get("rmb_up", null)
		var rc = ctrl.get("rclick", null)
		if rc != null:
			rd = rc
			ru = rc
		if rd != null:
			_rdown(sim, b, st, rd.pos)
		if ru != null:
			_rup(sim, b, st, ru.pos if ru.get("pos", null) != null else (cur if cur != null else b.pos + b.fwd()))
		if bool(st.hold) and cur != null:
			st.dest = cur                                    # holding the left button: the blob follows the cursor
	if l1:
		_track_escape(sim, b, st, dt)
	# ---- an action in progress owns the body
	if st.act != null:
		it.move = Vector2.ZERO
		it.move_k = 0.0
		_act_step(sim, b, st, dt)
		return it
	var tg = _valid_foe(sim, b, b.target)
	if tg == null:
		b.target = -1
	if sim.impact.on():
		_hop(sim, b, st, tg)
	elif st.has("hop"):
		st.erase("hop")
	var press_charge: bool = st.press != null and sim.tuning.get_i("pointer.charge_on") == 1 and sim.time - float(st.press.t0) >= sim.tuning.get_f("pointer.charge_tap_s")
	var rpress_charge: bool = l1 and st.rpress != null and sim.time - float(st.rpress.t0) >= sim.tuning.get_f("pointer.charge_tap_s")
	var charging: bool = press_charge or rpress_charge
	it.move_k = phase_k(sim, b, 0.5, 0.0, 0.4)
	if charging:
		it.move_k *= sim.tuning.get_f("pointer.charge_move_k")
	var aim_on: bool = sim.tuning.get_i("pointer.aim_cursor") == 1 and cur != null
	if manual:
		st.dest = null
		st.hold = false
	var use_dest: bool = st.dest != null and not manual and (l1 or tg == null)         # layout 1: moving by click beats the run to the target (the target stays)
	if use_dest:
		var d2: Vector2 = (st.dest as Vector2) - b.pos
		var spd: float = b.vel.length()
		var stop_d: float = spd * spd / (2.0 * maxf(sim.tuning.get_f("global.brake"), 1.0))      # brake early: the blob would slide past the point
		if d2.length() <= maxf(stop_d, 0.35):
			it.move = Vector2.ZERO
			it.face = null
			if spd < 0.4 or d2.length() < 0.35 and spd < 1.5:
				st.dest = null
		else:
			it.move = U.steer_around_rocks(b.pos, d2.normalized())
			var cg: int = sim.bonding.click_gait(b, d2.length())            # the gift bond: a walk inside the creature's zone for a short click, a run for a long one
			it.gait = cg if cg >= 0 else (2 if l1 else 1)
			it.face = null
			if l1 and not charging:
				it.move_k *= _escape_k(sim, b)
	elif tg != null:
		var d: Vector2 = tg.pos - b.pos
		var u: Vector2 = d.normalized() if d.length() > 0.001 else b.fwd()
		it.face = atan2(u.x, u.y)
		it.turn_rate = 6.0
		var reach: float = sim.reach_of("bite")
		var g: float = sim.cs(b, tg)
		var may_run: bool = (not l1) or bool(st.run)
		if not manual and may_run:
			if g > reach * sim.tuning.get_f("pointer.close_k"):
				it.move = U.steer_around_rocks(b.pos, u)
				it.gait = 1
			else:
				it.move = Vector2.ZERO
		var holding_foe: bool = st.press != null and int(st.press.foe) >= 0 and sim.tuning.get_i("pointer.charge_on") == 1
		var heavy: bool = float(st.heavy) > 0.0
		var due: bool = heavy or sim.time - float(st.last_bite) >= sim.tuning.get_f("pointer.bite_s")
		var may_bite: bool = (not l1) or bool(st.run) or sim.tuning.get_i("pointer.resume_bite") == 1      # layout 1: after a move the bites resume when it is in reach (resume_bite 1) or when the foe is clicked again
		if may_bite and not holding_foe and due and b.move == "" and g <= reach and absf(Shapes.angle_diff(b.yaw, it.face)) < 0.35 and sim.can_start(b, "bite") == "":
			it.fire_move = "bite"
			st.last_bite = sim.time
	elif aim_on:
		var dc: Vector2 = cur - b.pos
		if dc.length() > 0.3:
			it.face = atan2(dc.x, dc.y)
			it.turn_rate = 8.0
	if tg == null and st.dest == null and aim_on and manual:
		var dc2: Vector2 = cur - b.pos
		if dc2.length() > 0.3:
			it.face = atan2(dc2.x, dc2.y)
	return it

## Layout 1: the dash charges refill one at a time.
func _charges(sim, st: Dictionary, dt: float) -> void:
	var mx: int = sim.tuning.get_i("pointer.dash_charges")
	if not bool(st.charges_init):
		st.charges_init = true
		st.charges = mx
		st.refill = 0.0
	if int(st.charges) > mx:
		st.charges = mx
	if int(st.charges) < mx:
		st.refill = float(st.refill) - dt
		if float(st.refill) <= 0.0:
			st.charges = int(st.charges) + 1
			st["ready_at"] = sim.time
			st.refill = sim.tuning.get_f("pointer.dash_refill_s") if int(st.charges) < mx else 0.0
	else:
		st.refill = 0.0

## The move multiplier of a click-move: out of every foe's combat reach the blob is a bit faster than the foes' chase (pointer.escape_k x the sprint, the foes' top speed).
func _escape_k(sim, b) -> float:
	var k: float = sim.tuning.get_f("pointer.escape_k")
	if k == 1.0:
		return 1.0
	var lim: float = sim.tuning.get_f("pointer.escape_reach_m")
	for e in sim.enemies_of(b):
		if e.passive or sim.hidden(e):
			continue
		if sim.cs(e, b) <= lim:
			return 1.0
	return k

## `escapes` on the card: the blob was inside some foe's reach and then outside all of them for pointer.escape_s.
func _track_escape(sim, b, st: Dictionary, dt: float) -> void:
	var inside := false
	for e in sim.enemies_of(b):
		if e.passive or sim.hidden(e) or not b.alive:
			continue
		if sim.cs(e, b) <= U.basic_reach(sim, e) + 0.4:
			inside = true
			break
	var es: Dictionary = st.esc
	if inside:
		es["in"] = true
		es.out_t = 0.0
	elif bool(es["in"]):
		es.out_t = float(es.out_t) + dt
		if float(es.out_t) >= sim.tuning.get_f("pointer.escape_s"):
			es.n = int(es.n) + 1
			es["in"] = false
			es.out_t = 0.0

# ---- what is drawn (view3d calls this inside its ground shapes) ------------------------------------------------------------

func draw(view, sim) -> void:
	var b = sim.player
	if b == null or not b.alive:
		return
	var st := _st(b)
	var l1 := _l1(sim)
	var imp: bool = sim.impact.on()
	if l1:
		_pips(view, sim, b, st)
	else:
		var cd_frac := 1.0 - clampf(float(st.cd) / maxf(float(st.cd_max), 0.01), 0.0, 1.0)
		var col := Color(0.4, 1.0, 0.5, 0.9) if float(st.cd) <= 0.0 else Color(0.9, 0.5, 0.3, 0.9)
		_arc(view, b.pos, b.r + 0.75, cd_frac, col, 0.14 if imp else 0.07)       # the cooldown ring of the ground click, by the blob (impact on: thicker, and it flashes when it is full)
	if imp and st.has("ready_at"):
		var ra: float = (sim.time - float(st.ready_at)) / 0.3
		if ra >= 0.0 and ra < 1.0:
			view._ring(b.pos, b.r + 0.75 + 0.5 * (1.0 - pow(1.0 - ra, 2.0)), Color(0.5, 1.0, 0.6, 1.0 - ra), 0.12)
	var frac := 0.0
	var press = st.rpress if (l1 and st.rpress != null) else st.press
	if press != null and sim.tuning.get_i("pointer.charge_on") == 1:
		frac = _charge_frac(sim, sim.time - float(press.t0))
		var held: float = sim.time - float(press.t0)
		if held >= sim.tuning.get_f("pointer.charge_tap_s"):
			view._ring(b.pos, b.r + 0.2 + 0.7 * frac, Color(1.0, 0.6, 0.15, 0.95), 0.1)             # the charge ring grows
	if l1 and b.invuln > 0.0:
		view._ring(b.pos, b.r + 0.12, Color(1, 1, 1, 0.9), 0.07)                                   # the start of a dash cannot be hit
	var cur = st.cursor
	var rdown: bool = l1 and st.rpress != null
	if cur != null and st.act == null and (sim.tuning.get_i("pointer.aim_cursor") == 1 or l1):
		var reach: float = sim.reach_of("bite")
		var bm: Dictionary = sim.tuning.move("bite")
		if sim.tuning.get_i("pointer.aim_cursor") == 1:
			view._ribbon(Shapes.outline("cone", b.pos, b.yaw, reach, float(bm.arc), 0.6), Color(1, 1, 1, 0.22), 0.04)      # the bite arc follows the cursor
		var k := _ground_k(sim, frac)
		var v := variant(sim)
		var l: float = sim.tuning.get_f("pointer.lunge_len") * k[0]
		if v == "spit":
			l = sim.tuning.get_f("pointer.spit_range") * k[0]
		elif v == "leap":
			l = sim.tuning.get_f("pointer.leap_range") * k[0]
		var d: Vector2 = cur - b.pos
		if d.length() > 0.05:
			var cut: Vector2 = b.pos + d.normalized() * minf(d.length(), l)
			if rdown:                                                                              # the dash preview: bright while the right button is down, faint otherwise
				view._ribbon(PackedVector2Array([b.pos, cut]), Color(1.0, 0.7, 0.2, 0.95), 0.12, false, 0.03)
				view._ring(cut, 0.3, Color(1.0, 0.7, 0.2, 0.95), 0.08)
			elif sim.tuning.get_i("pointer.aim_cursor") == 1 or l1:
				view._ribbon(PackedVector2Array([b.pos, cut]), Color(1, 1, 1, 0.5 if not l1 else 0.2), 0.05, false, 0.02)
				if d.length() > l:
					view._ring(cut, 0.25, Color(1, 1, 1, 0.5 if not l1 else 0.2), 0.05)
	for fr in sim.blobs:                                       # friends: a thin line in their colour to the foe each one fights (part 3)
		if fr.team != "friend" or not fr.alive:
			continue
		var ft = sim.blob_by_id(int(fr.brain_mem.get("tgt", -1)))
		if ft != null and ft.alive and not bool(fr.brain_mem.get("resting", false)):
			view._ribbon(PackedVector2Array([fr.pos, ft.pos]), Color(fr.color(), 1.0), 0.11, false, 0.025)
			view._ring(ft.pos, ft.r + 0.25, Color(fr.color(), 0.7), 0.05)
	var life: float = sim.tuning.get_f("pointer.fx_s")
	for f in st.fx:
		var a := clampf(1.0 - (sim.time - float(f.t)) / life, 0.0, 1.0)
		match str(f.kind):
			"lunge":
				view._ribbon(PackedVector2Array([f.a, f.b]), Color(1.0, 0.9, 0.3, a), 0.14, false, 0.03)
				view._ring(f.b, 0.45, Color(1.0, 0.9, 0.3, a), 0.08)
			"spit":
				view._ribbon(PackedVector2Array([f.a, f.b]), Color(0.5, 1.0, 0.4, a), 0.08, false, 0.03)
				view._ring(f.b, 0.3, Color(0.5, 1.0, 0.4, a), 0.08)
			"leap":
				view._ribbon(PackedVector2Array([f.a, f.b]), Color(0.5, 0.8, 1.0, a), 0.08, false, 0.03)
				view._ring(f.b, float(f.r), Color(0.5, 0.8, 1.0, a), 0.1)
			"dest":
				view._ring(f.b, 0.4, Color(0.4, 0.9, 1.0, a), 0.08)
			"swipe":
				if (f.pts as PackedVector2Array).size() > 1:
					view._ribbon(f.pts, Color(1.0, 0.5, 0.9, a), 0.18, false, 0.03)

## Layout 1: the dash charges as pips by the blob (a full one is a thick ring, an empty one a thin ring that fills while it refills).
func _pips(view, sim, b, st: Dictionary) -> void:
	var mx: int = sim.tuning.get_i("pointer.dash_charges")
	var refill: float = maxf(sim.tuning.get_f("pointer.dash_refill_s"), 0.05)
	for i in mx:
		var c: Vector2 = b.pos + Vector2((float(i) - float(mx - 1) * 0.5) * 0.55, -(b.r + 0.55))
		if i < int(st.charges):
			view._ring(c, 0.11, Color(0.4, 1.0, 0.5, 0.95), 0.2)
		else:
			view._ring(c, 0.15, Color(0.9, 0.5, 0.3, 0.8), 0.04)
			if i == int(st.charges):
				_arc(view, c, 0.15, 1.0 - clampf(float(st.refill) / refill, 0.0, 1.0), Color(0.9, 0.5, 0.3, 0.95), 0.09)

static func _arc(view, c: Vector2, r: float, frac: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	var n := maxi(2, int(40.0 * clampf(frac, 0.0, 1.0)))
	for i in n + 1:
		var a := TAU * clampf(frac, 0.0, 1.0) * float(i) / float(n)
		pts.append(c + Vector2(sin(a), cos(a)) * r)
	view._ribbon(pts, col, w, false)
