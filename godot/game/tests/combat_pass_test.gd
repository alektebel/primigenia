extends SceneTree
# The combat pass (docs/briefs/combat-pass.md, A265, A266.4): a first-timer's fights measured on the real valley and the real C world, no frames.
#   godot --headless --path godot --script res://game/tests/combat_pass_test.gd -- part=thief|mound|alone|alone_guards|spines|death|alpha [runs=60] [seeds=1,7,42] [trace]
# The first-timer is a set of STARTING VALUES (nobody has been measured): how long until a click, how long until the dodge picture is answered and how often it is.
const Lab := preload("res://game/tests/prologue_lab.gd")
const Bots := preload("res://game/tests/prologue_bots.gd")
const BITE := 0
const FT := {
	"click_s": [0.3, 1.2],     # from the start of a fight to the click that keeps the target
	"react_s": [0.45, 1.1],    # from the start of a wind-up to the right click
	"answers": 0.8,            # how often a warning with the picture is answered at all
	"answers_plain": 0.35,     # ... a wind-up without the picture (every foe but the thief)
	"on_foe": 0.4,             # the right click goes where the cursor is: on the foe this often, else to any side
	"rest_s": [0.2, 0.9],      # between two clicks on the mound
}
var runs := 60
var seeds := [1, 7, 42]
var part := "thief"
var trace := false
var failed := 0
var died_all := 0
var mound_runs := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed += 0 if ok else 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("runs="):
			runs = int(a.substr(5))
		elif a.begins_with("part="):
			part = a.substr(5)
		elif a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(v): return int(v))
		trace = trace or a == "trace"
	for s: int in seeds:
		var lab = Lab.new(s)
		match part:
			"thief":
				_thief(lab, s)
			"mound", "alone", "alone_guards":
				_mound(lab, s, part != "mound")
			"spines":
				_spines(lab, s)
			"death":
				_death(lab, s)
			"alpha":
				_alpha(lab, s)
	if mound_runs > 0:
		check(_pct(died_all, mound_runs) >= 3.0 and _pct(died_all, mound_runs) <= 15.0, "mound: the first-timer dies in %d of %d (%.1f %%)" % [died_all, mound_runs, _pct(died_all, mound_runs)])
	print("combat pass %s: %s" % [part, "PASS" if failed == 0 else "%d FAILED" % failed])
	quit(1 if failed else 0)

func _pct(n: int, of: int) -> float:
	return 100.0 * n / maxf(of, 1.0)

static func median(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])

## One first-timer in a fight. `st` keeps what it is doing between ticks; the returned input is this tick's.
func _first_timer(lab, rng: RandomNumberGenerator, st: Dictionary, picture_for: Callable) -> Dictionary:
	var t: int = lab.tick()
	var fs: Array = lab.cur.combat.fighters
	if int(st.get("fight", -1)) != int(lab.cur.combat.tick) - (t - int(st.get("t", t))):     # a new fight: its clock does not follow ours
		st.click = t + int(rng.randf_range(FT.click_s[0], FT.click_s[1]) * 10.0)
		st.dash = -1
		st.wind = {}
		st.fight = int(lab.cur.combat.tick)
		st.t = t
	for f in fs:
		var id := int(f.world_id)
		if id <= 0 or int(f.team) != 1 or not bool(f.alive):
			continue
		var winding := int(f.phase) == 1 and int(f.aim) == 0
		if winding and not bool(st.wind.get(id, false)):
			if int(st.dash) < 0 and rng.randf() < float(FT.answers if picture_for.call(id) else FT.answers_plain):
				st.dash = t + int(rng.randf_range(FT.react_s[0], FT.react_s[1]) * 10.0)
				st.dash_of = id
		st.wind[id] = winding
	if int(st.dash) >= 0 and t >= int(st.dash):
		st.dash = -1
		var me: Dictionary = lab.me()
		var to: Vector2 = Vector2(float(lab.ent(st.dash_of).x) - float(me.x), float(lab.ent(st.dash_of).z) - float(me.z)).normalized()
		var dir := to if rng.randf() < FT.on_foe else to.rotated(rng.randf_range(-PI, PI))
		return {"verb": Lab.V_DASH, "hx": int(dir.x * 32767.0), "hz": int(dir.y * 32767.0), "dir": 0}
	var id2 := int(lab.cur.active) + 1
	if t >= int(st.click) and (int(lab.cur.order.verb) != Lab.V_ATTACK or int(lab.cur.order.target) != id2):
		return {"verb": Lab.V_ATTACK, "target": id2, "move": BITE, "dir": Lab.REPEAT_BIT}
	return {}

func _ev(lab, type: int) -> Array:
	return (lab.cur.get("social_events", []) as Array).filter(func(e): return int(e.type) == type)

func _thief(lab, seed_n: int) -> void:
	var start: PackedByteArray = lab.world.snapshot()
	var r := {"n": 0, "attempt": 0, "dodged": 0, "warned": 0, "won": 0, "died": 0, "hurt": 0, "opened": 0, "bites": 0, "free": 0}
	var len_s := []
	var ratio := {"open": [], "plain": []}
	for k in runs:
		lab.restore_from(start)
		lab.quest = Lab.Quest.new("res://game/data/quests/first.json")
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["thief", seed_n, k])
		var one := _thief_run(lab, rng, ratio)
		r.n += 1
		for key in ["attempt", "dodged", "warned", "won", "died", "hurt", "opened", "bites", "free"]:
			r[key] += int(one[key])
		if one.won:
			len_s.append(one.len / 10.0)
		if trace:
			print("   run %d: %s" % [k, one])
	len_s.sort()
	var head := "thief seed=%d " % seed_n
	check(_pct(r.attempt, r.n) >= 95.0, head + "it completes a bite attempt in %d of %d runs" % [r.attempt, r.n])
	check(_pct(r.dodged, r.n) >= 70.0, head + "the first-timer dodges a bite in %d of %d" % [r.dodged, r.n])
	check(median(len_s) >= 6.0 and median(len_s) <= 15.0, head + "fight length median %.1f s (%.1f to %.1f), won %d" % [median(len_s), len_s[0] if len_s else -1.0, len_s[-1] if len_s else -1.0, r.won])
	check(_pct(r.died, r.n) < 2.0, head + "the player dies in %d of %d" % [r.died, r.n])
	print("     bites %d, of them missed without a dodge %d; warned %d, bitten %d, opened %d; hits on an open foe %d (mean %.1f), others %d (mean %.1f)" % [r.bites, r.free, r.warned, r.hurt, r.opened, ratio.open.size(), _mean(ratio.open), ratio.plain.size(), _mean(ratio.plain)])

static func _mean(a: Array) -> float:
	return a.reduce(func(x, y): return x + y, 0.0) / maxf(a.size(), 1.0)

func _thief_run(lab, rng: RandomNumberGenerator, ratio: Dictionary) -> Dictionary:
	var out := {"attempt": false, "dodged": false, "warned": false, "won": false, "died": false, "hurt": false, "opened": false, "len": 0, "end": "", "bites": 0, "free": 0, "hp": 0}
	var bot = Bots.new(lab, rng.randi())
	var m: Dictionary = lab.mound()
	var thief := 0
	for i in 32:
		if (int(m.raiders) >> i) & 1:
			thief = i + 1
	var st := {}
	var t0 := -1
	var prev := {}
	var dash_at := -100
	var open_before := false
	for q in 1500:
		var input := {}
		if lab.in_fight():
			if t0 < 0:
				t0 = lab.tick()
			input = _first_timer(lab, rng, st, func(id): return id == thief)
		elif t0 >= 0:
			break
		elif lab.dist_to(thief) < 6.0:
			input = {} if int(lab.cur.order.verb) == Lab.V_ATTACK else {"verb": Lab.V_ATTACK, "target": thief, "move": BITE, "dir": Lab.REPEAT_BIT}
		else:
			input = bot.go(bot.ent_xz(thief), 2.0)[1]
			if lab.tick() % 10 == 0:
				input = {"verb": Lab.V_GO, "x": bot.ent_xz(thief).x, "z": bot.ent_xz(thief).y, "run": 1}
		if int(input.get("verb", 0)) == Lab.V_DASH:
			dash_at = lab.tick()
		lab.step(input)
		if not lab.in_fight():
			continue
		var f := {}
		for x in lab.cur.combat.fighters:
			if int(x.world_id) == thief:
				f = x
		if f.is_empty():
			continue
		var winding := int(f.phase) == 1 and int(f.move) == BITE
		out.warned = out.warned or (winding and int(f.phase_length) >= 10)
		if trace and winding and int(prev.get("phase", 0)) != 1:
			print("      t+%d wind-up %d ticks at gap, hp %.0f" % [lab.tick() - t0, int(f.phase_length), float(f.hp)])
		var hit := false
		for e in lab.cur.combat.events:
			if int(e.type) != 1:
				continue
			if int(e.b) == 0:
				out.hurt = true
				hit = true
			elif int(e.a) == 0 and int(e.move) == BITE:
				(ratio.open if open_before else ratio.plain).append(float(e.amount))
		hit = hit or bool(prev.get("hit", false))
		if int(prev.get("phase", 0)) == 2 and int(f.phase) != 2 and int(prev.get("move", -1)) >= 0:
			out.attempt = true
			out.bites += 1
			if not hit and dash_at >= int(prev.wind_at):
				out.dodged = true
			elif not hit:
				out.free += 1                                   # it missed a player who did not dodge
			hit = false
		if int(f.open_ticks) > 0:
			out.opened = true
		open_before = int(f.open_ticks) > 0
		prev = {"phase": int(f.phase), "move": int(f.move), "hit": hit and int(f.phase) == 2, "wind_at": lab.tick() - 1 if winding and int(prev.get("phase", 0)) != 1 else int(prev.get("wind_at", 0))}
	out.len = lab.tick() - t0 if t0 >= 0 else 0
	out.died = float(lab.me().hp) <= 0.0
	out.hp = int(lab.me().hp)
	out.won = t0 >= 0 and int(lab.cur.outcome) == 1
	out.end = str(lab.cur.outcome)
	return out

## The mound: the competent bot plays the game up to the task "break the mound" once per seed; from there the first-timer fights it `runs` times.
func _mound(lab, seed_n: int, alone: bool) -> void:
	var head := "%s seed=%d " % [part, seed_n]
	var bot = Bots.new(lab, seed_n)
	while lab.tick() < 20000 and not (lab.quest.done_at.has("egg_back") and lab.quest.done_at.has("recruit")) and not lab.lost():
		lab.step(bot.competent())
	if str(lab.mound().get("state", "")) == "broken" or lab.lost():
		check(false, head + "the bot could not reach the mound task (tick %d)" % lab.tick())
		return
	var start: PackedByteArray = lab.world.snapshot()
	var pack0: int = lab.cur.pack.size()
	print("     from tick %d, hp %.0f, pack %s" % [lab.tick(), float(lab.me().hp), lab.cur.pack.map(func(c): return "%d:%.0fhp" % [int(c.id), float(lab.ent(int(c.id)).hp)])])
	var fell := []
	var done := {"engaged": 0, "died": 0, "fell": 0, "mates": 0, "mate_bites": 0}
	for k in runs:
		lab.restore_from(start)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([part, seed_n, k])
		if alone:
			for c in lab.cur.pack:
				lab.world.debug({"op": 3, "id": int(c.id)})
			if part == "alone":                      # the guards already beaten: the time is the mound's
				for id in lab.mound().members:
					lab.world.debug({"op": 3, "id": int(id)})
			lab.cur = lab.world.state()
		var one := _mound_run(lab, rng)
		if trace:
			print("   run %d: %s" % [k, one])
		for key in ["engaged", "died", "fell"]:
			done[key] += int(one[key])
		done.mate_bites += one.mate_bites
		if one.fell:
			fell.append(one.len / 10.0)
	fell.sort()
	var lo := 45.0 if alone else 15.0
	var hi := 70.0 if alone else 25.0
	check(median(fell) >= lo and median(fell) <= hi, head + "pack of %d: the mound falls %.1f s after the first bite (median; %.1f to %.1f), in %d of %d runs" % [0 if alone else pack0, median(fell), fell[0] if fell else -1.0, fell[-1] if fell else -1.0, done.fell, runs])
	print("     bites by mates: %.1f a run" % (float(done.mate_bites) / runs))
	if not alone:
		check(_pct(done.engaged, runs) >= 90.0, head + "a guard engages in %d of %d" % [done.engaged, runs])
		print("     %sthe first-timer dies in %d of %d" % [head, done.died, runs])
		died_all += int(done.died)          # judged over the three seeds together (3 to 15 %): 60 runs of one seed are too few to tell 2 % from 5 %
		mound_runs += runs

func _mound_run(lab, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"engaged": false, "died": false, "fell": false, "len": 0, "mate_bites": 0, "hp": 0, "fights": 0}
	var bot = Bots.new(lab, rng.randi())
	var st := {}
	var t0 := -1
	var next: int = lab.tick() + int(rng.randf_range(0.0, 60.0))
	var was := false
	for q in 3000:
		var input := {}
		if lab.in_fight():
			if not was:
				out.fights += 1
				out.engaged = true
				if trace:
					print("      fight t=%d with %d, me %.0f hp" % [lab.tick(), int(lab.cur.active) + 1, float(lab.me().hp)])
			input = _first_timer(lab, rng, st, func(_id): return false)
		elif lab.tick() >= next:
			input = bot.break_mound()
			if int(input.get("verb", 0)) == Lab.V_ATTACK:
				next = lab.tick() + int(rng.randf_range(FT.rest_s[0], FT.rest_s[1]) * 10.0)
		was = lab.in_fight()
		lab.step(input)
		if trace and lab.in_fight():
			for e in lab.cur.combat.events:
				if int(e.type) == 1 and int(e.b) == 0:
					var by: Dictionary = lab.cur.combat.fighters[int(e.a)]
					print("      hurt %.0f by %d move %d, me %.0f; foes %d" % [float(e.amount), int(by.world_id), int(e.move), float(lab.me().hp), lab.cur.combat.fighters.filter(func(x): return int(x.team) == 1 and bool(x.alive)).size()])
		for e in _ev(lab, 34):
			if trace:
				print("      bite by %d, mound %.0f hp, t=%d" % [int(e.by), float(e.value), lab.tick()])
			if int(e.move) == 0:
				if t0 < 0:
					t0 = lab.tick()
				out.mate_bites += int(int(e.by) > 0)
		if float(lab.me().hp) <= 0.0 or int(lab.cur.respawn_ticks) > 0:
			out.died = true
			break
		if str(lab.mound().state) == "broken":
			out.fell = true
			break
	out.len = lab.tick() - t0
	out.hp = int(lab.me().hp)
	return out

func _played_to(lab, seed_n: int, task: String) -> bool:
	var bot = Bots.new(lab, seed_n)
	while lab.tick() < 30000 and not lab.quest.done_at.has(task) and not lab.lost():
		lab.step(bot.competent())
	return lab.quest.done_at.has(task)

const RAID_SPINES := 5

## The bot plays to the new body; from there a first-timer in fights and the bot between them play to the end, `runs` times. The film and the card wait while the raider is due (first_quest.gd spines_due).
func _spines(lab, seed_n: int) -> void:
	var head := "spines seed=%d " % seed_n
	if not _played_to(lab, seed_n, "evolve"):
		check(false, head + "the bot could not reach the new body")
		return
	var start: PackedByteArray = lab.world.snapshot()
	var q: Dictionary = lab.quest.to_dict()
	var r := {"fight": 0, "raider_first": 0, "pricked": 0, "felt": 0, "bites": 0, "died": 0, "finished": 0, "won": 0}
	var comes := []
	var waits := []
	var lens := []
	for k in runs:
		lab.restore_from(start)
		lab.quest = Lab.Quest.new("res://game/data/quests/first.json")
		lab.quest.from_dict(q.duplicate(true))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["spines", seed_n, k])
		var bot = Bots.new(lab, rng.randi())
		var st := {}
		var from: int = lab.tick()
		var fin := -1
		var f0 := -1
		var f1 := -1
		var first := 0
		var felt := false
		var idle: int = from + int(rng.randf_range(0.0, 100.0))       # looking at the new body
		var died := false
		for t in 6000:
			var m: Dictionary = lab.mound()
			var due: bool = int(m.raid_kind) == RAID_SPINES
			if fin < 0 and lab.finished():
				fin = lab.tick()
			if fin >= 0 and not due and not lab.in_fight() and lab.tick() > from + 2:
				break
			var input := {}
			var with_raider: bool = lab.in_fight() and ((int(m.raiders) >> int(lab.cur.active)) & 1) != 0 and due
			if lab.in_fight():
				input = _first_timer(lab, rng, st, func(_id): return false)
			elif lab.tick() >= idle:
				input = bot.competent()
			if trace and due and lab.tick() % 20 == 0 and int(m.raiders) > 0:
				for i in 32:
					if (int(m.raiders) >> i) & 1:
						print("      t+%d raider %d at %.0f,%.0f (%.0f m), me %.0f,%.0f speed %.1f, its speed %.1f" % [lab.tick() - from, i + 1, float(lab.ent(i + 1).x), float(lab.ent(i + 1).z), lab.dist_to(i + 1), float(lab.me().x), float(lab.me().z), float(lab.me().speed), float(lab.ent(i + 1).speed)])
			lab.step(input)
			if with_raider and f0 < 0:
				f0 = lab.tick() - 1
			if f0 >= 0 and f1 < 0:
				if not lab.in_fight():
					f1 = lab.tick()
					r.won += int(int(lab.cur.outcome) == 1)
				var fs: Array = lab.cur.combat.fighters
				if first == 0 and fs.size() > 1 and int(fs[1].move) == BITE and int(fs[1].phase) == 1:
					first = 1                                  # its bite is on the way before anybody touched it
				if trace and lab.tick() - f0 < 40:
					for e in lab.cur.combat.events:
						if int(e.type) == 1:
							print("        +%d hit a%d b%d move %d %.1f" % [lab.tick() - f0, int(e.a), int(e.b), int(e.move), float(e.amount)])
				for e in lab.cur.combat.events:
					if int(e.type) != 1 or fs.is_empty():
						continue
					if first == 0:
						first = 1 if int(e.a) == 1 or int(e.move) == -2 else 2
					felt = felt or int(e.move) == -2
					if int(e.a) == 1 and int(e.b) == 0:
						r.bites += 1
					if int(e.a) == 0 and int(e.b) == 1 and int(e.move) == -2:
						r.pricked += 1
			died = died or float(lab.me().hp) <= 0.0
		r.fight += int(f0 >= 0)
		r.raider_first += int(first == 1)
		r.felt += int(felt)
		r.died += int(died)
		r.finished += int(fin >= 0)
		if f0 >= 0:
			comes.append((f0 - from) / 10.0)
			if f1 > 0:
				lens.append((f1 - f0) / 10.0)
		waits.append(maxf(0.0, (lab.tick() - fin) / 10.0) if fin >= 0 else 999.0)
		if trace:
			print("   run %d: fight at %d, over %d, first %d, last task %d, end at %d" % [k, f0 - from, f1 - from, first, fin - from, lab.tick() - from])
	comes.sort()
	waits.sort()
	lens.sort()
	check(_pct(r.fight, runs) >= 95.0, head + "the fight with the spines happens before the end in %d of %d" % [r.fight, runs])
	check(not comes.is_empty() and comes[0] >= 20.0 and comes[-1] <= 40.0, head + "the raider is at the player %.1f to %.1f s after the new body" % [comes[0] if comes else -1.0, comes[-1] if comes else -1.0])
	check(_pct(r.raider_first, runs) >= 90.0, head + "the raider begins its bite before anybody bites it in %d of %d; the spines prick it in %d" % [r.raider_first, runs, r.felt])
	check(r.bites > 0 and r.pricked == r.bites, head + "%d of its %d bites on the player cost it health" % [r.pricked, r.bites])
	check(waits[-1] <= 60.0, head + "after the last task the end waits %.1f s at the most (median %.1f); the quest ends in %d of %d" % [waits[-1], median(waits), r.finished, runs])
	print("     fight length median %.1f s (%.1f to %.1f), won %d, the player died in %d" % [median(lens), lens[0] if lens else -1.0, lens[-1] if lens else -1.0, r.won, r.died])

## The player dies at the mound: how long after the new hatching is everybody who was in the pack, alive, beside them?
func _death(lab, seed_n: int) -> void:
	var head := "death seed=%d " % seed_n
	if not _played_to(lab, seed_n, "recruit"):
		check(false, head + "the bot could not reach the mound task")
		return
	var start: PackedByteArray = lab.world.snapshot()
	var took := []
	var back := 0
	var pack_n := 0
	var died := 0
	for k in runs:
		lab.restore_from(start)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["death", seed_n, k])
		var bot = Bots.new(lab, rng.randi())
		var hurt := false
		for t in 3000:
			var input := {}
			if not lab.in_fight():
				input = bot.break_mound()
			else:                                      # half a hit left, from somewhere in the middle of the fight on
				hurt = hurt or rng.randf() < 0.1
				if hurt:
					lab.world.debug({"op": 4, "id": 0, "x": 0.5, "z": -1.0})
			lab.step(input)
			if int(lab.cur.respawn_ticks) > 0:
				break
		if int(lab.cur.respawn_ticks) <= 0:
			continue
		died += 1
		var who: Array = lab.cur.pack.map(func(c): return int(c.id)).filter(func(id): return not bool(lab.ent(id).dead))
		while int(lab.cur.respawn_ticks) > 0:
			lab.step()
		var t0: int = lab.tick()
		var all := false
		while lab.tick() - t0 < 300 and not all:
			lab.step()
			all = who.all(func(id): return lab.in_pack(id) and lab.dist_to(id) <= 9.0)
		pack_n += who.size()
		back += int(all)
		took.append((lab.tick() - t0) / 10.0)
		if trace:
			print("   run %d: pack %s, together %s after %.1f s" % [k, who, all, took[-1]])
	took.sort()
	check(died == runs, head + "the player died in %d of %d" % [died, runs])
	check(back == died and died > 0 and took[-1] <= 10.0, head + "the living pack (%d in all) is at the nest with them in %d of %d, %.1f s after hatching at the latest (median %.1f)" % [pack_n, back, died, took[-1] if took else -1.0, median(took)])

## The whole prologue, from the first tick to the end card, `runs` times: a first-timer in the fights (the dodge picture shows in the thief's), the bot between them. Deaths by the task that was open.
func _alpha(lab, seed_n: int) -> void:
	var head := "alpha seed=%d " % seed_n
	var start: PackedByteArray = lab.world.snapshot()
	var ids: Array = lab.quest.steps().map(func(s): return str(s.id))
	var at := {}
	var ends := 0
	var with_death := 0
	var lost := 0
	var len_s := []
	var stuck := []
	for k in runs:
		lab.restore_from(start)
		lab.quest = Lab.Quest.new("res://game/data/quests/first.json")
		lab._paid = {}
		lab.cur = lab.world.state()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["alpha", seed_n, k])
		var bot = Bots.new(lab, rng.randi())
		var st := {}
		var deaths := 0
		var was := false
		var wait := int(rng.randf_range(3.0, 30.0))
		var done := false
		for t in 16000:
			if lab.lost():
				break
			var dead: bool = float(lab.me().hp) <= 0.0 or int(lab.cur.respawn_ticks) > 0
			if dead and not was:
				deaths += 1
				var open := "end"
				for id in ids:
					if not lab.quest.done_at.has(id):
						open = id
						break
				at[open] = int(at.get(open, 0)) + 1
			was = dead
			if lab.finished() and not lab.in_fight() and int(lab.mound().raid_kind) != RAID_SPINES and not dead:
				done = true
				break
			var input := {}
			if lab.in_fight():
				input = _first_timer(lab, rng, st, func(_id): return not lab.quest.done_at.has("egg_back"))
			elif t >= wait:
				input = bot.competent()
			lab.step(input)
		ends += int(done)
		with_death += int(deaths > 0)
		lost += int(lab.lost())
		if done:
			len_s.append(lab.tick() / 10.0)
		elif not lab.lost():
			stuck.append(k)
		if trace:
			print("   run %d: %s after %d ticks, deaths %d, open %s" % [k, "end" if done else "no end", lab.tick(), deaths, ids.filter(func(id): return not lab.quest.done_at.has(id))])
	check(ends + lost == runs, head + "%d of %d runs reach the end, %d lose the lineage, stuck %s" % [ends, runs, lost, stuck])
	print("     alpha seed=%d: %d of %d runs with a death; deaths by open task %s; %.0f s to the end (median)" % [seed_n, with_death, runs, at, median(len_s)])
