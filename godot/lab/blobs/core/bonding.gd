extends RefCounted
## The bonding layer of the lab (stage 3): `sim.bonding`. A bond is tried on a wild blob (grey-green, `foes/wild.gd`) or on a foe that yielded.
## Trust 0..100 above the blob; at 100 it turns into a friend (the `friend` brain). The styles (bonds/<id>.gd, base: core/bond_base.gd) decide how trust
## moves and when the blob gives up. This file: attempts, yields, the friend, outcomes, the food prop, keys. No node, no drawing.
## Keys (blob_lab.gd): N cycles the style (off, song, mirror, gift, playfight, ...), J starts or stops an attempt, the keys a style claims go to on_key().

const YieldBrain := preload("res://lab/blobs/core/yield_brain.gd")
const U := preload("res://lab/blobs/core/brain_util.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")

const FIRST := ["song", "mirror", "gift", "playfight", "copy"]
const FOOD_SPOTS := [Vector2(5, -8), Vector2(-5, -8), Vector2(0, -12), Vector2(8, -4), Vector2(-8, -4)]

var sim
var style_id := ""                 # "" = no bonding style on
var att := {}                      # the running attempt, {} when none
var last := {}                     # the outcome of the last attempt: {bond, bonded, seconds, misses, gave_up, turned_hostile, reason, trust}
var food = null                    # {pos: Vector2, state: "ground" | "carried" | "dropped" | "eaten", t} or null
var food_n := 0
var note := ""                     # one short line for the HUD ("no wild blob near")
var note_t := 0.0
var attempts := 0
var _yield_brain := YieldBrain.new()
var ctrl := {}                     # the player's controls of this tick (set by pre_step before the blobs move): the mouse styles read their clicks here
var greet := -1                    # id of a wild blob the player left-clicked: the blob walks to it and the attempt starts at the style's greet distance
var greet_t := 0.0                 # seconds since the last walk order of a greeting
var fruits: Array = []             # gift (default rules): [{pos, home, state: "ground" | "carried" | "dropped" | "eaten", t}] lying in the arena
var carried := -1                  # index of the fruit the player carries, -1 none
var fetch := -1                    # index of the fruit the player clicked: the blob is walking to it
var last_end_t := -99.0            # sim time the last attempt ended
var pops: Array = []               # [{id, text, t}]: a word over a creature that says why trust dropped ("too fast", "too close")

func reset() -> void:
	att = {}
	last = {}
	food = null
	note = ""
	greet = -1
	pops = []
	fruits = []
	carried = -1
	fetch = -1

func style():
	if style_id == "" or sim.registry == null:
		return null
	return sim.registry.get_item("bonds", style_id)

func style_ids() -> Array:
	var out: Array = []
	if sim.registry == null:
		return out
	for id in sim.registry.ordered("bonds", FIRST):
		var s = sim.registry.get_item("bonds", id)
		if s != null and s.has_method("update") and not str(id).begins_with("example"):
			out.append(id)
	return out

func set_style(id: String) -> void:
	if not att.is_empty():
		finish("stopped", "style changed")
	style_id = id if id == "" or sim.registry.get_item("bonds", id) != null else ""
	food = null
	fruits = []
	carried = -1
	fetch = -1

## Off, then each style, then off again. (dir -1 goes back.)
func cycle(dir: int = 1) -> String:
	var ids := style_ids()
	var all: Array = [""] + ids
	var i := all.find(style_id)
	set_style(all[posmod(i + dir, all.size())])
	return style_id

func say(text: String) -> void:
	note = text
	note_t = 3.0

# ---- the mouse: greeting by click, gait, pops, ground marks -------------------------------------------------------------------

## The wild blob (or yielded foe) whose body is at ground point `pos` (within its radius + 0.8 m), null when none.
func wild_at(pos: Vector2):
	var best = null
	var bd := 1e9
	for b in wild_blobs():
		var d: float = b.pos.distance_to(pos)
		if d <= b.r + 0.8 and d < bd:
			bd = d
			best = b
	return best

## Called by sim.step before the blobs move, with the player's controls of this tick.
func pre_step(c: Dictionary) -> void:
	ctrl = c
	for i in range(pops.size() - 1, -1, -1):
		pops[i].t = float(pops[i].t) - sim.dt
		if float(pops[i].t) <= 0.0:
			pops.remove_at(i)
	var s = style()
	if s == null or sim.player == null or not sim.player.alive:
		greet = -1
		return
	var dn = c.get("click", c.get("lmb_down", null))
	var moved: bool = (c.get("move", Vector2.ZERO) as Vector2).length() > 0.2
	if att.is_empty() and s.greets(self):
		if dn != null:
			var w = wild_at(dn.pos)
			greet = -1
			if w != null:
				match s.greet(self, w):
					"walk":
						greet = w.id
						greet_t = 0.0
						c.erase("click")                   # the click is the greeting, not a walk to the creature's own spot
						c.erase("lmb_down")
						c["move_to"] = _greet_point(s, w)
					"start":
						start(w, true)
		elif moved or c.has("rclick") or c.has("rmb_down"):
			greet = -1
		if greet >= 0:
			var gw = sim.blob_by_id(greet)
			if gw == null or not gw.alive or not (gw.wild or gw.yielding):
				greet = -1
			elif dn == null:
				greet_t += sim.dt
				if greet_t >= 0.4:                         # re-aim the walk: a creature moves
					greet_t = 0.0
					c["move_to"] = _greet_point(s, gw)
	elif not att.is_empty():
		greet = -1
	if dn != null:
		for r in sim.rules_on():
			if r.click(sim, c, dn):
				c.erase("click")
				c.erase("lmb_down")
				return
	if dn != null and s.clicks(self, c, dn):
		c.erase("click")                                   # the style took this click (a fruit put down): the blob does not also walk there
		c.erase("lmb_down")

## Where the player walks to greet `w`: on the line from it, a little inside the style's greet distance.
func _greet_point(s, w) -> Vector2:
	var from: Vector2 = sim.player.pos - w.pos
	return w.pos + (from.normalized() if from.length() > 0.01 else Vector2(0, -1)) * (s.greet_m(self) * 0.8 + w.r)

## The gait (0 walk, 1 run, 2 sprint) the bonding style wants for a click-move with `remaining` metres to go; -1 = the pointer's own.
func click_gait(b, remaining: float) -> int:
	var s = style()
	if s == null or b != sim.player:
		return -1
	return s.click_gait(self, att, remaining)

func halt_player() -> void:
	var st = sim.player.rs.get("pt", null)
	if st != null:
		st.dest = null
		st.hold = false

## A word over a creature for 1.4 s (a style says why trust dropped).
func pop(w, text: String) -> void:
	for q in pops:
		if int(q.id) == w.id and str(q.text) == text:
			q.t = 1.4
			return
	pops.append({"id": w.id, "text": text, "t": 1.4})

## What the style draws on the ground (the 3D view calls it after the fight style's own).
func draw_ground(view) -> void:
	var s = style()
	if s == null:
		return
	var w = sim.blob_by_id(int(att.wild)) if not att.is_empty() else nearest_wild()
	s.ground(view, self, att, w)

# ---- attempts -----------------------------------------------------------------------------------------------------------

func attempt_for(b):
	if not att.is_empty() and int(att.wild) == b.id:
		return att
	return null

func wild_blobs() -> Array:
	var out: Array = []
	for b in sim.blobs:
		if b.alive and (b.wild or b.yielding) and b.team == "foe":
			out.append(b)
	return out

func nearest_wild(max_gap: float = 1e9):
	var best = null
	var bd := max_gap
	for b in wild_blobs():
		var g: float = sim.gap(sim.player, b)
		if g < bd:
			bd = g
			best = b
	return best

## Why the player cannot bond right now because of its movement mode ("" when it can): in the air, dug in or under water or on a wall it cannot.
func player_block() -> String:
	var p = sim.player
	if p == null:
		return ""
	if p.under:
		return "cannot bond while hidden: surface first (X)"
	var st: String = sim.mcall(sim.mode_of(p), "state_of", [p], "")
	if st != "" and st != "none":
		return "cannot bond while digging: surface first"
	if p.z > 0.15:
		return "cannot bond in the air (%.0f m up): land first" % p.z
	return ""

## True when the bonding style takes `key` ("q", "e", "1" ...) right now (attempt running, or the gift food is at hand).
func claims_key(key: String) -> bool:
	var s = style()
	return s != null and s.claims(self, att, key)

func start(target = null, quiet := false) -> bool:
	var s = style()
	if s == null:
		if not quiet:
			say("no bonding style: press N")
		return false
	if not att.is_empty():
		return false
	if sim.player == null or not sim.player.alive:
		return false
	var blocked := player_block()
	if blocked != "":
		if not quiet:
			say(blocked)
		return false
	var w = target if target != null else nearest_wild(sim.tuning.get_f("bond.range"))
	if w == null:
		if not quiet:
			say("no wild blob near (a foe that yields also counts)")
		return false
	for r in sim.rules_on():                               # a scenario rule may refuse a greeting (the angry titan)
		var why: String = r.bond_refuse(sim, w)
		if why != "":
			if not quiet:
				say(why)
			pop(w, why)
			return false
	attempts += 1
	var head: float = sim.tuning.get_f("bond.yield_head") if w.yielding else 0.0
	att = {"n": attempts, "wild": w.id, "t": 0.0, "trust": head, "misses": 0, "style": style_id, "from_yield": w.yielding, "start_time": sim.time, "last_gain": 0.0}
	w.passive = true
	if w.yielding:
		w.brain_mem["until"] = sim.time + 1e6
	s.begin(self, att, w)
	sim.events.append({"type": "bond_start", "bond": style_id, "wild": w.id, "head": head})
	return true

func stop() -> void:
	if not att.is_empty():
		finish("stopped", "you stopped")

func add_trust(a: Dictionary, delta: float) -> void:
	if a.is_empty():
		return
	var before := float(a.trust)
	a.trust = clampf(before + delta, 0.0, 100.0)
	if a.trust > before + 0.0001:
		a["last_gain"] = a.t

## End the attempt: kind = bonded | gave_up | hostile | scared | stopped. `why` is a short reason for the marks and the HUD.
func finish(kind: String, why: String = "") -> void:
	if att.is_empty():
		return
	var w = sim.blob_by_id(int(att.wild))
	last_end_t = sim.time
	var out := {"bond": str(att.style), "bonded": kind == "bonded", "seconds": snappedf(float(att.t), 0.1), "misses": int(att.misses),
			"gave_up": kind in ["gave_up", "scared"], "turned_hostile": kind == "hostile", "reason": why, "trust": snappedf(float(att.trust), 0.1), "from_yield": bool(att.from_yield)}
	var s = sim.registry.get_item("bonds", str(att.style))
	att = {}
	last = out
	var handled := false
	if w != null and w.alive:
		for r in sim.rules_on():
			if r.bond_end(sim, w, kind, why, out):
				handled = true
	if w != null and w.alive and not handled:
		match kind:
			"bonded":
				_make_friend(w)
			"hostile":
				_become_hostile(w)
			"gave_up", "scared":
				var hostile: bool = kind == "gave_up" and s != null and s.hostile_on_give_up(self)
				if hostile:
					_become_hostile(w)
					last["turned_hostile"] = true
				else:
					_leave(w, kind == "scared")
			"stopped":
				if w.yielding:
					w.brain_mem["until"] = sim.time + sim.tuning.get_f("bond.yield_s")
	sim.events.append({"type": "bond_end", "kind": kind, "outcome": out})
	say({"bonded": "BONDED: it follows you now", "gave_up": "it gave up: %s" % why, "hostile": "it turned hostile", "scared": "you scared it", "stopped": "stopped"}[kind])

func _make_friend(w) -> void:
	sim.on_bonded(w)
	w.team = "friend"
	w.wild = false
	w.passive = false
	w.yielding = false
	w.mood = "calm"
	w.name = "friend"
	if sim.mode_of(w).id != "ground":
		sim.set_mode(w, "ground")                   # a friend made by bonding starts on the ground whatever mode the foe was in
	w.set_meta("bonded", true)
	sim.set_kit(w, sim.config.player_kit)
	sim.set_brain(w, "friend")
	w.hp = maxf(w.hp, w.hp_max * sim.tuning.get_f("bond.friend_hp"))
	w.stun = 0.0
	w.fear = 0.0
	if sim.style != null:
		sim.style.reset(sim, w)
	if sim.fight.state == "on":
		var foes := 0
		for b in sim.blobs:
			if b.team == "foe" and b.alive:
				foes += 1
		if foes == 0:
			sim.fight.state = "bonded"
			sim.fight.ttk = sim.fight.t

func _become_hostile(w) -> void:
	w.wild = false
	w.passive = false
	w.yielding = false
	w.mood = "angry"
	sim.set_brain(w, "brawler")
	w.say("angry")

func _to_wild(w) -> void:
	w.wild = true
	w.passive = true
	w.yielding = false
	sim.set_brain(w, "wild")

## The blob walks away (scared: runs) for bond.leave_s; a yielding foe becomes a wild one that leaves.
func _leave(w, scared: bool) -> void:
	if not (w.brain != null and w.brain_id == "wild"):
		_to_wild(w)
	w.brain_mem["home"] = w.pos
	w.brain_mem["leave_until"] = sim.time + sim.tuning.get_f("bond.leave_s")
	set_mood(w, "scared" if scared else "wary", sim.tuning.get_f("bond.leave_s") + 2.0)

func set_mood(w, mood: String, secs: float) -> void:
	w.mood = mood
	w.brain_mem["mood_until"] = sim.time + secs

## A foe's fight resumes (its yield ran out).
func resume(w) -> void:
	var mem: Dictionary = w.brain_mem
	w.yielding = false
	w.passive = false
	w.mood = ""
	if mem.has("prev_id"):
		sim.set_brain(w, str(mem.prev_id))
		w.brain_mem = mem.get("prev_mem", {})
	else:
		sim.set_brain(w, "brawler")

func wild_ctrl(w, dt: float) -> Variant:
	var a = attempt_for(w)
	var s = style()
	if a == null or s == null:
		return null
	return s.wild_ctrl(self, a, w, dt)

# ---- yields ---------------------------------------------------------------------------------------------------------------

func _yields() -> void:
	if style_id == "" or sim.tuning.get_i("bond.yield_on") == 0:
		return
	var thr: float = sim.tuning.get_f("bond.yield_hp")
	for b in sim.blobs:
		if b.alive and b.team == "foe" and not b.wild and not b.yielding and b.hp > 0.0 and b.hp <= b.hp_max * thr and not b.has_meta("yielded"):
			_yield(b)

func _yield(b) -> void:
	b.set_meta("yielded", true)
	if b.z > 0.0 or b.under or sim.mode_of(b).id != "ground":
		sim.set_mode(b, "ground")                   # a flyer lands, a digger surfaces, a swimmer climbs out: it waits where you can reach it
	sim.cancel_move(b)
	b.pending = {}
	b.yielding = true
	b.passive = true
	b.mood = "yield"
	var mem := {"prev_brain": b.brain, "prev_id": b.brain_id, "prev_mem": b.brain_mem, "until": sim.time + sim.tuning.get_f("bond.yield_s")}
	b.brain = _yield_brain
	b.brain_id = "yield"
	b.brain_mem = mem
	b.say("yields")
	sim.events.append({"type": "yield", "id": b.id})

# ---- the friend made by a bond: the food prop -------------------------------------------------------------------------------

func _food_step(dt: float) -> void:
	if style_id != "gift" or sim.tuning.get_i("gift.classic") == 0:
		food = null                                         # the default gift rules keep their fruit in `fruits` (bonds/gift.gd tick)
		return
	if food == null:
		food = {"pos": FOOD_SPOTS[food_n % FOOD_SPOTS.size()], "state": "ground", "t": 0.0}
		food_n += 1
		return
	food.t += dt
	match str(food.state):
		"carried":
			food.pos = sim.player.pos + sim.player.fwd() * 0.8
		"eaten":
			if food.t > 1.0:
				food = null

func food_near_player(max_d: float = 1.8) -> bool:
	return food != null and str(food.state) in ["ground", "dropped"] and sim.player.pos.distance_to(food.pos) <= max_d

# ---- the step -------------------------------------------------------------------------------------------------------------

func step(dt: float) -> void:
	note_t = maxf(0.0, note_t - dt)
	for b in sim.blobs:
		b.squash = move_toward(b.squash, 1.0, dt * 2.5)
		b.lift = move_toward(b.lift, 0.0, dt * 4.0)
	_yields()
	_food_step(dt)
	var s = style()
	if s == null:
		return
	s.tick(self, dt)
	if greet >= 0 and att.is_empty():
		var gw = sim.blob_by_id(greet)
		if gw != null and sim.gap(sim.player, gw) <= s.greet_m(self):
			greet = -1
			if start(gw, true):
				halt_player()
	if att.is_empty():
		var w = nearest_wild(sim.tuning.get_f("bond.range"))
		if w != null and not w.yielding and sim.time > float(w.brain_mem.get("leave_until", 0.0)) and s.auto_start(self, w):
			start(w, true)
		return
	var w2 = sim.blob_by_id(int(att.wild))
	if w2 == null or not w2.alive or sim.player == null or not sim.player.alive:
		finish("stopped", "it is gone" if w2 == null or not w2.alive else "you are down")
		return
	var lost := player_block()
	if lost != "":
		finish("stopped", lost)                     # you took off, dug in or dived while it ran
		return
	att.t += dt
	s.update(self, att, w2, dt)
	if not att.is_empty() and float(att.trust) >= 100.0:
		finish("bonded", "trust 100")

## Called by sim.resolve_hit for every hit (before a death is decided).
func on_hit(e: Dictionary) -> void:
	var s = style()
	if s == null:
		return
	if not att.is_empty():
		s.on_any_hit(self, att, e)
	var d = sim.blob_by_id(int(e.def))
	var a = sim.blob_by_id(int(e.att))
	if d == null or a == null or not d.wild or d.team != "foe" or a.team == "foe":
		return
	var at = attempt_for(d)
	if at != null and s.on_hit(self, at, d, e):
		return
	if at != null:
		finish("hostile", "you hit it")
	else:
		_become_hostile(d)
		sim.events.append({"type": "turned_hostile", "id": d.id})

## A key the style claims (see bond_base.claims). `stamp` = the press time in the attempt clock (use now(frac) from the lab).
func on_key(key: String, stamp: float) -> bool:
	var s = style()
	if s == null:
		return false
	if not s.claims(self, att, key):
		return false
	var w = sim.blob_by_id(int(att.wild)) if not att.is_empty() else null
	s.key(self, att, w, key, stamp)
	return true

## The attempt clock for a key press that arrives `frac` (0..1) of a tick after the last step.
func now(frac: float) -> float:
	return (float(att.t) + clampf(frac, 0.0, 1.0) * sim.dt) if not att.is_empty() else 0.0

func player_speed() -> float:
	return sim.player.vel.length() if sim.player != null else 0.0

## A hop, bow or throat pulse for the view (the view reads b.lift and b.squash).
func pulse(b, squash_to: float = 1.18) -> void:
	b.squash = squash_to
