extends RefCounted
## The blob lab's world: blobs, projectiles, the 60 Hz step, the combat rules of the game's move table, and the plug-in calls.
## Fixed step (call step(1/60) from _physics_process). Not bit-deterministic, but one seed replays a session closely (rng is only used here).
## Numbers: the move table and counters are the C ones (core/src/combat.c, copied to data/); the rest is in data/tunables with its source.
## Plug-ins used here: style (intent, ready, allows, adjust_move, on_start, camera), mode (move, can_start), foe brains (ctrl).

const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Bonding := preload("res://lab/blobs/core/bonding.gd")

const TICK := 0.1                   # CB_DT: one table tick is 100 ms
const GUARD_BREAK_S := 0.6          # CB_GUARD_BREAK_STUN 6 ticks
const REGEN_PER_S := 16.0           # CB_REGEN 1.6 per tick
const REGEN_DELAY := 0.4            # CB_REGEN_DELAY 4 ticks
const BLEED_DPS := 6.0              # CB_BLEED_DPT 0.6 per tick
const BURN_DPS := 5.0               # CB_BURN_DPT 0.5 per tick
const FLANK_SIDE := 1.25            # CB_FLANK_SIDE
const FLANK_BACK := 1.5             # CB_FLANK_BACK
const PECK_MIN_RUN := 2.5           # CB_PECK_MIN_RUN: below this gap the peck has no run-up
const PECK_JAB_REACH := 1.8         # CB_PECK_JAB_REACH
const PECK_JAB_K := 0.5             # CB_PECK_JAB_K
const KB_TIME := 0.15               # starting value: the pushback is spread over this time
const SIZE_HP := {"small": 0.6, "medium": 1.0, "large": 1.8}   # starting values

var data
var tuning
var registry
var style = null
var mode = null
var counters_on := true
var blobs: Array = []
var projs: Array = []
var rng := RandomNumberGenerator.new()
var seed_value := 1
var time := 0.0
var freeze := 0.0
var next_id := 1
var player = null
var player_ctrl := {}               # the player's controls this tick (keys, or a bot), consumed by step()
var events: Array = []              # {type, ...}: read by the view and the HUD, cleared by clear_events()
var fight := {"state": "on", "t": 0.0, "since_end": 0.0, "count": 0, "ttk": -1.0}
var config := {"player_kit": "biter", "player_size": "medium", "foe_kit": "bite_only", "foe_brain": "brawler", "foe_size": "medium", "n_foes": 1, "n_friends": 0}
var totals := {"hits_given": 0, "hits_taken": 0}
var auto_reset := true
var dt := 1.0 / 60.0                # the step length of the last step() (plug-ins read it)
var bonding                         # core/bonding.gd: the bonding layer (stage 3)

func _init(d, t, reg) -> void:
	data = d
	tuning = t
	registry = reg
	bonding = Bonding.new()
	bonding.sim = self

func seed_it(s: int) -> void:
	seed_value = s
	rng.seed = s

# ---- setup -------------------------------------------------------------------------------------------------------

func radius_of(size: String) -> float:
	return tuning.get_f("global.size_%s_r" % size)

func spawn(team: String, kit_id: String, size: String, brain_id: String, at: Vector2, yaw: float):
	var b = Blob.new()
	b.id = next_id
	next_id += 1
	b.team = team
	b.size = size
	b.r = radius_of(size)
	b.size_k = sqrt(b.r / radius_of("medium"))
	b.hp_max = tuning.get_f("global.hp_medium") * float(SIZE_HP.get(size, 1.0))
	b.hp = b.hp_max
	b.stamina = 100.0
	b.pos = at
	b.prev_pos = at
	b.draw_pos = at
	b.yaw = yaw
	b.prev_yaw = yaw
	b.draw_yaw = yaw
	b.born = time
	b.name = {"player": "you", "foe": "foe", "friend": "friend"}[team]
	set_kit(b, kit_id)
	set_brain(b, brain_id)
	blobs.append(b)
	return b

func set_kit(b, kit_id: String) -> void:
	b.kit_id = kit_id
	b.kit = (data.kits.get(kit_id, ["", "", "", ""]) as Array).duplicate()

func set_brain(b, brain_id: String) -> void:
	b.brain_id = brain_id
	b.brain_mem = {}
	b.brain = null
	b.wild = brain_id == "wild"                  # a wild blob is grey-green, wanders, can be bonded (foes/wild.gd)
	b.passive = b.wild
	b.yielding = false
	if brain_id != "" and registry != null:
		b.brain = registry.get_item("foes", brain_id)

## Builds (or rebuilds) the fight from `config`: the player at the south, foes in an arc to the north, friends beside the player.
func reset_fight() -> void:
	blobs.clear()
	projs.clear()
	events.clear()
	freeze = 0.0
	next_id = 1
	fight = {"state": "on", "t": 0.0, "since_end": 0.0, "count": int(fight.get("count", 0)) + 1, "ttk": -1.0}
	player = spawn("player", config.player_kit, config.player_size, "", Vector2(0, -7), 0.0)
	for i in int(config.n_foes):
		var a := (float(i) - float(int(config.n_foes) - 1) * 0.5) * 0.9
		var f = spawn("foe", config.foe_kit, config.foe_size, config.foe_brain, Vector2(sin(a), cos(a)) * 7.0 + Vector2(0, 0), PI)
		f.name = "foe%d" % (i + 1)
	for i in int(config.n_friends):
		var g = spawn("friend", config.player_kit, "medium", "friend", Vector2(-2.5 - 1.5 * i, -8.0), 0.0)
		g.name = "friend%d" % (i + 1)
	if style != null:
		for b in blobs:
			style.reset(self, b)
	bonding.reset()

func add_foe() -> void:
	if int(config.n_foes) < 4:
		config.n_foes = int(config.n_foes) + 1
		_add_one("foe")

func remove_foe() -> void:
	if int(config.n_foes) > 0:
		config.n_foes = int(config.n_foes) - 1
		for i in range(blobs.size() - 1, -1, -1):
			if blobs[i].team == "foe":
				blobs.remove_at(i)
				break

func add_friend() -> void:
	if int(config.n_friends) < 3:
		config.n_friends = int(config.n_friends) + 1
		_add_one("friend")

func _add_one(team: String) -> void:
	var at := Vector2(rng.randf_range(-3, 3), 6.0 if team == "foe" else -8.0)
	if team == "foe":
		var f = spawn("foe", config.foe_kit, config.foe_size, config.foe_brain, at, PI)
		f.name = "foe"
	else:
		var g = spawn("friend", config.player_kit, "medium", "friend", at, 0.0)
		g.name = "friend"
	if style != null:
		style.reset(self, blobs[blobs.size() - 1])

func apply_foe_config() -> void:
	for b in blobs:
		if b.team == "foe":
			set_kit(b, config.foe_kit)
			set_brain(b, config.foe_brain)

# ---- queries -----------------------------------------------------------------------------------------------------

func blob_by_id(id: int):
	for b in blobs:
		if b.id == id:
			return b
	return null

func enemies_of(b) -> Array:
	var out: Array = []
	for o in blobs:
		if o.alive and o.is_enemy_of(b) and not (o.passive and b.team == "friend"):     # a friend leaves a calm wild blob or a yielding foe alone
			out.append(o)
	return out

func gap(a, b) -> float:
	return a.pos.distance_to(b.pos) - a.r - b.r

## Distance from a's centre to b's surface: the game's "reach" (combat.h: user centre -> target surface) is compared with this.
func cs(a, b) -> float:
	return a.pos.distance_to(b.pos) - b.r

func nearest_enemy(b, max_gap: float = 1e9):
	var best = null
	var bd := max_gap
	for o in enemies_of(b):
		var g := gap(b, o)
		if g < bd:
			bd = g
			best = o
	return best

func move_row(id: String) -> Dictionary:
	return tuning.move(id)

func reach_of(id: String) -> float:
	var m = tuning.move(id)
	return float(m.get("reach", 0.0)) if not m.is_empty() else 0.0

func kind_of(id: String) -> String:
	var m = tuning.move(id)
	return str(m.get("lab", {}).get("kind", "cone")) if not m.is_empty() else ""

func flagged(id: String, flag: String) -> bool:
	return flag in tuning.move(id).get("flags", [])

func is_self_move(id: String) -> bool:
	return flagged(id, "self") or flagged(id, "guard")

func clear_events() -> void:
	events.clear()

func fight_state() -> String:
	return str(fight.state)

## What the marks file records about this fight.
func outcome() -> Dictionary:
	var p = player
	return {"won": fight.state == "won", "hits_given": p.hits_given if p else 0, "hits_taken": p.hits_taken if p else 0, "time_to_kill": fight.ttk,
			"state": fight.state, "seconds": fight.t, "player_hp": p.hp if p else 0.0}

# ---- the step ------------------------------------------------------------------------------------------------------

func step(step_dt: float) -> void:
	var dt := step_dt
	self.dt = dt
	if freeze > 0.0:
		freeze -= dt                 # hit pause: both stop; the view keeps drawing
		for b in blobs:
			b.prev_pos = b.pos
			b.prev_yaw = b.yaw
		return
	time += dt
	if fight.state == "on":
		fight.t += dt
	var ctrl_player := player_ctrl
	player_ctrl = {}                 # edges (fire, dodge, dash) are consumed here; held keys are re-sent by the lab each tick
	for b in blobs:
		if b.alive:
			_step_blob(b, dt, ctrl_player)
	_step_projectiles(dt)
	_collide(dt)
	bonding.step(dt)
	_check_fight(dt)

func _step_blob(b, dt: float, ctrl_player: Dictionary) -> void:
	b.prev_pos = b.pos
	b.prev_yaw = b.yaw
	_timers(b, dt)
	var ctrl: Dictionary
	if b == player and b.brain == null:
		ctrl = ctrl_player
	elif b.brain != null:
		ctrl = b.brain.ctrl(self, b, dt)
	else:
		ctrl = {}
	var it: Dictionary = style.intent(self, b, ctrl) if style != null else {}
	if b.controllable():
		_requests(b, it)
	_pending(b, dt)
	_move(b, it, dt)
	_turn(b, it, dt)
	_combat(b, dt)
	b.ground_y = Arena.ground_y(b.pos.x, b.pos.y)

func _timers(b, dt: float) -> void:
	for k in b.cd.keys():
		b.cd[k] = maxf(0.0, float(b.cd[k]) - dt)
	b.since_spend += dt
	if b.since_spend > REGEN_DELAY:
		b.stamina = minf(100.0, b.stamina + REGEN_PER_S * dt)
	b.stun = maxf(0.0, b.stun - dt)
	b.stagger = maxf(0.0, b.stagger - dt)
	b.down = maxf(0.0, b.down - dt)
	b.slow = maxf(0.0, b.slow - dt)
	b.fear = maxf(0.0, b.fear - dt)
	b.invuln = maxf(0.0, b.invuln - dt)
	b.dash_cd = maxf(0.0, b.dash_cd - dt)
	b.flash = maxf(0.0, b.flash - dt)
	b.msg_t = maxf(0.0, b.msg_t - dt)
	b.last_hit_age += dt
	if b.kb_t > 0.0:
		b.kb_t -= dt
		if b.kb_t <= 0.0:
			b.kb = Vector2.ZERO
	if b.bleed > 0.0:
		b.bleed -= dt
		_dot(b, BLEED_DPS * dt)
	if b.burn > 0.0:
		b.burn -= dt
		_dot(b, BURN_DPS * dt)

func _dot(b, amount: float) -> void:
	b.hp -= amount
	if b.hp <= 0.0 and b.alive:
		_die(b, b.status_src)

func _die(b, killer_id: int) -> void:
	b.hp = 0.0
	b.alive = false
	b.died_at = time
	b.move = ""
	b.phase = Blob.PH_IDLE
	b.vel = Vector2.ZERO
	b.dash_t = 0.0
	events.append({"type": "death", "id": b.id, "killer": killer_id, "t": time})

# ---- requests (fire, dodge, dash) -----------------------------------------------------------------------------------

func _requests(b, it: Dictionary) -> void:
	var slot := int(it.get("fire", -1))
	var mid := str(it.get("fire_move", ""))
	if slot >= 0 or mid != "":
		if slot >= 0:
			mid = str(b.kit[slot]) if slot < b.kit.size() else ""
		if mid != "":
			b.pending_slot = slot
			b.pending = {"id": mid, "dir": it.get("dir", Vector2.ZERO)}
			b.pending_t = maxf(0.4, float(it.get("queue_s", 0.0)))
	var dd: Vector2 = it.get("dash", Vector2.ZERO)
	if dd != Vector2.ZERO:
		start_dash(b, dd)

func _pending(b, dt: float) -> void:
	if not b.pending is Dictionary or b.pending.is_empty():
		return
	b.pending_t -= dt
	var id: String = b.pending.id
	var why := can_start(b, id)
	if why == "":
		var wait: String = style.ready(self, b, id) if style != null else ""
		if wait == "":
			start_move(b, id, {"dir": b.pending.dir})
			b.pending = {}
			return
		why = wait
	if why == "busy" or why == "range" or why == "turn":
		if b.pending_t <= 0.0:
			if why == "range":
				b.say("out of range")
			b.pending = {}
		return
	b.say(why)                                  # a reason that will not go away in 0.2 s: cooldown, stamina, water, not in this style
	b.pending = {}

func can_start(b, id: String) -> String:
	var m = tuning.move(id)
	if m.is_empty():
		return "no such move"
	if not b.alive or b.stun > 0.0 or b.stagger > 0.0 or b.down > 0.0:
		return "busy"
	if b.move != "" or b.dash_t > 0.0:
		return "busy"
	if float(b.cd.get(id, 0.0)) > 0.0:
		return "cooldown %.1f s" % float(b.cd[id])
	if style != null and not style.allows(id):
		return "%s has no %s" % [style.id, id]
	if mode != null:
		var w: String = mode.can_start(self, b, m)
		if w != "":
			return w
	if tuning.get_i("global.stamina_on") == 1 and b.stamina < float(m.stamina):
		return "no stamina"
	return ""

func start_move(b, id: String, opts: Dictionary = {}) -> bool:
	var m = tuning.move(id)
	var snap := _snapshot(m)
	if style != null:
		style.adjust_move(self, snap, b)
	if id == "peck":                                 # inside CB_PECK_MIN_RUN there is no run-up: a standing jab at half damage
		var e = nearest_enemy(b)
		if e != null and gap(b, e) < PECK_MIN_RUN:
			snap.kind = "cone"
			snap.reach = PECK_JAB_REACH
			snap.damage *= PECK_JAB_K
			snap.arc = maxf(snap.arc, 1.0)
			snap.flags = []
			snap.jab = true
	b.move = id
	b.mv = snap
	b.phase = Blob.PH_WINDUP
	b.t = 0.0
	b.hit_set = {}
	b.spawned = false
	b.travelled = 0.0
	var dv: Vector2 = opts.get("dir", Vector2.ZERO)
	if dv == Vector2.ZERO:
		dv = b.fwd() if snap.kind != "dodge" else -b.fwd()
	b.dir = dv.normalized()
	b.cd[id] = float(m.cooldown) * TICK
	if tuning.get_i("global.stamina_on") == 1:
		b.stamina = maxf(0.0, b.stamina - float(m.stamina))
		b.since_spend = 0.0
	if style != null:
		style.on_start(self, b, id)
	return true

func _snapshot(m: Dictionary) -> Dictionary:
	var lab: Dictionary = m.get("lab", {})
	return {"id": m.id, "kind": str(lab.get("kind", "cone")), "flags": (m.flags as Array).duplicate(), "windup_s": float(m.windup) * TICK,
			"active_s": maxf(float(m.active), 0.5) * TICK, "rec_s": float(m.recovery) * TICK, "reach": float(m.reach), "arc": float(m.arc),
			"damage": float(m.damage), "status": str(m.status), "status_ticks": int(m.status_ticks), "lunge": 0.0,
			"proj_speed": float(lab.get("proj_speed", 12.0)), "proj_count": int(lab.get("proj_count", 1)), "proj_spread": float(lab.get("proj_spread", 0.0)),
			"jab": false}

func start_dash(b, dirv: Vector2) -> bool:
	if b.dash_t > 0.0 or b.dash_cd > 0.0 or not b.controllable() or b.move != "":
		return false
	b.dash_dir = dirv.normalized()
	b.dash_t = tuning.get_f("melee.dash_s")
	b.dash_cd = tuning.get_f("melee.dash_cd_s")
	if tuning.get_i("melee.dash_invuln") == 1:
		b.invuln = b.dash_t
	return true

func cancel_move(b) -> void:
	b.move = ""
	b.phase = Blob.PH_IDLE
	b.t = 0.0
	b.dash_t = 0.0

# ---- movement ------------------------------------------------------------------------------------------------------

func _move(b, it: Dictionary, dt: float) -> void:
	if b.dash_t > 0.0:
		var sp = tuning.get_f("melee.dash_m") / maxf(tuning.get_f("melee.dash_s"), 0.01)
		b.dash_t -= dt
		b.vel = b.dash_dir * sp if b.dash_t > 0.0 else Vector2.ZERO
		_advance(b, b.dash_dir * sp * dt)
		return
	if b.retreat_t > 0.0:
		b.retreat_t -= dt
		b.vel = b.retreat_dir * (tuning.get_f("duel.retreat_m") / 0.4)
		_advance(b, b.vel * dt)
		return
	var dashing: bool = b.move != "" and b.phase == Blob.PH_ACTIVE and b.mv.kind in ["dash", "dodge"]
	if dashing:
		return                              # _combat moves the body
	var w := it
	if b.fear > 0.0:                        # a feared blob runs from whoever scared it
		var src = blob_by_id(b.fear_src)
		if src != null:
			w = {"move": (b.pos - src.pos).normalized(), "gait": 1, "move_k": 1.0}
	elif not b.controllable():
		w = {"move": Vector2.ZERO, "gait": 0, "move_k": 0.0}
	if mode != null:
		mode.move(self, b, w, dt)
	if b.kb != Vector2.ZERO:
		_advance(b, b.kb * dt)

func _advance(b, delta: Vector2) -> void:
	b.pos += delta

func _turn(b, it: Dictionary, dt: float) -> void:
	if b.move != "" and b.phase == Blob.PH_ACTIVE and b.mv.kind in ["dash", "dodge"]:
		return
	if b.dash_t > 0.0 or not b.controllable():
		return
	var want = it.get("face", null)
	if want == null:
		var mv: Vector2 = it.get("move", Vector2.ZERO)
		if mv.length() > 0.1 and float(it.get("move_k", 1.0)) > 0.0:
			want = Shapes.yaw_of(mv)
	if want == null:
		return
	var rate := float(it.get("turn_rate", tuning.get_f("global.pivot_rad_s"))) * float(it.get("turn_k", 1.0))
	var d := Shapes.angle_diff(b.yaw, float(want))
	b.yaw = wrapf(b.yaw + clampf(d, -rate * dt, rate * dt), -PI, PI)

# ---- combat ---------------------------------------------------------------------------------------------------------

func phase_name(p: int) -> String:
	return Blob.PHASE_NAMES[p]

func _combat(b, dt: float) -> void:
	if b.move == "":
		return
	b.t += dt
	var m: Dictionary = b.mv
	match b.phase:
		Blob.PH_WINDUP:
			if b.t >= m.windup_s:
				b.phase = Blob.PH_ACTIVE
				b.t = 0.0
				_enter_active(b)
		Blob.PH_ACTIVE:
			_active_step(b, dt)
			if b.move != "" and b.phase == Blob.PH_ACTIVE and b.t >= m.active_s:
				b.phase = Blob.PH_RECOVERY
				b.t = 0.0
				if m.kind in ["dash", "dodge"]:
					b.vel = Vector2.ZERO
		Blob.PH_RECOVERY:
			if b.t >= m.rec_s:
				cancel_move(b)

func _enter_active(b) -> void:
	var m: Dictionary = b.mv
	if m.kind == "projectile":
		_spawn_projectiles(b)
	elif m.kind == "dash":
		b.dir = b.fwd()

func _active_step(b, dt: float) -> void:
	var m: Dictionary = b.mv
	match m.kind:
		"cone", "back_cone", "circle":
			_melee_hits(b)
			if m.lunge > 0.0 and b.move != "":
				_advance(b, b.fwd() * (m.lunge / m.active_s) * dt)
		"dash":
			_dash_step(b, dt, true)
		"dodge":
			_dash_step(b, dt, false)

func _melee_hits(b) -> void:
	var m: Dictionary = b.mv
	var sweep: bool = "sweep" in m.flags
	var slack = tuning.get_f("global.lateral_slack")
	var cands: Array = []
	for e in enemies_of(b):
		if b.hit_set.has(e.id):
			continue
		if Shapes.in_cone(b.pos, b.yaw, m.reach, m.arc, e.pos, e.r, slack, m.kind == "back_cone"):
			cands.append(e)
	if cands.is_empty():
		return
	if not sweep:
		if not b.hit_set.is_empty():
			return
		cands.sort_custom(func(x, y): return b.pos.distance_to(x.pos) < b.pos.distance_to(y.pos))
		cands = [cands[0]]
	for e in cands:
		b.hit_set[e.id] = true
		resolve_hit(b, e, m, 1.0, false)

func _dash_step(b, dt: float, hits: bool) -> void:
	var m: Dictionary = b.mv
	var speed: float = m.reach / m.active_s
	var step_len := minf(speed * dt, m.reach - b.travelled)
	if step_len <= 0.0:
		return
	var dv: Vector2 = b.dir
	var np: Vector2 = b.pos + dv * step_len
	for r in Arena.rocks():
		if np.distance_to(r.pos) < r.r + b.r:
			b.travelled = m.reach                       # a rock stops the run
			return
	b.pos = np
	b.vel = dv * speed
	b.travelled += step_len
	if hits:
		var cg = tuning.get_f("global.contact_gap")
		var best = null
		var bg := 1e9
		for e in enemies_of(b):
			var g := gap(b, e)
			if g <= cg and g < bg and not b.hit_set.has(e.id):
				best = e
				bg = g
		if best != null:
			b.hit_set[best.id] = true
			resolve_hit(b, best, m, 1.0, false)
			b.phase = Blob.PH_RECOVERY                  # a dash ends on contact
			b.t = 0.0
			b.vel = Vector2.ZERO

func _spawn_projectiles(b) -> void:
	var m: Dictionary = b.mv
	var n := int(m.proj_count)
	for i in n:
		var a: float = b.yaw + float(m.proj_spread) * (float(i) - float(n - 1) * 0.5)
		var d := Shapes.dir_of(a)
		projs.append({"pos": b.pos + d * (b.r + 0.1), "dir": d, "speed": m.proj_speed, "left": m.reach + b.r, "owner": b.id, "mv": m, "dmg_k": 1.0 / float(n),
				"y": 0.0, "age": 0.0})

func _step_projectiles(dt: float) -> void:
	var keep: Array = []
	var pr = tuning.get_f("global.proj_radius")
	for p in projs:
		var owner = blob_by_id(p.owner)
		var step_len: float = minf(p.speed * dt, p.left)
		var np: Vector2 = p.pos + p.dir * step_len
		var dead = p.left <= 0.0
		if Arena.line_blocked(p.pos, np):
			dead = true
		if not dead and owner != null:
			for e in enemies_of(owner):
				if Shapes.seg_dist(e.pos, p.pos, np) < e.r + pr:
					resolve_hit(owner, e, p.mv, p.dmg_k, true)
					dead = true
					break
		p.pos = np
		p.left -= step_len
		p.age += dt
		if not dead and p.left > 0.0:
			keep.append(p)
	projs = keep

# ---- hits and counters ---------------------------------------------------------------------------------------------

func _builtin_counters() -> Array:
	return [
		{"attack": null, "defend": "dodge", "phases": ["active"], "effect": "avoid", "ticks": 0, "max_gap": 0.0, "mult": 0.0, "stamina": 0.0},
		{"attack": null, "defend": "guard", "phases": ["active"], "effect": "reduce", "ticks": 0, "max_gap": 0.0, "mult": 0.25, "stamina": 0.0},
		{"attack": null, "defend": "curl_up", "phases": ["active"], "effect": "reduce", "ticks": 0, "max_gap": 0.0, "mult": 0.25, "stamina": 0.0},
	]

func find_counter(att, d, move_id: String, g: float, from: Vector2):
	if d.move == "":
		return null
	var rows: Array = data.counters if counters_on else _builtin_counters()
	for r in rows:
		if r.attack != null and r.attack != move_id:
			continue
		if r.defend != d.move:
			continue
		if phase_name(d.phase) not in r.phases:
			continue
		if float(r.max_gap) > 0.0 and g > float(r.max_gap):
			continue
		var dm = tuning.move(d.move)
		if "guard" in dm.flags:                      # a guard only covers its front
			var arc := float(dm.arc)
			if arc < TAU - 0.01:
				var to = from - d.pos
				if absf(Shapes.angle_diff(d.yaw, atan2(to.x, to.y))) > arc * 0.5:
					continue
		return r
	return null

func _pay(d, cost: float) -> bool:
	if tuning.get_i("global.stamina_on") == 0:
		return true
	if d.stamina < cost:
		return false
	d.stamina -= cost
	d.since_spend = 0.0
	return true

func _stagger(b, ticks: int) -> void:
	if ticks > 0:
		b.stagger = maxf(b.stagger, float(ticks) * TICK)
		cancel_move(b)

func _flank(att, d) -> float:
	if tuning.get_i("global.flank_on") == 0:
		return 1.0
	var to = att.pos - d.pos
	var a := absf(Shapes.angle_diff(d.yaw, atan2(to.x, to.y)))
	if a > PI * 0.75:
		return FLANK_BACK
	if a > PI * 0.33:
		return FLANK_SIDE
	return 1.0

## Applies one hit from `att` on `d` with the move numbers `m` (a snapshot). Returns {hit, dmg, effect}.
func resolve_hit(att, d, m: Dictionary, dmg_k: float, proj: bool) -> Dictionary:
	if not d.alive or d.invuln > 0.0:
		return {"hit": false, "dmg": 0.0, "effect": "invulnerable"}
	var g := gap(att, d)
	var base: float = m.damage * dmg_k * rng.randf_range(0.9, 1.1) * _flank(att, d)
	var dmg := base
	var status_on := true
	var effect := ""
	var row = find_counter(att, d, m.id, g, att.pos)
	if row != null:
		effect = str(row.effect)
		match effect:
			"avoid":
				if _pay(d, float(row.stamina)):
					dmg = 0.0
					status_on = false
					_release(d)
					_stagger(att, int(row.ticks))
				else:
					effect = ""
			"negate", "reduce":
				var cost := base * float(row.stamina)
				if _pay(d, cost):
					dmg = base * float(row.mult)
					status_on = false
					_release(d)
					_stagger(att, int(row.ticks))
				else:                                  # the guard breaks: full damage and a stun
					effect = "guard_break"
					cancel_move(d)
					d.stagger = maxf(d.stagger, GUARD_BREAK_S)
			"break":
				dmg = base * float(row.mult)
				cancel_move(d)
				d.stamina = maxf(0.0, d.stamina - float(row.stamina))
				_stagger(d, int(row.ticks))
			"pierce":
				dmg = base * float(row.mult)
			"interrupt":
				dmg = base * float(row.mult)
				cancel_move(d)
				_stagger(d, int(row.ticks))
	if dmg > 0.0:
		d.hp -= dmg
		d.hits_taken += 1
		d.last_hit_age = 0.0
		d.flash = 0.12
		att.hits_given += 1
		att.dmg_dealt += dmg
		if att.team != "foe" and d.team == "foe":
			totals.hits_given += 1
		if d.team != "foe" and att.team == "foe":
			totals.hits_taken += 1
		_pushback(att, d)
		var hp_ms = tuning.get_f("global.hit_pause_ms")
		if hp_ms > 0.0:
			freeze = maxf(freeze, hp_ms / 1000.0)
		if status_on:
			_status(att, d, m)
	var hit_ev := {"type": "hit", "att": att.id, "def": d.id, "dmg": dmg, "effect": effect, "move": m.id, "pos": d.pos, "t": time}
	events.append(hit_ev)
	bonding.on_hit(hit_ev)                       # a bonding style may take the damage back (play-fight) or the wild blob turns hostile
	if d.hp <= 0.0 and d.alive:
		_die(d, att.id)
	return {"hit": true, "dmg": dmg, "effect": effect}

func _release(d) -> void:
	if d.move != "" and d.phase == Blob.PH_ACTIVE:
		d.phase = Blob.PH_RECOVERY
		d.t = 0.0

func _pushback(att, d) -> void:
	var push = tuning.get_f("global.pushback_m")
	if push <= 0.0:
		return
	var away = (d.pos - att.pos)
	away = away.normalized() if away.length() > 0.01 else att.fwd()
	d.kb = away * (push / KB_TIME)
	d.kb_t = KB_TIME

func _status(att, d, m: Dictionary) -> void:
	var secs := float(m.status_ticks) * TICK
	match str(m.status):
		"stun":
			d.stun = maxf(d.stun, secs)
			cancel_move(d)
		"bleed":
			d.bleed = maxf(d.bleed, secs)
			d.status_src = att.id
		"slow":
			d.slow = maxf(d.slow, secs)
		"fear":
			d.fear = maxf(d.fear, secs)
			d.fear_src = att.id
			cancel_move(d)
		"knockdown":
			d.down = maxf(d.down, secs)
			cancel_move(d)
		"burn":
			d.burn = maxf(d.burn, secs)
			d.status_src = att.id

# ---- collisions and the fight -------------------------------------------------------------------------------------

func _collide(dt: float) -> void:
	var rocks := Arena.rocks()
	for it in 2:
		for i in blobs.size():
			var a = blobs[i]
			if not a.alive:
				continue
			for j in range(i + 1, blobs.size()):
				var c = blobs[j]
				if not c.alive:
					continue
				var d: Vector2 = c.pos - a.pos
				var l := d.length()
				var min_d: float = a.r + c.r
				if l < min_d and l > 0.0001:
					var push := d / l * (min_d - l) * 0.5
					a.pos -= push
					c.pos += push
				elif l <= 0.0001:
					c.pos += Vector2(0.01, 0)
			for rk in rocks:
				var dr: Vector2 = a.pos - rk.pos
				var lr := dr.length()
				var mr: float = a.r + rk.r
				if lr < mr:
					a.pos = rk.pos + (dr / maxf(lr, 0.0001)) * mr
			var lim = Arena.HALF - a.r
			a.pos.x = clampf(a.pos.x, -lim, lim)
			a.pos.y = clampf(a.pos.y, -lim, lim)

func _check_fight(dt: float) -> void:
	if fight.state == "on":
		var foes_alive := 0
		for b in blobs:
			if b.team == "foe" and b.alive:
				foes_alive += 1
		var any_foe := false
		for b in blobs:
			if b.team == "foe":
				any_foe = true
		if player != null and not player.alive:
			fight.state = "lost"
		elif any_foe and foes_alive == 0:
			fight.state = "won"
			fight.ttk = fight.t
	else:
		fight.since_end += dt
		var ar = tuning.get_f("global.auto_reset_s")
		if auto_reset and ar > 0.0 and fight.since_end >= ar:
			reset_fight()
