extends RefCounted
## What the player should do right now for each open task of the prologue (docs/briefs/goals-obvious.md): one plain line, one place in the world and, when there
## is one, the thing to click. Pure functions of the public state: the C world decides, this only reads. The task card, the goal mark, the minimap and the
## reminder all show the same goal, so they can never disagree.
##
## A goal: {step (task id), key (strings.gd "goal_" + key), args, x, z, id (entity or 0), act (what the player does there), wait (true = nothing to do but wait)}

const EggTask := preload("res://game/stage/egg_task.gd")

const GRAZER := 0                    # species of the herd (stage_setup.gd first loop)
const PACK_MAX := 3                  # CP_PACK_MAX
const ARROW := "\u00a0→\u00a0"       # no-break spaces: the notes stay on one line of the card
const JOIN_M := 12.0                 # U reaches 15 m (stage_world.c RECRUIT); the line asks to come a little nearer
const HERD_M := 12.0                 # stage_nest.c grazer_step: the quiet approach counts inside 12 m of the leader
const MOUND_M := 8.0                 # island.gd NEST_BITE_FROM: from here a click on the mound bites it

static func nest(state: Dictionary, kind: String) -> Dictionary:
	for n in state.get("nests", []):
		if str(n.get("kind", "")) == kind:
			return n
	return {}

static func _me(state: Dictionary) -> Vector2:
	return Vector2(float(state.entities[0].x), float(state.entities[0].z))

static func _at(state: Dictionary, id: int) -> Vector2:
	return Vector2(float(state.entities[id].x), float(state.entities[id].z))

static func _spot(n: Dictionary) -> Vector2:
	return Vector2(float(n.x), float(n.z))

static func _alive(state: Dictionary, id: int) -> bool:
	return id > 0 and id < state.entities.size() and not bool(state.entities[id].get("dead", false)) and not bool(state.entities[id].get("hidden", false))

static func _goal(key: String, p: Vector2, act: String, id := 0, args: Array = [], wait := false) -> Dictionary:
	return {"key": key, "x": p.x, "z": p.y, "act": act, "id": id, "args": args, "wait": wait}

static func in_pack(state: Dictionary, id: int) -> bool:
	for m in state.get("pack", []):
		if int(m.id) == id:
			return true
	return false

## One goal per open task, in quest order. A task the guide does not know (the second chain) gives none: the card keeps its own hint.
static func goals(state: Dictionary, quest) -> Array:
	var out: Array = []
	if state.is_empty() or state.get("entities", []).is_empty() or state.get("nests", []).is_empty() or str(quest.chain.get("id", "")) != "first":
		return out
	for s in quest.active_steps():
		var g := {}
		match String(s.id):
			"egg_back": g = _egg(state)
			"friend":
				if not raid_pending(state) or quest.done_at.has("egg_back"):      # while the thief has the egg in its tusks there is one thing to do
					g = _friend(state, 1)
			"recruit": g = _friend(state, 2)
			"nest": g = _mound(state)
			"evolve": g = _grow(state, quest)
			"giant": g = _goal("pass_go", quest.Places.overlook(quest.island_id), "go")
		if not g.is_empty():
			g["step"] = String(s.id)
			out.append(g)
	return out

static func _egg(state: Dictionary) -> Dictionary:
	var m := EggTask.mound(state)
	if m.is_empty():
		return {}
	match EggTask.phase(state):
		"wait":
			var home := nest(state, "home")
			return _goal("egg_wait", _spot(home) if not home.is_empty() else _me(state), "wait", 0, [], true)
		"coming":
			var scout := raider_out(state, m)
			if scout > 0:
				return _goal("egg_coming", _at(state, scout), "bite", scout)
		"scout":
			var c := EggTask.carrier(state, m)
			return _goal("egg_scout", _at(state, c), "bite", c)
		"dropped":
			return _goal("egg_dropped", Vector2(float(m.food_x), float(m.food_z)), "pick_egg")
	var g := _mound(state)             # it is in the mound, or the scout got away: the mound is the way
	if not g.is_empty() and str(g.act) == "go":
		g.key = "egg_mound" if int(m.get("eggs_held", 0)) > 0 else "egg_gone"
	return g

## True for a goal the "!" of the egg task (interact_mark.gd) already marks.
static func has_own_mark(g: Dictionary) -> bool:
	return String(g.key) in ["egg_scout", "egg_dropped"]

## The name beside the mark of a goal: a strings.gd key, or "" for no mark (the place is where the player stands, or a card on the right is the thing to click).
static func mark_key(g: Dictionary) -> String:
	match String(g.key):
		"herd_listen", "herd_answer" when bool(g.get("second", false)): return "goal_at_singer"      # the second friend calls for itself
		"egg_wait", "grow_go", "grow_edit": return "goal_at_nest"
		"egg_coming": return "goal_at_scout"
		"egg_mound", "egg_gone", "mound_go", "mound_bite", "friend_raid": return "mound_name"
		"herd_walk", "herd_stay", "herd_give", "herd_listen", "herd_answer": return "goal_at_leader"
		"herd_reed": return "goal_at_reed"
		"herd_scared", "herd_empty": return "goal_at_herd"
		"friend_join": return "goal_at_friend"
		"grow_dna": return "goal_at_food"
		"pass_go": return "goal_at_pass"
	return ""

## Which goal the card shows: the one already in front, unless the player walked up to the other one (both tasks can be done in either order).
const NEAR_M := 25.0                 # STARTING VALUE: this near to the other goal, it comes to the front (goals_test: the card names the task the bot is doing)
const FAR_M := 40.0                  # and only when the one in front is farther than this
static func focus(list: Array, before: String, me: Vector2) -> int:
	var at := 0
	for i in list.size():
		if String(list[i].step) == before:
			at = i
	if list.size() < 2:
		return at
	if String(list[at].key) == "friend_raid":         # the herd waits for the mound: that is the task to do
		return 1 - at
	var herd := -1                        # A265.3: no friend yet, so the herd before the mound, unless the player is at the mound
	for i in list.size():
		if String(list[i].step) == "friend" and String(list[i].key) != "friend_raid":
			herd = i
	if herd >= 0 and String(list[at].key) in ["egg_mound", "egg_gone", "mound_go"] and me.distance_to(Vector2(float(list[at].x), float(list[at].z))) > FAR_M:
		return herd
	var d := func(i: int) -> float: return me.distance_to(Vector2(float(list[i].x), float(list[i].z)))
	if String(list[at].act) in ["send_home", "recruit"] or float(d.call(at)) <= FAR_M:
		return at
	for i in list.size():
		if i != at and String(list[i].key) != "friend_raid" and float(d.call(i)) <= NEAR_M:
			return i
	return at

## The living raider of the running sortie, or -1.
static func raider_out(state: Dictionary, m: Dictionary) -> int:
	var mask := int(m.get("raiders", 0))
	for i in range(1, state.entities.size()):
		if (mask & (1 << (i - 1))) != 0 and _alive(state, i):
			return i
	return -1

static func _mound(state: Dictionary) -> Dictionary:
	var m := EggTask.mound(state)
	if m.is_empty():
		return {}
	var p := _spot(m)
	return _goal("mound_bite", p, "bite_mound") if _me(state).distance_to(p) <= MOUND_M else _goal("mound_go", p, "go")

## The herd only listens once the first raid is over (stage_nest.c opening_raid_resolved, the same test).
static func raid_pending(state: Dictionary) -> bool:
	var m := EggTask.mound(state)
	return not m.is_empty() and str(m.get("state", "alive")) != "broken" and (int(m.get("raid_kind", 0)) < EggTask.RAID_DONE or int(m.get("food_left", 0)) > 0)

static func _friend(state: Dictionary, need: int) -> Dictionary:
	var herd := nest(state, "grazer")
	if herd.is_empty():
		return {}
	var leader := int(herd.get("leader", 0))
	var free := 0
	var waiting := -1
	for id in herd.get("members", []):
		var i := int(id)
		if not _alive(state, i) or i == leader:
			continue
		if not bool(state.entities[i].get("bonded", false)):
			free += 1
		elif not in_pack(state, i):
			waiting = i
	if waiting > 0:                      # a friend was made and is not in the pack yet
		if state.get("pack", []).size() >= PACK_MAX:
			return _goal("friend_slot", _me(state), "send_home")
		return _goal("friend_join", _at(state, waiting), "recruit", waiting)
	if raid_pending(state):
		return _goal("friend_raid", _spot(EggTask.mound(state)), "go")
	if free == 0 or not _alive(state, leader):
		return _goal("herd_empty", _spot(herd), "wait", 0, [], true)      # R4: the missing ones walk in within half a minute
	if int(herd.get("scatter_t", 0)) != 0:
		return _goal("herd_scared", _spot(herd), "wait", 0, [], true)
	var singer := int(herd.get("singer", leader))
	var lead := _at(state, singer if _alive(state, singer) else leader)
	var near := _me(state).distance_to(lead) <= HERD_M
	if int(herd.get("call_n", 0)) > 0:
		var keys: PackedStringArray = []
		for j in range(int(herd.get("call_i", 0)), int(herd.call_n)):
			keys.append(str(int(herd.call[j]) + 1))
		return _goal("herd_answer", lead, "answer", singer, [ARROW.join(keys)]).merged({"second": singer != leader})
	match int(herd.get("beat", 0)):
		0:
			if int(herd.get("food_left", 0)) > 0 and not bool(herd.get("carried_reed", false)):      # it lies on the way
				return _goal("herd_reed", Vector2(float(herd.food_x), float(herd.food_z)), "pick_reed")
			return _goal("herd_stay", lead, "wait", leader, [], true) if near else _goal("herd_walk", lead, "walk", leader)
		1:
			if bool(herd.get("carried_reed", false)):
				return _goal("herd_give", lead, "give", leader)
			return _goal("herd_reed", Vector2(float(herd.food_x), float(herd.food_z)), "pick_reed")
	return _goal("herd_listen", lead, "walk", singer).merged({"second": singer != leader})

static func _grow(state: Dictionary, quest) -> Dictionary:
	var need := int(state.get("social", {}).get("first_growth_dna", quest.FIRST_GROWTH_DNA_FALLBACK))
	var gap := need - int(state.get("social", {}).get("dna_total", 0))
	if gap > 0:
		var id := _food(state)
		if id > 0:
			return _goal("grow_dna", _at(state, id), "eat", id, [gap])
	var home := nest(state, "home")
	if home.is_empty():
		return {}
	return _goal("grow_edit", _spot(home), "edit") if bool(state.get("parts", {}).get("can_edit", false)) else _goal("grow_go", _spot(home), "go")

## The nearest remains with meat, else the nearest wild creature: what pays DNA. -1 for none.
static func _food(state: Dictionary) -> int:
	var best := -1
	var score := INF
	for i in range(1, state.entities.size()):
		var e: Dictionary = state.entities[i]
		if bool(e.get("hidden", false)) or bool(e.get("family", false)) or bool(e.get("bonded", false)):
			continue
		var dead := bool(e.get("dead", false))
		if dead and int(e.get("meat", 0)) <= 0:
			continue
		var d := _me(state).distance_to(_at(state, i)) + (0.0 if dead else 1000.0)
		if d < score:
			score = d
			best = i
	return best
