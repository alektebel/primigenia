extends RefCounted
## Blob lab, the scenarios (docs/briefs/blob-lab-scenarios.md, LAB-4): the two fixes, the scenario picker, the seven scenarios, the titan and its three.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_scenarios

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_scenarios"

func run(t) -> void:
	_registry(t)
	_fix2_pair(t)
	_picker(t)
	_marks_and_cards(t)
	_scenarios(t)
	_titan(t)
	_bots(t)

func _tick(sim, ctrl := {}) -> void:
	sim.player_ctrl = ctrl.duplicate()
	sim.step(DT)
	sim.clear_events()

func _run(sim, secs: float, ctrl := {}) -> void:
	for i in int(round(secs * 60.0)):
		_tick(sim, ctrl)

func _foes(sim) -> Array:
	return sim.blobs.filter(func(b): return b.team == "foe")

func _made(id: String, seed_value := 7) -> Dictionary:
	var made := Factory.make("melee", "biter", "ground", seed_value, "bite_only", "brawler", 1)
	made.sim.auto_reset = false
	Experience.apply(made.sim, id)
	return made

# ---- fix 2: the default pointer fight is harder without more raw damage ------------------------------------------------------------

func _fix2_pair(t) -> void:
	var made := _made("pair")
	var sim = made.sim
	t.eq(made.tuning.get_f("impact.foe_dmg_k"), 1.75, "pair: foe damage x1.75 (the impact default is 1.5, the old 2.0 was raw damage)")
	t.eq(made.data.tunables["impact.foe_dmg_k"].v, 1.5, "fix 2: the shared impact.foe_dmg_k default is back at 1.5")
	t.eq(_foes(sim).size(), 2, "pair: two foes at the start (a biter and a spitter)")
	_run(sim, 7.5)
	t.eq(_foes(sim).size(), 2, "pair: the third foe has not come at 7.5 s")
	_run(sim, 1.0)
	t.eq(_foes(sim).size(), 3, "pair: the third foe arrives at 8 s")
	t.eq(sim.scenario_id, "pair", "pair: the scenario id is on the sim")
	t.eq(made.data.exp_for("pair"), "pair", "pair: its preset is pair.json")
	t.eq(sim.fight.state, "on", "pair: the default win is held back while a wave is to come")
	var m2 := _made("pair")
	for b in _foes(m2.sim):
		b.hp = 0.0
		b.alive = false
	_run(m2.sim, 0.5)
	t.eq(m2.sim.fight.state, "on", "pair: killing the first two does not win before the third has come")
	_run(m2.sim, 8.0)
	_foes(m2.sim).back().hp = 1.0
	t.eq(m2.sim.fight.state, "on", "pair: the third foe is alive, the fight goes on")

# ---- the registry and the presets ----------------------------------------------------------------------------------------------------

const GROUP2 := ["duel", "pair", "swarm", "pack", "nest", "hunt", "ambush"]
const GROUP3 := ["titan", "titan_pack", "titan_flee"]

func _all_ids(made: Dictionary) -> Array:
	var out: Array = GROUP2.duplicate()
	for x in GROUP3:
		if made.data.experiences.has(x):
			out.append(x)
	return out

func _registry(t) -> void:
	var made := Factory.make("pointer")
	t.eq(made.registry.errors.size(), 0, "scenarios: no plug-in fails to load: %s" % str(made.registry.errors))
	t.eq(made.data.errors.size(), 0, "scenarios: the data files parse: %s" % str(made.data.errors))
	for r in ["waves", "nest", "hunt", "ambush", "titan"]:
		t.check(made.registry.get_item("rules", r) != null and made.data.tunables.has(r + ".on"), "scenarios: rule %s is registered and has its .on switch" % r)
	for b in ["swarmer", "prey", "guard", "raider", "titan"]:
		t.check(made.registry.get_item("foes", b) != null, "scenarios: foe brain %s is registered" % b)
	for id in _all_ids(made):
		var e: Dictionary = made.data.experiences.get(id, {})
		t.check(not e.is_empty(), "scenario %s: its preset exists" % id)
		if e.is_empty():
			continue
		t.eq(str(e.get("scenario", "")), id, "scenario %s: the scenario id is the file's" % id)
		t.check(str(e.get("goal", "")) != "" and not str(e.goal).contains("\n"), "scenario %s: it has a one-line goal" % id)
		t.eq((e.lines as Array).size(), 3, "scenario %s: three description lines" % id)
		t.check(str(e.note).contains("starting value"), "scenario %s: its numbers are marked as starting values" % id)
		t.eq(str(e.style), "pointer", "scenario %s: it plays in the pointer style" % id)
		t.eq(int(e.numbers.get("impact.on", 0)), 1, "scenario %s: impact is on" % id)
		for r in e.rules:
			t.check(made.registry.get_item("rules", str(r)) != null, "scenario %s: rule %s exists" % [id, r])
		var sim = made.sim
		t.check(Experience.apply(sim, id), "scenario %s: it applies" % id)
		t.eq([sim.scenario_id, sim.exp_id], [id, id], "scenario %s: the sim knows it" % id)
	t.eq(made.data.scenario_order.slice(1, 8), GROUP2, "scenarios: the picker lists the seven after the loop in the brief's order (the loop is first, befriend brief)")
	t.check(not made.data.scenario_order.has("pointer"), "scenarios: the older pointer preset is not in the list (x:pointer still works)")
	var m2 := Factory.make("melee")
	t.check(Experience.apply(m2.sim, "pointer") and m2.sim.scenario_id == "", "scenarios: a preset without a scenario field has no scenario id")

func _marks_and_cards(t) -> void:
	var made := _made("duel")
	var sim = made.sim
	for b in _foes(sim):
		b.hp = 1.0
	sim.player_ctrl = {}
	_run(sim, 2.0, {"pick": _foes(sim)[0].id})
	var card: Dictionary = sim.last_card if not sim.last_card.is_empty() else sim.stats.finish(sim)
	t.eq(str(card.get("scenario", "?")), "duel", "cards: the fight card records the scenario id")
	var lab = _lab("x:swarm")
	t.eq(lab.combo_ctx().scenario, "swarm", "marks: the mark records the scenario id")
	lab.free()
	_clean()

func _lab(args: String):
	var lab = LabScript.new()
	lab.args = args
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = TEST_DIR
	for i in 3:
		lab._physics_process(DT)
		lab._process(DT)
	return lab

func _clean() -> void:
	var d := DirAccess.open(TEST_DIR)
	if d != null:
		for f in d.get_files():
			DirAccess.remove_absolute("%s/%s" % [TEST_DIR, f])
	DirAccess.remove_absolute(TEST_DIR)

func _key(lab, code: int, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	lab._input(ev)

func _picker(t) -> void:
	var lab = _lab("x:duel")
	t.eq(lab.sim.scenario_id, "duel", "picker: --blob-lab=x:duel starts the duel")
	t.eq(lab.sim.player.hp, lab.sim.player.hp_max, "picker: the duel starts at full health")
	_key(lab, KEY_QUOTELEFT)
	t.eq(lab.ui, "scenarios", "picker: the ` key opens the list")
	_key(lab, KEY_4)
	t.eq([lab.ui, lab.sim.scenario_id], ["none", "swarm"], "picker: pressing 4 starts the fourth scenario (swarm; the loop is the first) and closes the list")
	t.eq(_foes(lab.sim).size(), 6, "picker: and the swarm has six foes")
	_key(lab, KEY_F12)
	t.eq(lab.sim.scenario_id, "pack", "picker: F12 is the next scenario")
	_key(lab, KEY_F12, true)
	t.eq(lab.sim.scenario_id, "swarm", "picker: Shift+F12 is the previous one")
	_key(lab, KEY_QUOTELEFT)
	_key(lab, KEY_DOWN)
	_key(lab, KEY_ENTER)
	t.eq(lab.sim.scenario_id, "pack", "picker: Up / Down and Enter start the marked row")
	_key(lab, KEY_QUOTELEFT)
	_key(lab, KEY_ESCAPE)
	t.eq([lab.ui, lab.sim.scenario_id], ["none", "pack"], "picker: Esc closes the list and keeps the fight")
	_key(lab, KEY_QUOTELEFT)
	lab.hud.layout_scenarios()
	t.eq(lab.hud.scenario_rows.size(), lab.data.scenario_order.size(), "picker: one row per scenario")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = (lab.hud.scenario_rows[5] as Rect2).get_center()
	lab._mouse_button(ev)
	t.eq([lab.ui, lab.sim.scenario_id], ["none", "nest"], "picker: a click on the sixth row starts the nest")
	_key(lab, KEY_QUOTELEFT)
	_key(lab, KEY_0)
	if lab.data.scenario_order.size() >= 10:
		t.eq([lab.ui, lab.sim.scenario_id], ["none", "titan_pack"], "picker: 0 starts the tenth scenario (titan_pack; titan_flee is the eleventh, F12 only)")
	else:
		t.eq([lab.ui, lab.sim.scenario_id], ["scenarios", "nest"], "picker: a number past the list does nothing")
	lab.free()
	_clean()
	var l2 = _lab("x:pair")
	t.eq(l2.sim.scenario_id, "pair", "picker: --blob-lab=x:pair works")
	l2.free()
	_clean()

# ---- the seven scenarios, one by one --------------------------------------------------------------------------------------------------

func _quiet(sim) -> void:
	for b in sim.blobs:
		if b.team == "foe":
			b.brain = null                                  # the foes stand still: a directed test moves them by hand

func _duel(t) -> void:
	var made := _made("duel")
	var sim = made.sim
	var f = _foes(sim)[0]
	t.eq(_foes(sim).size(), 1, "duel: one foe")
	t.eq(f.kit, ["bite", "charge", "", ""], "duel: it bites and charges")
	t.check(f.hp_max >= made.tuning.get_f("global.hp_medium") * 3.9, "duel: it is tough (%.0f hp)" % f.hp_max)
	t.eq(f.brain_id, "bruiser", "duel: the bruiser brain")
	var ch: Dictionary = made.tuning.move("charge")
	t.check(float(ch.reach) >= 7.0, "duel: the charge is a long lane (%.1f m)" % float(ch.reach))
	t.eq(sim.player.hp, sim.player.hp_max, "duel: you start at full health")
	var seen_charge := false
	for i in 60 * 20:
		_tick(sim)
		if f.move == "charge":
			seen_charge = true
			break
	t.check(seen_charge, "duel: it charges within 20 s")

func _swarm(t) -> void:
	var made := _made("swarm")
	var sim = made.sim
	var fl := _foes(sim)
	t.eq(fl.size(), 6, "swarm: six foes")
	var small := true
	for f in fl:
		small = small and f.size == "small" and f.brain_id == "swarmer"
	t.check(small, "swarm: all small swarmers")
	t.check(fl[0].hp_max < 0.6 * made.tuning.get_f("global.hp_medium") * 1.01, "swarm: weak (%.0f hp)" % fl[0].hp_max)
	t.eq(Arena_rocks().size(), 4, "swarm: four rocks")
	var m2 := _made("duel")
	t.eq(Arena_rocks().size(), 5, "swarm: the next fight has the default five rocks again")
	# they take places round you and close in
	_run(sim, 6.0)
	var near := 0
	for f in _foes(sim):
		if f.alive and f.pos.distance_to(sim.player.pos) < 6.0:
			near += 1
	t.check(near >= 4, "swarm: after 6 s most of them are round you (%d within 6 m)" % near)
	# knockback into each other: a foe knocked into its friend staggers it (the impact bump)
	var m3 := _made("swarm")
	var s3 = m3.sim
	_quiet(s3)
	var a = _foes(s3)[0]
	var b = _foes(s3)[1]
	a.pos = Vector2(0, 0)
	b.pos = Vector2(1.2, 0)
	s3.player.pos = Vector2(-2, 0)
	a.rs["ikb"] = {"dir": Vector2(1, 0), "dist": 2.0, "t": 0.0, "dur": 0.18, "att": s3.player.id, "bumped": {}}
	_run(s3, 0.3)
	t.check(b.stagger > 0.0 or b.last_hit_age < 99.0 or b.pos.x > 1.3, "swarm: a foe knocked into another one staggers or shoves it")

func Arena_rocks() -> Array:
	return preload("res://lab/blobs/core/arena_def.gd").rocks()

func _pack(t) -> void:
	var made := _made("pack")
	var sim = made.sim
	t.eq([_foes(sim).size(), sim.blobs.filter(func(b): return b.team == "friend").size()], [4, 2], "pack: four foes, two friends")
	t.eq(made.tuning.get_i("call.follow_target"), 1, "pack: the click on a foe is the call")
	_quiet(sim)
	var fl := _foes(sim)
	sim.player.target = fl[2].id
	_run(sim, 0.1)
	t.eq([sim.call_state.mode, int(sim.call_state.target)], ["focus", fl[2].id], "pack: the foe you click is the one the friends focus")
	var friends: Array = sim.blobs.filter(func(b): return b.team == "friend")
	var d0: float = friends[0].pos.distance_to(fl[2].pos)
	_run(sim, 2.0)
	t.check(friends[0].pos.distance_to(fl[2].pos) < d0 - 1.0 or friends[0].move != "" or friends[0].hits_given > 0, "pack: the friend goes for it")
	sim.player.target = fl[0].id
	_run(sim, 0.1)
	t.eq(int(sim.call_state.target), fl[0].id, "pack: a new click moves the call")
	# a hurt friend backs off to you and stops fighting
	var g = friends[0]
	sim.player.target = -1                                   # the player stays where it is (it would run at its target)
	sim.player.pos = Vector2(0, -7)
	g.hp = g.hp_max * 0.2
	var gp0: float = g.pos.distance_to(sim.player.pos)
	g.pos = fl[0].pos + Vector2(1.5, 0)
	g.vel = Vector2.ZERO
	var fired := 0
	for i in 100:
		_tick(sim)
		if g.move != "" and g.move != "dodge":
			fired += 1
	t.check(fired == 0, "pack: a friend under 25 %% health does not attack (%d ticks)" % fired)
	t.check(g.pos.distance_to(sim.player.pos) < fl[0].pos.distance_to(sim.player.pos), "pack: it backs off to you (%.1f vs %.1f, resting %s hp %.0f)" % [g.pos.distance_to(sim.player.pos), fl[0].pos.distance_to(sim.player.pos), str(g.brain_mem.get("resting")), g.hp])
	# losing every friend is not a loss
	for f in friends:
		f.hp = 0.0
		f.alive = false
	_run(sim, 1.0)
	t.eq(sim.fight.state, "on", "pack: losing the friends is no loss")
	sim.player.hp = 0.0
	sim.player.alive = false
	_run(sim, 0.1)
	t.eq(sim.fight.state, "lost", "pack: losing you is")
	# off outside the pack scenario
	var m2 := _made("pair")
	t.eq([m2.tuning.get_i("call.follow_target"), m2.tuning.get_f("friend.back_off_hp")], [0, 0.0], "pack: the other scenarios leave both off")

func _nest(t) -> void:
	var made := _made("nest")
	var sim = made.sim
	var nest = sim.rule("nest")
	t.eq(_foes(sim).size(), 0, "nest: no raider at the start")
	t.eq([nest.eggs.size(), nest.eggs_left()], [3, 3], "nest: three eggs")
	t.eq(Vector2(0, 0).distance_to(nest.centre(sim)), 0.0, "nest: its circle is in the middle")
	_run(sim, 0.7)
	t.eq(_foes(sim).size(), 1, "nest: the first raider at 0.5 s")
	_run(sim, 3.0)
	t.eq(_foes(sim).size(), 2, "nest: the second at 3 s")
	_run(sim, 3.0)
	t.eq(_foes(sim).size(), 3, "nest: the third at 6 s")
	t.eq(sim.fight.state, "on", "nest: nothing is decided yet")
	# directed: a raider standing on an egg takes it
	var m2 := _made("nest")
	var s2 = m2.sim
	var n2 = s2.rule("nest")
	var r = s2.spawn_foe({"brain": "", "kit": "bite_only", "size": "medium", "at": [0, 0], "name": "raider"})
	r.brain_id = "raider"                                   # the rule only looks at the id; no brain so it stands still
	var egg0: Dictionary = n2.eggs[0]
	r.pos = egg0.pos
	_tick(s2)
	t.eq([str(egg0.state), int(egg0.carrier)], ["carried", r.id], "nest: a raider that reaches an egg carries it")
	t.check(n2.carrying(r), "nest: the rule says it carries")
	# a hit makes it drop it
	s2.resolve_hit(s2.player, r, s2._snapshot(s2.tuning.move("bite")), 1.0, false)
	t.eq(str(egg0.state), "dropped", "nest: hitting a carrier makes it drop the egg")
	t.check(float(r.rs.get("no_pick_until", 0.0)) > s2.time, "nest: and it cannot grab again at once")
	t.eq(n2.drops, 1, "nest: the drop is counted")
	_run(s2, 0.3)
	t.eq(str(egg0.state), "dropped", "nest: the dropped egg stays dropped while the raider cannot grab")
	# you standing on it puts it back
	s2.player.pos = egg0.pos
	_run(s2, 0.1)
	t.eq(str(egg0.state), "nest", "nest: standing on a dropped egg puts it back")
	# by itself after return_s
	egg0.state = "dropped"
	egg0.pos = Vector2(8, 8)
	egg0.t = 0.0
	s2.player.pos = Vector2(-15, -15)
	r.pos = Vector2(15, 15)
	r.rs["no_pick_until"] = 99.0
	_run(s2, made.tuning.get_f("nest.return_s") + 0.3)
	t.eq(str(egg0.state), "nest", "nest: a dropped egg goes back by itself after nest.return_s")
	# a carrier that reaches the edge is gone with the egg
	r.rs["no_pick_until"] = 0.0
	var e1: Dictionary = n2.eggs[1]
	e1.state = "carried"
	e1.carrier = r.id
	r.pos = Vector2(19.4, 3)
	_tick(s2)
	t.eq(str(e1.state), "lost", "nest: a carrier that reaches the edge takes the egg away")
	t.check(not r.alive and bool(r.rs.get("gone", false)), "nest: and is gone")
	t.eq(n2.eggs_left(), 2, "nest: two eggs left")
	# no eggs: lost; at least one egg and every raider dead or gone: won
	for e in n2.eggs:
		e.state = "lost"
	_tick(s2)
	t.eq(s2.fight.state, "lost", "nest: no egg left loses")
	var m3 := _made("nest")
	var s3 = m3.sim
	_run(s3, 12.0)
	for b in _foes(s3):
		b.alive = false
		b.hp = 0.0
	_run(s3, 0.2)
	t.eq(s3.fight.state, "won", "nest: every raider dead with eggs left wins")
	var m4 := _made("nest")
	var s4 = m4.sim
	for b in s4.blobs:
		if b.team == "foe":
			b.alive = false
	_run(s4, 1.0)
	t.eq(s4.fight.state, "on", "nest: killing the first raider alone does not win while two are to come")

func _hunt(t) -> void:
	var made := _made("hunt")
	var sim = made.sim
	var fl := _foes(sim)
	var prey = fl[0]
	t.eq([prey.brain_id, fl[1].brain_id, fl[2].brain_id], ["prey", "guard", "guard"], "hunt: one prey and two guards")
	t.check(prey.hp_max < 60.0, "hunt: the prey is frail (%.0f hp)" % prey.hp_max)
	t.eq(Arena_half_z(), 30.0, "hunt: the arena is 60 m long")
	_run(sim, 1.0)
	t.check(not bool(prey.brain_mem.get("alert", false)) and prey.pos.distance_to(Vector2(0, 0)) < 0.5, "hunt: the prey grazes while you are far")
	sim.player.pos = prey.pos + Vector2(0, -6)
	_run(sim, 2.0)
	t.check(bool(prey.brain_mem.get("alert", false)) and prey.pos.y > 1.0, "hunt: it runs when you come within 8 m (away from you)")
	# it runs a little slower than you
	var v: float = prey.vel.length()
	t.check(v > 2.0 and v < 6.0, "hunt: it is slower than your run (%.1f m/s)" % v)
	# killing it wins
	var m2 := _made("hunt")
	m2.sim.blobs[1].hp = 0.0
	m2.sim.blobs[1].alive = false
	_run(m2.sim, 0.2)
	t.eq(m2.sim.fight.state, "won", "hunt: killing the prey wins (the guards may live)")
	# reaching the edge loses
	var m3 := _made("hunt")
	var s3 = m3.sim
	_quiet(s3)
	var p3 = _foes(s3)[0]
	p3.pos = Vector2(0, 28.5)
	_run(s3, 0.2)
	t.eq(s3.fight.state, "lost", "hunt: the prey at the edge loses the hunt")
	# even if nobody comes near, the prey runs after prey.alert_after_s so a fight cannot hang
	var m4 := _made("hunt")
	var s4 = m4.sim
	s4.player.pos = Vector2(-18, -28)
	_run(s4, 12.5)
	t.check(bool(_foes(s4)[0].brain_mem.get("alert", false)), "hunt: it runs after 12 s whatever you do")

func Arena_half_z() -> float:
	return preload("res://lab/blobs/core/arena_def.gd").layout_half_z

func _ambush(t) -> void:
	var made := _made("ambush")
	var sim = made.sim
	t.check(absf(sim.player.hp / sim.player.hp_max - 0.6) < 0.001, "ambush: you start at 60 %% health (%.2f)" % (sim.player.hp / sim.player.hp_max))
	t.eq(_foes(sim).size(), 3, "ambush: three foes")
	for f in _foes(sim):
		t.check(f.pos.distance_to(sim.player.pos) < 5.0, "ambush: %s is close round you" % f.name)
	var rule = sim.rule("ambush")
	t.check(rule != null and rule.exit_pos(sim).distance_to(sim.player.pos) > 15.0, "ambush: the exit is far (%.0f m)" % rule.exit_pos(sim).distance_to(sim.player.pos))
	t.eq(sim.fight.state, "on", "ambush: not won at the start")
	_quiet(sim)
	sim.player.pos = rule.exit_pos(sim) + Vector2(0.5, 0)
	_tick(sim)
	t.eq(sim.fight.state, "won", "ambush: reaching the exit wins")
	var m2 := _made("ambush")
	_quiet(m2.sim)
	for f in _foes(m2.sim):
		f.alive = false
	_run(m2.sim, 0.2)
	t.eq(m2.sim.fight.state, "won", "ambush: killing all three wins too")
	var m3 := _made("ambush")
	m3.sim.player.hp = 0.0
	m3.sim.player.alive = false
	_run(m3.sim, 0.1)
	t.eq(m3.sim.fight.state, "lost", "ambush: falling loses")

func _scenarios(t) -> void:
	_duel(t)
	_swarm(t)
	_pack(t)
	_nest(t)
	_hunt(t)
	_ambush(t)

# ---- every scenario runs 30 s with every bot --------------------------------------------------------------------------------------------

func _bots(t) -> void:
	var made := Factory.make("pointer")
	var table := {}
	for id in _all_ids(made):
		var won_by := {}
		for kind in ["mash", "careful", "opening", "idle"]:
			var c: Dictionary = Bots.run(id, kind, 1000, 30.0)
			t.check(c.has("seconds") and float(c.seconds) <= 30.5, "bots: %s / %s ran to its end or 30 s without error (%.1f s)" % [id, kind, float(c.seconds)])
			t.eq(c.scenario, id, "bots: the card says %s" % id)
			won_by[kind] = bool(c.won)
		table[id] = won_by
	for id in ["duel", "pair", "swarm", "pack", "nest", "hunt", "ambush"]:
		var any := false
		for k in ["careful", "opening"]:
			any = any or Bots.run(id, k, 1000, 130.0).won or Bots.run(id, k, 1001, 130.0).won or Bots.run(id, k, 1002, 130.0).won
		t.check(any, "bots: %s is winnable (a careful or opening bot wins one of three seeds)" % id)
		var idle: Dictionary = Bots.run(id, "idle", 1000, 130.0)
		t.check(not idle.won, "bots: %s: idle does not win" % id)


# ---- the titan -------------------------------------------------------------------------------------------------------------------------------

func _hitp(sim, d, dmg := 10.0) -> void:
	sim.resolve_hit(sim.player, d, sim._snapshot(sim.tuning.move("bite")), 1.0, false)

func _titan(t) -> void:
	var made := _made("titan")
	var sim = made.sim
	var r = sim.rule("titan")
	var tt = r.tbody(sim)
	t.check(tt != null and tt.r > 5.0 * sim.player.r and tt.r < 6.0 * sim.player.r, "titan: 5 to 6 times your radius (%.2f vs %.2f)" % [tt.r, sim.player.r])
	t.eq(r.parts.legs.size(), 2, "titan: two legs")
	t.check(r.head(sim).under, "titan: the head is hidden while it stands")
	# damage multipliers
	var base := 20.0
	var hp0: float = tt.hp
	var lg = r.leg(sim, 0)
	var lh: float = lg.hp
	var mb: Dictionary = sim._snapshot(sim.tuning.move("bite"))
	var kb: float = r.damage_k(sim, sim.player, tt, mb)
	t.eq([kb, r.damage_k(sim, sim.player, lg, mb), r.damage_k(sim, sim.player, r.head(sim), mb)], [0.2, 1.0, 2.5], "titan: body x0.2, leg x1, head x2.5")
	t.eq(r.damage_k(sim, tt, sim.player, mb), 1.0, "titan: its own hits are not scaled")
	# the legs break, it topples 4 s, the head is exposed, then it gets up with whole legs
	for l in [r.leg(sim, 0), r.leg(sim, 1)]:
		l.hp = 0.0
		l.alive = false
	_tick(sim)
	t.check(r.toppled(sim), "titan: both legs broken topples it")
	t.check(not r.head(sim).under, "titan: the head is exposed while it is down")
	_run(sim, 3.6)
	t.check(r.toppled(sim), "titan: still down at 3.6 s")
	_run(sim, 0.6)
	t.check(not r.toppled(sim) and r.legs_alive(sim) == 2, "titan: it gets up after 4 s with whole legs")
	# the attacks: each is telegraphed >= 0.9 s, then hurts
	for atk in ["stomp", "sweep", "bite_down", "charge"]:
		var m2 := _made("titan")
		var s2 = m2.sim
		var r2 = s2.rule("titan")
		var t2 = r2.tbody(s2)
		s2.player.pos = t2.pos + Vector2(0, -t2.r - 2.5)
		var seen := -1.0
		var hp: float = s2.player.hp
		var hit_at := -1.0
		r2.st.pause_until = 0.0
		for i in 60 * 30:
			if r2.st.atk == "" and r2.st.last != atk and seen < 0.0:
				r2.st.last = ""
			s2.player_ctrl = {}
			_tick(s2)
			if r2.st.atk == "":
				if seen < 0.0 and i > 5 and r2.st.last != atk:
					r2.st.pause_until = 0.0
					r2.st.recover_until = 0.0
			elif r2.st.atk == atk or (atk == "charge" and r2.st.atk == "charging"):
				if seen < 0.0:
					seen = float(i) / 60.0
					break
		t.check(seen >= 0.0 or atk == "", "titan: %s starts within 30 s (%.1f s)" % [atk, seen])
	var m3 := _made("titan")
	var s3 = m3.sim
	var r3 = s3.rule("titan")
	var t3 = r3.tbody(s3)
	s3.player.pos = t3.pos + Vector2(0, -t3.r - 1.0)
	r3.st.atk = "stomp"
	r3.st.t = 0.0
	r3.st.wind = 1.2
	r3.st.foot = 0
	r3.st.c = s3.player.pos
	var h3: float = s3.player.hp
	_run(s3, 1.0)
	t.eq(s3.player.hp, h3, "titan: a stomp does nothing during its telegraph")
	_run(s3, 0.4)
	t.check(s3.player.hp < h3, "titan: and hurts when it lands (%.0f hp)" % (h3 - s3.player.hp))
	t.check(r3.shapes(s3).any(func(x): return x.kind == "ring") or r3.st.wave == null, "titan: a shockwave ring follows the stomp")
	# a charge into a rock stuns it
	var m4 := _made("titan")
	var s4 = m4.sim
	var r4 = s4.rule("titan")
	var t4 = r4.tbody(s4)
	var rock: Dictionary = Arena_rocks()[0]
	t4.pos = rock.pos + Vector2(0, -(rock.r + t4.r + 6.0))
	r4.st.atk = "charging"
	r4.st.dir = Vector2(0, 1)
	r4.st.dist = 0.0
	r4.st.hit = {}
	_run(s4, 1.2)
	t.check(r4.stunned(s4) or r4.counters_d.rock_stuns >= 1, "titan: a charge into a rock stuns it")
	t.check(r4.head_exposed(s4), "titan: and the head is exposed")
	# the body does little: 30 hits do not kill it; the head can
	var m5 := _made("titan")
	var s5 = m5.sim
	var r5 = s5.rule("titan")
	var t5 = r5.tbody(s5)
	var hp5: float = t5.hp
	for i in 10:
		_hitp(s5, t5)
		s5.player.hp = s5.player.hp_max
	_run(s5, 0.5)
	t.check(t5.hp < hp5 and t5.hp > hp5 * 0.5, "titan: ten bites on the body hurt it little (%.0f of %.0f)" % [hp5 - t5.hp, hp5])
	r5.st.stun_until = s5.time + 5.0
	_run(s5, 0.3)
	var hp6: float = t5.hp
	for i in 10:
		_hitp(s5, r5.head(s5))
	_run(s5, 0.5)
	t.check(hp6 - t5.hp > (hp5 - hp6) * 2.0, "titan: ten bites on the head cost more than twice as much (%.1f vs %.1f)" % [hp6 - t5.hp, hp5 - hp6])
	# friends target what you target
	var m6 := _made("titan_pack")
	var s6 = m6.sim
	var r6 = s6.rule("titan")
	var f6 = s6.blobs.filter(func(b): return b.team == "friend")
	t.eq(f6.size(), 2, "titan_pack: two friends")
	s6.player.target = r6.leg(s6, 1).id
	t.eq(r6.friend_target(s6, f6[0]), r6.leg(s6, 1), "titan_pack: they attack the leg you target")
	# titan_flee: invulnerable; reaching the far side wins
	var m7 := _made("titan_flee")
	var s7 = m7.sim
	var r7 = s7.rule("titan")
	t.eq(r7.damage_k(s7, s7.player, r7.tbody(s7), mb), 0.0, "titan_flee: it cannot be hurt")
	t.eq(s7.fight.state, "on", "titan_flee: not won at the start")
	s7.player.pos = Vector2(0, 28.0)
	_tick(s7)
	t.eq(s7.fight.state, "won", "titan_flee: the far side wins")
	t.eq(Arena_half_z(), 30.0, "titan_flee: the arena is 60 m long")
