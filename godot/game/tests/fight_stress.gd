extends SceneTree
# The stress test of the fight (docs/briefs/fight-stress.md, A270.6, AL-23): seven players against five fights on the real valley and the real C world, without a picture.
#   godot --headless --path godot --script res://game/tests/fight_stress.gd -- [fights=thief,scout,mound,mound_alone,spines,no_spines] [who=clicker,...] [runs=20] [seeds=1,7,42] [out=<file.json>] [trace]
# One bot with settings: a player is a line of numbers. There is no camera here: every warning counts as seen (fight_camera_test.gd measures how many really are in the frame).
const Lab := preload("res://game/tests/prologue_lab.gd")
const Bots := preload("res://game/tests/prologue_bots.gd")
const BITE := 0
const LIMIT := 1200                 # ticks: 120 s without an end is a fault
const V_DISMISS := Lab.V_RECRUIT
## dodge: share of the warnings answered. plain: the same without the picture (only the thief's fight shows it). react: ticks from the start of the warning to the right click, from..to.
## on_foe: how often that click goes at the foe itself. hold: keeps its bite for the open moment. run_hp: share of health under which it runs. pack: keeps the pack. bites: clicks at all.
## STARTING VALUES all, but the first-timer's, which are those of combat_pass_test.gd. AL-23 checks them.
const WHO := {
	"clicker":    {"dodge": 0.0, "plain": 0.0,  "react": [4, 4],  "on_foe": 0.0, "click": [0, 1],  "hold": false, "run_hp": 0.0, "pack": true,  "bites": true},
	"first_timer":{"dodge": 0.8, "plain": 0.35, "react": [4, 11], "on_foe": 0.4, "click": [3, 12], "hold": false, "run_hp": 0.0, "pack": true,  "bites": true},
	"normal":     {"dodge": 0.6, "plain": 0.6,  "react": [4, 4],  "on_foe": 0.2, "click": [2, 6],  "hold": false, "run_hp": 0.0, "pack": true,  "bites": true},
	"expert":     {"dodge": 1.0, "plain": 1.0,  "react": [3, 3],  "on_foe": 0.0, "click": [0, 1],  "hold": true,  "run_hp": 0.0, "pack": true,  "bites": true},
	"runner":     {"dodge": 0.6, "plain": 0.6,  "react": [4, 4],  "on_foe": 0.2, "click": [2, 6],  "hold": false, "run_hp": 0.5, "pack": true,  "bites": true},
	"loner":      {"dodge": 0.6, "plain": 0.6,  "react": [4, 4],  "on_foe": 0.2, "click": [2, 6],  "hold": false, "run_hp": 0.0, "pack": false, "bites": true},
	"idle":       {"dodge": 0.0, "plain": 0.0,  "react": [4, 4],  "on_foe": 0.0, "click": [0, 1],  "hold": false, "run_hp": 0.0, "pack": true,  "bites": false},
}
var fights := ["thief", "scout", "mound", "mound_alone", "spines", "no_spines"]
var who: Array = WHO.keys()
var runs := 20
var seeds := [1, 7, 42]
var out := ""
var trace := false
var cells := {}                     # "fight/player" -> array of runs

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fights="):
			fights = Array(a.substr(7).split(","))
		elif a.begins_with("who="):
			who = Array(a.substr(4).split(","))
		elif a.begins_with("runs="):
			runs = int(a.substr(5))
		elif a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(v): return int(v))
		elif a.begins_with("out="):
			out = a.substr(4)
		trace = trace or a == "trace"
	for s: int in seeds:
		for f: String in fights:
			var lab = Lab.new(s)
			var foe := _stage(lab, s, f)
			if foe < 0:
				print("FAIL %s seed=%d: the fight could not be set up" % [f, s])
				continue
			lab.world.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})      # everybody begins whole
			lab.cur = lab.world.state()
			var start: PackedByteArray = lab.world.snapshot()
			for p: String in who:
				for k in runs:
					lab.restore_from(start)
					var one := _run(lab, f, p, foe, hash([f, p, s, k]))
					one.seed = s
					cells.get_or_add(f + "/" + p, []).append(one)
					if trace:
						print("   %s/%s seed=%d run %d: %s" % [f, p, s, k, one])
	_table()
	if out != "":
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(cells))
	quit()

func _until(lab, bot, cond: Callable, most := 30000) -> bool:
	while lab.tick() < most and not cond.call() and not lab.lost():
		lab.step(bot.competent())
	return cond.call()

## Plays to where the fight begins; returns the foe's world id (0: the mound), or -1.
func _stage(lab, s: int, f: String) -> int:
	var bot = Bots.new(lab, s)
	match f:
		"thief":
			for i in 32:
				if (int(lab.mound().raiders) >> i) & 1:
					return i + 1
		"scout":                              # one of the mound's own scouts, met on the open ground by the nest, by a player without anybody
			if not _until(lab, bot, func(): return lab.quest.done_at.has("egg_back")):
				return -1
			for i in 40:
				lab.step()
			for c in lab.cur.pack:
				lab.world.debug({"op": 3, "id": int(c.id)})
			lab.cur = lab.world.state()
			for id in lab.mound().members:
				if int(roundf(float(lab.ent(int(id)).radius_cm))) == 42 and not bool(lab.ent(int(id)).dead):
					for turn in 16:
						var at: Vector2 = Vector2(float(lab.me().x), float(lab.me().z)) + Vector2.from_angle(turn * TAU / 16.0) * 9.0
						if int(lab.world.debug({"op": 1, "id": int(id), "x": at.x, "z": at.y})) == 0:
							lab.cur = lab.world.state()
							return int(id)
		"mound", "mound_alone":
			if not _until(lab, bot, func(): return lab.quest.done_at.has("egg_back") and lab.quest.done_at.has("recruit")) or str(lab.mound().state) == "broken":
				return -1
			if f == "mound_alone":
				for c in lab.cur.pack:
					lab.world.debug({"op": 3, "id": int(c.id)})
				lab.cur = lab.world.state()
			return 0
		"spines", "no_spines":
			if not _until(lab, bot, func(): return lab.quest.done_at.has("evolve")):
				return -1
			for t in 900:                     # beside the nest until the raider is there; both players' bodies are edited once more then, one keeps the spines
				var m: Dictionary = lab.mound()
				if int(m.raid_kind) == 5 and int(m.raiders) > 0:
					var id := 0
					for i in 32:
						if (int(m.raiders) >> i) & 1:
							id = i + 1
					if f == "no_spines" and not _bare(lab):
						return -1
					return id
				if lab.in_fight():
					lab.step({} if int(lab.cur.order.verb) == Lab.V_ATTACK else {"verb": Lab.V_ATTACK, "target": int(lab.cur.active) + 1, "move": BITE, "dir": Lab.REPEAT_BIT})
				else:
					var here := Vector2(float(lab.me().x), float(lab.me().z))
					lab.step(bot.go(lab.nest, 3.0)[1] if here.distance_to(lab.nest) > 5.0 else {})
	return -1

## The same player without the spines: the mark is on the profile, so the same body is edited back.
func _bare(lab) -> bool:
	var rc: int = lab.world.debug({"op": 9, "id": 0})
	lab.cur = lab.world.state()
	return rc == 0

func _f(lab, id: int) -> Dictionary:
	for x in lab.cur.combat.fighters:
		if int(x.world_id) == id:
			return x
	return {}

func _run(lab, f: String, p: String, foe: int, sd: int) -> Dictionary:
	var w: Dictionary = WHO[p]
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var bot = Bots.new(lab, rng.randi())
	var r := {"end": "none", "len": 0.0, "hp": 0.0, "tried": 0, "refused": 0, "worked": 0, "bitten": 0, "bites": 0, "open_bites": 0, "by_me": 0.0, "by_pack": 0.0, "by_spines": 0.0, "dead_time": 0,
		"unseen": 0, "piles": 0, "lost_clicks": 0, "clicks": 0, "burst": false, "reset": false, "ran": 0, "warned": 0, "mates": 0, "mates_lost": 0, "foes": 0, "mound_me": 0, "mound_pack": 0}
	if not w.pack:
		for c in lab.cur.pack.duplicate():
			lab.step({"verb": V_DISMISS, "target": int(c.id)})
	var picture := f == "thief"
	var pack0: Array = lab.cur.pack.map(func(c): return int(c.id))
	r.mates = pack0.size()
	var learnt := false
	var full: float = maxf(float(lab.me().get("hp_max", 0.0)), float(lab.me().hp))
	var t0 := -1
	var last := 0                    # the last tick something happened
	var wind := {}                   # foe id -> the tick its warning began
	var began := {}                  # foe id -> how long its last warning was
	var dash := -1
	var dash_of := -1
	var dash_dir := Vector2.ZERO
	var dodging := {}                # foe id -> a dash was made against the warning that runs
	var hit_by := {}
	var click := 0
	var asked := -1                  # the tick of a click still without its bite
	var strikes: Array = []
	var hist: Array = []             # health, last 30 ticks
	var foe_hp := -1.0
	var was_fight := false
	var gone := 0
	for q in LIMIT + 1500:         # the walk to the mound is up to 900 ticks
		var t: int = lab.tick()
		var fighting: bool = lab.in_fight()
		var input := {}
		var target: int = int(lab.cur.active) + 1
		var mine := _f(lab, 0) if fighting else {}
		if fighting:
			if t0 < 0:
				t0 = t
				last = t
			if not was_fight:
				click = t + rng.randi_range(w.click[0], w.click[1])
				wind = {}
			# what it sees
			var coming := false
			for x in lab.cur.combat.fighters:
				var id := int(x.world_id)
				if id <= 0 or int(x.team) != 1 or not bool(x.alive):
					continue
				var winding: bool = int(x.phase) == 1 and int(x.aim) == 0
				if winding:
					coming = true
				if winding and not wind.has(id):
					wind[id] = t
					began[id] = int(x.phase_length)
					dodging[id] = false
					hit_by[id] = false
					r.warned += 1
					var share: float = w.dodge if (picture and not learnt) or not w.plain < w.dodge else w.plain
					if dash < 0 and rng.randf() < share:
						dash = t + rng.randi_range(w.react[0], w.react[1])
						dash_of = id
				elif not winding and wind.has(id) and int(x.phase) != 2:
					wind.erase(id)
			var runs_now: bool = float(w.run_hp) > 0.0 and float(lab.me().hp) < full * float(w.run_hp)
			if dash >= 0 and t >= dash:
				dash = -1
				var to := Vector2(float(lab.ent(dash_of).x) - float(lab.me().x), float(lab.ent(dash_of).z) - float(lab.me().z)).normalized()
				dash_dir = to if rng.randf() < float(w.on_foe) else to.rotated((1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(PI * 0.4, PI * 0.8))
				if int(mine.get("charges", 0)) > 0:
					input = {"verb": Lab.V_DASH, "hx": int(dash_dir.x * 32767.0), "hz": int(dash_dir.y * 32767.0), "dir": 0}
					r.tried += 1
					if trace:
						print("      t=%d dash, warning %d of %d ticks old, foe %.1f m" % [t, t - int(wind.get(dash_of, t)), int(began.get(dash_of, 0)), lab.dist_to(dash_of)])
					learnt = true
					last = t
					for id in wind:
						dodging[id] = true
			elif runs_now and w.bites:
				var from := Vector2(float(lab.ent(target).x), float(lab.ent(target).z))
				var here := Vector2(float(lab.me().x), float(lab.me().z))
				var back := Vector2(float(lab.ent(target).fx), float(lab.ent(target).fz)).dot(here - from) < 0.0
				if back:
					input = _attack(lab, target)
				elif t % 5 == 0:
					var to := here + (here - from).normalized() * 20.0
					input = {"verb": Lab.V_GO, "x": to.x, "z": to.y, "run": 1}
					r.ran += 1
			elif w.bites and t >= click:
				if w.hold:                          # the one who waits for the open moment bites whoever is open
					for x in lab.cur.combat.fighters:
						if int(x.team) == 1 and bool(x.alive) and int(x.open_ticks) > 0 and lab.dist_to(int(x.world_id)) < 4.0:
							target = int(x.world_id)
				var open := int(_f(lab, target).get("open_ticks", 0)) > 0
				if w.hold and coming and not open:
					input = {"verb": Lab.V_WAIT} if int(lab.cur.order.verb) == Lab.V_ATTACK else {}
				else:
					input = _attack(lab, target)
		else:
			dash = -1
			if t0 >= 0 and foe > 0:
				gone += 1
				if gone > 100 or bool(lab.ent(foe).dead) or p == "idle":
					break
			input = _approach(lab, bot, f, p, foe, rng)
		was_fight = fighting
		if int(input.get("verb", 0)) == Lab.V_ATTACK and int(input.target) > 0 and int(input.target) < 3000:
			r.clicks += 1
			if asked < 0 and lab.dist_to(int(input.target)) < 3.0:
				asked = t
		elif not input.is_empty():
			asked = -1
		var open_before := {}
		if fighting:
			for x in lab.cur.combat.fighters:
				open_before[int(x.world_id)] = int(x.open_ticks) > 0
		lab.step(input)
		t = lab.tick()
		if int(input.get("verb", 0)) == Lab.V_DASH and lab.in_fight() and not bool(_f(lab, 0).get("dashing", false)):
			r.refused += 1                       # the right click did nothing: the pips shake on the screen
			for id in wind:
				dodging[id] = false
			if trace:
				print("      t=%d the dash was refused: own move %s phase %s" % [t, mine.get("move"), mine.get("phase")])
		if lab.in_fight():
			gone = 0
			var fs: Array = lab.cur.combat.fighters
			r.foes = maxi(r.foes, fs.filter(func(x): return int(x.team) == 1 and bool(x.alive)).size())
			for e in lab.cur.combat.events:
				if int(e.type) != 1:
					continue
				if trace:
					var ids := [int(e.a), int(e.b)].map(func(i): return int(fs[i].world_id) if i < fs.size() else -9)
					print("      t=%d hit by %d on %d move %d %.0f" % [t, ids[0], ids[1], int(e.move), float(e.amount)])
				last = t
				var a := int(e.a)
				var b := int(e.b)
				if b == 0 and a < fs.size() and int(fs[a].team) == 1:
					var id := int(fs[a].world_id)
					r.bitten += 1
					hit_by[id] = true
					if not wind.has(id) or t - int(wind[id]) < 4:
						r.unseen += 1
				elif b < fs.size() and int(fs[b].team) == 1:
					if int(e.move) == -2:
						r.by_spines += float(e.amount)
					elif a == 0:
						r.by_me += float(e.amount)
						r.bites += int(int(e.move) == BITE)
						r.open_bites += int(int(e.move) == BITE and bool(open_before.get(int(fs[b].world_id), false)))
					else:
						r.by_pack += float(e.amount)
			for x in fs:
				var id := int(x.world_id)
				if int(x.team) != 1 or id <= 0:
					continue
				if int(x.phase) == 1:
					last = t
				if int(x.phase) == 2 and int(x.aim) == 0 and wind.has(id) and not strikes.any(func(v): return v[0] == id and t - v[1] < 6):
					strikes.append([id, t])
				if wind.has(id) and int(x.phase) != 1 and int(x.phase) != 2:        # the strike is over
					if bool(dodging.get(id, false)) and not bool(hit_by.get(id, false)):
						r.worked += 1
					wind.erase(id)
			strikes = strikes.filter(func(v): return t - v[1] < 5)
			if strikes.size() > 2:
				r.piles += 1
				strikes.clear()
			var now := _f(lab, 0)
			if not now.is_empty() and asked >= 0:
				if int(now.move) == BITE and int(now.phase) in [1, 2]:
					asked = -1
				elif int(now.phase) != 0 or int(lab.cur.order.verb) != Lab.V_ATTACK or lab.dist_to(int(lab.cur.active) + 1) > 3.0:
					asked = -1                       # it is doing something else, or the foe went away: no bite was due
				elif t - asked > 8 + 5:                  # CP_PT_BITE_TICKS and five more
					r.lost_clicks += 1
					asked = -1
					if trace:
						print("      lost click t=%d %s target %d %.1f m %s" % [t, now, int(lab.cur.active) + 1, lab.dist_to(int(lab.cur.active) + 1), _f(lab, int(lab.cur.active) + 1)])
			if foe > 0:
				var x := _f(lab, foe)
				if not x.is_empty():
					if foe_hp >= 0.0 and float(x.hp) > foe_hp + 20.0:
						r.reset = true
					foe_hp = float(x.hp)
		elif foe > 0 and foe_hp > 0.0 and t0 >= 0 and not bool(lab.ent(foe).dead) and float(lab.ent(foe).hp) > foe_hp + 20.0:
			r.reset = true
		if trace and t % 20 == 0:
			var m: Dictionary = lab.mound()
			print("      %s/%s t=%d hp %.0f fight %d order %s mound %.0f hp %.1f m off pack %s foes %s" % [f, p, t, float(lab.me().hp), int(lab.cur.active) + 1, [int(lab.cur.order.verb), int(lab.cur.order.target)], float(m.hp), Vector2(float(lab.me().x) - float(m.x), float(lab.me().z) - float(m.z)).length(), lab.cur.pack.map(func(c): return "%d:%.0fhp m%s %.0fm" % [int(c.id), float(lab.ent(int(c.id)).hp), str(c.get("mode", "?")), lab.dist_to(int(c.id))]),
				lab.cur.combat.fighters.filter(func(x): return int(x.team) == 1 and bool(x.alive)).map(func(x): return "%d:%.0f %.1fm g%d" % [int(x.world_id), float(x.hp), lab.dist_to(int(x.world_id)), int(x.get("gave_up", 0))]) if lab.in_fight() else []])
		if t0 >= 0:
			if t - last > 30:
				r.dead_time += 1 if t - last > 31 else 31
			hist.append(float(lab.me().hp))
			if hist.size() > 30:
				hist.pop_front()
		if float(lab.me().hp) <= 0.0 or int(lab.cur.respawn_ticks) > 0:
			r.end = "death"
			r.burst = hist.size() > 0 and hist[0] > full * 0.5
			break
		if foe > 0 and bool(lab.ent(foe).dead) or foe > 0 and t0 >= 0 and int(lab.cur.outcome) == 1 and not lab.in_fight():
			r.end = "win"
			break
		if foe == 0 and t0 < 0 and not _bit(lab).is_empty():
			t0 = t
			last = t
		for e in _bit(lab):
			if foe == 0 and int(e.move) == 0:
				last = t
				r.mound_me += int(int(e.by) == 0)
				r.mound_pack += int(int(e.by) > 0)
		if foe == 0 and str(lab.mound().state) == "broken":
			r.end = "win"
			break
		if t0 >= 0 and t - t0 >= LIMIT:
			break
	r.len = (lab.tick() - t0) / 10.0 if t0 >= 0 else -1.0
	r.mates_lost = pack0.filter(func(id): return bool(lab.ent(id).dead)).size()
	r.hp = maxf(0.0, float(lab.me().hp)) / full
	if r.end == "none" and r.len < LIMIT / 10.0:
		r.end = "apart"                                      # the fight broke up: nobody won
	return r

func _bit(lab) -> Array:
	return (lab.cur.get("social_events", []) as Array).filter(func(e): return int(e.type) == 34)

func _attack(lab, id: int) -> Dictionary:
	if int(lab.cur.order.verb) == Lab.V_ATTACK and int(lab.cur.order.target) == id:
		return {}
	return {"verb": Lab.V_ATTACK, "target": id, "move": BITE, "dir": Lab.REPEAT_BIT}

func _approach(lab, bot, f: String, p: String, foe: int, rng: RandomNumberGenerator) -> Dictionary:
	if foe == 0:
		if p == "idle":
			var m: Dictionary = lab.mound()
			return bot.go(Vector2(float(m.x), float(m.z)), 4.0)[1]
		return bot.break_mound() if rng.randf() < 0.3 else {}
	if p == "idle":
		return {"verb": Lab.V_GO, "x": float(lab.ent(foe).x), "z": float(lab.ent(foe).z), "run": 1} if lab.tick() % 10 == 0 else {}
	if lab.dist_to(foe) < 6.0:
		return _attack(lab, foe)
	if f in ["spines", "no_spines"]:
		return {}                                            # it comes to them
	return {"verb": Lab.V_GO, "x": float(lab.ent(foe).x), "z": float(lab.ent(foe).z), "run": 1} if lab.tick() % 10 == 0 else {}

# ---- the table

static func q(a: Array, k: float) -> float:
	if a.is_empty():
		return -1.0
	var b := a.duplicate()
	b.sort()
	return float(b[mini(b.size() - 1, int(b.size() * k))])

func _table() -> void:
	print("| Fight | Player | runs | win | death | apart | no end | median s | p90 s | health left | dodges worked/tried | bitten | open bites | me / pack / spines | dead time | unseen | piles | lost clicks | burst deaths | reset |")
	print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for f in fights:
		for p in who:
			var c: Array = cells.get(f + "/" + p, [])
			if c.is_empty():
				continue
			var n := c.size()
			var sum := func(k: String) -> float: return c.reduce(func(s, x): return s + float(x[k]), 0.0)
			var ends := func(e: String) -> int: return c.filter(func(x): return x.end == e).size()
			var len_all: Array = c.map(func(x): return x.len)
			var dealt: float = maxf(sum.call("by_me") + sum.call("by_pack") + sum.call("by_spines"), 0.001)
			print("| %s | %s | %d | %d | %d | %d | %d | %.1f | %.1f | %.0f %% | %d/%d | %.1f | %.0f %% | %.0f/%.0f/%.0f %% | %.0f %% | %d of %d | %d | %d of %d | %d | %d |" % [f, p, n, ends.call("win"), ends.call("death"), ends.call("apart"),
				ends.call("none"), q(len_all, 0.5), q(len_all, 0.9), 100.0 * sum.call("hp") / n, sum.call("worked"), sum.call("tried"), sum.call("bitten") / n, 100.0 * sum.call("open_bites") / maxf(sum.call("bites"), 1.0),
				100.0 * sum.call("by_me") / dealt, 100.0 * sum.call("by_pack") / dealt, 100.0 * sum.call("by_spines") / dealt, 100.0 * sum.call("dead_time") / maxf(sum.call("len") * 10.0, 1.0), sum.call("unseen"), sum.call("bitten"),
				sum.call("piles"), sum.call("lost_clicks"), sum.call("clicks"), sum.call("burst"), sum.call("reset")])
