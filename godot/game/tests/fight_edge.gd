extends "res://game/tests/fight_stress.gd"
# A277 (AL-23): the raiders that defend the mound turn back 40 m from it. Who is still hit out there, and can a player use the line?
#   godot --headless --path godot --script res://game/tests/fight_edge.gd -- [runs=20] [seeds=1,7,42] [who=retreat,edge,edge_pack] [trace]
# retreat: starts a fight at the mound and runs home. edge: leads the raiders over the line and bites them while they walk home, again and again, then breaks the mound; edge_pack: with the pack.
# back: like edge, but it only leads them out to be rid of them and bites the mound while they are away. No picture; the real C world.
const LINE := 40.0
const LONG := 3000

func _initialize() -> void:
	who = ["retreat", "edge", "edge_pack", "back"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("who="):
			who = Array(a.substr(4).split(","))
		elif a.begins_with("runs="):
			runs = int(a.substr(5))
		elif a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(v): return int(v))
		trace = trace or a == "trace"
	for s: int in seeds:
		var lab = Lab.new(s)
		if _stage(lab, s, "mound") < 0:
			print("FAIL seed=%d: the mound could not be set up" % s)
			continue
		lab.world.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
		lab.cur = lab.world.state()
		var start: PackedByteArray = lab.world.snapshot()
		for p: String in who:
			for k in runs:
				lab.restore_from(start)
				cells.get_or_add(p, []).append(_edge(lab, p, hash([p, s, k])))
				if trace:
					print("  %s seed=%d run %d %s" % [p, s, k, cells[p][-1]])
	var bad := 0
	for p: String in who:
		var c: Array = cells.get(p, [])
		var sum := func(key: String) -> float: return c.reduce(func(t, x): return t + float(x[key]), 0.0)
		var won: Array = c.filter(func(x): return x.end == "win")
		print("edge %s: %d runs, mound broken %d, died %d, got away %d, no end %d; median %.0f s, health left %.0f %%; crossings %d; bites on somebody of the player's by a raider that had given up %d, not counted, one already under way that landed in the very tick it gave up %d; bites on the player beyond the line %d by a defender (one still inside, or not over it yet), %d by a party on its way to the nest or the herd; with the player out there too, those that fight on at most %.1f m out; damage to raiders that had given up %.0f of %.0f; raiders killed %.1f a run, of those walking home %.1f" % [
			p, c.size(), won.size(), c.filter(func(x): return x.end == "death").size(), c.filter(func(x): return x.end == "away").size(), c.filter(func(x): return x.end == "none").size(),
			q(c.map(func(x): return x.len), 0.5), 100.0 * sum.call("hp") / maxf(1.0, c.size()), sum.call("gave"), sum.call("hit_gave"), sum.call("last"), sum.call("hit_out"), sum.call("hit_party"), c.reduce(func(t, x): return maxf(t, x.far), 0.0),
			sum.call("free"), sum.call("dealt"), sum.call("killed") / maxf(1.0, c.size()), sum.call("free_kill") / maxf(1.0, c.size())])
		bad += int(sum.call("hit_gave"))
	# allowed: the bite or charge that lands in the very tick the raider gives up (it was already in the air), and a defender that is still inside the line. Not allowed: any later one.
	print("fight_edge: %s" % ("a raider that had given up hit somebody %d times: FAIL" % bad if bad > 0 else "no raider that had given up hit anybody (a bite or charge already under way in the tick it gives up is not counted): ok"))
	quit(int(bad > 0))

func _edge(lab, p: String, sd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var bot = Bots.new(lab, rng.randi())
	if p != "edge_pack":
		for c in lab.cur.pack.duplicate():
			lab.step({"verb": V_DISMISS, "target": int(c.id)})
	var r := {"end": "none", "len": 0.0, "hp": 0.0, "gave": 0, "hit_gave": 0, "last": 0, "hit_out": 0, "hit_party": 0, "far": 0.0, "free": 0.0, "dealt": 0.0, "killed": 0, "free_kill": 0}
	var full: float = maxf(float(lab.me().get("hp_max", 0.0)), float(lab.me().hp))
	var m0: Dictionary = lab.mound()
	var mound := Vector2(float(m0.x), float(m0.z))
	var out: Vector2 = (lab.nest - mound).normalized().rotated(rng.randf_range(-0.6, 0.6))
	var t0 := -1
	var given := {}
	var leading := false
	for i in LONG + 900:
		var t: int = lab.tick()
		var here := Vector2(float(lab.me().x), float(lab.me().z))
		var fighting: bool = lab.in_fight()
		var living: Array = (lab.mound().members as Array).filter(func(id): return not bool(lab.ent(int(id)).dead))
		var input := {}
		if fighting and t0 < 0:
			t0 = t
		if fighting and not leading and here.distance_to(mound) < LINE:
			leading = p != "back" or int(lab.cur.combat.fighters.filter(func(x): return int(x.team) == 1 and bool(x.alive)).size()) > 0
		if leading:
			var walkers := living.filter(func(id): return given.has(int(id)) and lab.dist_to(int(id)) < 30.0)
			if here.distance_to(mound) < LINE + 0.4:
				if t % 3 == 0:
					input = {"verb": Lab.V_GO, "x": (mound + out * (LINE + 8.0)).x, "z": (mound + out * (LINE + 8.0)).y, "run": 1}
			elif fighting and lab.dist_to(int(lab.cur.active) + 1) < 5.0 and not given.has(int(lab.cur.active) + 1):
				input = _attack(lab, int(lab.cur.active) + 1)       # one that has not given up (a party on its way to the herd or the nest) is fought
			elif p.begins_with("edge") and not walkers.is_empty() and fighting:
				walkers.sort_custom(func(a, b): return lab.dist_to(int(a)) < lab.dist_to(int(b)))
				var id := int(walkers[0])
				var to := (Vector2(float(lab.ent(id).x), float(lab.ent(id).z)) - here).normalized()
				if lab.dist_to(id) > 1.5 and lab.dist_to(id) < 6.0 and int(_f(lab, 0).get("charges", 0)) > 0 and not bool(_f(lab, 0).get("dashing", false)):
					input = {"verb": Lab.V_DASH, "hx": int(to.x * 32767.0), "hz": int(to.y * 32767.0), "dir": 0}
				elif lab.dist_to(id) < 4.0:
					input = _attack(lab, id)          # from outside the line, for as long as one is in reach
			elif not fighting:
				if p == "retreat":
					r.end = "away"
					break
				if p == "back" or float(lab.me().hp) > full * 0.6 or i % 200 == 0:
					leading = false
		elif not fighting:
			input = bot.break_mound() if rng.randf() < 0.3 else {}
		elif living.size() > 0 and t % 4 == 0:
			input = _attack(lab, int(lab.cur.active) + 1)
		var hp_was := {}
		for id in living:
			hp_was[int(id)] = float(lab.ent(int(id)).hp)
		var slots := {}                 # who is in which place of the fight, and who had given up, before the tick: the places change when the lock moves to another raider
		var gone: Dictionary = given.duplicate()
		var was := {}
		if fighting:
			for k in lab.cur.combat.fighters.size():
				slots[k] = lab.cur.combat.fighters[k]
			for id in living:
				was[int(id)] = bool(lab.ent(int(id)).returning)
		lab.step(input)
		for id in living:
			var e: Dictionary = lab.ent(int(id))
			var d := Vector2(float(e.x), float(e.z)).distance_to(mound)
			var gave: bool = given.has(int(id))
			if lab.in_fight() and bool(e.returning) and lab.cur.combat.fighters.any(func(x): return int(x.world_id) == int(id) and bool(x.alive)):
				if not gave and not was.get(int(id), false):      # it turned round in this tick, in the fight: that is giving up (one attacked on its way home was `returning` before)
					r.gave += 1
					given[int(id)] = true
			elif gave and not bool(e.returning):
				given.erase(int(id))
			if lab.in_fight() and not ((int(lab.mound().raiders) >> (int(id) - 1)) & 1) and lab.cur.combat.fighters.any(func(x): return int(x.world_id) == int(id) and bool(x.alive)):
				if Vector2(float(lab.me().x), float(lab.me().z)).distance_to(mound) > LINE and not given.has(int(id)):
					if trace and d > 42.0 and r.far <= 42.0:
						print("      t=%d raider %d fights on %.1f m out, returning %s, was %s" % [lab.tick(), int(id), d, e.returning, was.get(int(id), "-")])
					r.far = maxf(r.far, d)
			var lost := maxf(0.0, float(hp_was[int(id)]) - float(e.hp))
			r.dealt += lost
			r.free += lost if gave else 0.0
			if bool(e.dead):
				r.killed += 1
				r.free_kill += int(gave)
		if lab.in_fight():
			var fs: Array = lab.cur.combat.fighters
			for e in lab.cur.combat.events:
				if int(e.type) != 1:
					continue
				var from: Dictionary = slots.get(int(e.a), fs[int(e.a)] if int(e.a) < fs.size() else {})
				var on: Dictionary = slots.get(int(e.b), fs[int(e.b)] if int(e.b) < fs.size() else {})
				if int(from.get("team", 0)) == 1 and int(on.get("team", 1)) != 1:
					var by := int(from.world_id)
					if trace and int(e.a) < fs.size() and int(fs[int(e.a)].world_id) != by:
						print("      t=%d bitten by raider %d, %.1f m out; the same place holds raider %d after the tick; player %.1f m out, move %d for %.0f" % [lab.tick(), by, Vector2(float(lab.ent(by).x), float(lab.ent(by).z)).distance_to(mound), int(fs[int(e.a)].world_id), Vector2(float(lab.me().x), float(lab.me().z)).distance_to(mound), int(e.move), float(e.amount)])
					if trace and not gone.has(by) and given.has(by):
						print("      t=%d raider %d bit in the tick it gave up, %.1f m out; move %d for %.0f" % [lab.tick(), by, Vector2(float(lab.ent(by).x), float(lab.ent(by).z)).distance_to(mound), int(e.move), float(e.amount)])
					r.last += int(not gone.has(by) and given.has(by))
					r.hit_gave += int(gone.has(by))
					if gone.has(by):
						print("      t=%d raider %d (returning %s) %.1f m out bit somebody, move %d for %.0f; the player %.1f m out" % [lab.tick(), by, lab.ent(by).returning, Vector2(float(lab.ent(by).x), float(lab.ent(by).z)).distance_to(mound), int(e.move), float(e.amount), Vector2(float(lab.me().x), float(lab.me().z)).distance_to(mound)])
					var party := bool((int(lab.mound().raiders) >> (by - 1)) & 1)
					r.hit_party += int(int(e.b) == 0 and party)
					r.hit_out += int(int(e.b) == 0 and not party and Vector2(float(lab.me().x), float(lab.me().z)).distance_to(mound) > LINE)
		if float(lab.me().hp) <= 0.0 or int(lab.cur.respawn_ticks) > 0:
			r.end = "death"
			break
		if str(lab.mound().state) == "broken":
			r.end = "win"
			break
		if t0 >= 0 and lab.tick() - t0 >= LONG:
			break
	r.len = (lab.tick() - t0) / 10.0 if t0 >= 0 else -1.0
	r.hp = maxf(0.0, float(lab.me().hp)) / full
	return r
