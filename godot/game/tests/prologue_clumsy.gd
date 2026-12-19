extends RefCounted
## The bad stretches of the clumsy bots (EV-1 part 2). `make(name, bot)` returns a Callable(bot) -> Variant: the input of this tick, or null once the
## stretch is over (then the competent bot takes over, see prologue_bots.gd `play`). Every stretch has a tick limit so a bot can not stay bad for ever.
## All inputs are real verbs through the lab (GO, ATTACK, ...); nothing touches the world directly.
const Lab := preload("res://game/tests/prologue_lab.gd")

const BOTS := ["scout-far", "scout-mound", "dies-in-raid", "ignore-3000", "friend-first", "never-dash", "wrong-targets"]

static func make(bot_name: String, bot) -> Callable:
	var st := {"t0": -1, "n": 0, "target": -1}
	match bot_name:
		"competent", "never-dash":
			return Callable()          # never-dash plays the competent bot with the dash switched off (prologue_eval.gd)
		"scout-far":
			return func(b): return _scout_far(b, st)
		"scout-mound":
			return func(b): return _scout_mound(b, st)
		"dies-in-raid":
			return func(b): return _dies_in_raid(b, st)
		"ignore-3000":
			return func(b): return _ignore(b, st)
		"friend-first":
			return func(b): return _friend_first(b, st)
		"wrong-targets":
			return func(b): return _wrong_targets(b, st)
	push_error("unknown bot " + bot_name)
	return Callable()

static func _started(b, st: Dictionary) -> void:
	if int(st.t0) < 0:
		st.t0 = b.lab.tick()

static func _alive(b, id: int) -> bool:
	return b.alive(id)

## Walk to the entity and bite it until it is dead (a real fight if the bite starts one: the fight itself is played by bot.fight_input).
static func _attack(b, id: int) -> Dictionary:
	if b.lab.in_fight():
		return b.fight_input()
	if bool(b.lab.me().get("dead", false)) or int(b.lab.cur.respawn_ticks) > 0:
		return {}
	var p: Vector2 = b.ent_xz(id)
	if b.me_xz().distance_to(p) > 3.0:
		return b.go(p, 2.5)[1]
	return {"verb": Lab.V_ATTACK, "target": id, "move": 0}

## 1. Kills a scout far from the nest: walks to the raiders' mound and kills the scouts (the smallest raiders, ids 6 and 7) before they ever raid.
static func _scout_far(b, st: Dictionary):
	_started(b, st)
	var left := []
	for id in [6, 7]:
		if _alive(b, id):
			left.append(id)
	if left.is_empty() or b.lab.tick() - int(st.t0) > 2500 or b.lab.lost():
		return null
	return _attack(b, left[0])

## 2. Lets the scout reach the mound: does nothing at the nest until the raid is over (the mound holds the egg, or the raid is DONE/GRAZER), 2400 ticks at most.
static func _scout_mound(b, st: Dictionary):
	_started(b, st)
	var m: Dictionary = b.lab.mound()
	if int(m.get("raid_kind", 0)) >= 3 or b.lab.tick() - int(st.t0) > 2400:
		return null
	if b.lab.in_fight():
		return b.fight_input()
	return {}

## 3. Dies during the raid: walks into the mound's guards and fights until it has died once (and is back), 3000 ticks at most.
static func _dies_in_raid(b, st: Dictionary):
	_started(b, st)
	if b.lab.deaths >= 1 and int(b.lab.cur.respawn_ticks) == 0 and not bool(b.lab.me().get("dead", false)):
		return null
	if b.lab.tick() - int(st.t0) > 3000 or b.lab.lost():
		return null
	for id in [8, 9, 10, 6, 7]:
		if _alive(b, id):
			if b.lab.in_fight():
				return {}          # stands in the fight and does nothing: the guards win
			return _attack(b, id)
	return null

## 4. Ignores the task: wanders to a new random place within 60 m of the nest every 150 ticks for 3000 ticks (a fight it walks into is fought).
static func _ignore(b, st: Dictionary):
	_started(b, st)
	if b.lab.tick() - int(st.t0) > 3000:
		return null
	if b.lab.in_fight():
		return b.fight_input()
	if b.lab.tick() % 150 == 0 or int(st.n) == 0:
		st.n = 1
		var a: float = b.rng.randf() * TAU
		var r: float = 15.0 + b.rng.randf() * 45.0
		return {"verb": Lab.V_GO, "x": b.lab.nest.x + cos(a) * r, "z": b.lab.nest.y + sin(a) * r}
	return {}

## 5. Befriends before the raid: goes to the herd at once and plays the quiet approach, reed and gift (the ritual proper waits for the raid) until tick 1500.
static func _friend_first(b, st: Dictionary):
	_started(b, st)
	if b.lab.tick() > 1500:
		return null
	if b.lab.in_fight():
		return b.fight_input()
	return b.friends(2)

## 6. Attacks the wrong creatures: bites two random grazers or Zanco (the herd's leader included), up to 800 ticks each.
static func _wrong_targets(b, st: Dictionary):
	_started(b, st)
	if int(st.n) >= 2 or b.lab.lost():
		return null
	if int(st.target) < 0 or not _alive(b, int(st.target)) or b.lab.tick() - int(st.t0) > 800:
		if int(st.target) >= 0 and (not _alive(b, int(st.target)) or b.lab.tick() - int(st.t0) > 800):
			st.n = int(st.n) + 1
			st.t0 = b.lab.tick()
			st.target = -1
			if int(st.n) >= 2:
				return null
		var pool := []
		for i in range(1, b.lab.cur.entities.size()):
			var e: Dictionary = b.lab.ent(i)
			if int(e.species) in [0, 1] and not bool(e.get("family", false)) and _alive(b, i):
				pool.append(i)
		if pool.is_empty():
			return null
		st.target = pool[b.rng.randi() % pool.size()]
	return _attack(b, int(st.target))
