extends RefCounted
## EV-1 bots: players of the first loop that use only the real verbs (see prologue_lab.gd). `Competent` plays what is missing from the quest, in the
## order the game teaches it, from ANY state. The clumsy bots play badly on purpose for a stretch (`bad`), then the same competent bot takes over.

const Lab := preload("res://game/tests/prologue_lab.gd")
const EggTask := preload("res://game/stage/egg_task.gd")

var lab
var rng := RandomNumberGenerator.new()
var verbose := false
var dash_enabled := true
var flee_enabled := false
# competent bot memory
var go_goal := Vector2.INF
var go_sent := -100
var cooldown := {}
var mode := "idle"
var note_i := 0
var note_wait := 0
var edit_done := false
var last_edit_try := -1000
var fight_sent := -100
var dashes := 0
var end_reason := ""
var heading_until := -1
var escape_k := 0
var pos_mark := Vector2.INF
var pos_tick := -1000
var detours := 0

func _init(l, seed_value := 1) -> void:
	lab = l
	rng.seed = seed_value * 7919 + 13

func say(s: String) -> void:
	if verbose:
		print("  [", lab.tick(), "] ", s)

# ---- little helpers -----------------------------------------------------------------------------------------------------

func me_xz() -> Vector2:
	return Vector2(float(lab.me().x), float(lab.me().z))

func ent_xz(id: int) -> Vector2:
	return Vector2(float(lab.ent(id).x), float(lab.ent(id).z))

func alive(id: int) -> bool:
	var e: Dictionary = lab.ent(id)
	return not bool(e.get("dead", false)) and not bool(e.get("hidden", false))

## One GO toward p until within `radius`; returns true when there. Resends only when the standing order is not this GO.
func go(p: Vector2, radius: float, walk := false) -> Array:
	var d := me_xz().distance_to(p)
	if d <= radius:
		return [true, {}]
	# A GO the planner refuses ("unreachable", error -4: seen where the bite walked the player onto a steep cell, seed 1 of wrong-targets) leaves the player standing:
	# walk by heading (the keyboard's way) for 60 ticks, then try the planner again.
	if int(lab.cur.error) == -4 and heading_until < lab.tick():
		heading_until = lab.tick() + 60
		detours += 1
	if heading_until >= lab.tick():
		if lab.tick() - pos_tick >= 60:           # standing still for 60 ticks of heading: turn 45 degrees more each time (a steep cell may only be left one way)
			escape_k = escape_k + 1 if me_xz().distance_to(pos_mark) < 0.5 else 0
			pos_mark = me_xz()
			pos_tick = lab.tick()
			if escape_k > 0:
				heading_until = lab.tick() + 60
		var dv := (p - me_xz()).rotated(float(escape_k) * PI / 4.0)
		var l := maxf(dv.length(), 0.001)
		if lab.tick() % 20 == 0 or int(lab.cur.order.verb) != Lab.V_HEADING:
			return [false, {"verb": Lab.V_HEADING, "hx": int(dv.x / l * 32767.0), "hz": int(dv.y / l * 32767.0)}]
		return [false, {}]
	var inp := {}
	var order: Dictionary = lab.cur.order
	var same := int(order.verb) == Lab.V_GO and Vector2(float(order.x), float(order.z)).distance_to(p) < 1.0
	if not same or lab.tick() - go_sent > 150:
		inp = {"verb": Lab.V_GO, "x": p.x, "z": p.y}
		go_sent = lab.tick()
	if walk:
		inp["walk"] = 1
	return [false, inp]

# ---- fighting ----------------------------------------------------------------------------------------------------------

func fight_input() -> Dictionary:
	var id := int(lab.cur.active) + 1
	var foe: Dictionary = lab.ent(id)
	var hp := float(lab.me().hp)
	# the player's hp does not come back by itself (only a respawn restores it, core/src/stage_world.c), so running away from the last 25 hp only postpones the same fight:
	# (seed 18 of the first run: the bot fled at 18 hp, could not heal, and never broke the mound in 20000 ticks.) So the competent bot does not flee.
	if flee_enabled and hp < 25.0 and float(foe.hp) > 10.0:
		return {"verb": Lab.V_FLEE}
	if dash_enabled:
		var fs: Array = lab.cur.get("combat", {}).get("fighters", [])
		var mine := {}
		for f in fs:
			if int(f.get("world_id", -1)) == 0:
				mine = f
		if not mine.is_empty() and int(mine.get("charges", 0)) > 0 and lab.tick() - int(cooldown.get("dash", -10)) > 0:
			for f in fs:
				if int(f.get("team", 0)) != 1 or not bool(f.get("alive", false)) or not bool(f.get("in_wedge", false)) or int(f.get("phase", 0)) != 1:
					continue
				var dx := float(lab.me().x) - float(f.x)
				var dz := float(lab.me().z) - float(f.z)
				var l := sqrt(dx * dx + dz * dz)
				if l > 0.01:
					cooldown["dash"] = lab.tick()
					return {"verb": Lab.V_DASH, "hx": int(-dz / l * 32767.0), "hz": int(dx / l * 32767.0), "dir": 0}
	# the pointer fight: click the foe = LOCK + a repeating bite; re-sent when the standing order is not that bite
	if int(lab.cur.order.verb) != Lab.V_ATTACK or int(lab.cur.order.target) != id or lab.tick() - fight_sent > 60:
		fight_sent = lab.tick()
		return {"verb": Lab.V_ATTACK, "target": id, "move": 0, "dir": Lab.REPEAT_BIT}
	return {}

# ---- the competent player: what is still missing, from any state -------------------------------------------------------------

func pack_species(sp: int) -> Array:
	var out := []
	for c in lab.cur.get("pack", []):
		var e: Dictionary = lab.ent(int(c.id))
		if int(e.species) == sp and not bool(e.get("dead", false)) and not bool(e.get("family", false)):
			out.append(int(c.id))
	return out

## The model's dead ends that can be read from the real state (tools/proof/prologue_model.py, run "herd harmed"): "" while the chain can still be finished.
## friend: the herd has no live leader to make the call, or fewer live non-leader grazers than the friends still needed (1 for "friend", 2 for "recruit").
func dead_end() -> String:
	var done: Dictionary = lab.quest.done_at
	var need := 1 if not done.has("friend") else (2 if not done.has("recruit") else 0)
	if need == 0:
		return ""
	var n: Dictionary = lab.herd()
	var leader := int(n.get("leader", -1))
	var friends := 0
	var free := 0
	for id in n.get("members", []):
		var e: Dictionary = lab.ent(int(id))
		if int(id) == leader or bool(e.get("dead", false)):
			continue
		if bool(e.get("bonded", false)):
			friends += 1
		else:
			free += 1
	if friends + free < need:
		return "grazers-gone"
	if not alive(leader) and friends < need:
		return "leader-dead"
	return ""

func competent() -> Dictionary:
	if lab.lost() or lab.finished():
		return {}
	if bool(lab.me().get("dead", false)) or int(lab.cur.respawn_ticks) > 0:
		return {}
	if lab.in_fight():
		return fight_input()
	var q = lab.quest
	var done: Dictionary = q.done_at
	var m: Dictionary = lab.mound()
	var nest_home: Vector2 = lab.nest
	# 1. the egg: wait for the raid, hit the scout that carries it, pick the egg up
	if not done.has("egg_back"):
		var ph := EggTask.phase(lab.cur)
		if ph == "dropped":
			var egg := Vector2(float(m.food_x), float(m.food_z))
			var r := go(egg, 1.0)
			if r[0]:
				return {"verb": Lab.V_EAT, "target": Lab.EGG_ID}
			return r[1]
		if ph == "scout":
			var c := EggTask.carrier(lab.cur, m)
			if c > 0:
				if lab.dist_to(c) < 3.0:
					return {"verb": Lab.V_ATTACK, "target": c, "move": 0}
				return go(ent_xz(c), 2.0)[1]
		if ph in ["wait", "coming"]:
			var r2 := go(nest_home, 6.0)
			return r2[1]
		# the egg is in the mound (the scout got there) or was never stolen: the mound is the way
		return break_mound()
	# 2. friends: the herd, then the second grazer
	var need := 1 if not done.has("friend") else (2 if not done.has("recruit") else 0)
	if need > 0:
		var inp := friends(need)
		if inp.has("_busy"):
			inp.erase("_busy")
		return inp
	# 3. the mound
	if not done.has("nest"):
		return break_mound()
	# 4. the body change
	if not done.has("evolve"):
		return evolve()
	return {}

func break_mound() -> Dictionary:
	var m: Dictionary = lab.mound()
	if m.is_empty() or str(m.state) == "broken":
		return {}
	var mp := Vector2(float(m.x), float(m.z))
	if me_xz().distance_to(mp) > 6.0:          # first_loop_e2e.gd: the planner brings the player into the hollow, then the bite order itself walks in
		return go(mp, 4.0)[1]
	if int(lab.cur.order.verb) == Lab.V_ATTACK:
		return {}
	return {"verb": Lab.V_ATTACK, "target": Lab.MOUND_ID, "move": 0}

func evolve() -> Dictionary:
	var r := go(lab.nest, 4.0)
	if not r[0]:
		return r[1]
	if lab.tick() - last_edit_try < 50:
		return {}
	last_edit_try = lab.tick()
	var doc: Dictionary = lab.player_genome.duplicate(true)
	doc.parts.append({"type": "pua", "t": 0.55, "ang": 0.0, "size": 0.3, "len": 0.12})
	doc.schema = "cpore.creature/5"            # the nest editor's own document (studio.gd _nest_doc): every part with a level and a tier
	for part in doc.parts:
		part["level"] = 1
		part["tier"] = 0
	var rc: int = lab.world.nest_edit(JSON.stringify(doc))
	say("nest_edit rc=%d" % rc)
	lab.cur = lab.world.state()
	return {}

## The herd: quiet approach, the reeds, the call, then recruit with U (a sibling goes home if the pack is full).
func friends(need: int) -> Dictionary:
	var n: Dictionary = lab.herd()
	if n.is_empty():
		return {}
	var leader := int(n.leader)
	if not alive(leader):
		return {"_busy": true}       # nothing to do: the leader is dead (the model's dead end)
	var have := pack_species(0)
	# a bonded grazer outside the pack: free a slot, then U
	for id in n.members:
		var e: Dictionary = lab.ent(int(id))
		if int(id) != leader and bool(e.get("bonded", false)) and not bool(e.get("dead", false)) and not lab.in_pack(int(id)):
			return recruit(int(id))
	if have.size() >= need:
		return {}
	var lp := ent_xz(leader)
	var bonds := 0
	for id in n.members:
		if int(id) != leader and bool(lab.ent(int(id)).get("ever_bonded", false)):
			bonds += 1
	if int(n.call_n) > 0 and int(n.scatter_t) == 0:
		# answer the call, one note every few ticks, facing the leader
		if me_xz().distance_to(lp) > 4.0:
			return go(lp, 2.5, true)[1]
		if lab.tick() - note_wait >= 3:
			note_wait = lab.tick()
			note_i = int(n.call_i)
			if note_i < int(n.call_n):
				return {"verb": Lab.V_BEFRIEND, "target": leader, "move": int(n.call[note_i]), "walk": 1}
		return {"walk": 1}
	if int(n.beat) == 0 or int(n.scatter_t) != 0:
		# the quiet approach: walk to within 10 m and wait
		if me_xz().distance_to(lp) > 9.0:
			return go(lp, 8.0, true)[1]
		return {"walk": 1}
	if int(n.beat) == 1:
		if not bool(n.carried_reed):
			var reed := Vector2(float(n.food_x), float(n.food_z))
			var r := go(reed, 1.2, true)
			if r[0]:
				return {"verb": Lab.V_EAT, "target": int(n.food_id), "walk": 1}
			return r[1]
		var r2 := go(lp, 2.0, true)
		if r2[0]:
			return {"verb": Lab.V_GIFT, "target": leader, "move": 0, "walk": 1}
		return r2[1]
	# beat >= 2 and no call yet: stay with the leader, facing it, walking
	if me_xz().distance_to(lp) > 4.0:
		return go(lp, 3.0, true)[1]
	return {"walk": 1}

func recruit(id: int) -> Dictionary:
	if lab.cur.get("pack", []).size() >= 3:
		var best := -1
		var weakest := INF
		for c in lab.cur.pack:
			var e: Dictionary = lab.ent(int(c.id))
			if bool(e.get("family", false)) and not bool(e.get("dead", false)):
				var h := float(e.hp) / maxf(float(e.get("hp_max", 100.0)), 1.0)
				if h < weakest:
					weakest = h
					best = int(c.id)
		if best > 0 and lab.tick() - int(cooldown.get("disband", -100)) > 20:
			cooldown["disband"] = lab.tick()
			return {"verb": Lab.V_RECRUIT, "target": best}
		return {}
	if lab.dist_to(id) > 12.0:
		return go(ent_xz(id), 8.0)[1]
	if lab.tick() - int(cooldown.get("recruit", -100)) > 20:
		cooldown["recruit"] = lab.tick()
		return {"verb": Lab.V_RECRUIT, "target": id}
	return {}

# ---- running a bot -----------------------------------------------------------------------------------------------------

## Plays `budget` ticks: `bad` is a Callable(bot) -> Variant: a Dictionary input while the bad stretch lasts, null once it is over.
func play(budget: int, bad: Callable = Callable(), until := "") -> void:
	var bad_over := not bad.is_valid()
	while lab.tick_count < budget and not lab.finished() and not lab.lost() and (until == "" or lab.task_tick(until) < 0):
		if lab.tick() % 50 == 0:
			end_reason = dead_end()
			if end_reason != "":
				break
		var inp: Dictionary = {}
		if not bad_over:
			var r = bad.call(self)
			if r == null:
				bad_over = true
				say("the bad stretch is over")
			else:
				inp = r
		if bad_over:
			inp = competent()
		if verbose and lab.tick() % 1000 == 0:
			var m: Dictionary = lab.mound()
			say("me=(%.0f,%.0f) hp=%.0f order=%s %s,%s phase=%s eggs=%s mound=%s raid_kind=%s eggs_held=%s food_left=%s pack=%d active=%d err=%s inp=%s" % [float(lab.me().x), float(lab.me().z), float(lab.me().hp), lab.cur.order.verb, lab.cur.order.x, lab.cur.order.z, EggTask.phase(lab.cur), lab.cur.parts.eggs, m.get("state"), m.get("raid_kind"), m.get("eggs_held"), m.get("food_left"), lab.cur.pack.size(), lab.cur.active, lab.cur.get("last_error", ""), inp])
		if inp.get("verb", 0) == Lab.V_DASH:
			dashes += 1
		lab.step(inp)
