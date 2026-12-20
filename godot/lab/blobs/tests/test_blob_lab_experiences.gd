extends RefCounted
## Blob lab, the five experiences (LAB-4): each preset loads and sets what its file says; each rule has a unit check (run-up scales with speed, stamina empties and
## refills, flank doubles from behind and not from the front, latch holds / damages / flings a biter who did not release / three biters pin a large foe, call, flee,
## telegraph, punish, chain); the keys switch experience; a saved experience reloads equal; the result card adds up on a scripted fight; blob_marks.py fights on a fixture.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_experiences

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Base := preload("res://lab/blobs/tests/test_blob_lab.gd")
const DT := 1.0 / 60.0
const IDS := ["duelist", "brawler", "hunter", "pack_leader", "jaws"]
const RULES := ["telegraph", "punish", "sidestep", "chain", "run_up", "stamina", "flee", "flank", "call", "latch"]
const TEST_DIR := "user://blob_lab_test_experiences"

func run(t) -> void:
	_registry(t)
	_presets(t)
	_telegraph_punish_chain(t)
	_bruiser(t)
	_run_up(t)
	_stamina(t)
	_flank(t)
	_flee(t)
	_call(t)
	_latch(t)
	_card(t)
	_keys(t)
	_saved(t)
	_fights_tool(t)
	_plug_in(t)
	_bots(t)

func _step(sim, n: int, ctrl := {}) -> void:
	for i in n:
		sim.player_ctrl = ctrl.duplicate()
		sim.step(DT)
		sim.clear_events()

func _new(id: String, seed_value := 7) -> Dictionary:
	var made := Bots.make(id, seed_value)
	made.sim.tuning.set_value("global.hit_pause_ms", 0)
	return made

func _key(lab, code: int, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	lab._input(ev)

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
	for sub in ["", "/experiences"]:
		var d := DirAccess.open(TEST_DIR + sub)
		if d != null:
			for f in d.get_files():
				DirAccess.remove_absolute("%s%s/%s" % [TEST_DIR, sub, f])
	DirAccess.remove_absolute(TEST_DIR + "/experiences")
	DirAccess.remove_absolute(TEST_DIR)

# ---------------------------------------------------------------------------------------------------------------------------

func _registry(t) -> void:
	var made := Factory.make()
	t.eq(made.registry.errors.size(), 0, "no plug-in fails to load (rules included): %s" % str(made.registry.errors))
	for r in RULES:
		t.check(made.registry.get_item("rules", r) != null, "rule %s is registered" % r)
		t.check(made.data.tunables.has(r + ".on"), "rule %s has its .on switch" % r)
	t.eq(made.data.errors.size(), 0, "the data files parse: %s" % str(made.data.errors))
	t.eq(made.data.experience_order.slice(0, 5), IDS, "the five experiences come first, in the F6 F7 F8 F10 F11 order")
	t.check(made.registry.get_item("foes", "rhythm") != null, "the rhythm foe brain is registered")

func _presets(t) -> void:
	for id in IDS:
		var made := Factory.make("melee", "biter", "ground", 3)
		var sim = made.sim
		var e: Dictionary = made.data.experiences[id]
		t.eq((e.lines as Array).size(), 3, "%s has its three description lines" % id)
		t.check(str(e.note) != "" and (e.note as String).contains("starting value"), "%s marks its numbers as starting values" % id)
		t.check(Experience.apply(sim, id), "%s applies" % id)
		t.eq(sim.style.id, e.style, "%s: the fight style is the file's" % id)
		t.eq(sim.exp_id, id, "%s: sim.exp_id" % id)
		var kit = e.kit
		var want: Array = kit if kit is Array else made.data.kits[str(kit)]
		t.eq(sim.player.kit, want, "%s: your kit is the file's" % id)
		var foes: Array = sim.blobs.filter(func(b): return b.team == "foe")
		t.eq(foes.size(), (e.foes as Array).size(), "%s: foe count" % id)
		for i in foes.size():
			t.eq([foes[i].brain_id, foes[i].kit_id, foes[i].size], [e.foes[i].brain, e.foes[i].kit, e.foes[i].size], "%s: foe %d brain, kit and size" % [id, i + 1])
		t.eq(sim.blobs.filter(func(b): return b.team == "friend").size(), int(e.friends), "%s: friends" % id)
		var ids: Array = []
		for r in sim.rules:
			ids.append(r.id)
		t.eq(ids, e.rules, "%s: its rules are on" % id)
		var bad := 0
		for k in e.numbers:
			if not made.tuning.has_key(k) or absf(made.tuning.get_f(k) - float(e.numbers[k])) > 0.13:
				bad += 1
				printerr("  %s: number %s is %s, the file says %s" % [id, k, str(made.tuning.get_f(k)), str(e.numbers[k])])
		t.eq(bad, 0, "%s: every number of the file is set" % id)
	var made2 := Factory.make("melee", "biter", "ground", 3)
	t.check(not Experience.apply(made2.sim, "no_such"), "an unknown experience is refused")

func _telegraph_punish_chain(t) -> void:
	var d := _new("duelist")
	var foe = d.sim.blobs[1]
	d.sim.start_move(foe, "bite")
	t.check(absf(foe.mv.windup_s - 0.6) < 0.001, "telegraph: the duelist's foe bite winds up 600 ms (got %.3f)" % foe.mv.windup_s)
	var p = d.sim.player
	d.sim.start_move(p, "bite")
	t.check(absf(p.mv.windup_s - 0.3) < 0.001, "telegraph: your own bite keeps 300 ms (got %.3f)" % p.mv.windup_s)
	var b := _new("brawler")
	var f2 = b.sim.blobs[1]
	b.sim.start_move(f2, "bite")
	t.check(absf(f2.mv.windup_s - 0.6) < 0.001, "telegraph: the brawler's foe bite winds up 600 ms (got %.3f)" % f2.mv.windup_s)
	b.sim.start_move(b.sim.player, "bite")
	t.check(absf(b.sim.player.mv.windup_s - 0.15) < 0.001, "the brawler's own bite winds up 150 ms (got %.3f)" % b.sim.player.mv.windup_s)
	# punish: a foe attack that hits nobody leaves the foe open for its recovery + extra; a hit then does x1.5
	var sim = d.sim
	sim.auto_reset = false
	var pr = sim.rule("punish")
	foe.pos = Vector2(0, 8)
	p.pos = Vector2(0, -7)
	sim.cancel_move(foe)
	foe.cd = {}
	sim.start_move(foe, "bite")
	_step(sim, 80)                                                  # the bite whiffs (you are 15 m away) and reaches its recovery
	t.check(pr.is_open(sim, foe) or foe.move == "", "punish: the whiffed foe was open (windows %d)" % pr.windows)
	t.check(pr.windows >= 1, "punish: one open window counted")
	foe.rs["open_until"] = sim.time + 1.0
	var k: float = pr.damage_k(sim, p, foe, {"id": "bite"})
	t.check(absf(k - 1.5) < 0.001, "punish: damage x1.5 while open (got %.2f)" % k)
	foe.rs["open_until"] = 0.0
	t.check(absf(pr.damage_k(sim, p, foe, {"id": "bite"}) - 1.0) < 0.001, "punish: no bonus when it is not open")
	# a foe attack that lands is not an opening
	foe.rs.clear()
	foe.cd = {}
	p.pos = foe.pos + Vector2(0, -1.4)
	p.invuln = 0.0
	sim.start_move(foe, "bite")
	foe.yaw = PI
	for i in 90:
		sim.step(DT)
		sim.clear_events()
		if foe.move == "":
			break
	t.check(not pr.is_open(sim, foe), "punish: a foe attack that landed leaves no opening")
	# sidestep: your dodge is invulnerable, the foe's is not
	sim.start_move(p, "dodge")
	t.check(p.invuln >= 0.2, "sidestep: your dodge starts an invulnerable window (%.2f s)" % p.invuln)
	# chain: the third bite in a row pushes far
	var made := Factory.make("melee", "biter", "ground", 5, "bite_only", "dummy", 1)
	var s2 = made.sim
	s2.tuning.set_value("global.hit_pause_ms", 0)
	s2.tuning.set_value("global.pushback_m", 0.6)
	Experience.apply(s2, "brawler")
	s2.tuning.set_value("global.hit_pause_ms", 0)
	for bl in s2.blobs:
		if bl.team == "foe":
			bl.brain = null
			bl.hp = 5000.0
			bl.hp_max = 5000.0
	var tgt = s2.blobs[1]
	s2.blobs[2].pos = Vector2(15, 15)
	var ch = s2.rule("chain")
	var pushes: Array = []
	for n in 3:
		s2.player.pos = Vector2(0, 0)
		s2.player.yaw = 0.0
		tgt.pos = Vector2(0, 1.5)
		tgt.kb = Vector2.ZERO
		s2.player.cd = {}
		s2.player.stamina = 100.0
		s2.start_move(s2.player, "bite")
		for i in 40:
			s2.step(DT)
			s2.clear_events()
			if tgt.kb != Vector2.ZERO:
				break
		pushes.append(tgt.kb.length() * 0.15)
		for i in 30:
			s2.step(DT)
			s2.clear_events()
		tgt.kb = Vector2.ZERO
	t.check(pushes[2] > pushes[0] * 2.0, "chain: the third bite pushes far more than the first (%.1f m vs %.1f m)" % [pushes[2], pushes[0]])
	t.eq(ch.chains, 1, "chain: one chain counted")

func _bruiser(t) -> void:
	var made := _new("brawler", 5)
	var sim = made.sim
	sim.player.pos = Vector2(0, -7)
	var starts: Array = []
	var seen := {}
	for i in 60 * 12:
		sim.player_ctrl = {"move": Vector2.ZERO}
		sim.step(DT)
		sim.clear_events()
		for f in sim.blobs:
			if f.team == "foe" and f.move != "" and not is_same(seen.get(f.id, null), f.mv):
				seen[f.id] = f.mv
				starts.append(sim.time)
	t.check(starts.size() >= 4, "bruiser: both foes keep attacking a player who stands still (%d attacks in 12 s)" % starts.size())
	var gap := 9.0
	for i in range(1, starts.size()):
		gap = minf(gap, starts[i] - starts[i - 1])
	t.check(gap >= 0.85, "bruiser: no two attacks start within the stagger time (closest %.2f s)" % gap)

func _run_up(t) -> void:
	var h := _new("hunter")
	var sim = h.sim
	var p = sim.player
	var r = sim.rule("run_up")
	p.vel = Vector2.ZERO
	t.check(absf(r.k_of(sim, p) - 1.0) < 0.001, "run-up: standing gives x1")
	p.vel = Vector2(0, 6.0)
	var k6: float = r.k_of(sim, p)
	p.vel = Vector2(0, 9.0)
	var k9: float = r.k_of(sim, p)
	t.check(k6 > 1.0 and k9 > k6, "run-up: the bonus grows with speed (run %.2f, sprint %.2f)" % [k6, k9])
	t.check(absf(k9 - 1.6) < 0.01, "run-up: sprint is x(1 + 0.6) = 1.6 (got %.2f)" % k9)
	p.vel = Vector2.ZERO
	t.check(sim.can_start(p, "pounce") != "", "run-up: pounce does not start from standing (%s)" % sim.can_start(p, "pounce"))
	t.check(sim.can_start(p, "charge") != "", "run-up: charge does not start from standing")
	p.vel = Vector2(0, 6.0)
	t.eq(sim.can_start(p, "pounce"), "", "run-up: pounce starts from a run")
	p.vel = Vector2.ZERO
	sim.start_move(p, "bite")
	var base: float = p.mv.damage
	sim.cancel_move(p)
	p.cd = {}
	p.vel = Vector2(0, 9.0)
	sim.start_move(p, "bite")
	t.check(absf(p.mv.damage / base - 1.6) < 0.01, "run-up: a bite started at sprint does x1.6 (%.1f vs %.1f)" % [p.mv.damage, base])
	t.check(p.mv.lunge > 0.9, "run-up: and lunges further (%.2f m)" % p.mv.lunge)

func _stamina(t) -> void:
	var h := _new("hunter")
	var sim = h.sim
	sim.auto_reset = false
	var p = sim.player
	var st = sim.rule("stamina")
	for b in sim.blobs:
		if b.team == "foe":
			b.pos = Vector2(18, 18)
			b.brain = null
	p.pos = Vector2(-18, -18)
	_step(sim, 30, {"move": Vector2(1, 1).normalized(), "gait": 2})
	var bar_mid: float = p.rs.sprint
	t.check(bar_mid < 100.0 and bar_mid > 0.0, "stamina: sprinting drains the bar (%.0f)" % bar_mid)
	_step(sim, 60 * 6, {"move": Vector2(0, 1), "gait": 2})
	t.check(st.is_empty(p), "stamina: the bar empties after a few seconds of sprint (%.0f)" % p.rs.sprint)
	_step(sim, 30, {"move": Vector2(1, 0), "gait": 2})
	t.check(p.vel.length() < sim.tuning.get_f("global.run_mps") * 1.05, "stamina: empty means no sprint (speed %.1f)" % p.vel.length())
	sim.start_move(p, "bite")
	t.check(absf(p.mv.windup_s - 0.3 * 1.5) < 0.001, "stamina: empty means slower attacks (wind-up %.2f s)" % p.mv.windup_s)
	sim.cancel_move(p)
	_step(sim, 60 * 5, {})
	t.check(not st.is_empty(p) and p.rs.sprint > 60.0, "stamina: standing refills it (%.0f)" % p.rs.sprint)
	t.check(st.counters().stamina_empty_s > 0.5, "stamina: the empty seconds are counted (%.1f)" % st.counters().stamina_empty_s)

func _flank(t) -> void:
	var made := Factory.make("target", "biter", "ground", 5, "bite_only", "dummy", 1)
	var sim = made.sim
	Experience.apply(sim, "pack_leader")
	var fl = sim.rule("flank")
	var foe = sim.blobs.filter(func(b): return b.team == "foe")[0]
	var p = sim.player
	foe.pos = Vector2(0, 0)
	foe.yaw = 0.0                                                    # faces +z
	p.pos = Vector2(0, 2)                                            # in front of it
	t.check(absf(fl.damage_k(sim, p, foe, {"id": "bite"}) - 1.0) < 0.001, "flank: from the front there is no bonus")
	p.pos = Vector2(0, -2)                                           # behind it
	t.check(absf(fl.damage_k(sim, p, foe, {"id": "bite"}) - 2.0) < 0.001, "flank: from behind the damage doubles")
	p.pos = Vector2(2, 0.3)                                          # at its side
	t.check(absf(fl.damage_k(sim, p, foe, {"id": "bite"}) - 1.0) < 0.001, "flank: from the side there is no bonus")
	var fr = sim.blobs.filter(func(b): return b.team == "friend")[0]
	foe.brain_mem["tgt"] = fr.id                                    # the foe is busy with a friend
	p.pos = Vector2(0, 2)
	t.check(absf(fl.damage_k(sim, p, foe, {"id": "bite"}) - 2.0) < 0.001, "flank: x2 while the foe's target is someone else")
	foe.brain_mem["tgt"] = p.id
	t.check(absf(fl.damage_k(sim, p, foe, {"id": "bite"}) - 1.0) < 0.001, "flank: no bonus when the foe looks at you")
	t.eq(sim.tuning.get_i("global.flank_on"), 0, "flank: the game's own flank bonus is off in this experience (no x3)")
	# through resolve_hit: the ratio of two hits
	foe.hp = 5000.0
	foe.hp_max = 5000.0
	foe.brain_mem.clear()
	var mrow: Dictionary = sim.tuning.move("bite").duplicate()
	var snap := {"id": "bite", "damage": 20.0, "status": "none", "status_ticks": 0}
	p.pos = Vector2(0, 2)
	var h0: float = foe.hp
	sim.resolve_hit(p, foe, snap, 1.0, false)
	var front: float = h0 - foe.hp
	p.pos = Vector2(0, -2)
	h0 = foe.hp
	sim.resolve_hit(p, foe, snap, 1.0, false)
	var back: float = h0 - foe.hp
	t.check(back / front > 1.6 and back / front < 2.5, "flank: a hit from behind does about twice a hit from the front (%.1f vs %.1f)" % [back, front])
	t.check(fl.flank_hits >= 1, "flank: flank hits are counted (%d)" % fl.flank_hits)

func _flee(t) -> void:
	var h := _new("hunter")
	var sim = h.sim
	sim.auto_reset = false
	var fl = sim.rule("flee")
	var foe = sim.blobs.filter(func(b): return b.team == "foe")[1]            # the coward
	var other = sim.blobs.filter(func(b): return b.team == "foe")[0]
	other.pos = Vector2(18, 18)
	other.brain = null
	foe.brain = null
	foe.pos = Vector2(0, 0)
	foe.yaw = 0.0
	sim.player.pos = Vector2(0, -6)
	foe.hp = foe.hp_max * 0.3
	_step(sim, 2)
	t.check(fl.is_fleeing(sim, foe), "flee: a foe under 40 percent health flees")
	var d0: float = foe.pos.distance_to(sim.player.pos)
	_step(sim, 120)
	t.check(foe.pos.distance_to(sim.player.pos) > d0 + 3.0, "flee: it runs away (%.1f m to %.1f m)" % [d0, foe.pos.distance_to(sim.player.pos)])
	t.check(foe.vel.length() > sim.tuning.get_f("global.run_mps") * 1.2, "flee: at its sprint speed (%.1f m/s)" % foe.vel.length())
	foe.yaw = 0.0
	foe.down = 0.0
	var snap := {"id": "bite", "damage": 10.0, "status": "none", "status_ticks": 0}
	sim.player.pos = foe.pos - Vector2(0, 1.5)                               # behind it (it faces +z)
	sim.resolve_hit(sim.player, foe, snap, 1.0, false)
	t.check(foe.down > 1.0, "flee: a hit from behind knocks it down (%.1f s)" % foe.down)
	foe.down = 0.0
	sim.player.pos = foe.pos + Vector2(0, 1.5)                               # in front of it
	sim.resolve_hit(sim.player, foe, snap, 1.0, false)
	t.check(foe.down < 0.01, "flee: a hit from the front does not")
	t.eq(fl.counters().flee_knockdowns, 1, "flee: one knockdown counted")
	# it recovers and comes back
	foe.rs["flee_until"] = sim.time - 0.1
	var hp_low: float = foe.hp
	_step(sim, 2)
	t.check(foe.hp > hp_low + foe.hp_max * 0.2 and not fl.is_fleeing(sim, foe), "flee: after flee.s it stops running and regains health (%.0f -> %.0f)" % [hp_low, foe.hp])
	t.eq(fl.counters().flee_returns, 1, "flee: one return counted")

func _call(t) -> void:
	var made := Factory.make("target", "biter", "ground", 5, "bite_only", "dummy", 1)
	var sim = made.sim
	sim.auto_reset = false
	Experience.apply(sim, "pack_leader")
	var friends = sim.blobs.filter(func(b): return b.team == "friend")
	var foes = sim.blobs.filter(func(b): return b.team == "foe")
	t.eq(friends.size(), 2, "call: two friends in the pack leader fight")
	for f in foes:
		f.brain = null                                                     # still foes: nobody attacks, the friends' movement shows the call
	foes[0].pos = Vector2(-8, 6)
	foes[1].pos = Vector2(8, 6)
	foes[2].pos = Vector2(0, 14)
	for f in friends:
		f.pos = Vector2(0, -8)
	sim.player.pos = Vector2(0, -9)
	sim.player.target = foes[0].id
	sim.player.yaw = 0.0
	_step(sim, 1, {"call": "focus"})
	_step(sim, 1)
	t.eq(sim.call_state.mode, "focus", "call: 5 sets all on my target")
	t.eq(int(sim.call_state.target), foes[0].id, "call: the target is the one you picked")
	_step(sim, 60 * 4)
	var closer := 0
	for f in friends:
		if f.pos.distance_to(foes[0].pos) < f.pos.distance_to(foes[1].pos):
			closer += 1
	t.eq(closer, 2, "call: both friends go for the called foe, not the nearest")
	sim.tuning.set_value("call.back_s", 12.0)
	_step(sim, 1, {"call": "back"})
	t.eq(sim.call_state.mode, "back", "call: 6 sets back to me")
	sim.player.pos = Vector2(10, -10)
	_step(sim, 60 * 6)
	var near := 0
	for f in friends:
		if f.pos.distance_to(sim.player.pos) < 4.0:
			near += 1
	t.eq(near, 2, "call: both friends came back to you")
	_step(sim, 60 * 8)
	t.eq(sim.call_state.mode, "free", "call: the back call ends by itself")
	var c = sim.rule("call").counters()
	t.check(c.focus_calls == 1 and c.back_calls == 1, "call: both calls are counted (%s)" % str(c))

func _latch_setup(foe_size := "large", brain := "dummy") -> Dictionary:
	var made := _new("jaws", 9)
	var sim = made.sim
	sim.auto_reset = false
	var foe = sim.blobs.filter(func(b): return b.team == "foe")[0]
	if foe_size != "large":
		sim.config.foe_size = foe_size
		sim.config.foe_list[0].size = foe_size
		sim.reset_fight()
		foe = sim.blobs.filter(func(b): return b.team == "foe")[0]
	sim.set_brain(foe, brain)
	foe.pos = Vector2(0, 1.5)
	foe.yaw = PI
	sim.player.pos = Vector2(0, -0.5)
	sim.player.yaw = 0.0
	return {"made": made, "sim": sim, "foe": foe, "p": sim.player, "rule": sim.rule("latch")}

func _bite_held(sim) -> void:
	_step(sim, 1, {"fire": 0, "slot_held": [true, false, false, false]})

func _hold(sim, n: int, on := true, extra := {}) -> void:
	var c := {"slot_held": [on, false, false, false]}
	c.merge(extra)
	_step(sim, n, c)

func _latch(t) -> void:
	var a := _latch_setup()
	var sim = a.sim
	var foe = a.foe
	var p = a.p
	var lr = a.rule
	_bite_held(sim)
	_hold(sim, 60)
	t.check(lr.is_latched(p) and int(p.rs.latch) == foe.id, "latch: a bite that lands while the bite key is held latches on")
	t.check(lr.counters().latches == 1, "latch: one latch counted")
	var hp0: float = foe.hp
	_hold(sim, 60)
	var dps: float = hp0 - foe.hp
	t.check(absf(dps - sim.tuning.get_f("latch.dps")) < 1.5, "latch: it deals latch.dps per second while held (%.1f in 1 s)" % dps)
	var gap: float = p.pos.distance_to(foe.pos)
	t.check(absf(gap - (foe.r + p.r * 0.45)) < 0.05, "latch: the biter sticks to the foe's surface (%.2f m)" % gap)
	foe.pos += Vector2(2, 0)
	_hold(sim, 1)
	t.check(p.pos.distance_to(foe.pos) < foe.r + p.r, "latch: the biter is carried with the foe")
	var th0: float = foe.rs.thrash
	_hold(sim, 30)
	t.check(foe.rs.thrash > th0, "latch: the thrash meter fills (%.2f)" % foe.rs.thrash)
	# release before the throw: drop off safely with a burst
	var hp_you: float = p.hp
	_hold(sim, 5, false)
	t.check(not lr.is_latched(p), "latch: letting go drops you off")
	t.check(p.rs.burst_t > 0.0 and p.hp == hp_you and p.stun <= 0.0, "latch: with a speed burst, no damage, no stun")
	t.eq(lr.counters().safe_drops, 1, "latch: one safe drop counted")
	# hold on to the throw: flung
	var b := _latch_setup()
	sim = b.sim
	foe = b.foe
	p = b.p
	_bite_held(sim)
	_hold(sim, 60)
	t.check(b.rule.is_latched(p), "latch: (second run) latched")
	var guard := 0
	while foe.rs.get("throw_t", -1.0) < 0.0 and guard < 60 * 10:
		_hold(sim, 1)
		guard += 1
	t.check(float(foe.rs.get("throw_t", -1.0)) >= 0.0, "latch: the foe telegraphs the throw once the meter is full (after %.1f s)" % (guard / 60.0))
	_hold(sim, 10)
	t.check(b.rule.body(sim, foe).get("scale", 1.0) > 1.05, "latch: the foe swells during the telegraph")
	var hp_before: float = p.hp
	_hold(sim, 20)
	t.check(not b.rule.is_latched(p), "latch: a biter who did not release is thrown off")
	t.check(p.hp <= hp_before - 14.0 and p.stun > 0.5, "latch: flung means damage and a stun (hp %.0f -> %.0f, stun %.2f s)" % [hp_before, p.hp, p.stun])
	t.eq(b.rule.counters().throws_taken, 1, "latch: one throw counted")
	# three biters pin a large foe, two do not
	var c := _latch_setup()
	sim = c.sim
	foe = c.foe
	var bl: Array = [sim.player]
	for i in 2:
		sim.add_friend()
		bl.append(sim.blobs[-1])
	for i in 3:
		bl[i].rs["latch"] = foe.id
		bl[i].rs["latch_ang"] = float(i) * 2.0
		if i == 1:
			t.check(not c.rule.pinned(sim, foe), "latch: two biters do not pin a large foe (slow %.2f)" % c.rule.slow_of(sim, foe))
	t.check(c.rule.pinned(sim, foe), "latch: three biters pin a large foe")
	foe.brain = null
	var at: Vector2 = foe.pos
	_step(sim, 60, {})
	t.check(foe.pos.distance_to(at) < 0.3, "latch: a pinned foe does not move (%.2f m)" % foe.pos.distance_to(at))
	# a smaller foe is slowed less
	var d := _latch_setup("medium")
	d.foe.rs.clear()
	d.p.rs["latch"] = d.foe.id
	t.check(d.rule.slow_of(d.sim, d.foe) < 0.25, "latch: one biter on a medium foe slows it less (%.2f)" % d.rule.slow_of(d.sim, d.foe))
	# a bigger foe thrashes faster
	var big := _latch_setup()
	var small := _latch_setup("small")
	for z in [big, small]:
		z.p.rs["latch"] = z.foe.id
		z.p.rs["latch_ang"] = 0.0
		z.p.rs["hold"] = true
		_hold(z.sim, 60)
	t.check(big.foe.rs.thrash > small.foe.rs.thrash, "latch: the thrash meter fills faster on a bigger foe (%.2f vs %.2f)" % [big.foe.rs.thrash, small.foe.rs.thrash])
	# a latched small foe can be shaken for a finisher
	var s := _latch_setup("small")
	_bite_held(s.sim)
	_hold(s.sim, 60)
	t.check(s.rule.is_latched(s.p), "latch: latched on a small foe")
	var f_hp: float = s.foe.hp
	for i in 7:
		_hold(s.sim, 6, true, {"act": true})
	t.check(s.rule.counters().finishers == 1 and s.foe.hp < f_hp - 30.0, "latch: mashing X shakes a small foe loose for a finisher (hp %.0f -> %.0f)" % [f_hp, s.foe.hp])
	# a friend's bite latches too and lets go before the throw
	var fr := _latch_setup()
	var fsim = fr.sim
	fsim.add_friend()
	var friend = fsim.blobs[-1]
	friend.pos = fr.foe.pos + Vector2(0, -1.4)
	friend.yaw = 0.0
	fsim.set_brain(friend, "")
	friend.brain = null
	fr.p.pos = Vector2(20, -20)
	fsim.start_move(friend, "bite")
	_step(fsim, 60)
	t.check(fr.rule.is_latched(friend), "latch: a friend's bite latches too")

func _card(t) -> void:
	var made := Factory.make("melee", "biter", "ground", 11, "bite_only", "dummy", 1)
	var sim = made.sim
	sim.auto_reset = false
	sim.tuning.set_value("global.hit_pause_ms", 0)
	sim.exp_id = "scripted"
	var foe = sim.blobs[1]
	foe.hp = 40.0
	foe.hp_max = 40.0
	foe.pos = Vector2(0, 1.2)
	sim.player.pos = Vector2(0, -0.8)
	var seen := 0.0
	var hits := 0
	var guard := 0
	while sim.fight.state == "on" and guard < 60 * 20:
		sim.player_ctrl = {"fire": 0}
		foe.pos = Vector2(0, 1.2)                                   # the pushback of a hit does not take it out of reach
		foe.kb = Vector2.ZERO
		sim.step(DT)
		for e in sim.events:
			if e.type == "hit" and e.att == sim.player.id:
				seen += float(e.dmg)
				hits += 1
		sim.clear_events()
		guard += 1
	var c: Dictionary = sim.last_card
	t.check(sim.fight.state == "won" and c.won, "card: the scripted fight is won and says so")
	t.eq(c.hits_given, hits, "card: hits given equals the hits seen")
	t.check(float(c.dmg_given) >= seen - 0.5 and absf(float(c.dmg_given) - 40.0) < 12.0, "card: damage given adds up: the hits (%.1f) plus the bleed make about the foe's 40 hp (%.1f)" % [seen, c.dmg_given])
	t.eq(c.hits_taken, 0, "card: no hits taken from a dummy")
	t.eq(c.foe_attacks, 0, "card: a dummy attacks never")
	t.check(absf(float(c.seconds) - sim.fight.t) < 0.06, "card: seconds is the fight time (%.1f)" % c.seconds)
	t.check(float(c.idle_s) <= float(c.seconds) and float(c.idle_s) >= 0.0, "card: seconds with no attack of yours in progress is within the fight (%.1f of %.1f)" % [c.idle_s, c.seconds])
	t.check(float(c.longest_dry_s) <= float(c.seconds), "card: the longest dry spell fits in the fight")
	t.check(c.has("distance") and c.has("sprint_s") and c.has("avoidable") and c.has("avoided") and c.has("rules"), "card: every number of the brief is there")
	t.eq(sim.card_seq, 1, "card: made once")
	# a fight with a foe that attacks: the avoidable and avoided counts are consistent
	var m2 := Bots.make("brawler", 21)
	var s2 = m2.sim
	var mem := {}
	var started := 0
	var prev := {}
	while s2.fight.state == "on" and s2.fight.t < 60.0:
		s2.player_ctrl = Bots.ctrl(s2, "careful", mem)
		s2.step(DT)
		for f in s2.blobs:
			if f.team == "foe" and f.move != "" and not is_same(prev.get(f.id, null), f.mv):
				prev[f.id] = f.mv
				if float(f.mv.damage) > 0.0:
					started += 1
		s2.clear_events()
	var c2: Dictionary = s2.stats.finish(s2) if s2.last_card.is_empty() else s2.last_card
	t.eq(c2.foe_attacks, started, "card: foe attacks started equals the attacks seen (%d)" % started)
	t.check(c2.avoided <= c2.avoidable and c2.avoidable <= c2.foe_attacks, "card: avoided <= avoidable <= foe attacks (%d <= %d <= %d)" % [c2.avoided, c2.avoidable, c2.foe_attacks])
	t.check(float(c2.dmg_taken) > 0.0 and float(c2.distance) > 1.0, "card: damage taken and distance moved are counted")
	# the lab writes the card to fights.jsonl and prints it
	_clean()
	var lab = _lab("x:duelist")
	lab.sim.auto_reset = false
	lab.note_input()                      # a fight with no input at all is not written (test_blob_lab_pointer.gd); this one is played
	t.eq(lab.sim.exp_id, "duelist", "x:duelist launches the experience")
	for b in lab.sim.blobs:
		if b.team == "foe":
			b.hp = 0.0
			b.alive = false
	lab._physics_process(DT)
	lab._physics_process(DT)
	t.check(lab.card_shown, "card: the panel opens when a fight ends")
	var f := FileAccess.open(TEST_DIR + "/fights.jsonl", FileAccess.READ)
	t.check(f != null, "card: fights.jsonl is written")
	if f != null:
		var rec = JSON.parse_string(f.get_line())
		t.check(rec is Dictionary and rec.experience == "duelist" and rec.has("seconds") and rec.has("rules"), "card: the line holds the experience and the numbers")
	t.check(lab.card_text(lab.sim.last_card).begins_with("FIGHT CARD: duelist"), "card: the printed text names the experience")
	lab.queue_free()

func _keys(t) -> void:
	_clean()
	var lab = _lab("x:duelist")
	t.eq(lab.sim.exp_id, "duelist", "keys: starts in the duelist")
	t.eq(lab.style.id, "duel", "keys: duelist is the duel style")
	_key(lab, KEY_F7)
	t.eq([lab.sim.exp_id, lab.style.id, int(lab.sim.config.n_foes)], ["brawler", "melee", 2], "keys: F7 jumps to the brawler (melee, two foes)")
	_key(lab, KEY_F8)
	t.eq([lab.sim.exp_id, lab.sim.player.kit_id], ["hunter", "hunter"], "keys: F8 hunter and its kit")
	_key(lab, KEY_F10)
	t.eq([lab.sim.exp_id, lab.style.id, lab.sim.blobs.filter(func(b): return b.team == "friend").size()], ["pack_leader", "target", 2], "keys: F10 pack leader (target style, two friends)")
	_key(lab, KEY_F11)
	t.eq([lab.sim.exp_id, lab.sim.blobs.filter(func(b): return b.size == "large").size()], ["jaws", 1], "keys: F11 jaws and its large foe")
	_key(lab, KEY_F6)
	t.eq(lab.sim.exp_id, "duelist", "keys: F6 duelist again")
	# Shift+F: only the rules and numbers; the kit and foes stay
	_key(lab, KEY_F7)
	var kit_before: Array = lab.sim.player.kit.duplicate()
	var foes_before: int = lab.sim.config.n_foes
	_key(lab, KEY_F8, true)
	t.eq(lab.sim.exp_id, "hunter", "keys: Shift+F8 applies the hunter's rules")
	var ids: Array = lab.sim.rules.map(func(r): return r.id)
	t.eq(ids, ["run_up", "stamina", "flee"], "keys: Shift+F8 turns on its rules")
	t.eq(lab.sim.player.kit, kit_before, "keys: Shift+F8 keeps your kit")
	t.eq(int(lab.sim.config.n_foes), foes_before, "keys: Shift+F8 keeps the foes")
	t.eq(lab.sim.blobs.filter(func(b): return b.team == "foe")[0].brain_id, "bruiser", "keys: Shift+F8 keeps the foes' brains")
	t.eq(lab.sim.tuning.get_f("global.player_hp_k"), 3.0, "keys: Shift+F8 sets its numbers")
	# Shift+Tab cycles experiences; Tab still cycles styles
	_key(lab, KEY_F6)
	_key(lab, KEY_TAB, true)
	t.eq(lab.sim.exp_id, "brawler", "keys: Shift+Tab is the next experience")
	var st: String = lab.style.id
	_key(lab, KEY_TAB)
	t.check(lab.style.id != st, "keys: Tab still cycles the fight style")
	# Enter shows / hides the card; 5 and 6 are the calls
	var shown: bool = lab.card_shown
	_key(lab, KEY_ENTER)
	t.check(lab.card_shown != shown, "keys: Enter toggles the result card")
	_key(lab, KEY_5)
	t.eq(lab.edges.get("call", ""), "focus", "keys: 5 is all on my target")
	_key(lab, KEY_6)
	t.eq(lab.edges.get("call", ""), "back", "keys: 6 is back to me")
	t.check(not lab.hint_lines().is_empty() and str(lab.hint_lines()).contains("F6 duelist"), "keys: the key lines name the experience keys")
	lab.queue_free()
	var lab2 = _lab("x:jaws")
	t.eq(lab2.sim.exp_id, "jaws", "launch: x:jaws")
	t.check(str(lab2.hint_lines()).contains("Hold 1"), "keys: the jaws key lines say to hold 1")
	lab2.queue_free()
	var lab3 = _lab("x:nonesuch")
	t.check(lab3.last_mark.contains("no experience"), "launch: an unknown experience says so")
	lab3.queue_free()

func _saved(t) -> void:
	_clean()
	var lab = _lab("x:hunter")
	lab.tuning.set_value("global.hit_pause_ms", 130)
	var id: String = lab.save_experience()
	t.check(id != "", "save: F5 writes an experience file (%s)" % id)
	t.check(FileAccess.file_exists("%s/experiences/%s.json" % [TEST_DIR, id]), "save: the file is in the user folder")
	t.check(id in lab.data.experience_order, "save: it joins the Shift+Tab cycle")
	t.eq(lab.data.experience_order.slice(0, 5), IDS, "save: the shipped five keep their keys")
	var e1: Dictionary = Experience.capture(lab.sim, "x")
	# change everything, then load the saved one back
	_key(lab, KEY_F11)
	t.eq(lab.sim.exp_id, "jaws", "save: moved to jaws")
	lab.apply_experience(id, false)
	var e2: Dictionary = Experience.capture(lab.sim, "x")
	for k in ["style", "kit", "foes", "friends", "rules", "numbers", "player_size"]:
		t.eq(JSON.stringify(e2[k]), JSON.stringify(e1[k]), "save: a saved experience reloads equal (%s)" % k)
	lab.queue_free()
	_clean()

func _fights_tool(t) -> void:
	var base := Base.repo_path("godot/lab/blobs/tests/fixture")
	var out: Dictionary = t.exec("python3", [Base.repo_path("tools/lab/blob_marks.py"), "fights", "--fights", base + "/fights.jsonl", "--marks", base + "/marks_exp.jsonl"])
	t.eq(out.rc, 0, "blob_marks.py fights runs on a fixture")
	var lines: Array = str(out.out).split("\n")
	var duel := ""
	var jaws := ""
	for l in lines:
		if str(l).begins_with("duelist ") and duel == "":
			duel = l
		if str(l).begins_with("jaws ") and jaws == "":
			jaws = l
	t.check(duel != "" and jaws != "", "fights tool: one row per experience")
	var dp: Array = duel.split(" ", false)
	t.eq(dp[1], "2", "fights tool: duelist has two fights")
	t.eq(dp[2], "50", "fights tool: duelist won 50 percent")
	t.eq(dp[3], "36.0", "fights tool: mean seconds 36.0")
	t.check(duel.contains("1") and str(dp[-3]) == "1" and str(dp[-2]) == "1", "fights tool: the owner's marks are joined (1 good, 1 off)")
	var jp: Array = jaws.split(" ", false)
	t.check(str(jp[-3]) == "2" and str(jp[-2]) == "1", "fights tool: jaws has 2 good, 1 off")
	t.check(str(out.out).contains("rule counters") and str(out.out).contains("latches"), "fights tool: the rule counters are averaged")
	t.check(str(out.out).contains("too slow x1"), "fights tool: the reasons of the off marks are listed")

func _plug_in(t) -> void:
	var base := Base.repo_path("godot/lab/blobs") + "/"
	var files := {
		"rules/zz_test_rule.gd": "extends \"res://lab/blobs/core/rule_base.gd\"\nfunc damage_k(_s, _a, _d, _m) -> float:\n\treturn 3.0\n",
		"data/tunables/zz_test_rule.json": "{\"zz_test_rule.on\": {\"v\": 1, \"min\": 0, \"max\": 1, \"step\": 1, \"note\": \"test\"}, \"zz_test_rule.x\": {\"v\": 2, \"min\": 0, \"max\": 5, \"step\": 1, \"note\": \"test\"}}",
		"experiences/zz_test_exp.json": "{\"style\": \"melee\", \"kit\": [\"bite\", \"\", \"\", \"\"], \"foes\": [{\"brain\": \"dummy\", \"kit\": \"bite_only\", \"size\": \"small\"}], \"friends\": 1, \"rules\": [\"zz_test_rule\"], \"numbers\": {\"zz_test_rule.x\": 4}, \"lines\": [\"a\", \"b\", \"c\"], \"note\": \"starting value\"}",
	}
	var written: Array = []
	for rel in files:
		var f := FileAccess.open(base + rel, FileAccess.WRITE)
		if f == null:
			t.check(false, "cannot write %s (read-only checkout?)" % rel)
			continue
		f.store_string(files[rel])
		f.close()
		written.append(base + rel)
	var made := Factory.make()
	t.check(made.registry.get_item("rules", "zz_test_rule") != null, "a new rule file is registered")
	t.check(made.data.experiences.has("zz_test_exp"), "a new experience file is in the table")
	t.check(Experience.apply(made.sim, "zz_test_exp"), "a new experience applies without any other edit")
	t.eq(made.sim.rules.size(), 1, "its rule is on")
	t.eq(made.tuning.get_f("zz_test_rule.x"), 4.0, "its number is set")
	t.eq(made.sim.player.kit, ["bite", "", "", ""], "its kit is the one written in the file")
	var foe = made.sim.blobs.filter(func(b): return b.team == "foe")[0]
	t.eq(foe.size, "small", "its foe is the one written in the file")
	made.tuning.set_value("zz_test_rule.on", 0)
	t.eq(made.sim.rules_on().size(), 0, "the .on switch turns a rule off live")
	for p in written:
		DirAccess.remove_absolute(p)
		if FileAccess.file_exists(p + ".uid"):
			DirAccess.remove_absolute(p + ".uid")
	var again := Factory.make()
	t.check(again.registry.get_item("rules", "zz_test_rule") == null and not again.data.experiences.has("zz_test_exp"), "the test files are gone again")

func _bots(t) -> void:
	for id in IDS:
		var r: Dictionary = Bots.run(id, "mash", 1000, 40.0)
		t.check(r.has("won") and r.has("seconds") and r.has("rules") and r.experience == id, "bots: a mash fight of %s ends with a card" % id)
	var idle: Dictionary = Bots.run("jaws", "idle", 1000, 40.0)
	t.check(not idle.won, "bots: the idle bot does not win by running")
