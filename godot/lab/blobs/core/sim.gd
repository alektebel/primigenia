extends RefCounted
## The blob lab's world: blobs, projectiles, the 60 Hz step, the combat rules of the game's move table, and the plug-in calls.
## Fixed step (call step(1/60) from _physics_process). Not bit-deterministic, but one seed replays a session closely (rng is only used here).
## Numbers: the move table and counters are the C ones (core/src/combat.c, copied to data/); the rest is in data/tunables with its source.
## Plug-ins used here: style (intent, ready, allows, adjust_move, on_start, camera), mode (move, can_start), foe brains (ctrl).

const Chase := preload("res://lab/blobs/core/chase.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Bonding := preload("res://lab/blobs/core/bonding.gd")
const FightStats := preload("res://lab/blobs/core/fight_stats.gd")
const Impact := preload("res://lab/blobs/core/impact.gd")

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
const UNDER_HITS := ["stomp"]       # starting value: the moves that reach a blob that is underground / under water (a circle that shakes the ground)
const SAFE_DROP := 2.0              # flight_test.gd SAFE_DROP: metres of fall that cost nothing
const DAMAGE_PER_M := 6.0           # flight_test.gd DAMAGE_PER_M: hp per metre of fall above SAFE_DROP (placeholder there too)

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
var config := {"player_kit": "biter", "player_size": "medium", "foe_kit": "bite_only", "foe_brain": "brawler", "foe_size": "medium", "n_foes": 1, "n_friends": 0, "foe_mode": "ground", "foe_mix": [], "n_wild": 0, "foe_list": [],
		"arena": {}, "player_at": null, "player_hp": 1.0, "friends_at": []}      # arena / player_at / player_hp / friends_at: a scenario's layout (experience.gd)
var scenario := {}                  # the scenario preset on screen ({} none): its rules read their own settings from it (waves, nest, exit, titan ...)
var scenario_id := ""               # its id (marks and cards record it)
var totals := {"hits_given": 0, "hits_taken": 0}
var auto_reset := true
var dt := 1.0 / 60.0                # the step length of the last step() (plug-ins read it)
var bonding                         # core/bonding.gd: the bonding layer (stage 3)
var impact                          # core/impact.gd: hit-stop, knockback, interrupts, the opening (the impact pass; off unless impact.on = 1)
var rules: Array = []               # the experience rules switched on (rules/<id>.gd instances, in the order of the preset)
var exp_id := ""                    # the experience on screen ("" none)
var stats = FightStats.new()        # the numbers of this fight (result card)
var last_card := {}                 # the card of the last finished fight
var card_seq := 0                   # bumps when a card is made
var hit_tags: Array = []            # words the rules put on the damage number of the hit being resolved
var call_state := {"mode": "free", "target": -1, "until": 0.0}      # the call rule: friends obey it (foes/friend.gd)

func _init(d, t, reg) -> void:
	data = d
	tuning = t
	registry = reg
	bonding = Bonding.new()
	bonding.sim = self
	impact = Impact.new(self)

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
	b.hp_max = tuning.get_f("global.hp_medium") * float(SIZE_HP.get(size, 1.0)) * (tuning.get_f("global.foe_hp_k") if team == "foe" and brain_id != "wild" else (tuning.get_f("global.player_hp_k") if team == "player" else 1.0))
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
	if team == "foe" and registry != null:
		b.mode = registry.get_item("modes", "ground" if b.wild else str(config.foe_mode))   # a wild blob (bonding) always walks
	blobs.append(b)
	return b

# ---- movement modes (one per blob: yours is `mode`, a foe's is its own) ---------------------------------------------------

func mode_of(b):
	return b.mode if b.mode != null else mode

## Calls an optional function of a mode (a plug-in written for stage 1 has only title, can_start and move).
func mcall(md, fn: String, args: Array = [], dflt = null):
	return md.callv(fn, args) if md != null and md.has_method(fn) else dflt

## Puts `b` in the mode `id` (leaves the old one, enters the new: a mode may move the blob to its place in the arena).
func set_mode(b, id: String) -> void:
	var m = registry.get_item("modes", id) if registry != null else null
	if m == null:
		return
	var old = mode_of(b)
	if old != null:
		mcall(old, "exit", [self, b])
	if b.team == "foe":
		b.mode = m
	elif b == player:
		mode = m
	else:
		b.mode = m
	b.z = 0.0
	b.vz = 0.0
	b.under = false
	b.bank = 0.0
	b.ms = {}
	mcall(m, "enter", [self, b])

## Sets the mode of your blob (and your friends) or of the foes; the foes' mode is kept in config for the next restart.
func set_player_mode(id: String) -> void:
	var m = registry.get_item("modes", id)
	if m == null:
		return
	for b in blobs:
		if b.team != "foe" and not b.has_meta("bonded"):      # a friend made by a bond stays on the ground
			set_mode(b, id)
	mode = m

func set_foe_mode(id: String) -> void:
	if registry.get_item("modes", id) == null:
		return
	config.foe_mode = id
	config.foe_mix = []
	var i := 0
	for b in blobs:
		if b.team == "foe" and not b.has_meta("extra_wild"):
			set_mode(b, id)
			var slot: int = i
			i += 1
			b.ms["slot"] = slot

func enter_all_modes() -> void:
	var i := 0
	for b in blobs:
		b.ms = {}
		if b.team == "foe":
			b.ms["slot"] = i
			i += 1
		mcall(mode_of(b), "enter", [self, b])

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
	Arena.set_layout(config.get("arena", {}))
	var pat = config.get("player_at", null)
	var p0: Vector2 = Vector2(float(pat[0]), float(pat[1])) if pat is Array else Vector2(0, -7)
	player = spawn("player", config.player_kit, config.player_size, "", p0, 0.0)
	player.hp = player.hp_max * clampf(float(config.get("player_hp", 1.0)), 0.05, 1.0)
	for i in int(config.n_foes):
		var a := (float(i) - float(int(config.n_foes) - 1) * 0.5) * 0.9
		var fl: Array = config.get("foe_list", [])
		var fe: Dictionary = fl[i] if i < fl.size() else {}                 # a preset's own foe: brain, kit, size (and `at`: [x, z])
		var at: Vector2 = Vector2(sin(a), cos(a)) * 7.0 + Vector2(0, 0)
		var fyaw := PI
		if fe.get("at", null) is Array:
			at = Vector2(float(fe.at[0]), float(fe.at[1]))
			fyaw = atan2(p0.x - at.x, p0.y - at.y)
		var f = spawn("foe", str(fe.get("kit", config.foe_kit)), str(fe.get("size", config.foe_size)), str(fe.get("brain", config.foe_brain)), at, fyaw)
		f.name = str(fe.get("name", "foe%d" % (i + 1)))
		if fe.has("hp"):                                                    # a scenario's own health for this foe (prey, a raider ...), not scaled by foe_hp_k
			f.hp_max = float(fe.hp)
			f.hp = f.hp_max
		var mix: Array = config.foe_mix
		if i < mix.size():                                  # foes of mixed modes (Shift+I): each has its own mode, kit and brain
			_give_mode(f, str(mix[i]))
	for i in int(config.get("n_wild", 0)):                 # extra wild blobs (bonding) next to foes that are in another movement mode
		var wb = spawn("foe", config.foe_kit, "medium", "wild", Vector2(-9.0 + 4.0 * i, 3.0), PI)
		wb.name = "wild"
		wb.set_meta("extra_wild", true)
	for i in int(config.n_friends):
		var fa: Array = config.get("friends_at", [])
		var g = spawn("friend", config.player_kit, "medium", "friend", Vector2(float(fa[i][0]), float(fa[i][1])) if i < fa.size() else Vector2(-2.5 - 1.5 * i, -8.0), 0.0)
		g.name = "friend%d" % (i + 1)
	if style != null:
		for b in blobs:
			style.reset(self, b)
	bonding.reset()
	impact.reset()
	enter_all_modes()
	call_state = {"mode": "free", "target": -1, "until": 0.0}
	stats.start()
	stats.begin(self)
	for r in rules:
		r.reset(self)

## A wild blob became your friend (core/bonding.gd). When the scenario carries friends over (loop, or "get stronger"), the fight now starts with it: one more friend
## and one wild blob fewer, so every restart builds the same fight.
func on_bonded(w) -> void:
	if not bool(config.get("carry", false)):
		return
	config.n_friends = int(config.n_friends) + 1
	if w.has_meta("extra_wild"):
		config.n_wild = maxi(int(config.get("n_wild", 0)) - 1, 0)
		return
	var fl: Array = config.get("foe_list", [])
	for i in fl.size():
		if str(fl[i].get("name", "")) == w.name and str(fl[i].get("brain", "")) == "wild":
			fl.remove_at(i)
			config.n_foes = int(config.n_foes) - 1
			return

## Puts a foe in mode `id` with that mode's kit and brain (when it has them).
func _give_mode(f, id: String) -> void:
	var m = registry.get_item("modes", id)
	if m == null:
		return
	f.mode = m
	var k: String = mcall(m, "kit_id", [], "")
	var br: String = mcall(m, "foe_brain", [], "")
	if k != "":
		set_kit(f, k)
	if br != "" and not f.wild:
		set_brain(f, br)

func add_foe() -> void:
	if int(config.n_foes) < 4:
		config.n_foes = int(config.n_foes) + 1
		if not (config.foe_mix as Array).is_empty():
			config.foe_mix.append(config.foe_mode)
		_add_one("foe")

## Adds a foe in the mode `id` (up to 4 foes): the foes then have mixed modes until Shift+M sets them all alike again.
func add_foe_in(id: String) -> void:
	if int(config.n_foes) >= 4:
		return
	if (config.foe_mix as Array).is_empty():
		for i in int(config.n_foes):
			config.foe_mix.append(config.foe_mode)
	config.n_foes = int(config.n_foes) + 1
	config.foe_mix.append(id)
	reset_fight()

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
	var nb = blobs[blobs.size() - 1]
	nb.ms = {"slot": int(config.n_foes) - 1} if team == "foe" else {}
	mcall(mode_of(nb), "enter", [self, nb])

func apply_foe_config() -> void:
	config.foe_list = []                                  # K / O / Z by hand: every foe is alike again
	for b in blobs:
		if b.team == "foe" and not b.has_meta("extra_wild"):
			set_kit(b, config.foe_kit)
			set_brain(b, config.foe_brain)

# ---- queries -----------------------------------------------------------------------------------------------------

func blob_by_id(id: int):
	for b in blobs:
		if b.id == id:
			return b
	return null

## The pointer's new mouse layout is on: its escape rules (chase give-up, soft body push, no slow on hit, invulnerable dash start) apply.
func escape_on() -> bool:
	return style != null and style.id == "pointer" and tuning.get_i("pointer.layout") == 1

func enemies_of(b) -> Array:
	var out: Array = []
	for o in blobs:
		if o.alive and o.is_enemy_of(b) and not ((o.passive or (o.brain_id == "sentry" and not bool(o.brain_mem.get("angry", false)))) and b.team == "friend"):     # a friend leaves a calm wild blob, a yielding foe and a sentry that sleeps alone
			out.append(o)
	return out

func gap(a, b) -> float:
	return a.pos.distance_to(b.pos) - a.r - b.r

## Distance from a's centre to b's surface: the game's "reach" (combat.h: user centre -> target surface) is compared with this.
func cs(a, b) -> float:
	return a.pos.distance_to(b.pos) - b.r

## A blob that is underground or under water is not seen by foes (unless dig.foe_sees = 1).
func hidden(o) -> bool:
	return o.under and tuning.get_i("dig.foe_sees") == 0

func nearest_enemy(b, max_gap: float = 1e9):
	if b.team == "foe" and not b.wild and not b.passive and tuning.get_i("friend.tie_reach_m") >= 0:       # a friend that ties this foe up draws its attacks (foes/friend.gd, friend.fight_on)
		for f in blobs:
			if f.team == "friend" and f.alive and int(f.rs.get("tie", -1)) == b.id and gap(b, f) <= tuning.get_f("friend.tie_reach_m"):
				return f
	var best = null
	var bd := max_gap
	for o in enemies_of(b):
		if hidden(o):
			continue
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

# ---- experience rules ---------------------------------------------------------------------------------------------

## The rules that are switched on (in the preset and `<id>.on` = 1).
func rules_on() -> Array:
	var out: Array = []
	for r in rules:
		if tuning.get_i(r.id + ".on") == 1:
			out.append(r)
	return out

func rule(id: String):
	for r in rules:
		if r.id == id:
			return r
	return null

func rule_counters() -> Dictionary:
	var out := {}
	for r in rules_on():
		var c: Dictionary = r.counters()
		for k in c:
			out[k] = c[k]
	return out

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
	bonding.pre_step(ctrl_player)    # the mouse bonding styles read the clicks here (and may add a walk order)
	for b in blobs:
		if b.alive:
			_step_blob(b, dt, ctrl_player)
	_step_projectiles(dt)
	_collide(dt)
	if impact.on():
		impact.step(dt)
	for r in rules_on():
		r.step(self, dt)
	bonding.step(dt)
	stats.step(self, dt)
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
		if b.team == "foe" and escape_on():
			ctrl = Chase.apply(self, b, ctrl)               # pointer layout 1: a foe that chased too long gives up and circles
	else:
		ctrl = {}
	var it: Dictionary = style.intent(self, b, ctrl) if style != null else {}
	var md = mode_of(b)
	it["ctrl"] = ctrl
	for r in rules_on():
		r.adjust_intent(self, b, ctrl, it)
	mcall(md, "adjust_intent", [self, b, ctrl, it])
	if b.carried_by >= 0:
		_carried(b)
		b.ground_y = Arena.ground_y(b.pos.x, b.pos.y)
		return
	if b.controllable():
		_requests(b, it)
	_pending(b, dt)
	_move(b, it, dt)
	if b.rs.has("ikb"):
		impact.step_kb(b, dt)
	_turn(b, it, dt)
	_combat(b, dt)
	b.ground_y = Arena.ground_y(b.pos.x, b.pos.y)

## A small foe dragged by a flyer's swoop_grab: it follows the flyer until the move ends.
func _carried(b) -> void:
	var c = blob_by_id(b.carried_by)
	if c == null or not c.alive or c.move != "swoop_grab" or c.phase != Blob.PH_ACTIVE:
		b.carried_by = -1
		b.z = 0.0
		b.down = maxf(b.down, 0.5)
		return
	b.vel = Vector2.ZERO
	cancel_move(b)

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
	stats.on_dot(self, b, amount)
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
	b.z = 0.0
	b.vz = 0.0
	b.under = false
	b.carried_by = -1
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
	var why_lab := _lab_needs(b, m)
	if why_lab != "":
		return why_lab
	for r in rules_on():
		var w: String = r.can_start(self, b, id)
		if w != "":
			return w
	var md = mode_of(b)
	if md != null:
		var w: String = md.can_start(self, b, m)
		if w != "":
			return w
	if tuning.get_i("global.stamina_on") == 1 and b.stamina < float(m.stamina):
		return "no stamina"
	return ""

## The generic needs a move row may name in its `lab` block: `min_z` (metres of height), `mode` (a mode id or a list), `state` ("under", "wall", "water").
func _lab_needs(b, m: Dictionary) -> String:
	var lab: Dictionary = m.get("lab", {})
	if lab.is_empty():
		return ""
	if lab.has("mode"):
		var want = lab.mode
		var ids: Array = want if want is Array else [want]
		if mode_of(b).id not in ids:
			return "needs %s mode (M)" % " or ".join(ids)
	if lab.has("min_z") and b.z < float(lab.min_z):
		return "needs height (%d m)" % int(lab.min_z)
	match str(lab.get("state", "")):
		"under":
			if not b.under:
				return "dig in first (X)"
		"wall":
			if not bool(b.ms.get("wall", false)):
				return "needs a wall (walk into it, Space)"
		"water":
			if not Arena.in_water(b.pos):
				return "needs water"
			if Arena.POND[2] - b.pos.distance_to(Vector2(Arena.POND[0], Arena.POND[1])) > tuning.get_f("swim.edge_m"):
				return "go to the water's edge"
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
	snap.z0 = b.z
	for r in rules_on():
		r.adjust_move(self, snap, b)
	stats.on_move_start(self, b, snap)
	if impact.on():
		impact.on_start(b, snap)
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
	mcall(mode_of(b), "on_start", [self, b, id, snap])
	for r in rules_on():
		r.on_start(self, b, id, snap)
	return true

func _snapshot(m: Dictionary) -> Dictionary:
	var lab: Dictionary = m.get("lab", {})
	return {"id": m.id, "kind": str(lab.get("kind", "cone")), "flags": (m.flags as Array).duplicate(), "windup_s": float(m.windup) * TICK,
			"active_s": maxf(float(m.active), 0.5) * TICK, "rec_s": float(m.recovery) * TICK, "reach": float(m.reach), "arc": float(m.arc),
			"damage": float(m.damage), "status": str(m.status), "status_ticks": int(m.status_ticks), "lunge": 0.0,
			"proj_speed": float(lab.get("proj_speed", 12.0)), "proj_count": int(lab.get("proj_count", 1)), "proj_spread": float(lab.get("proj_spread", 0.0)),
			"jab": false, "lab": lab.duplicate(), "z0": 0.0, "zA": 0.0}

func start_dash(b, dirv: Vector2) -> bool:
	if b.dash_t > 0.0 or b.dash_cd > 0.0 or not b.controllable() or b.move != "" or not mcall(mode_of(b), "dash_ok", [self, b], true):
		return false
	b.dash_dir = dirv.normalized()
	b.dash_t = tuning.get_f("melee.dash_s")
	b.dash_cd = tuning.get_f("melee.dash_cd_s")
	if tuning.get_i("melee.dash_invuln") == 1:
		b.invuln = b.dash_t
	return true

func cancel_move(b) -> void:
	if b.move != "":
		stats.on_move_end(b)
	b.ms.erase("carry")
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
	var dashing: bool = b.move != "" and b.phase == Blob.PH_ACTIVE and b.mv.kind in ["dash", "dodge", "drop"]
	if dashing:
		return                              # _combat moves the body
	var w := it
	if b.fear > 0.0:                        # a feared blob runs from whoever scared it
		var src = blob_by_id(b.fear_src)
		if src != null:
			w = {"move": (b.pos - src.pos).normalized(), "gait": 1, "move_k": 1.0}
	elif not b.controllable():
		w = {"move": Vector2.ZERO, "gait": 0, "move_k": 0.0}
	var md = mode_of(b)
	if md != null:
		md.move(self, b, w, dt)
	if b.kb != Vector2.ZERO:
		_advance(b, b.kb * dt)

func _advance(b, delta: Vector2) -> void:
	b.pos += delta

func _turn(b, it: Dictionary, dt: float) -> void:
	if b.move != "" and b.phase == Blob.PH_ACTIVE and b.mv.kind in ["dash", "dodge", "drop"]:
		return
	if b.dash_t > 0.0 or not b.controllable():
		return
	if mcall(mode_of(b), "turn", [self, b, it, dt], false):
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
	m.zA = b.z
	if m.lab.get("surface", false):                    # ambush, lunge from water: the blob comes up for the hit
		b.under = false
	if str(m.lab.get("state", "")) == "wall":          # a leap off the wall: it lets go
		b.ms["wall"] = false
	if m.kind == "projectile":
		_spawn_projectiles(b)
	elif m.kind == "dash":
		if not bool(m.lab.get("keep_dir", false)):
			b.dir = b.fwd()
		if float(m.lab.get("slope", 0.0)) > 0.0 and not bool(m.lab.get("keep_dir", false)):
			_dive_aim(b)
	elif m.kind == "drop":
		b.vz = 0.0

## Aim help of a stoop (fly.dive_aim_deg, like the melee aim help): the dive line turns toward the nearest foe inside that half-cone of the heading.
func _dive_aim(b) -> void:
	var cone := deg_to_rad(tuning.get_f("fly.dive_aim_deg"))
	if cone <= 0.0:
		return
	var best = null
	var bd := 1e9
	for e in enemies_of(b):
		if hidden(e):
			continue
		var d: Vector2 = e.pos - b.pos
		if absf(Shapes.angle_diff(b.yaw, atan2(d.x, d.y))) <= cone and d.length() < bd:
			bd = d.length()
			best = e
	if best != null:
		b.dir = (best.pos - b.pos).normalized()
		b.yaw = Shapes.yaw_of(b.dir)

## Can `att` reach `e` with the move row `m` right now? Height gate (cones, circles and dashes reach only within global.reach_h of the attacker's
## height) and the underground rule (only UNDER_HITS reach a blob that is dug in).
func can_hit(att, e, m: Dictionary) -> bool:
	if e.under and str(m.id) not in UNDER_HITS:
		return false
	var gate: float = tuning.get_f("global.reach_h")
	if float(m.get("lab", {}).get("slope", 0.0)) > 0.0:       # a stoop or a leap lands on the body: the gate is the body's height
		gate = maxf(gate, e.height() + 0.3)
	return absf(att.z - e.z) <= gate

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
		"drop":
			_drop_step(b, dt)

func _drop_step(b, dt: float) -> void:
	var m: Dictionary = b.mv
	var g: float = tuning.get_f("global.gravity")
	b.vz -= g * dt
	b.z += b.vz * dt
	var floor_z := maxf(Arena.branch_top(b.pos, minf(b.z + 0.05, float(m.zA) - 0.3), 0.0), 0.0)     # not the branch it started on
	if b.z <= floor_z:
		var lost: float = m.zA - floor_z
		b.z = floor_z
		b.vz = 0.0
		var mm := m.duplicate()
		mm.damage = float(m.damage) + float(m.lab.get("dmg_per_m", 0.0)) * maxf(lost, 0.0)
		mm.height_lost = lost
		for e in enemies_of(b):
			if e.under or absf(e.z - floor_z) > tuning.get_f("global.reach_h"):
				continue
			if Shapes.in_cone(b.pos, b.yaw, m.reach, TAU, e.pos, e.r, tuning.get_f("global.lateral_slack")):
				resolve_hit(b, e, mm, 1.0, false)
		if lost > SAFE_DROP:
			land_hurt(b, lost, false)
		b.phase = Blob.PH_RECOVERY
		b.t = 0.0
		events.append({"type": "land", "id": b.id, "pos": b.pos, "t": time})

## A fall: hp lost above SAFE_DROP at DAMAGE_PER_M (flight_test.gd, placeholders there too), `slip` adds a short knockdown.
func land_hurt(b, height: float, slip: bool) -> void:
	var over: float = maxf(0.0, height - SAFE_DROP) * tuning.get_f("global.fall_dmg_per_m")
	if over > 0.0:
		b.hp -= over
		b.flash = 0.12
		b.hits_taken += 1
		events.append({"type": "hit", "att": b.id, "def": b.id, "dmg": over, "effect": "fall", "move": "fall", "pos": b.pos, "t": time})
		if b.hp <= 0.0 and b.alive:
			_die(b, -1)
	if slip or over > 0.0:
		b.down = maxf(b.down, 0.5)
		cancel_move(b)

func _melee_hits(b) -> void:
	var m: Dictionary = b.mv
	var sweep: bool = "sweep" in m.flags
	var slack = tuning.get_f("global.lateral_slack")
	var cands: Array = []
	for e in enemies_of(b):
		if b.hit_set.has(e.id):
			continue
		if can_hit(b, e, m) and Shapes.in_cone(b.pos, b.yaw, m.reach, m.arc, e.pos, e.r, slack, m.kind == "back_cone"):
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
	if b.z < 2.6:
		for r in Arena.rocks():
			if np.distance_to(r.pos) < r.r + b.r:
				b.travelled = m.reach                       # a rock stops the run
				return
	b.pos = np
	b.vel = dv * speed
	b.travelled += step_len
	var lab: Dictionary = m.lab
	var slope := float(lab.get("slope", 0.0))
	if slope > 0.0:                                         # a stoop or a leap: height is lost along the line
		b.z = maxf(0.0, float(m.zA) - b.travelled * slope)
	if lab.get("swoop", false):
		b.z = move_toward(b.z, tuning.get_f("fly.swoop_z"), 12.0 * dt)
	if b.carried_by < 0 and b.ms.has("carry"):
		_swoop_carry(b)
	if hits:
		var cg = tuning.get_f("global.contact_gap")
		var best = null
		var bg := 1e9
		for e in enemies_of(b):
			var g := gap(b, e)
			if g <= cg and g < bg and not b.hit_set.has(e.id) and can_hit(b, e, m):
				best = e
				bg = g
		if best != null:
			b.hit_set[best.id] = true
			var mm: Dictionary = m
			if float(lab.get("dmg_per_m", 0.0)) > 0.0:
				mm = m.duplicate()
				mm.height_lost = maxf(0.0, float(m.zA) - b.z)
				mm.damage = float(m.damage) + float(lab.dmg_per_m) * mm.height_lost
			resolve_hit(b, best, mm, 1.0, false)
			if lab.get("swoop", false) and best.size == "small" and best.alive:
				best.carried_by = b.id                       # a small foe is dragged along until the pass ends
				best.z = b.z
				b.ms["carry"] = best.id
				cancel_move(best)
				return
			b.phase = Blob.PH_RECOVERY                  # a dash ends on contact
			b.t = 0.0
			b.vel = Vector2.ZERO
			if slope > 0.0:                             # a stoop or a leap that lands on its target: the diver is on the ground now
				b.z = best.z
				b.ms["fly"] = false
				b.ms["wall"] = false
	if slope > 0.0 and b.z <= 0.0 and b.phase == Blob.PH_ACTIVE:
		b.ms["fly"] = false                              # on the ground again: the rest is recovery, exposed
		b.ms["wall"] = false
		b.phase = Blob.PH_RECOVERY
		b.t = 0.0
		b.vel = Vector2.ZERO

func _swoop_carry(b) -> void:
	var e = blob_by_id(int(b.ms.carry))
	if e == null or not e.alive or e.carried_by != b.id:
		b.ms.erase("carry")
		return
	e.pos = b.pos + b.dir * (b.r + e.r + 0.05)
	e.z = b.z

## The foe nearest to the line of fire (within about 30 degrees and the move's reach + 2 m) that is not hidden: what a shot is aimed at in height.
func _aim_target(b, m: Dictionary):
	var best = null
	var bd := 1e9
	for e in enemies_of(b):
		if hidden(e):
			continue
		var d: Vector2 = e.pos - b.pos
		var l := d.length()
		if l > float(m.reach) + b.r + 2.0:
			continue
		if absf(Shapes.angle_diff(b.yaw, atan2(d.x, d.y))) > 0.5:
			continue
		if l < bd:
			bd = l
			best = e
	return best

func _spawn_projectiles(b) -> void:
	var m: Dictionary = b.mv
	var n := int(m.proj_count)
	var y0: float = b.z + b.height() * 0.45
	var yaw: float = b.yaw
	var vy := 0.0                                   # metres of height per metre travelled
	var tgt = _aim_target(b, m)
	if tgt != null and (tgt.z > 0.5 or b.z > 0.5):
		var aim: Vector2 = tgt.pos
		if tgt.z > 0.5 and tuning.get_i("global.proj_lead") == 1:     # lead a flyer: where it will be when the ball arrives (two passes)
			for i in 2:
				var tt: float = aim.distance_to(b.pos) / maxf(float(m.proj_speed), 1.0)
				aim = tgt.pos + tgt.vel * tt
		var dd: Vector2 = aim - b.pos
		yaw = atan2(dd.x, dd.y)
		vy = (tgt.z + tgt.height() * 0.5 - y0) / maxf(dd.length(), 0.5)
	elif b.z > 0.5:
		vy = -y0 / (float(m.reach) * 0.7)           # fired from the air at nothing: it comes down to the ground at 70 % of its range
	for i in n:
		var a: float = yaw + float(m.proj_spread) * (float(i) - float(n - 1) * 0.5)
		var d := Shapes.dir_of(a)
		projs.append({"pos": b.pos + d * (b.r + 0.1), "dir": d, "speed": m.proj_speed, "left": m.reach + b.r, "owner": b.id, "mv": m, "dmg_k": 1.0 / float(n),
				"y": y0, "vy": vy, "age": 0.0})

func _step_projectiles(dt: float) -> void:
	var keep: Array = []
	var pr = tuning.get_f("global.proj_radius")
	for p in projs:
		var owner = blob_by_id(p.owner)
		var step_len: float = minf(p.speed * dt, p.left)
		var np: Vector2 = p.pos + p.dir * step_len
		var ny: float = p.y + p.vy * step_len
		var dead = p.left <= 0.0
		if Arena.line_blocked(p.pos, np) and p.y < 2.5:
			dead = true
		if ny <= 0.0:
			dead = true                                 # it hit the ground
		if not dead and owner != null:
			for e in enemies_of(owner):
				if e.under or ny < e.z - pr or ny > e.z + e.height() + pr:
					continue
				if Shapes.seg_dist(e.pos, p.pos, np) < e.r + pr:
					resolve_hit(owner, e, p.mv, p.dmg_k, true)
					dead = true
					break
		p.pos = np
		p.y = ny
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
		if d == player and att.move != "":
			d.rs["inv_abs"] = {"id": att.id, "mv": att.mv}         # an attack the start of a dash swallowed: the impact pass counts it as dodged
		return {"hit": false, "dmg": 0.0, "effect": "invulnerable"}
	var g := gap(att, d)
	hit_tags = []
	var rule_k := 1.0
	for r in rules_on():
		rule_k *= r.damage_k(self, att, d, m)
	var imp: bool = impact.on()
	if imp:
		rule_k *= impact.damage_k(att, d, m)
	var base: float = m.damage * dmg_k * rng.randf_range(0.9, 1.1) * _flank(att, d) * rule_k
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
		d.flash = tuning.get_f("global.flash_s")
		att.hits_given += 1
		att.dmg_dealt += dmg
		if att.team == "friend" and d.team == "foe":
			events.append({"type": "friend_hit", "id": att.id, "pos": d.pos, "dmg": dmg, "t": time})
		if att.team != "foe" and d.team == "foe":
			totals.hits_given += 1
		if d.team != "foe" and att.team == "foe":
			totals.hits_taken += 1
		if not imp:
			_pushback(att, d)
		mcall(mode_of(d), "on_hit", [self, d, att, dmg])
		for r in rules_on():
			r.on_hit(self, att, d, dmg, m)
		if imp:
			impact.on_hit(att, d, m, dmg)            # hit-stop, knockback, interrupt, flash (replace the two global numbers below)
		else:
			var hp_ms = tuning.get_f("global.hit_pause_ms")
			if hp_ms > 0.0:
				freeze = maxf(freeze, hp_ms / 1000.0)
		if status_on:
			_status(att, d, m)
	var hit_ev := {"type": "hit", "att": att.id, "def": d.id, "dmg": dmg, "effect": effect, "move": m.id, "pos": d.pos, "t": time, "tags": hit_tags.duplicate()}
	stats.on_hit(self, att, d, dmg, effect)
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
			if not (d == player and escape_on() and tuning.get_i("pointer.hit_slow") == 0):          # layout 1: being hit never slows you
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
				if not c.alive or a.under or c.under or c.carried_by == a.id or a.carried_by == c.id:
					continue
				if bool(a.rs.get("ghost", false)) or bool(c.rs.get("ghost", false)):          # a lunge or a leap goes through bodies (pointer style)
					continue
				if int(a.rs.get("latch", -1)) == c.id or int(c.rs.get("latch", -1)) == a.id:       # a biter hangs on its foe (latch rule)
					continue
				if absf(a.z - c.z) > 1.6:                # a flyer over your head, a blob on a branch above you: no contact
					continue
				var d: Vector2 = c.pos - a.pos
				var l := d.length()
				var min_d: float = a.r + c.r
				if l < min_d and l > 0.0001:
					var share_a := 0.5                       # pointer layout 1: a moving player shoves foes aside (soft push), a ring of foes cannot pin it
					if escape_on():
						var ps: float = tuning.get_f("pointer.soft_push")
						if a == player and c.team == "foe" and a.vel.length() > 1.0:
							share_a = clampf(ps, 0.0, 1.0) * 0.5
						elif c == player and a.team == "foe" and c.vel.length() > 1.0:
							share_a = 1.0 - clampf(ps, 0.0, 1.0) * 0.5
					var push_all := d / l * (min_d - l)
					a.pos -= push_all * share_a
					c.pos += push_all * (1.0 - share_a)
				elif l <= 0.0001:
					c.pos += Vector2(0.01, 0)
			if a.z < 2.5 and not a.under:
				for rk in rocks:
					var dr: Vector2 = a.pos - rk.pos
					var lr := dr.length()
					var mr: float = a.r + rk.r
					if lr < mr:
						a.pos = rk.pos + (dr / maxf(lr, 0.0001)) * mr
			if a.z < Arena.TREE_H and not a.under:             # the trunk of the canopy tree
				var dt2: Vector2 = a.pos - Arena.TREE_POS
				var lt := dt2.length()
				if lt < Arena.TREE_R + a.r:
					a.pos = Arena.TREE_POS + (dt2 / maxf(lt, 0.0001)) * (Arena.TREE_R + a.r)
			var lim = Arena.HALF - a.r
			a.pos.x = clampf(a.pos.x, -lim, lim)
			a.pos.y = clampf(a.pos.y, -(Arena.layout_half_z - a.r), Arena.layout_half_z - a.r)
			if bool(a.ms.get("wall", false)):
				a.pos.y = Arena.WALL_Z - a.r - 0.05
			elif a.z < Arena.WALL_H and Arena.on_wall_zone(a.pos) and a.pos.y > Arena.WALL_Z - a.r:
				a.pos.y = Arena.WALL_Z - a.r                 # the cliff is solid

## A foe that arrives during the fight (the waves rule, a raider): it is given the mode and the style reset a first-tick foe gets. `fe`: {brain, kit, size, at: [x, z], name}.
func spawn_foe(fe: Dictionary):
	var at := Vector2(float(fe.at[0]), float(fe.at[1])) if fe.get("at", null) is Array else Vector2(0, 14)
	var yaw := atan2(player.pos.x - at.x, player.pos.y - at.y) if player != null else PI
	var f = spawn("foe", str(fe.get("kit", config.foe_kit)), str(fe.get("size", config.foe_size)), str(fe.get("brain", config.foe_brain)), at, yaw)
	f.name = str(fe.get("name", "foe"))
	if fe.has("hp"):
		f.hp_max = float(fe.hp)
		f.hp = f.hp_max
	if style != null:
		style.reset(self, f)
	var n := 0
	for b in blobs:
		if b.team == "foe":
			n += 1
	f.ms = {"slot": n - 1}
	mcall(mode_of(f), "enter", [self, f])
	return f

func _check_fight(dt: float) -> void:
	if fight.state == "on":
		var foes_alive := 0
		var any_foe := false
		for b in blobs:
			if b.team == "foe" and not b.wild:                  # a calm wild blob is not an enemy: the fight is about the others
				any_foe = true
				if b.alive:
					foes_alive += 1
		var verdict := ""                                       # a rule may decide the fight ("won", "lost") or hold the default off ("hold": more foes are coming)
		if player != null and player.alive:
			for r in rules_on():
				var v: String = r.verdict(self)
				if v != "" and (verdict == "" or v != "hold"):
					verdict = v
		if player != null and not player.alive:
			fight.state = "lost"
		elif verdict == "won" or verdict == "lost":
			fight.state = verdict
			if verdict == "won":
				fight.ttk = fight.t
		elif verdict == "" and any_foe and foes_alive == 0:
			fight.state = "won"
			fight.ttk = fight.t
		if fight.state != "on":
			last_card = stats.finish(self)
			card_seq += 1
			events.append({"type": "card", "t": time})
	else:
		fight.since_end += dt
		var ar = tuning.get_f("global.auto_reset_s")
		if auto_reset and ar > 0.0 and fight.since_end >= ar:
			reset_fight()
