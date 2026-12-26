extends "res://game/tests/combat_pass_test.gd"
# What happens to a player hurt at the mound (the coordinator's three questions on candidate 5's five deaths): reads every blow from the core. Measures; the checks are at the end.
#   godot --headless --path godot --script res://game/tests/mound_blows_test.gd -- [runs=60] [seeds=1,7,42] [part=stay|leave|pair] [trace] [measure]
# stay: the first-timer of combat_pass_test.gd fights the mound with its pack of three. leave: the same, but once a guard has hit it, it is put at 30 health and runs for the nest.
# pair: the same, but it turns only when two guards or more are in the fight. (In a fight the player always runs: a pace asked for changes nothing.) A blow that kills ends the fight in its own tick, so the core shows only the health it took.
# measure: no check fails the run (for the build of candidate 5).
const CHARGE := 1
const LEAVE_HP := 30.0
const NAMES := {0: "bite", 1: "charge"}
var blows := []                      # [amount, move, warning ticks, metres from the mound, ticks since another foe's blow, health before]
var pairs := []                      # ticks between the starts of two foes' warnings that overlapped
var over := {1: 0, 2: 0, 3: 0}       # ticks with that many foes winding up at the player
var mates := {}                      # what the friends do in the ten ticks before each blow
var left := []                       # one per retreat
var stay_n := 0
var worst := {10: [], 30: []}         # window in ticks -> the most health each run lost inside it
var stay_died := []

func _initialize() -> void:
	var measure := false
	part = "both"
	runs = 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("runs="):
			runs = int(a.substr(5))
		elif a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif a.begins_with("part="):
			part = a.substr(5)
		elif a == "trace":
			trace = true
		elif a == "measure":
			measure = true
	for s in seeds:
		var lab = Lab.new(s)
		var bot = Bots.new(lab, s)
		while lab.tick() < 20000 and not (lab.quest.done_at.has("egg_back") and lab.quest.done_at.has("recruit")) and not lab.lost():
			lab.step(bot.competent())
		if str(lab.mound().get("state", "")) == "broken" or lab.lost():
			check(false, "seed %d: the bot could not reach the mound task" % s)
			continue
		var start: PackedByteArray = lab.world.snapshot()
		for k in runs:
			for p in ["stay", "leave", "pair"]:
				if part != "both" and part != p:
					continue
				lab.restore_from(start)
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(["mound", s, k])
				_one(lab, rng, p != "stay", "%s seed %d run %d" % [p, s, k])
	_report(measure)
	quit(1 if failed > 0 else 0)

func _mxz(lab) -> Vector2:
	return Vector2(float(lab.mound().x), float(lab.mound().z))

func _here(lab) -> Vector2:
	return Vector2(float(lab.me().x), float(lab.me().z))

func _doing(lab, id: int) -> String:
	if bool(lab.ent(id).dead):
		return "down"
	for f in lab.cur.combat.fighters:
		if int(f.world_id) == id and bool(f.alive):
			return "fights a guard"
	for c in lab.cur.pack:
		if int(c.id) == id:
			var at := Vector2(float(lab.ent(id).x), float(lab.ent(id).z))
			return "at the mound" if at.distance_to(_mxz(lab)) < 4.0 else "elsewhere (mode %s)" % str(c.get("mode", "?"))
	return "elsewhere"

func _one(lab, rng: RandomNumberGenerator, leave: bool, head: String) -> void:
	var bot = Bots.new(lab, rng.randi())
	var st := {}
	var warn := {}                   # foe id -> [start tick, length]
	var last := {}                   # foe id -> tick of its last blow
	var next: int = lab.tick() + int(rng.randf_range(0.0, 60.0))
	var away := -1                   # the tick it turned
	var r := {"died": false, "blows": 0, "far": 0.0, "from": 0.0, "ticks": 0, "hp": 0.0, "moves": [], "who": head.get_slice(" ", 0), "fight": 0.0}
	var from_blow := blows.size()
	var hist := [float(lab.me().hp)]
	if not leave:
		stay_n += 1
	for q in 3000:
		var input := {}
		if away >= 0:
			if lab.tick() % 5 == 0:
				input = {"verb": Lab.V_GO, "x": lab.nest.x, "z": lab.nest.y, "run": 1}
		elif lab.in_fight():
			input = _first_timer(lab, rng, st, func(_id): return false)
		elif lab.tick() >= next:
			input = bot.break_mound()
			if int(input.get("verb", 0)) == Lab.V_ATTACK:
				next = lab.tick() + int(rng.randf_range(FT.rest_s[0], FT.rest_s[1]) * 10.0)
		var hp0 := float(lab.me().hp)
		lab.step(input)
		var t: int = lab.tick()
		hist.append(maxf(0.0, float(lab.me().hp)))
		if away >= 0 and lab.in_fight():
			r.fight = maxf(r.fight, _here(lab).distance_to(_mxz(lab)))
		if lab.in_fight():
			var fs: Array = lab.cur.combat.fighters
			for e in lab.cur.combat.events:
				if int(e.type) != 1 or int(e.b) != 0 or int(e.a) >= fs.size() or int(fs[int(e.a)].team) != 1:
					continue
				var id := int(fs[int(e.a)].world_id)
				var gap := 999
				for o in last:
					if o != id:
						gap = mini(gap, t - int(last[o]))
				last[id] = t
				var w: Array = warn.get(id, [t, 0, -2])
				var far := _here(lab).distance_to(_mxz(lab))
				if away >= 0:
					r.blows += 1
					r.far = maxf(r.far, far)
					r.moves.append("%d:%.0f at %.0f m, foe %.0f m off, %.1f s after" % [int(e.move), float(e.amount), far, lab.dist_to(id), (t - away) / 10.0])
				elif not leave:
					blows.append([float(e.amount), int(e.move), t - int(w[0]), far, gap, hp0, int(w[2])])
					for c in lab.cur.pack:
						var d := _doing(lab, int(c.id))
						mates[d] = int(mates.get(d, 0)) + 1
				if trace:
					print("      %s t=%d: %d does move %d for %.0f of %.0f, warned %d ticks, aimed at %d" % [head, t, id, int(e.move), float(e.amount), hp0, t - int(w[0]), int(w[2])])
			var n := 0
			for f in fs:
				var id := int(f.world_id)
				if id <= 0 or int(f.team) != 1:
					continue
				if bool(f.alive) and int(f.phase) == 1:
					if int(f.aim) == 0:
						n += 1
					if not warn.has(id):
						for o in warn:
							if not leave and int(f.aim) == 0 and int(warn[o][2]) == 0:
								pairs.append(t - int(warn[o][0]))
						warn[id] = [t, int(f.phase_length), int(f.aim)]
				elif int(f.phase) != 2 or not bool(f.alive):
					warn.erase(id)
			if n > 0 and not leave:
				over[mini(n, 3)] += 1
		if float(lab.me().hp) <= 0.0 or int(lab.cur.respawn_ticks) > 0:
			r.died = true
			break
		if leave and away < 0 and not last.is_empty() and lab.in_fight() and (r.who == "leave" or lab.cur.combat.fighters.filter(func(f): return int(f.team) == 1 and bool(f.alive)).size() > 1):
			away = t
			lab.world.debug({"op": 4, "id": 0, "x": LEAVE_HP, "z": float(lab.me().stamina)})
			lab.cur = lab.world.state()
			r.from = _here(lab).distance_to(_mxz(lab))
		if away >= 0 and (t - away > 300 or _here(lab).distance_to(lab.nest) < 4.0):
			break
		if str(lab.mound().state) == "broken":
			break
	if not leave:
		for w in worst:
			var most := 0.0
			for i in hist.size():
				most = maxf(most, float(hist[maxi(0, i - int(w))]) - float(hist[i]))
			worst[w].append(most)
	if leave and away >= 0:
		r.ticks = lab.tick() - away
		r.hp = float(lab.me().hp)
		left.append(r)
		if trace or r.died:
			print("   %s: %s" % [head, r])
	elif not leave and r.died:
		stay_died.append([hp0_last(hist), blows.slice(maxi(from_blow, blows.size() - 3))])

func hp0_last(hist: Array) -> float:
	return float(hist[-2]) if hist.size() > 1 else 0.0

func _q(a: Array, k: float) -> float:
	if a.is_empty():
		return -1.0
	var b := a.duplicate()
	b.sort()
	return float(b[mini(b.size() - 1, int(b.size() * k))])

func _report(measure: bool) -> void:
	if stay_n > 0:
		print("STAY %d runs, %d deaths, %d blows" % [stay_n, stay_died.size(), blows.size()])
		var kinds := {}
		for b in blows:
			if not kinds.has(b[1]):
				kinds[b[1]] = []
			kinds[b[1]].append(b)
		for m in kinds:
			var a: Array = kinds[m].map(func(b): return b[0])
			var w: Array = kinds[m].map(func(b): return b[2])
			print("  move %d: %d blows, %.0f to %.0f health (median %.0f); warned %.0f to %.0f ticks before (median %.0f), under 4 ticks %d" % [m, a.size(), _q(a, 0.0), _q(a, 1.0), _q(a, 0.5), _q(w, 0.0), _q(w, 1.0), _q(w, 0.5), w.filter(func(x): return x < 4).size()])
		print("  blows of an attack aimed at somebody else: %d; without a warning seen: %d" % [blows.filter(func(b): return b[6] > 0 or b[6] == -1).size(), blows.filter(func(b): return b[6] == -2).size()])
		for g in [5, 10, 20]:
			print("  a blow within %.1f s of another foe's: %d of %d" % [g / 10.0, blows.filter(func(b): return b[4] <= g).size(), blows.size()])
		print("  ticks with 1/2/3 foes winding up at the player: %s; second warning starts after the first by %s ticks (min, median)" % [over, [_q(pairs, 0.0), _q(pairs, 0.5)]])
		for w in worst:
			print("  most health lost inside %.0f s: median %.0f, worst %.0f, over half in %d of %d runs" % [w / 10.0, _q(worst[w], 0.5), _q(worst[w], 1.0), worst[w].filter(func(x): return x > 50.0).size(), stay_n])
		print("  the friends at the moment of a blow: %s" % mates)
		for d in stay_died:
			print("  death at a blow with %.0f left, before it: %s" % [d[0], str(d[1].map(func(b): return "move %d %.0f of %.0f, warned %d, aimed at %d, %.0f m, %d ticks after another's" % [b[1], b[0], b[5], b[2], b[6], b[3], b[4]]))])
	if not left.is_empty():
		for g in ["leave", "pair"]:
			var a: Array = left.filter(func(r): return r.who == g)
			if a.is_empty():
				continue
			var died: int = a.filter(func(r): return r.died).size()
			print("%s %d runs at %.0f health: %d deaths, hit again in %d; furthest blow %.0f m from the mound, the fight lasts to %.0f m (median), %.0f at most" % [g.to_upper(), a.size(), LEAVE_HP, died, a.filter(func(r): return r.blows > 0 or r.died).size(),
				_q(a.map(func(r): return r.far), 1.0), _q(a.map(func(r): return r.fight), 0.5), _q(a.map(func(r): return r.fight), 1.0)])
			if not measure:
				check(_pct(died, a.size()) <= 5.0, "a hurt player who leaves the mound (%s) gets away (%d of %d die)" % [g, died, a.size()])
