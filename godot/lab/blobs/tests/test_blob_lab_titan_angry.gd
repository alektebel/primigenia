extends RefCounted
## Blob lab, the angry titan (docs/briefs/blob-lab-angry-titan.md, LAB-3): anger falls on a dodged strike and rises on a hit, fruit is trampled above half anger and eaten below,
## greeting is refused while angry, a failed sequence resets it to 40, three sequences bond it, the friends hold back, the card and the log.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_titan_angry

const Bots := preload("res://lab/blobs/tests/titan_angry_bots.gd")
const Factory := preload("res://lab/blobs/core/factory.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_titan_angry"

func _tick(sim, ctrl := {}, n := 1) -> void:
	for i in n:
		sim.player_ctrl = ctrl.duplicate() if i == 0 else {}
		sim.step(DT)
		sim.clear_events()

func _bite(sim, att, d) -> void:
	sim.resolve_hit(att, d, sim._snapshot(sim.tuning.move("bite")), 1.0, false)

func _made(friends := false, seed_value := 7) -> Dictionary:
	return Bots.make(seed_value, friends)

func run(t) -> void:
	_setup(t)
	_anger(t)
	_fruit(t)
	_greet(t)
	_reset_and_bond(t)
	_ends(t)
	_friends(t)
	_second_pass(t)
	_bots(t)

func _setup(t) -> void:
	var m := _made()
	var sim = m.sim
	t.eq(m.registry.errors.size(), 0, "titan_angry: no plug-in fails to load: %s" % str(m.registry.errors))
	t.eq(m.data.errors.size(), 0, "titan_angry: the data files parse")
	t.check(m.registry.get_item("rules", "titan_angry") != null and m.data.tunables.has("titan_angry.on"), "titan_angry: the rule and its tunables exist")
	var order: Array = m.data.scenario_order
	t.eq(order[order.find("titan_flee") + 1], "titan_angry", "titan_angry: the picker lists it right after titan_flee")
	t.eq(m.data.exp_for("titan_angry"), "titan_angry", "titan_angry: the scenario id opens its own preset (not the variant)")
	t.check(m.data.experiences.has("titan_angry2") and int(m.data.experiences.titan_angry2.friends) == 2, "titan_angry: the variant with two friends exists (x:titan_angry:2)")
	t.eq(sim.scenario_id, "titan_angry", "titan_angry: the scenario id is on the sim")
	var ar = sim.rule("titan_angry")
	t.eq([ar.mode, int(ar.anger)], ["angry", 100], "titan_angry: it starts angry, anger 100")
	t.eq(sim.bonding.style_id, "gift", "titan_angry: stages 1 and 2 use the gift verbs")
	t.eq(sim.player.pos.distance_to(Vector2(0, -20)) < 0.01 and sim.blobs.filter(func(b): return b.team == "friend").size() == 0, true, "titan_angry: you start alone, 30 m south of it")
	var ids: Array = ["standing.skull_r"]
	var marks: Array = Standing_marks(sim)
	t.check(marks.size() > 0 and marks[0].skull, "titan_angry: it shows a skull (deadly) for you alone")
	t.eq(m.tuning.get_i("copy.len_start") * 100 + m.tuning.get_i("copy.max_len") * 10 + m.tuning.get_i("copy.miss_limit"), 4 * 100 + 6 * 10 + 1, "titan_angry: copy is 4 .. 6 gestures with one miss allowed")
	t.eq(m.tuning.get_f("copy.window_s"), 2.0, "titan_angry: 2.0 s for each gesture")
	var m0 := Factory.make("melee", "biter", "ground", 3)
	t.eq([m0.tuning.get_i("copy.len_start"), m0.tuning.get_i("copy.max_len"), m0.tuning.get_i("copy.miss_limit")], [2, 4, 3], "other scenarios: copy keeps its own numbers (the hard sequence is only in this preset)")

func Standing_marks(sim) -> Array:
	return load("res://lab/blobs/core/standing.gd").marks(sim)

func _anger(t) -> void:
	var m := _made()
	var sim = m.sim
	var ar = sim.rule("titan_angry")
	ar.strike_end(sim, false)
	t.eq(int(ar.anger), 92, "anger: a strike that missed (you left its shape in time) takes 8 off")
	ar.strike_end(sim, true)
	t.eq(int(ar.anger), 92, "anger: a strike that landed changes nothing")
	var tb = ar.tb(sim)
	_bite(sim, sim.player, tb)
	t.eq(int(ar.anger), 100, "anger: a hit by you puts 15 on (92 + 15, capped at 100)")
	ar.anger = 60.0
	_bite(sim, sim.player, tb)
	t.eq(int(ar.anger), 75, "anger: a hit by you raises it by 15")
	# a real strike that misses: the player stands 25 m away (a charge it can see coming is stepped out of by the bot)
	var run: Dictionary = Bots.run("patient", 11, 30.0)
	t.check(run.dodged >= 1 and run.anger < 100.0, "anger: playing on, the patient bot's dodged strikes tire it (dodged %d, anger %d after 30 s)" % [run.dodged, int(run.anger)])
	# staying out of reach slowly tires it (no hit in the last 5 s)
	var m2 := _made()
	var s2 = m2.sim
	var a2 = s2.rule("titan_angry")
	var t2 = a2.tb(s2)
	t2.pos = Vector2(0, 26)
	s2.player.pos = Vector2(0, -10)
	s2.rule("titan").st["pause_until"] = 1e9
	_tick(s2, {}, 60 * 10)
	t.check(a2.anger < 96.0 and a2.anger > 93.0, "anger: out of its reach it falls slowly (0.5 per second): %.1f after 10 s" % a2.anger)
	a2.last_hit_t = s2.time
	var before: float = a2.anger
	_tick(s2, {}, 60 * 3)
	t.eq(snappedf(a2.anger, 0.01), snappedf(before, 0.01), "anger: no calming for 5 s after you hit it")
	# a hit by a friend raises it too
	var m3 := _made(true)
	var s3 = m3.sim
	var a3 = s3.rule("titan_angry")
	a3.anger = 50.0
	var fr = s3.blobs.filter(func(b): return b.team == "friend")[0]
	_bite(s3, fr, a3.tb(s3))
	t.eq(int(a3.anger), 65, "anger: a friend's hit raises it too")
	t.check(a3.last_hit_t < 0.0, "anger: ... but it is not YOUR hit (the friends keep holding back)")

func _drop(sim, pos: Vector2) -> void:
	var bc = sim.bonding
	bc.fruits[0].state = "dropped"
	bc.fruits[0].pos = pos
	bc.fruits[0].t = 0.0

func _fruit(t) -> void:
	var m := _made()
	var sim = m.sim
	var ar = sim.rule("titan_angry")
	var tb = ar.tb(sim)
	sim.rule("titan").st["pause_until"] = 1e9
	_tick(sim)
	_drop(sim, tb.pos + Vector2(0, -(tb.r + 2.0)))
	_tick(sim, {}, 3)
	t.eq([str(sim.bonding.fruits[0].state), ar.trampled], ["eaten", 1], "fruit: put down above half anger it is trampled")
	var m1b := _made()
	var s1b = m1b.sim
	var a1b = s1b.rule("titan_angry")
	a1b.anger = 70.0
	s1b.rule("titan").st["pause_until"] = 1e9
	_tick(s1b)
	_drop(s1b, a1b.tb(s1b).pos + Vector2(0, -(a1b.tb(s1b).r + 2.0)))
	_tick(s1b, {}, 3)
	t.check(a1b.anger > 87.0 and a1b.anger <= 90.0, "fruit: ... and a trampled fruit makes it angrier (+20, now %.1f)" % a1b.anger)
	t.check(ar.coach(sim).get("flash", "").contains("trampled"), "fruit: the coach line says why it was trampled")
	# below half: it walks over (the player is far) and eats, 25 off, and does not attack while it eats
	var m2 := _made()
	var s2 = m2.sim
	var a2 = s2.rule("titan_angry")
	var t2 = a2.tb(s2)
	a2.anger = 40.0
	s2.rule("titan").st["pause_until"] = 1e9
	_tick(s2)
	s2.player.pos = Vector2(0, -20)
	_drop(s2, t2.pos + Vector2(0, -(t2.r + 2.0)))
	_tick(s2, {}, 10)
	t.check(not a2.eat.is_empty(), "fruit: under half anger it goes for the fruit once you are 4 m away")
	s2.rule("titan").st["pause_until"] = 0.0
	var attacks0: int = s2.rule("titan").counters().titan_attacks
	for i in 60 * 20:
		if a2.fruit_used >= 1:
			break
		_tick(s2)
	t.check(a2.fruit_used == 1 and a2.anger > 14.0 and a2.anger <= 15.0, "fruit: it ate it: anger 40 - 25 = 15 (%.1f; out of reach it also falls 0.5 a second)" % a2.anger)
	t.eq(s2.rule("titan").counters().titan_attacks, attacks0, "fruit: it did not attack while it walked and ate")
	t.check(a2.mode == "angry", "fruit: still angry at 15, not wary yet")
	# a hit while it eats: full anger
	var m3 := _made()
	var s3 = m3.sim
	var a3 = s3.rule("titan_angry")
	a3.anger = 40.0
	s3.rule("titan").st["pause_until"] = 1e9
	_tick(s3)
	s3.player.pos = Vector2(0, -20)
	_drop(s3, a3.tb(s3).pos + Vector2(0, -(a3.tb(s3).r + 2.0)))
	_tick(s3, {}, 10)
	a3.eat["phase"] = "eat"
	a3.eat["t"] = 0.0
	_bite(s3, s3.player, a3.tb(s3))
	t.eq([int(a3.anger), a3.eat.is_empty()], [100, true], "fruit: hit while it eats = full anger and no meal")
	# the gift verbs: a click beside the titan with a fruit in hand puts it down; a click far from it does not
	var m4 := _made()
	var s4 = m4.sim
	var a4 = s4.rule("titan_angry")
	var t4 = a4.tb(s4)
	_tick(s4)
	a4.anger = 40.0
	s4.bonding.fruits[0].state = "carried"
	s4.bonding.carried = 0
	s4.player.pos = t4.pos + Vector2(0, -(t4.r + 4.0))
	_tick(s4, {"click": {"pos": t4.pos + Vector2(0, -(t4.r + 2.0)), "pick": -2}})
	t.eq(str(s4.bonding.fruits[0].state), "dropped", "fruit: a click beside the titan puts the carried fruit down")

func _wary_made(seed_value := 7) -> Dictionary:
	var m := _made(false, seed_value)
	var sim = m.sim
	var ar = sim.rule("titan_angry")
	sim.rule("titan").st["pause_until"] = 1e9
	ar.anger = 0.5
	ar._set_angry(sim, 0.0)
	_tick(sim)
	m["ar"] = ar
	m["tb"] = ar.tb(sim)
	return m

func _greet(t) -> void:
	var m := _made()
	var sim = m.sim
	var ar = sim.rule("titan_angry")
	var tb = ar.tb(sim)
	t.check(not sim.bonding.start(tb, false), "greet: refused while it is angry (start)")
	t.check(sim.bonding.note.contains("still angry"), "greet: it says why (%s)" % sim.bonding.note)
	sim.player.pos = tb.pos + Vector2(0, -(tb.r + 3.0))
	_tick(sim, {"click": {"pos": tb.pos, "pick": -2}}, 3)
	t.check(sim.bonding.att.is_empty() and sim.bonding.wild_blobs().is_empty(), "greet: a click on it while angry greets nothing")
	t.eq(sim.bonding.nearest_wild(), null, "greet: J finds no creature to greet")
	var w := _wary_made()
	var s2 = w.sim
	t.eq([w.ar.mode, w.tb.wild, w.tb.passive, s2.bonding.style_id], ["wary", true, true, "copy"], "greet: at anger 0 it is wary (a creature to greet, copy on)")
	t.eq(w.tb.mood, "wary", "greet: its ring turns yellow (mood wary)")
	t.eq(s2.rule("titan").counters().titan_attacks, 0, "greet: it does not attack while wary")
	_tick(s2, {}, 60 * 6)
	t.eq(s2.rule("titan").counters().titan_attacks, 0, "greet: ... not even after six seconds")
	s2.player.pos = w.tb.pos + Vector2(0, -(w.tb.r + 6.0))
	_tick(s2, {"click": {"pos": w.tb.pos, "pick": -2}}, 200)
	t.check(not s2.bonding.att.is_empty(), "greet: a click on the wary titan starts copy")

func _reset_and_bond(t) -> void:
	# a failed sequence: angry again at 40, stage 1 again
	var w := _wary_made()
	var sim = w.sim
	var bc = sim.bonding
	sim.player.pos = w.tb.pos + Vector2(0, -(w.tb.r + 4.0))
	_tick(sim, {"click": {"pos": w.tb.pos, "pick": -2}}, 300)
	var att: Dictionary = bc.att
	t.check(not att.is_empty() and att.seq.size() == 4 and not bool(att.guided), "copy: the first sequence has 4 gestures and no guide")
	att.ph = "copy"
	att.ph_t = 0.0
	att.i = 0
	att.seq = ["dash", "dash", "dash", "dash"]
	att.deadline = 2.0
	_tick(sim, {"click": {"pos": sim.player.pos + Vector2(0, 0.2), "pick": -2}})
	_tick(sim, {"mmb": true})                                                      # a spin where a dash was wanted: one miss = failed sequence
	var ar = w.ar
	t.eq([ar.mode, int(ar.anger), ar.resets], ["angry", 60, 1], "copy: one failed sequence: angry again at 60, one reset")
	t.check(w.tb.brain_id == "titan" and not w.tb.wild and not w.tb.passive and w.tb.team == "foe", "copy: it is still the titan, angry, an enemy (not walked off, not a brawler)")
	_tick(sim, {}, 5)
	t.eq(bc.style_id, "gift", "copy: back to stage 1-2: the fruit verbs are on again")
	t.eq(str(bc.last.get("bond", "")), "titan_angry", "log: the attempt is recorded with bond titan_angry")
	t.check(bc.last.has("fruit_used") and bc.last.has("anger_resets") and int(bc.last.anger_resets) == 1, "log: it carries the fruit used and the anger resets")
	t.check(bc.fruits.size() > 0 and bc.fruits.all(func(f): return str(f.state) != "carried"), "copy: the fruit are on the ground again (they respawn)")
	# three sequences: a friend
	var run: Dictionary = Bots.run("patient", 21, 300.0)
	t.check(run.bonded and run.state == "won", "bond: the patient bot bonds it (%s, %.0f s)" % [run.state, run.seconds])
	var s2 = run.sim
	var tb2 = s2.rule("titan_angry").tb(s2)
	t.eq([tb2.team, s2.rule("titan_angry").mode], ["friend", "bonded"], "bond: after three sequences it is a friend")
	t.eq(s2.last_card.get("lead", ""), "You befriended what you could not beat", "bond: the win card says it")
	t.eq(int(s2.last_card.rules.bonded) * 10 + int(s2.last_card.rules.killed), 10, "card: recorded as a bond, not a kill")
	t.check(bool(s2.bonding.last.bonded) and str(s2.bonding.last.bond) == "titan_angry" and int(s2.bonding.last.fruit_used) >= 1, "log: the bond is logged (bonded, bond titan_angry, fruit used)")
	var seqs := 0
	t.check(s2.bonding.last.seconds > 20.0, "bond: the copy took %.0f s" % float(s2.bonding.last.seconds))

func _ends(t) -> void:
	# the player dies while it is angry
	var m := _made()
	var sim = m.sim
	sim.player.hp = 0.0
	sim.player.alive = false
	_tick(sim, {}, 3)
	t.eq(sim.fight.state, "lost", "end: the player dies: lost")
	t.check(str(sim.last_card.reason).contains("Dodge its strikes"), "end: the card says what to do (%s: %s)" % [sim.last_card.lead, sim.last_card.reason])
	var m2 := _made()
	var s2 = m2.sim
	s2.rule("titan_angry").anger = 30.0
	s2.player.hp = 0.0
	s2.player.alive = false
	_tick(s2, {}, 3)
	t.check(str(s2.last_card.reason).contains("Feed it"), "end: dying under half anger without a bond: 'Feed it before you greet it' (%s)" % s2.last_card.reason)
	# the player kills it
	var m3 := _made()
	var s3 = m3.sim
	var tb3 = s3.rule("titan_angry").tb(s3)
	s3.rule("titan").st["pause_until"] = 1e9
	tb3.hp = 0.0
	s3._die(tb3, s3.player.id)
	_tick(s3, {}, 5)
	t.eq(s3.fight.state, "won", "end: killing it ends the fight")
	t.check(int(s3.last_card.rules.killed) == 1 and int(s3.last_card.rules.bonded) == 0 and s3.last_card.lead == "You killed it", "end: ... recorded as a kill, not a bond")
	# the player runs off by the arena edge
	var m4 := _made()
	var s4 = m4.sim
	s4.rule("titan").st["pause_until"] = 1e9
	s4.player.pos = Vector2(-19.4, -20)
	_tick(s4, {}, 60 * 3)
	t.check(s4.fight.state == "lost" and s4.last_card.lead == "You ran off", "end: pressed against the arena edge for 2 s is running away: lost, 'You ran off'")

func _friends(t) -> void:
	var m := _made(true)
	var sim = m.sim
	var ar = sim.rule("titan_angry")
	var fr: Array = sim.blobs.filter(func(b): return b.team == "friend")
	t.eq(fr.size(), 2, "friends: the variant starts with two friends")
	t.check(ar.friend_hold(sim, fr[0]), "friends: they hold back while you have not hit it")
	var c: Dictionary = fr[0].brain.ctrl(sim, fr[0], DT)
	t.eq(int(c.get("fire", -1)), -1, "friends: a held friend does not fire")
	ar.last_hit_t = sim.time
	t.check(not ar.friend_hold(sim, fr[0]), "friends: they join in for 5 s after you hit it")
	for i in 2000:
		if sim.time - ar.last_hit_t >= 5.05:
			break
		_tick(sim)
	t.check(ar.friend_hold(sim, fr[0]), "friends: and hold back again when you stop")
	var m2 := _made(true, 9)
	var s2 = m2.sim
	var friends_hits := 0
	for i in 60 * 40:
		s2.player_ctrl = Bots.ctrl(s2, "patient", {})
		s2.step(DT)
		s2.clear_events()
	var fh: int = int(s2.stats.friend_hits)
	t.eq(fh, 0, "friends: 40 s of dodging: the friends landed no hit (they would have undone the calming)")

func _second_pass(t) -> void:
	# a: dodging and waiting have a floor at half anger
	var m := _made()
	var sim = m.sim
	var ar = sim.rule("titan_angry")
	ar.anger = 54.0
	ar.strike_end(sim, false)
	t.eq(int(ar.anger), 50, "floor: a dodged strike cannot take anger under 50")
	ar.strike_end(sim, false)
	t.eq(int(ar.anger), 50, "floor: ... however many it dodges")
	var m2 := _made()
	var s2 = m2.sim
	var a2 = s2.rule("titan_angry")
	s2.rule("titan").st["pause_until"] = 1e9
	a2.tb(s2).pos = Vector2(0, 26)
	s2.player.pos = Vector2(0, -10)
	_tick(s2, {}, 60 * 120)
	t.check(int(a2.anger) == 50, "floor: two minutes out of its reach (waiting): anger stops at 50 (%.1f)" % a2.anger)
	# fruit takes it under
	a2.eat = {"phase": "eat", "fruit": 0, "t": 0.0}
	a2.eat.t = a2.f(s2, "eat_s")
	_tick(s2)
	t.eq(int(a2.anger), 25, "floor: only fruit takes it under 50 (-25 each)")
	# c: it creeps back while you stand in reach below half
	var m3 := _made()
	var s3 = m3.sim
	var a3 = s3.rule("titan_angry")
	s3.rule("titan").st["pause_until"] = 1e9
	a3.anger = 25.0
	s3.player.pos = a3.tb(s3).pos + Vector2(0, -(a3.tb(s3).r + 8.0))
	_tick(s3, {}, 60 * 5)
	t.check(a3.anger > 34.0 and a3.anger < 36.0, "creep: 5 s inside its reach: +2 per second (%.1f)" % a3.anger)
	_tick(s3, {}, 60 * 30)
	t.check(int(a3.anger) == 50, "creep: ... up to half and no further")
	# b: a greeting click while angry is a provocation
	var m4 := _made()
	var s4 = m4.sim
	var a4 = s4.rule("titan_angry")
	var t4 = a4.tb(s4)
	a4.anger = 70.0
	s4.player.pos = t4.pos + Vector2(0, -(t4.r + 6.0))
	_tick(s4, {"click": {"pos": t4.pos, "pick": -2}})
	t.eq([int(a4.anger), a4.provoked], [100, 1], "provoke: a greeting click while angry puts anger back to full")
	_tick(s4, {}, 3)
	t.check(str(s4.rule("titan").st.atk) in ["charge", "charging"], "provoke: it charges at once (%s)" % str(s4.rule("titan").st.atk))
	t.check(a4.coach(s4).get("flash", "").contains("still angry"), "provoke: the coach says 'It is still angry'")
	# d: ordinary creatures keep the guided first sequence; the titan does not
	var m0 := Factory.make("melee", "biter", "ground", 3)
	t.eq(m0.tuning.get_i("copy.guided"), 1, "copy: ordinary creatures keep the guided first sequence")
	t.eq(m.tuning.get_i("copy.guided"), 0, "copy: the titan preset turns it off")
	t.eq(int(m.tuning.get_f("titan_angry.fail_anger")), 60, "copy: a failed sequence sets it to 60")
	# e: Try again only: the stronger button does nothing here
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var lab = LabScript.new()
	lab.args = "x:titan_angry"
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = TEST_DIR
	for i in 3:
		lab._physics_process(DT)
		lab._process(DT)
	lab.sim.player.hp = 0.0
	lab.sim.player.alive = false
	for i in 4:
		lab._physics_process(DT)
		lab._process(DT)
	lab.card_button("stronger")
	t.check(int(lab.sim.config.n_wild) == 0 and not bool(lab.sim.config.get("carry", false)), "card: Get stronger adds no calm creature in this scenario (n_wild %s, style %s)" % [str(lab.sim.config.n_wild), lab.sim.bonding.style_id])
	var hud_card: Array = lab.view.hud.layout_card() if lab.view != null and lab.view.get("hud") != null else []
	t.check(hud_card.is_empty() or (hud_card.size() == 1 and hud_card[0].id == "retry"), "card: only 'Try again' is offered after a loss")
	lab.card_button("retry")
	t.eq(lab.sim.fight.state, "on", "card: Try again restarts the fight")
	lab.free()
	for f in (DirAccess.open(TEST_DIR).get_files() if DirAccess.open(TEST_DIR) != null else PackedStringArray()):
		DirAccess.remove_absolute("%s/%s" % [TEST_DIR, f])
	DirAccess.remove_absolute(TEST_DIR)

func _bots(t) -> void:
	var f: Dictionary = Bots.run("fighter", 5, 120.0)
	t.check(not f.bonded, "bots: the fighter never bonds it (dead %s, killed %s)" % [str(f.dead), str(f.killed)])
	var i: Dictionary = Bots.run("idle", 5, 120.0)
	t.check(not i.bonded, "bots: idle never bonds it")
	var g: Dictionary = Bots.run("greedy", 5, 300.0)
	t.check(g.trampled >= 1 or g.fruit_used >= 1, "bots: the greedy bot feeds at once (trampled %d, eaten %d)" % [g.trampled, g.fruit_used])
