extends RefCounted
## Three bots that play every experience headless: `mash` (attacks whenever it can, never defends), `careful` (steps out of what is avoidable, then attacks,
## and plays the experience's rule: run-up, latch and release, flank and call), `idle` (only moves away). They drive the player's blob through the
## same controls the keys make, so every style and rule rule applies. Used by exp_table.gd (the bot table) and the tests.

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const U := preload("res://lab/blobs/core/brain_util.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Stats := preload("res://lab/blobs/core/fight_stats.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")

static var tune := {}                  # numbers a caller sets on every fight made here (the layout 0 tests set {"pointer.layout": 0})
const DT := 1.0 / 60.0
const MAX_S := 130.0
const RUN_HP := 0.4                    # pointer_runner fights until it is under this share of its health, then runs
const RUN_SURVIVE_S := 15.0            # and must be alive this long after it began to run
const REACT_S := 0.15                  # careful sees a wind-up this late

static func make(exp_id: String, seed_value: int) -> Dictionary:
	var made := Factory.make("melee", "biter", "ground", seed_value, "bite_only", "brawler", 1)
	var sim = made.sim
	sim.seed_it(seed_value)
	sim.auto_reset = false
	Experience.apply(sim, exp_id)
	for k in tune:
		sim.tuning.set_value(k, float(tune[k]))
	for kv in OS.get_environment("EXP_TUNE").split(";", false):        # a sweep: EXP_TUNE="latch.telegraph_s=0.8;latch.dps=14"
		var parts := kv.split("=")
		if parts.size() == 2:
			sim.tuning.set_value(parts[0], float(parts[1]))
	return made

## One fight: returns the result card plus {timeout, survived_s}. `max_s` caps the fight.
static func run(exp_id: String, kind: String, seed_value: int, max_s := MAX_S) -> Dictionary:
	var made := make(exp_id, seed_value)
	var sim = made.sim
	var mem := {}
	var runner_done := false
	while sim.fight.state == "on" and sim.fight.t < max_s:
		sim.player_ctrl = ctrl(sim, kind, mem)
		sim.step(DT)
		sim.clear_events()
		if kind == "runner" and mem.has("run_t0") and sim.fight.t >= float(mem.run_t0) + RUN_SURVIVE_S and sim.player.alive:
			runner_done = true                                  # it got away and stayed alive for the 15 s: that is the test
			break
	var timeout: bool = sim.fight.state == "on" and not runner_done
	var card: Dictionary = sim.last_card if (sim.fight.state != "on") else sim.stats.finish(sim)
	card = card.duplicate(true)
	card["timeout"] = timeout
	card["survived_s"] = card.seconds if not timeout or sim.player.alive else float(sim.fight.t)
	card["hp_left"] = snappedf(sim.player.hp, 0.1)
	if kind == "runner":
		card["runner_t0"] = float(mem.get("run_t0", -1.0))          # when it began to run (under RUN_HP of its health); -1: it won before
		card["runner_ok"] = runner_done or bool(card.won)                # alive 15 s after it began to run, or the fight was won (by it or its friends) first
		card["runner_ran"] = card.runner_t0 >= 0.0
		if runner_done:
			card["timeout"] = false
	return card

static func ctrl(sim, kind: String, mem: Dictionary) -> Dictionary:
	var p = sim.player
	if not p.alive:
		return {}
	var foes: Array = []
	for e in sim.enemies_of(p):
		if not e.passive and not sim.hidden(e):
			foes.append(e)
	if foes.is_empty():
		return {}
	if sim.style != null and sim.style.id == "pointer" and kind != "idle":
		return _pointer(sim, p, foes, kind, mem)
	var tgt = _target(sim, p, foes, kind, mem)
	var d: Vector2 = tgt.pos - p.pos
	var u: Vector2 = d.normalized() if d.length() > 0.001 else p.fwd()
	var g: float = sim.cs(p, tgt)
	var c := {"move": Vector2.ZERO, "gait": 1, "face": atan2(u.x, u.y), "fire": -1, "dodge": 0, "slot_held": [false, false, false, false], "pick": tgt.id}
	match kind:
		"idle":
			c.move = _away(sim, p, foes)
			c.face = null
			if sim.style.id == "pointer":
				c.erase("pick")                                 # idle never clicks
		"mash":
			_mash(sim, p, tgt, u, g, c)
		_:
			_careful(sim, p, foes, tgt, u, g, c, mem)
	return c

static func _target(sim, p, foes: Array, kind: String, mem: Dictionary):
	if kind == "careful":
		var fl = sim.rule("flee")
		if fl != null:                                          # the hunter chases the one that runs (if it is close enough to matter)
			for e in foes:
				if fl.is_fleeing(sim, e) and p.pos.distance_to(e.pos) < 14.0:
					return e
		var t = sim.blob_by_id(int(mem.get("tgt", -1)))
		if t != null and t.alive and t in foes:
			return t
	var best = foes[0]
	for e in foes:
		if p.pos.distance_to(e.pos) < p.pos.distance_to(best.pos):
			best = e
	mem["tgt"] = best.id
	return best

## Away from the foes, curving along the walls so it is not cornered at once.
static func _away(sim, p, foes: Array) -> Vector2:
	var v := Vector2.ZERO
	for e in foes:
		var dd: Vector2 = p.pos - e.pos
		v += dd.normalized() / maxf(dd.length(), 1.0)
	v = v.normalized() if v.length() > 0.001 else p.fwd()
	var edge := maxf(absf(p.pos.x), absf(p.pos.y))
	var wall := clampf((edge - (Arena.HALF - 7.0)) / 6.0, 0.0, 1.0)
	var inward: Vector2 = -p.pos.normalized() if p.pos.length() > 0.5 else Vector2.ZERO
	var side := Vector2(v.y, -v.x)
	if side.dot(inward) < 0.0:
		side = -side
	return U.steer_around_rocks(p.pos, (v * (1.0 - 0.7 * wall) + inward * wall + side * wall * 0.9).normalized())

## The kit slot with the most damage that can start now and reaches `g` (centre to surface); -1 none. `skip` lists move ids to leave out.
static func best_slot(sim, p, g: float, skip: Array = []) -> int:
	var best := -1
	var bd := -1.0
	for i in p.kit.size():
		var id: String = p.kit[i]
		if id == "" or id in skip or sim.is_self_move(id) or sim.kind_of(id) == "dodge":
			continue
		if sim.can_start(p, id) != "":
			continue
		var m: Dictionary = sim.tuning.move(id)
		var reach := float(m.reach)
		var kind: String = sim.kind_of(id)
		if kind == "dash":
			if g > reach * 0.95 or g < 1.0:
				continue
		elif g > reach + 0.25:
			continue
		if float(m.damage) > bd:
			bd = float(m.damage)
			best = i
	return best

static func _slot_of(p, id: String) -> int:
	return p.kit.find(id)

static func _mash(sim, p, tgt, u: Vector2, g: float, c: Dictionary) -> void:
	c.move = U.steer_around_rocks(p.pos, u)
	if sim.rule("stamina") != null or sim.rule("run_up") != null:
		c.gait = 2 if g > 2.5 else 1
	else:
		c.gait = 2 if g > 9.0 else 1
	c.fire = best_slot(sim, p, g)
	if sim.rule("latch") != null:
		c.slot_held = [true, true, true, true]                  # holds the bite for ever: never lets go

## The foe that is winding up an attack that would hit `p` as things stand (`late` = it has been winding up at least REACT_S, so a person has seen it).
static func _threats(sim, p, foes: Array, late := true) -> Array:
	var out: Array = []
	for e in foes:
		if e.move != "" and e.phase == Blob.PH_WINDUP and (e.t >= REACT_S or not late) and float(e.mv.damage) > 0.0 and str(e.mv.kind) not in ["guard", "dodge"]:
			if str(e.mv.kind) == "projectile" and sim.rule("run_up") != null:      # a hunter runs through small volleys; it dodges only what bites
				continue
			if Stats.would_hit(sim, e, p, e.mv):
				out.append(e)
	out.sort_custom(func(a, b): return a.pos.distance_to(p.pos) < b.pos.distance_to(p.pos))
	return out

## The nearest foe that is winding up an attack that would hit `p` as things stand (`late` = it has been winding up at least REACT_S, so a person has seen it).
static func _threat(sim, p, foes: Array, late := true):
	var l := _threats(sim, p, foes, late)
	return l[0] if not l.is_empty() else null

static func _can_dodge(sim, p) -> bool:
	var why: String = sim.can_start(p, "dodge")
	return (why == "" or why == "busy") and sim.style.allows("dodge") and p.dash_t <= 0.0

static func _careful(sim, p, foes: Array, tgt, u: Vector2, g: float, c: Dictionary, mem: Dictionary) -> void:
	var latched: bool = sim.rule("latch") != null and sim.rule("latch").is_latched(p)
	# 1. step out of an attack that would hit
	var th = _threat(sim, p, foes) if sim.rule("run_up") == null else null       # the hunter does not stop for what bites: it is all speed
	var ths: Array = _threats(sim, p, foes) if sim.rule("run_up") == null else []
	if ths.size() >= 2 and not latched and p.dash_cd <= 0.0 and p.dash_t <= 0.0 and p.move == "" and sim.style.id == "melee":
		var away := Vector2.ZERO                                  # two shapes overlap me: dash out, away from both
		for e in ths:
			away += (p.pos - e.pos).normalized()
		c.dash = true
		c.move = U.steer_around_rocks(p.pos, away.normalized() if away.length() > 0.1 else (p.pos - ths[0].pos).normalized())
		c.face = atan2(u.x, u.y)
		return
	if th != null and not latched and not is_same(mem.get("handled", null), th.mv):
		var f: Vector2 = th.fwd()
		var perp := Vector2(f.y, -f.x)
		if perp.dot(p.pos - th.pos) < 0.0:
			perp = -perp
		var ds := _slot_of(p, "dodge")
		var use_dodge: bool = _can_dodge(sim, p) and (sim.style.id == "duel" or (ds >= 0 and sim.kind_of("dodge") == "dodge"))
		if use_dodge and th.t < float(th.mv.windup_s) - 0.2:          # time the dodge: its untouchable moment must be where the hit lands
			c.face = atan2(u.x, u.y)
			c.fire = -1
			return
		mem["handled"] = th.mv
		mem["evade_until"] = sim.time + (0.45 if use_dodge else (0.35 if foes.size() >= 2 else 0.6))
		mem["evade_dir"] = perp
		mem["dodge_slot"] = -1
		mem["dodge_dir"] = 0
		if use_dodge and sim.style.id == "duel":
			var to: Vector2 = th.pos - p.pos
			var tn := Vector2(to.y, -to.x).normalized()                 # the duel's dodge side: tangent of the line to the foe it is locked on
			mem["dodge_dir"] = 1 if perp.dot(tn) >= 0.0 else -1
		elif use_dodge:
			mem["dodge_slot"] = ds
	if sim.time < float(mem.get("evade_until", 0.0)) and not latched:
		if int(mem.get("dodge_slot", -1)) >= 0:
			c.fire = int(mem.dodge_slot)
		if int(mem.get("dodge_dir", 0)) != 0:
			c.dodge = int(mem.dodge_dir)
		c.move = mem.evade_dir
		c.gait = 2
		c.face = atan2(u.x, u.y)
		if sim.time >= float(mem.get("evade_until", 0.0)) - 0.02:
			mem["dodge_dir"] = 0
		return
	mem["dodge_dir"] = 0
	var early = _threat(sim, p, foes, false) if sim.rule("run_up") == null else null
	if early != null and not latched and sim.rule("latch") == null:      # a hit is coming: do not start an attack that cannot be cancelled
		c.move = Vector2.ZERO
		c.face = atan2(u.x, u.y)
		return
	# 2. the experience's own play
	if sim.rule("latch") != null:
		_jaws(sim, p, tgt, u, g, c, latched)
		return
	var behind := false
	if sim.rule("call") != null:
		var cs: Dictionary = sim.call_state
		if cs.mode != "focus" or int(cs.target) != tgt.id:
			c.call = "focus"
		behind = true
	if sim.rule("run_up") != null:
		_hunt(sim, p, tgt, u, g, c)
		return
	var slot := best_slot(sim, p, g)
	if slot >= 0 and sim.style.id == "duel":                  # a person learns the foe's beat: no attack of mine overlaps its next wind-up
		for e in foes:
			var nxt := float(e.brain_mem.get("next_at", -1.0))
			if nxt >= 0.0 and e.move == "" and nxt - sim.time < 0.4:
				slot = -1
	if slot >= 0:
		c.fire = slot
		c.move = Vector2.ZERO
	else:
		c.move = U.steer_around_rocks(p.pos, u)
		if behind:
			var spot: Vector2 = tgt.pos - tgt.fwd() * (tgt.r + p.r + 1.0)
			if p.pos.distance_to(tgt.pos) < 7.0 and p.pos.distance_to(spot) > 0.8:
				c.move = U.steer_around_rocks(p.pos, (spot - p.pos).normalized())
		c.gait = 2 if g > 9.0 else 1

static func _hunt(sim, p, tgt, u: Vector2, g: float, c: Dictionary) -> void:
	var bar := float(p.rs.get("sprint", 100.0))
	var empty: bool = bool(p.rs.get("empty", false))
	var fleeing: bool = sim.rule("flee") != null and sim.rule("flee").is_fleeing(sim, tgt)
	var slot := best_slot(sim, p, g, ["charge"] if fleeing or g < 3.0 else [])            # a charge winds up for a second: not at a runner, not point blank
	c.move = U.steer_around_rocks(p.pos, u)
	if fleeing:
		c.move = U.steer_around_rocks(p.pos, (tgt.pos + tgt.vel * 0.35 - p.pos).normalized())
	if slot >= 0 and (p.vel.length() > 5.0 or float(sim.tuning.move(p.kit[slot]).reach) < 2.5):
		c.fire = slot
	if g > 2.0:
		c.gait = 2 if (bar > 8.0 and not empty and g > 3.0) else 1
	elif slot >= 0 and p.vel.length() < 3.0 and not fleeing:
		pass
	if empty and g > 4.0 and not fleeing:                                   # out of breath: stand and refill (walk away a little)
		c.gait = 0
		c.move = Vector2.ZERO if g > 8.0 else c.move

static func _jaws(sim, p, tgt, u: Vector2, g: float, c: Dictionary, latched: bool) -> void:
	var bs := _slot_of(p, "bite")
	var foe = sim.blob_by_id(int(p.rs.get("latch", -1))) if latched else tgt
	var th: float = float(foe.rs.get("thrash", 0.0)) if foe != null else 0.0
	var tt: float = float(foe.rs.get("throw_t", -1.0)) if foe != null else -1.0
	if latched:
		var release: bool = th >= 0.7 or tt >= 0.0 or p.hp < 20.0
		c.slot_held[bs] = not release
		c.face = atan2(u.x, u.y)
		if foe != null and foe.size == "small":
			c.act = (int(sim.time * 12.0) % 2 == 0)
		return
	c.move = U.steer_around_rocks(p.pos, u)
	c.gait = 2 if g > 8.0 else 1
	var skip: Array = ["bite"] if th > 0.35 else []
	var slot := best_slot(sim, p, g, skip)
	if slot >= 0:
		c.fire = slot
		c.move = Vector2.ZERO
		if slot == bs:
			c.slot_held[bs] = true
	if p.move == "bite":
		c.slot_held[bs] = true

## The pointer style's bots (the mouse only). `mash` (pointer_mash) clicks the nearest foe and nothing else. `careful` (pointer_careful) targets the nearest foe, lunges out of a
## wind-up that would hit it (through the attacker, a perpendicular step when the lunge is on cooldown), and lunges through two foes that stand in a line.
## Neither uses charge or swipe (the careful one could charge a foe in recovery; it does not). `opening` (pointer_opening, the impact pass): lunges out of a wedge only with
## the lunge, then bites whichever foe the lunge left open (a free heavy hit); it never steps aside by hand.
static func _pointer(sim, p, foes: Array, kind: String, mem: Dictionary) -> Dictionary:
	if kind == "runner":
		var stress_t: float = float(OS.get_environment("RUNNER_T")) if OS.get_environment("RUNNER_T") != "" else 1e9         # RUNNER_T=6: the stress table, it runs at 6 s whatever its health (a ring has closed by then)
		if not mem.has("run_t0") and (p.hp < RUN_HP * p.hp_max or sim.fight.t >= stress_t):
			mem["run_t0"] = sim.fight.t
		if mem.has("run_t0"):
			return _runner_escape(sim, p, foes, mem)
		kind = "careful"                                        # until then it fights like the careful bot
	var near = foes[0]
	for e in foes:
		if p.pos.distance_to(e.pos) < p.pos.distance_to(near.pos):
			near = e
	var c := {"move": Vector2.ZERO, "gait": 1}
	var cur = sim.blob_by_id(p.target)
	var want = near
	if kind != "mash":                                       # a scenario's rule may name the foe to click (the carrier, the prey, a leg) and the place to walk to
		for r in sim.rules_on():
			var bp = r.bot_pick(sim, p, foes, kind)
			if bp != null:
				want = bp
				break
	if cur == null or not cur.alive or (want != near and cur != want):
		c["pick"] = want.id                                  # click the nearest foe (once: the blob keeps its target)
	if kind != "careful" and kind != "opening":
		return c
	var goal = null
	var danger := Vector2.ZERO
	for r in sim.rules_on():
		if goal == null:
			goal = r.bot_goal(sim, p, kind)
		if danger == Vector2.ZERO:
			danger = r.danger_dir(sim, p)
	if danger != Vector2.ZERO:                               # a telegraphed shape covers me: leave it first (the titan)
		c["move"] = danger
		c["gait"] = 2
		return c
	if goal != null:
		c.erase("pick")
		c["move"] = U.steer_around_rocks(p.pos, ((goal as Vector2) - p.pos).normalized())
		c["gait"] = 2
	var st: Dictionary = p.rs.get("pt", {})
	var lunge_ready: bool = _dash_ready(sim, p)
	var len: float = sim.tuning.get_f("pointer.lunge_len")
	if kind == "opening":                                       # pointer_opening: bites whichever foe is open (the impact pass), otherwise the nearest
		for e in foes:
			if sim.impact.opening_left(e) > 0.0 and p.target != e.id:
				c["pick"] = e.id
	var th = _threat(sim, p, foes)
	for r in sim.rules_on():
		if kind != "mash" and r.bot_urgent(sim, want):                  # a raider runs off with an egg: no time to dodge, chase it, lunge at it when it is in reach
			th = null
			if lunge_ready and sim.tuning.get_i("pointer.ground_move") == 0 and p.pos.distance_to(want.pos) < len + want.r + 0.5:
				c.merge(_dash_click(sim, p.pos + (want.pos + want.vel * 0.15 - p.pos).normalized() * len))
				c["pick"] = want.id
				return c
	if kind == "opening" and th != null and str(th.mv.kind) == "projectile":
		th = null                                              # a lunge does not beat a volley: it only answers what bites
	if th != null and not is_same(mem.get("handled", null), th.mv):
		if lunge_ready and sim.tuning.get_i("pointer.ground_move") == 0:
			mem["handled"] = th.mv
			var dir: Vector2 = (th.pos - p.pos).normalized()          # through the attacker: its bite whiffs, the lunge hurts it and I end up behind it
			if goal != null:
				dir = ((goal as Vector2) - p.pos).normalized()          # running for an exit: lunge towards it
			if kind == "opening":                                     # the opening bot goes sideways, clear of the wedge, on the side with room (the foe cannot turn on it in time)
				var side := Vector2(dir.y, -dir.x)
				if _clamp_arena(p.pos + side * len).distance_to(p.pos + side * len) > 0.1:
					side = -side
				dir = side
			c.merge(_dash_click(sim, _clamp_arena(p.pos + dir * len)))
			return c
		if kind == "opening" and sim.tuning.get_i("pointer.ground_move") != 0:
			mem["handled"] = th.mv
			return c
		if goal == null:
			var f2: Vector2 = th.fwd()
			var perp2 := Vector2(f2.y, -f2.x)
			if perp2.dot(p.pos - th.pos) < 0.0:
				perp2 = -perp2
			c["move"] = perp2
			c["gait"] = 2
		return c
	if kind == "careful" and lunge_ready and foes.size() >= 2 and sim.tuning.get_i("pointer.ground_move") == 0 and th == null:
		var first = null                                      # two foes on one line from me, both inside the lunge length
		var second = null
		for e in foes:
			if p.pos.distance_to(e.pos) <= len + e.r:
				if first == null or p.pos.distance_to(e.pos) < p.pos.distance_to(first.pos):
					first = e
		if first != null:
			for e in foes:
				if e != first and p.pos.distance_to(e.pos) <= len + e.r and Shapes.seg_dist(e.pos, p.pos, p.pos + (first.pos - p.pos).normalized() * len) < e.r + p.r + 0.2:
					second = e
		if first != null and second != null:
			c.merge(_dash_click(sim, p.pos + (first.pos - p.pos).normalized() * len))
			c["pick"] = near.id
	return c

## The runner's escape: click-move to a point away from the foes (curving along the walls, `_away`), a fresh click every 0.3 s, and dash away through a foe that is winding up on it.
static func _runner_escape(sim, p, foes: Array, mem: Dictionary) -> Dictionary:
	var c := {"move": Vector2.ZERO, "gait": 2}
	var dir := _away(sim, p, foes)
	if sim.time - float(mem.get("last_click", -9.0)) >= 0.3:
		mem["last_click"] = sim.time
		c["click"] = {"pos": _clamp_arena(p.pos + dir * 12.0), "pick": -2}
	var th = _threat(sim, p, foes)
	if th != null and _dash_ready(sim, p) and not is_same(mem.get("handled", null), th.mv):
		mem["handled"] = th.mv
		c.merge(_dash_click(sim, _clamp_arena(p.pos + dir * sim.tuning.get_f("pointer.lunge_len"))))
	return c

## A ground click that lunges (layout 0) or a right click that dashes (layout 1; the move-dash brief): `pos` is the point to dash at.
static func _dash_click(sim, pos: Vector2) -> Dictionary:
	if sim.tuning.get_i("pointer.layout") == 1:
		return {"rclick": {"pos": pos}}
	return {"click": {"pos": pos, "pick": -2}}

## Can the pointer's dash start now? Layout 0: the lunge cooldown is over. Layout 1: a dash charge is left.
static func _dash_ready(sim, p) -> bool:
	var st: Dictionary = p.rs.get("pt", {})
	var free: bool = p.controllable() and st.get("act", null) == null
	if sim.tuning.get_i("pointer.layout") == 1:
		return free and int(st.get("charges", sim.tuning.get_i("pointer.dash_charges"))) > 0
	return free and float(st.get("cd", 0.0)) <= 0.0

static func _clamp_arena(v: Vector2) -> Vector2:
	var h := Arena.HALF - 1.5
	var hz := Arena.layout_half_z - 1.5
	return Vector2(clampf(v.x, -h, h), clampf(v.y, -hz, hz))
