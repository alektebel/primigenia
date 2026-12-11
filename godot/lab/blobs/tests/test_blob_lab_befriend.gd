extends RefCounted
## Blob lab, the befriend brief (A233, LAB-3): copy with the mouse, the gift in three visible steps with a coach, fights that tell you where you stand,
## and the loop scenario (befriend, then fight; friends carry across retries; bonds.jsonl).
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_befriend

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/befriend_bots.gd")
const CopyBond := preload("res://lab/blobs/bonds/copy.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Standing := preload("res://lab/blobs/core/standing.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_befriend"

var table := {}                                 # printed at the end: bot results

func run(t) -> void:
	_copy_registry(t)
	_copy_gestures(t)
	_copy_rules(t)
	_copy_greet(t)
	_copy_bots(t)
	_copy_lab(t)
	_gift_basics(t)
	_gift_fetch_start(t)
	_gift_zone(t)
	_gift_offer(t)
	_gift_coach(t)
	_gift_bots(t)
	_standing_formula(t)
	_standing_words(t)
	_standing_card(t)
	_standing_pack(t)
	_standing_lab(t)
	print("BEFRIEND tables: ", table)

func _tick(sim, ctrl := {}, n := 1) -> void:
	for i in n:
		sim.player_ctrl = ctrl.duplicate() if i == 0 else {}
		sim.step(DT)
		sim.clear_events()

## An attempt of the copy style with the sequence `seq` already shown: it is YOUR TURN.
func _turn(seq: Array, seed_value := 5) -> Dictionary:
	var a := Bots.arena("copy", seed_value)
	var sim = a.sim
	var bc = sim.bonding
	var w = sim.blobs[1]
	w.pos = Vector2(0, -2.5)                            # 4.5 m north of the player at (0, -7)... (0, -7) to (0, -2.5)
	w.brain_mem["home"] = w.pos
	w.brain_mem["goal"] = w.pos
	bc.start()
	bc.att.seq = seq
	bc.att.ph = "copy"
	bc.att.ph_t = 0.0
	bc.att.i = 0
	bc.att.done = []
	bc.att.deadline = sim.tuning.get_f("copy.window_s")
	a["w"] = w
	return a

func _left(sim, w) -> Vector2:
	var to_w: Vector2 = (w.pos - sim.player.pos).normalized()
	return Vector2(to_w.y, -to_w.x)

# ---------------------------------------------------------------------------------------------------------------------------

func _copy_registry(t) -> void:
	var made := Factory.make()
	var bc = made.sim.bonding
	t.check(made.registry.get_item("bonds", "copy") != null, "copy is registered as a bond")
	t.check("copy" in bc.style_ids(), "the N cycle lists copy")
	var s = made.registry.get_item("bonds", "copy")
	t.check(s.line().length() > 40 and s.line().length() <= 190, "copy has one line of text (%d characters)" % s.line().length())
	for key in made.data.tunables:
		if key.begins_with("copy."):
			if str(made.data.tunables[key].get("note", "")) == "":
				t.check(false, "%s has a note (source or starting value)" % key)
	t.eq(made.tuning.get_i("copy.len_start"), 2, "sequences start at 2 gestures")
	t.eq(made.tuning.get_i("copy.max_len"), 4, "and end at 4")
	t.eq(made.tuning.get_f("copy.window_s"), 2.5, "each gesture has a 2.5 s window")
	t.eq(made.tuning.get_f("copy.tell_s"), 0.5, "each gesture has a 0.5 s tell")

func _copy_gestures(t) -> void:
	# every gesture is recognised from simulated mouse input, and no other
	var inputs := {
		"left": func(sim, w): return {"click": {"pos": sim.player.pos + _left(sim, w) * 2.5, "pick": -2}},
		"right": func(sim, w): return {"click": {"pos": sim.player.pos - _left(sim, w) * 2.5, "pick": -2}},
		"dash": func(sim, w): return {"rclick": {"pos": sim.player.pos + Vector2(3, 0)}},
	}
	for g in ["left", "right", "dash"]:
		for other in CopyBond.GESTURES:
			var a := _turn([other, "left"])
			var sim = a.sim
			var att: Dictionary = sim.bonding.att
			_tick(sim, inputs[g].call(sim, a.w))
			if other == g:
				t.eq(int(att.i), 1, "%s is recognised when %s is wanted" % [g, other])
				t.eq(int(att.misses), 0, "...and is no miss")
			else:
				t.eq(int(att.misses), 1, "%s is a miss when %s is wanted (it is not mistaken for it)" % [g, other])
	# the bow: a hold on your own blob of 0.4 s, then release
	var a := _turn(["bow", "left"])
	var sim = a.sim
	var att: Dictionary = sim.bonding.att
	_tick(sim, {"lmb_down": {"pos": sim.player.pos, "pick": -2}})
	t.eq(int(att.i), 0, "pressing on your own blob is not yet a bow")
	a = _turn(["bow", "left"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"lmb_down": {"pos": sim.player.pos, "pick": -2}})
	_tick(sim, {}, 28)                                                   # 0.47 s
	_tick(sim, {"lmb_up": {"pos": sim.player.pos}})
	t.eq(int(att.i), 1, "hold on your own blob 0.4 s and release: a bow")
	a = _turn(["bow", "left"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"lmb_down": {"pos": sim.player.pos, "pick": -2}})
	_tick(sim, {}, 10)
	_tick(sim, {"lmb_up": {"pos": sim.player.pos}})
	t.check(int(att.i) == 0 and int(att.misses) == 0, "a quick tap on yourself (0.17 s) is nothing: no bow and no miss")
	a = _turn(["dash", "left"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"lmb_down": {"pos": sim.player.pos, "pick": -2}})
	_tick(sim, {}, 28)
	_tick(sim, {"lmb_up": {"pos": sim.player.pos}})
	t.eq(int(att.misses), 1, "a bow when dash is wanted is a miss")
	# the spin: the cursor goes round your blob; 3/4 of a turn is enough, either way; middle click is the fallback
	for dirn in [1.0, -1.0]:
		a = _turn(["spin", "left"])
		sim = a.sim
		att = sim.bonding.att
		var ang := 0.0
		var n := 0
		while int(att.i) == 0 and n < 200:
			ang += 0.1 * dirn
			_tick(sim, {"cursor": sim.player.pos + Vector2(cos(ang), sin(ang)) * 3.0})
			n += 1
		t.check(int(att.i) == 1 and absf(ang) >= TAU * 0.74 and absf(ang) < TAU * 0.74 + 0.4, "the cursor circling %s is a spin after about 3/4 of a turn (%.2f turns)" % ["anticlockwise" if dirn > 0.0 else "clockwise", absf(ang) / TAU])
	a = _turn(["spin", "left"])
	sim = a.sim
	att = sim.bonding.att
	var ang2 := 0.0
	for i in 20:                                                        # only half a turn
		ang2 += 0.16
		_tick(sim, {"cursor": sim.player.pos + Vector2(cos(ang2), sin(ang2)) * 3.0})
	t.eq(int(att.i), 0, "half a turn of the cursor is not a spin")
	a = _turn(["spin", "left"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"mmb": true})
	t.eq(int(att.i), 1, "a middle click is a spin (the fallback)")
	a = _turn(["spin", "left"])
	sim = a.sim
	att = sim.bonding.att
	for i in 60:                                                        # a cursor that sits still or wanders in a line is no spin
		_tick(sim, {"cursor": sim.player.pos + Vector2(3.0, 0.0) + Vector2(0.02 * float(i), 0.0)})
	t.eq(int(att.i), 0, "a cursor moving in a straight line is not a spin")
	# other kinds of click are not gestures
	a = _turn(["left", "left"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"click": {"pos": sim.player.pos + Vector2(0, 5), "pick": -2}})
	_tick(sim, {"click": {"pos": sim.player.pos + Vector2(0.5, 5), "pick": -2}})
	t.check(int(att.i) == 0 and int(att.misses) == 0, "a click ahead of you (a walk) is no gesture and no miss")
	var lside: Vector2 = _left(sim, a.w)
	a = _turn(["left", "right"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"click": {"pos": sim.player.pos + _left(sim, a.w) * 1.0, "pick": -2}})
	t.eq(int(att.i), 0, "a click 1 m beside you is too close to be a step (it is the bow's zone)")
	t.check(lside.length() > 0.9, "left is a unit vector")
	# a dash that ends near the creature: a click on both of you is yours
	a = _turn(["bow", "left"])
	sim = a.sim
	att = sim.bonding.att
	sim.player.pos = a.w.pos + Vector2(0, -1.0)
	_tick(sim, {"lmb_down": {"pos": sim.player.pos, "pick": -2}})
	t.check(att.get("bow", null) != null, "standing next to the creature, pressing on yourself still starts a bow")

func _copy_rules(t) -> void:
	# wrong order counts a miss and shows the same sequence again
	var a := _turn(["left", "dash", "bow"])
	var sim = a.sim
	var att: Dictionary = sim.bonding.att
	var seq0: Array = att.seq.duplicate()
	_tick(sim, {"rclick": {"pos": sim.player.pos + Vector2(3, 0)}})
	t.eq(int(att.misses), 1, "dash before step left: a miss")
	t.eq(str(att.ph), "shake", "it shakes its head")
	_tick(sim, {}, 60)
	t.eq(str(att.ph), "pause", "...then shows the sequence again")
	t.eq(att.seq, seq0, "the same sequence")
	# in order it works, and the sequence ends in a pip
	a = _turn(["left", "dash"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"click": {"pos": sim.player.pos + _left(sim, a.w) * 2.5, "pick": -2}})
	_tick(sim, {"rclick": {"pos": sim.player.pos + Vector2(3, 0)}})
	t.check(absf(float(att.trust) - 100.0 / 3.0) < 0.1, "a whole sequence fills one pip of trust (a third)")
	t.eq(str(att.ph), "approve", "it celebrates")
	_tick(sim, {}, 70)
	t.check(int(att.stage) == 2 and att.seq.size() == 3, "then the next sequence is 3 long")
	# late = a miss
	a = _turn(["left", "dash"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {}, int(2.6 * 60.0))
	t.check(int(att.misses) >= 1, "no gesture inside 2.5 s is a miss (too late)")
	# three misses in one sequence and it walks off, not hostile
	a = _turn(["left", "dash"])
	sim = a.sim
	att = sim.bonding.att
	var bc = sim.bonding
	var w = a.w
	for i in 3:
		if att.is_empty():
			break
		att.ph = "copy"
		att.ph_t = 0.0
		att.i = 0
		_tick(sim, {"rclick": {"pos": sim.player.pos + Vector2(3, 0)}})
	t.check(bc.att.is_empty() and not bool(bc.last.bonded) and bool(bc.last.gave_up), "three misses in one sequence and it gives up")
	t.check(not bool(bc.last.turned_hostile) and w.team == "foe" and w.wild, "...it walks off, it does not turn hostile")
	t.eq(int(bc.last.misses), 3, "the log has the three misses")
	# a hint after two misses; none before
	a = _turn(["left", "dash"])
	sim = a.sim
	att = sim.bonding.att
	t.eq(int(att.seq_misses), 0, "no misses, no hint")
	var cp = sim.registry.get_item("bonds", "copy")
	var hud_calls := []
	var fake := FakeHud.new()
	cp.draw(fake, sim.bonding, att, a.w)
	t.eq(fake.lines, 0, "during your turn nothing hints the next gesture before two misses")
	att.seq_misses = 2
	fake = FakeHud.new()
	cp.draw(fake, sim.bonding, att, a.w)
	t.check(fake.lines >= 4, "after two misses the first gesture is hinted (its icon is drawn)")
	# show again: free once per sequence, then it costs a miss
	a = _turn(["left", "dash"])
	sim = a.sim
	att = sim.bonding.att
	_tick(sim, {"click": {"pos": a.w.pos, "pick": -2}})
	t.check(int(att.misses) == 0 and str(att.ph) == "pause", "a click on the creature shows the sequence again at no cost")
	att.ph = "copy"
	att.ph_t = 0.0
	_tick(sim, {"click": {"pos": a.w.pos, "pick": -2}})
	t.eq(int(att.misses), 1, "the second time in one sequence it costs a miss")
	# its gestures: it moves, hops, sinks, turns
	a = _turn(["left"])
	sim = a.sim
	att = sim.bonding.att
	att.ph = "pause"
	att.ph_t = 0.0
	var w2 = a.w
	var yaw0: float = w2.yaw
	var lo := 0.0
	var minsq := 1.0
	var maxd := 0.0
	var p0: Vector2 = w2.pos
	for g in ["left", "dash", "bow", "spin"]:
		a = _turn([g, "left"])
		sim = a.sim
		att = sim.bonding.att
		att.ph = "pause"
		att.ph_t = 0.0
		att.i = 0
		att["sub"] = "tell"
		var w3 = sim.blobs[1]
		var pos0: Vector2 = w3.pos
		var turned := 0.0
		var sq := 1.0
		var far := 0.0
		var snd := false
		for i in 240:
			sim.player_ctrl = {}
			var yaw_b: float = w3.yaw
			sim.step(DT)
			turned += absf(wrapf(w3.yaw - yaw_b, -PI, PI))
			sq = minf(sq, w3.squash)
			far = maxf(far, w3.pos.distance_to(pos0))
			for e in sim.events:
				if e.type == "sound" and e.lane == CopyBond.SOUND[g] and e.who == "wild":
					snd = true
			sim.clear_events()
			if str(att.ph) == "copy":
				break
		match g:
			"left": t.check(far > 0.9, "the creature's step moves it %.1f m aside" % far)
			"dash": t.check(far > 1.1, "the creature's dash darts %.1f m" % far)
			"bow": t.check(sq < 0.7, "the creature's bow sinks it to %.2f" % sq)
			"spin": t.check(turned > 5.0, "the creature's spin turns it %.1f rad" % turned)
		t.check(snd, "gesture %s has a sound of its own (lane %d)" % [g, CopyBond.SOUND[g]])
	var lanes := []
	for g in CopyBond.GESTURES:
		if CopyBond.SOUND[g] not in lanes:
			lanes.append(CopyBond.SOUND[g])
	t.eq(lanes.size(), 4, "step (both sides), dash, bow and spin each have their own sound")

func _copy_greet(t) -> void:
	# a left click on a calm wild blob walks you up and starts the attempt (no J)
	var a := Bots.arena("copy", 7)
	var sim = a.sim
	var bc = sim.bonding
	var w = sim.blobs[1]
	t.check(bc.att.is_empty(), "no attempt before the click")
	_tick(sim, {"click": {"pos": w.pos, "pick": -2}})
	var n := 0
	while bc.att.is_empty() and n < 60 * 20:
		_tick(sim)
		n += 1
	t.check(not bc.att.is_empty(), "left click on a calm creature: you walk up and the attempt starts (%.1f s)" % (float(n) / 60.0))
	t.check(sim.gap(sim.player, w) <= sim.tuning.get_f("copy.greet_m") + 0.3, "...at about copy.greet_m (%.1f m)" % sim.gap(sim.player, w))
	# a click elsewhere cancels the greeting
	a = Bots.arena("copy", 7)
	sim = a.sim
	w = sim.blobs[1]
	_tick(sim, {"click": {"pos": w.pos, "pick": -2}})
	_tick(sim, {"click": {"pos": Vector2(-10, -12), "pick": -2}}, 1)
	_tick(sim, {}, 60 * 12)
	t.check(sim.bonding.att.is_empty(), "a click elsewhere cancels the greeting")
	# J still works
	a = Bots.arena("copy", 7)
	sim = a.sim
	sim.player.pos = sim.blobs[1].pos + Vector2(0, -5)
	t.check(sim.bonding.start(), "J still starts it")
	# a yielded foe: the click greets it, with a head start
	a = Bots.arena("copy", 8)
	sim = a.sim
	bc = sim.bonding
	var foe = sim.blobs[1]
	foe.hp = foe.hp_max * 0.2
	sim.set_brain(foe, "brawler")
	foe.wild = false
	foe.passive = false
	_tick(sim, {}, 5)
	t.check(foe.yielding, "a foe under 30 % health yields")
	sim.player.pos = foe.pos + Vector2(0, -4)
	_tick(sim, {"click": {"pos": foe.pos, "pick": -2}})
	t.check(not bc.att.is_empty() and int(bc.att.stage) == 2 and float(bc.att.trust) >= 33.0, "clicking a yielded foe starts copy with a head start (the first sequence is done)")
	# marks record the bond
	t.eq(str(bc.att.style), "copy", "the attempt is recorded as bond: copy")

func _copy_bots(t) -> void:
	var rows := {}
	for mode in ["perfect", "forgetful", "idle"]:
		var wins := 0
		var secs := 0.0
		var miss := 0
		var n := 8 if mode != "perfect" else 4
		for s in n:
			var a := Bots.arena("copy", 100 + s)
			var r := Bots.copy(a.sim, mode, 150.0)
			if r.bonded:
				wins += 1
			secs += float(r.seconds)
			miss += int(r.misses)
		rows[mode] = {"bonded_pct": int(100.0 * float(wins) / float(n)), "seconds": snappedf(secs / float(n), 0.1), "misses": snappedf(float(miss) / float(n), 0.1), "n": n}
	table["copy"] = rows
	t.check(rows.perfect.bonded_pct == 100 and rows.perfect.seconds >= 25.0 and rows.perfect.seconds <= 60.0, "the perfect copy bot bonds every time in 25-60 s (%s)" % str(rows.perfect))
	t.check(rows.forgetful.bonded_pct >= 60, "the forgetful bot (20 percent wrong) bonds at least 60 percent (%s)" % str(rows.forgetful))
	t.eq(rows.idle.bonded_pct, 0, "the idle bot never bonds")
	# the spin by middle click, by a bot
	var a2 := Bots.arena("copy", 31)
	var r2 := Bots.copy(a2.sim, "perfect", 150.0, 0.2, "mmb")
	t.check(r2.bonded, "a perfect bot that spins with the middle button bonds too")

func _lab(args: String):
	var lab = LabScript.new()
	lab.args = args
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = TEST_DIR
	for i in 3:
		lab._physics_process(DT)
		lab._process(DT)
	return lab

func _lab_ticks(lab, n: int) -> void:
	for i in n:
		lab._physics_process(DT)
		lab._process(DT)

func _clear_dir() -> void:
	var d := DirAccess.open(TEST_DIR)
	if d != null:
		for f in d.get_files():
			DirAccess.remove_absolute("%s/%s" % [TEST_DIR, f])
	DirAccess.remove_absolute(TEST_DIR)

## The real mouse path of the lab: a middle click while a copy attempt runs is the spin fallback (it does not reset the camera), the right click and the left press become the edges the style reads.
func _copy_lab(t) -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var lab = _lab("x:pointer")
	lab.sim.bonding.set_style("copy")
	lab._sync_wild()
	_lab_ticks(lab, 3)
	var bc = lab.sim.bonding
	t.check(not bc.wild_blobs().is_empty(), "lab: a wild blob is there with copy on")
	var vp: Vector2 = lab.get_viewport().get_visible_rect().size
	var mid := InputEventMouseButton.new()
	mid.position = vp * 0.5
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.pressed = true
	lab._input(mid)
	t.check(not lab.edges.has("mmb"), "lab: a middle click with no attempt is the camera (no mmb edge)")
	mid.pressed = false
	lab._input(mid)
	var w = bc.wild_blobs()[0]
	lab.sim.player.pos = w.pos + Vector2(0, -4.5)
	bc.start()
	bc.att.seq = ["spin", "left"]
	bc.att.ph = "copy"
	bc.att.ph_t = 0.0
	bc.att.i = 0
	bc.att.deadline = 5.0
	mid.pressed = true
	lab._input(mid)
	t.check(lab.edges.has("mmb"), "lab: a middle click during a copy attempt becomes the mmb edge")
	_lab_ticks(lab, 1)
	t.eq(int(bc.att.i), 1, "lab: ... and counts as the spin")
	mid.pressed = false
	lab._input(mid)
	var r := InputEventMouseButton.new()
	r.position = vp * 0.5
	r.button_index = MOUSE_BUTTON_RIGHT
	r.pressed = true
	bc.att.seq = ["dash", "left"]
	bc.att.i = 0
	lab._input(r)
	_lab_ticks(lab, 1)
	t.eq(int(bc.att.i), 1, "lab: a right click is the dash gesture")
	lab.free()
	_clear_dir()

# ---- gift ---------------------------------------------------------------------------------------------------------------------

## A gift arena after one tick (the three fruit lie there); the creature at (0, 7), you at (0, -7) or `at`; `carry` puts the first fruit in your hands; an attempt runs when `start`.
func _gift(at := Vector2(0, -7), carry := false, start := false, seed_value := 5) -> Dictionary:
	var a := Bots.arena("gift", seed_value)
	var sim = a.sim
	_tick(sim)
	sim.player.pos = at
	sim.player.prev_pos = at
	var bc = sim.bonding
	if carry:
		bc.fruits[0].state = "carried"
		bc.carried = 0
	if start:
		bc.start(sim.blobs[1])
	a["w"] = sim.blobs[1]
	return a

func _gift_basics(t) -> void:
	var made := Factory.make()
	t.eq(made.tuning.get_i("gift.classic"), 0, "gift: the three-step rules are the default (classic 0)")
	var s = made.registry.get_item("bonds", "gift")
	t.check(s.line().length() > 40 and s.line().length() <= 170, "gift: one line of text (%d characters)" % s.line().length())
	t.check(not s.claims(made.sim.bonding, {}, "e"), "gift: E is not taken by the bond in the default rules (it stays the dodge)")
	var a := _gift()
	t.eq(a.sim.bonding.fruits.size(), 3, "gift: three fruit lie in the arena")
	t.check(a.sim.bonding.fruits.all(func(f): return str(f.state) == "ground"), "...on the ground")
	t.check(a.sim.bonding.food == null, "gift: the old food prop is not there")

func _gift_fetch_start(t) -> void:
	# 1 Fetch: a left click on a fruit and the blob walks there and carries it
	var a := _gift()
	var sim = a.sim
	var bc = sim.bonding
	var f: Dictionary = bc.fruits[0]
	_tick(sim, {"click": {"pos": f.pos, "pick": -2}})
	t.eq(bc.fetch, 0, "fetch: a click on a fruit sets the errand")
	var n := 0
	while bc.carried < 0 and n < 60 * 10:
		_tick(sim)
		n += 1
	t.check(bc.carried == 0 and str(f.state) == "carried", "fetch: the blob walked there and picked it up (%.1f s)" % (float(n) / 60.0))
	_tick(sim, {}, 30)
	t.check((f.pos as Vector2).distance_to(sim.player.pos) < 1.2, "fetch: the carried fruit is by your blob")
	# a click elsewhere is no pick-up
	a = _gift()
	sim = a.sim
	bc = sim.bonding
	_tick(sim, {"click": {"pos": Vector2(-10, -10), "pick": -2}})
	_tick(sim, {}, 120)
	t.check(bc.carried < 0 and bc.fetch < 0, "fetch: walking near nothing picks nothing up")
	# the second fruit while carrying one: a click on it does nothing
	a = _gift(Vector2(0, -7), true)
	sim = a.sim
	bc = sim.bonding
	_tick(sim, {"click": {"pos": bc.fruits[1].pos, "pick": -2}})
	t.check(bc.fetch < 0, "fetch: with a fruit in hand another one is not an errand")
	# a click on the creature without a fruit: it says to fetch one; with a fruit it starts the attempt at once
	a = _gift()
	sim = a.sim
	bc = sim.bonding
	_tick(sim, {"click": {"pos": a.w.pos, "pick": -2}}, 3)
	t.check(bc.att.is_empty() and bc.note.contains("fruit"), "start: clicking the creature with empty hands starts nothing and says to pick up a fruit")
	a = _gift(Vector2(0, -7), true)
	sim = a.sim
	bc = sim.bonding
	_tick(sim, {"click": {"pos": a.w.pos, "pick": -2}}, 2)
	t.check(not bc.att.is_empty() and str(bc.att.style) == "gift", "start: clicking the creature with a fruit in hand starts it at once (bond: gift)")
	# no auto start at 12 m unless you carry food
	a = _gift(Vector2(0, -1))
	_tick(a.sim, {}, 30)
	t.check(a.sim.bonding.att.is_empty(), "start: no auto start within 12 m when your hands are empty")
	a = _gift(Vector2(0, -1), true)
	_tick(a.sim, {}, 30)
	t.check(not a.sim.bonding.att.is_empty(), "start: it starts by itself within 12 m when you carry a fruit")
	# J still works
	a = _gift(Vector2(0, -1))
	t.check(a.sim.bonding.start(), "start: J still starts it")

func _speed_over(sim, ctrl: Dictionary, ticks: int) -> float:
	var mx := 0.0
	_tick(sim, ctrl)
	for i in ticks:
		_tick(sim)
		mx = maxf(mx, sim.player.vel.length())
	return mx

func _gift_zone(t) -> void:
	# 2 Approach: inside the zone a short click walks (and does not scare), a long one runs (and does)
	var a := _gift(Vector2(0, -2.5), true, true)
	var sim = a.sim
	var bc = sim.bonding
	var att: Dictionary = bc.att
	t.check(sim.player.pos.distance_to(a.w.pos) < bc.style().zone_of(bc, att), "zone: you are inside the creature's outer zone")
	var tr0: float = att.trust
	var v := _speed_over(sim, {"click": {"pos": sim.player.pos + Vector2(0, 2.0), "pick": -2}}, 60)
	t.check(v > 1.0 and v <= sim.tuning.get_f("gift.calm_mps"), "zone: a click 2 m ahead walks at %.2f m/s (not over %.1f)" % [v, sim.tuning.get_f("gift.calm_mps")])
	t.check(float(att.trust) >= tr0 and float(att.fear) < 0.3, "zone: walking does not scare it (trust %d, fear %.2f)" % [int(att.trust), float(att.fear)])
	a = _gift(Vector2(0, -3.5), true, true)
	sim = a.sim
	bc = sim.bonding
	att = bc.att
	tr0 = att.trust
	v = _speed_over(sim, {"click": {"pos": sim.player.pos + Vector2(6.0, 0), "pick": -2}}, 50)
	t.check(v > sim.tuning.get_f("gift.calm_mps"), "zone: a click 6 m ahead runs at %.2f m/s" % v)
	t.check(float(att.trust) < tr0 or float(att.fear) > 0.2, "zone: running scares it (trust %d to %d, fear %.2f)" % [int(tr0), int(att.trust), float(att.fear)])
	t.check(bc.pops.any(func(q): return str(q.text) == "too fast"), "zone: a word over it says why: too fast")
	# a short click gait applies only inside the zone: far away the blob still sprints
	a = _gift(Vector2(0, -13.5), true, true)
	sim = a.sim
	v = _speed_over(sim, {"click": {"pos": sim.player.pos + Vector2(0, 2.0), "pick": -2}}, 50)
	var v2 := _speed_over(_gift(Vector2(0, -16), false, false).sim, {"click": {"pos": Vector2(0, -3), "pick": -2}}, 90)
	t.check(v2 > 4.5, "zone: outside the zone a long click is the normal sprint (%.1f m/s)" % v2)
	# holding the left button near the blob walks too (the held cursor 1.5 m ahead)
	a = _gift(Vector2(0, -3.5), true, true)
	sim = a.sim
	var vh := 0.0
	sim.player_ctrl = {"lmb_down": {"pos": sim.player.pos + Vector2(0, 1.5), "pick": -2}, "cursor": sim.player.pos + Vector2(0, 1.5)}
	sim.step(DT)
	for i in 80:
		sim.player_ctrl = {"cursor": sim.player.pos + Vector2(0, 1.5)}
		sim.step(DT)
		vh = maxf(vh, sim.player.vel.length())
	t.check(vh <= sim.tuning.get_f("gift.calm_mps") and vh > 1.0, "zone: holding the button with the cursor near the blob walks (%.2f m/s)" % vh)
	# a right click (dash) inside the zone always scares it
	a = _gift(Vector2(0, 0.0), true, true)
	sim = a.sim
	bc = sim.bonding
	att = bc.att
	bc.add_trust(att, 40.0)
	tr0 = att.trust
	_tick(sim, {"rclick": {"pos": sim.player.pos + Vector2(3, 0)}})
	t.check(float(att.trust) <= tr0 - sim.tuning.get_f("gift.sprint_trust") + 0.5, "zone: a right click inside the zone costs trust (%d to %d)" % [int(tr0), int(att.trust)])
	_tick(sim, {}, 3)
	t.eq(a.w.mood, "scared", "zone: ... and it is scared")
	t.check(bc.pops.any(func(q): return str(q.text) == "a dash scares it"), "zone: ... and says so")
	t.check(bc.style().meter(bc, att, a.w) > 0.8, "zone: the calm / scared meter is at scared")
	# a dash outside the zone does not
	a = _gift(Vector2(0, -16), true, true)
	sim = a.sim
	bc = sim.bonding
	bc.add_trust(bc.att, 20.0)
	tr0 = bc.att.trust
	_tick(sim, {"rclick": {"pos": sim.player.pos + Vector2(3, 0)}})
	t.check(float(bc.att.trust) >= tr0, "zone: a dash far away costs nothing")
	# too close: standing inside 0.8 x the comfort ring
	a = _gift(Vector2(0, 4.0), true, true)
	sim = a.sim
	bc = sim.bonding
	bc.add_trust(bc.att, 30.0)
	tr0 = bc.att.trust
	a.w.pos = Vector2(0, 7)
	_tick(sim, {}, 20)
	t.check(bc.pops.any(func(q): return str(q.text) == "too close"), "zone: a word says too close")
	# calm in the zone raises trust up to the cap, and no further
	a = _gift(Vector2(0, -2.5), true, true)
	sim = a.sim
	bc = sim.bonding
	_tick(sim, {}, 60 * 12)
	t.check(float(bc.att.get("trust", bc.last.get("trust", 0.0))) >= sim.tuning.get_f("gift.eat_trust") and float(bc.att.get("trust", 0.0)) <= sim.tuning.get_f("gift.calm_cap") + 0.1, "zone: standing calm in the zone raises trust to the cap (%d)" % int(bc.att.get("trust", 0.0)))

func _gift_offer(t) -> void:
	# 3 Offer: a fruit in hand, a click inside the green ring puts it down; the blob does not walk there
	var a := _gift(Vector2(0, 2.0), true, true)
	var sim = a.sim
	var bc = sim.bonding
	var att: Dictionary = bc.att
	bc.add_trust(att, 40.0)
	var w = a.w
	w.pos = Vector2(0, 7.0)
	var q := Vector2(0, 4.5)
	t.check(q.distance_to(w.pos) <= sim.tuning.get_f("gift.place_m") and q.distance_to(sim.player.pos) <= sim.tuning.get_f("gift.reach_m"), "offer: the test spot is in the valid area")
	var p0: Vector2 = sim.player.pos
	_tick(sim, {"click": {"pos": q, "pick": -2}})
	t.check(str(bc.fruits[0].state) == "dropped" and (bc.fruits[0].pos as Vector2).distance_to(q) < 0.01 and bc.carried < 0, "offer: the fruit is put down where you clicked")
	_tick(sim, {}, 30)
	t.check(sim.player.pos.distance_to(p0) < 0.3, "offer: the click was used up: your blob did not walk there")
	# invalid: too far from the creature
	a = _gift(Vector2(0, 2.0), true, true)
	sim = a.sim
	bc = sim.bonding
	bc.add_trust(bc.att, 40.0)
	_tick(sim, {"click": {"pos": Vector2(0, -2.0), "pick": -2}})
	t.eq(str(bc.fruits[0].state), "carried", "offer: a click outside the green ring is just a walk (the fruit stays in your hands)")
	# invalid: you are too far from the spot
	a = _gift(Vector2(0, -8.0), true, true)
	sim = a.sim
	bc = sim.bonding
	_tick(sim, {"click": {"pos": Vector2(0, 3.0), "pick": -2}})
	t.check(str(bc.fruits[0].state) == "carried" and bc.note.contains("closer"), "offer: too far from the spot says to come closer")
	# no fruit in hand: a click near it is a walk
	a = _gift(Vector2(0, 2.0), false, true)
	sim = a.sim
	_tick(sim, {"click": {"pos": Vector2(0, 4.5), "pick": -2}})
	t.check(sim.bonding.fruits.all(func(f): return str(f.state) == "ground"), "offer: with empty hands nothing is put down")
	# back off: while you stand inside the orange ring it does not come; outside it, it eats and trust jumps
	a = _gift(Vector2(0, 2.0), true, true)
	sim = a.sim
	bc = sim.bonding
	att = bc.att
	bc.add_trust(att, 40.0)
	a.w.pos = Vector2(0, 7.0)
	_tick(sim, {"click": {"pos": Vector2(0, 4.5), "pick": -2}})
	_tick(sim, {}, 90)
	t.check(not bool(att.eating) and int(att.gifts) == 0, "back off: standing inside the second ring it does not come")
	var tr1: float = att.trust
	n_walk(sim, Vector2(0, -1), 60 * 12)
	t.check(int(att.gifts) == 1, "back off: once you are out of the ring it comes and eats")
	t.check(float(att.trust) >= tr1 + sim.tuning.get_f("gift.offer_trust") - 8.0 or bc.att.is_empty(), "back off: trust jumps by the gift (%d to %d)" % [int(tr1), int(att.trust)])
	# not trusting enough: it will not eat, and a word says so
	a = _gift(Vector2(0, 2.0), true, true)
	sim = a.sim
	bc = sim.bonding
	att = bc.att
	a.w.pos = Vector2(0, 7.0)
	_tick(sim, {"click": {"pos": Vector2(0, 4.5), "pick": -2}})
	t.check(bc.pops.any(func(q): return str(q.text).begins_with("not yet")), "offer: with too little trust a word says: not yet")
	n_walk(sim, Vector2(0, -1), 60 * 4)
	t.eq(int(att.gifts), 0, "offer: ...and it does not eat before it trusts you")
	# a fruit that was eaten lies in its place again later
	a = _gift(Vector2(0, -8), false, false)
	sim = a.sim
	sim.bonding.fruits[1].state = "eaten"
	sim.bonding.fruits[1].t = 0.0
	_tick(sim, {}, int((sim.tuning.get_f("gift.respawn_s") + 1.0) * 60.0))
	t.eq(str(sim.bonding.fruits[1].state), "ground", "fruit: an eaten one lies in its place again after gift.respawn_s")

func n_run(sim, first: Dictionary, ticks: int) -> void:
	_tick(sim, first)
	for i in ticks:
		_tick(sim)

## Walks slowly in direction `dir` for `ticks`: a short click (2 m) every 25 ticks, the way a calm player moves inside the zone.
func n_walk(sim, dir: Vector2, ticks: int) -> void:
	for i in ticks:
		if i % 25 == 0:
			_tick(sim, {"click": {"pos": sim.player.pos + dir.normalized() * 2.0, "pick": -2}})
		else:
			_tick(sim)

func _gift_coach(t) -> void:
	var a := _gift()
	var sim = a.sim
	var bc = sim.bonding
	var s = bc.style()
	t.eq(int(s.coach(bc, {}, a.w).step), 1, "coach: empty hands: step 1")
	t.check(str(s.coach(bc, {}, a.w).line).begins_with("1"), "coach: the line says 1 and to pick up a fruit")
	a = _gift(Vector2(0, -7), true)
	bc = a.sim.bonding
	s = bc.style()
	t.eq(int(s.coach(bc, {}, a.w).step), 2, "coach: a fruit in hand, no attempt: step 2")
	a = _gift(Vector2(0, -3.0), true, true)
	bc = a.sim.bonding
	s = bc.style()
	t.eq(int(s.coach(bc, bc.att, a.w).step), 2, "coach: approaching, trust too low: still step 2")
	bc.add_trust(bc.att, 35.0)
	a.sim.player.pos = Vector2(0, 2.0)
	t.eq(int(s.coach(bc, bc.att, a.w).step), 3, "coach: close enough and calm enough: step 3, put it down")
	bc.fruits[0].state = "dropped"
	bc.fruits[0].pos = Vector2(0, 4.5)
	bc.carried = -1
	t.check(int(s.coach(bc, bc.att, a.w).step) == 3 and str(s.coach(bc, bc.att, a.w).line).contains("Step back"), "coach: the fruit is down: step 3, step back")
	# the HUD draws the three step boxes
	var fake := FakeHud.new()
	s.draw(fake, bc, bc.att, a.w)
	t.check(fake.rects >= 4 and fake.texts >= 4, "coach: the panel draws the 1-2-3 boxes and the lines (%d rects, %d texts)" % [fake.rects, fake.texts])

func _gift_bots(t) -> void:
	var rows := {}
	for mode in ["calm", "rusher", "idle"]:
		var wins := 0
		var secs := 0.0
		var gifts := 0
		var n := 6
		for s in n:
			var a := Bots.arena("gift", 200 + s)
			var r := Bots.gift(a.sim, mode, 240.0)
			if r.bonded:
				wins += 1
			secs += float(r.seconds)
		rows[mode] = {"bonded_pct": int(100.0 * float(wins) / float(n)), "seconds": snappedf(secs / float(n), 0.1), "n": n}
	table["gift"] = rows
	t.check(rows.calm.bonded_pct == 100 and rows.calm.seconds >= 25.0 and rows.calm.seconds <= 60.0, "gift bots: the calm bot bonds every time in 25-60 s (%s)" % str(rows.calm))
	t.eq(rows.rusher.bonded_pct, 0, "gift bots: the rusher never bonds")
	t.eq(rows.idle.bonded_pct, 0, "gift bots: the idle bot never bonds")
	var a2 := Bots.arena("gift", 211)
	var r2 := Bots.gift(a2.sim, "calm", 240.0)
	t.check(r2.bonded and int(a2.sim.bonding.last.get("misses", 0)) == 0 and str(r2.outcome.bond) == "gift", "gift: the three steps with simulated clicks bond (bond: gift)")
	t.eq(a2.sim.bonding.fruits.filter(func(f): return str(f.state) == "eaten" or float(f.t) > 0.0).size() >= 1, true, "gift: it ate the fruit that were put down")

# ---- fights that tell you where you stand ---------------------------------------------------------------------------------------

func _fight(exp_id := "pack", seed_value := 1000, friends := -1) -> Dictionary:
	var made := Factory.make("pointer", "biter", "ground", seed_value, "bite_only", "brawler", 1)
	var sim = made.sim
	sim.auto_reset = false
	Experience.apply(sim, exp_id)
	if friends >= 0:
		sim.config.n_friends = friends
		sim.reset_fight()
	return made

func _standing_formula(t) -> void:
	var made := _fight("duel", 1000, 0)
	var sim = made.sim
	var foe = sim.blobs.filter(func(b): return b.team == "foe")[0]
	var p = sim.player
	# the formula as written: power = health x damage per second; ratio = foe power / (your health x your dps)
	var bite: float = float(sim.tuning.move("bite").damage)
	var my_dps: float = bite / sim.tuning.get_f("pointer.bite_s")
	var side: Dictionary = Standing.side(sim)
	t.check(absf(float(side.dps) - my_dps) < 0.001 and absf(float(side.hp) - p.hp) < 0.001, "formula: your side is your health and your bite per pointer.bite_s (%.1f dps, %.0f hp)" % [side.dps, side.hp])
	var fdps: float = Standing.dps_of(sim, foe)
	var ch: Dictionary = sim.tuning.move("charge")
	var bm: Dictionary = sim.tuning.move("bite")
	var cyc_bite: float = (float(bm.windup) + maxf(float(bm.active), 0.5) + float(bm.recovery)) * sim.TICK + sim.tuning.get_f("standing.pause_s")
	var want_bite: float = float(bm.damage) * sim.impact.f("foe_dmg_k") / cyc_bite
	t.check(fdps >= want_bite - 0.001, "formula: a foe's dps is at least its bite x foe_dmg_k over its cycle (%.1f >= %.1f)" % [fdps, want_bite])
	var r: float = Standing.ratio(sim, foe)
	t.check(absf(r - Standing.power_of(sim, foe) / (float(side.hp) * float(side.dps))) < 1e-6, "formula: ratio = foe power / your side's power (%.2f)" % r)
	# more health or damage on the foe, more ratio; friends and your own health lower it
	var r0 := r
	foe.hp *= 0.5
	t.check(Standing.ratio(sim, foe) < r0, "formula: a hurt foe is weaker")
	foe.hp *= 2.0
	var f1 = sim.spawn("friend", "biter", "medium", "friend", Vector2(-2, -8), 0.0)
	t.check(Standing.ratio(sim, foe) < r0 * 0.6, "formula: a friend lowers a foe's ratio (%.2f to %.2f)" % [r0, Standing.ratio(sim, foe)])
	f1.alive = false
	t.check(absf(Standing.ratio(sim, foe) - r0) < 1e-6, "formula: a dead friend does not count")
	# pips and words from the ratio
	var cases := {0.1: [1, "easy"], 0.4: [1, "easy"], 0.5: [2, "even"], 0.8: [2, "even"], 1.0: [3, "tough"], 1.5: [4, "tough"], 1.9: [5, "deadly"], 2.9: [5, "deadly"], 3.0: [5, "deadly"]}
	for k in cases:
		t.check(Standing.pips_of(sim, float(k)) == cases[k][0] and Standing.word_of(sim, float(k)) == cases[k][1], "pips: r %.1f is %d pip(s), '%s'" % [float(k), Standing.pips_of(sim, float(k)), Standing.word_of(sim, float(k))])
	t.check(Standing.is_skull(sim, 3.0) and not Standing.is_skull(sim, 2.9), "pips: a skull from r 3.0 (far above you)")
	var mk: Array = Standing.marks(sim)
	t.check(mk.size() == 1 and int(mk[0].id) == foe.id and mk[0].pips >= 1, "marks: one mark for the one foe that is a fight")
	foe.wild = true
	foe.passive = true
	t.eq(Standing.marks(sim).size(), 0, "marks: a calm wild blob has none")
	# the loop's guard and the pack are on the scale
	var packm := _fight("pack", 1000, 0)
	var ms: Array = Standing.marks(packm.sim)
	t.eq(ms.size(), 4, "marks: four foes, four marks (pack)")
	var packf := _fight("pack", 1000, 2)
	var ms2: Array = Standing.marks(packf.sim)
	t.check(ms2[0].ratio < ms[0].ratio, "marks: pack with two friends is easier than alone (%.2f vs %.2f)" % [ms2[0].ratio, ms[0].ratio])

func _standing_words(t) -> void:
	var made := Factory.make()
	var sim = made.sim
	# four fixture fights, one reason each
	var close := {"won": false, "scenario": "pack", "foes_start": 4, "friends_start": 2, "foe_left_frac": 0.12, "hit_k": 3.0, "dash_used": 0, "dmg_taken": 225.0, "player_hp_max": 225.0}
	var w1: Dictionary = Standing.words(sim, close)
	t.check(w1.lead == "You need to get stronger" and w1.reason == "Close: 12 % of their health left" and w1.kind == "close", "words: close fight: '%s'" % w1.reason)
	var alone := {"won": false, "scenario": "pack", "foes_start": 4, "friends_start": 0, "foe_left_frac": 0.8, "hit_k": 1.5, "dash_used": 3, "dmg_taken": 225.0, "player_hp_max": 225.0}
	var w2: Dictionary = Standing.words(sim, alone)
	t.eq(w2.reason, "You fought alone against four: bring friends", "words: alone against four")
	alone["scenario"] = "loop"
	t.eq(Standing.words(sim, alone).reason, "You fought alone against four: befriend first", "words: in the loop it says befriend first")
	var hit := {"won": false, "scenario": "duel", "foes_start": 1, "friends_start": 0, "foe_left_frac": 0.7, "hit_k": 3.1, "dash_used": 2, "dmg_taken": 225.0, "player_hp_max": 225.0}
	t.eq(Standing.words(sim, hit).reason, "They hit for 3× your bite: bring friends", "words: they hit for 3x your bite")
	var nodash := {"won": false, "scenario": "duel", "foes_start": 1, "friends_start": 0, "foe_left_frac": 0.7, "hit_k": 1.2, "dash_used": 0, "dmg_taken": 225.0, "player_hp_max": 225.0}
	t.eq(Standing.words(sim, nodash).reason, "You never dashed out: right click to escape", "words: never dashed")
	var plain := nodash.duplicate()
	plain["dash_used"] = 4
	t.check(Standing.words(sim, plain).kind == "power" and Standing.words(sim, plain).lead == "You need to get stronger", "words: none of those: they out-powered you")
	var old := nodash.duplicate()
	old.erase("dash_used")
	t.check(Standing.words(sim, old).kind == "power", "words: the old layout has no dash count, so it never says 'never dashed'")
	var one := close.duplicate()
	one["foes_start"] = 1
	t.eq(Standing.words(sim, one).reason, "Close: 12 % of its health left", "words: one foe is 'its'")
	# wins get one line too
	var win := {"won": true, "scenario": "pack", "friends_start": 2, "friend_dmg": 160.0, "dmg_given": 240.0}
	t.eq(Standing.words(sim, win).reason, "Your friends did 40 % of the damage.", "words: win with friends: your friends did 40 %")
	var win2 := {"won": true, "scenario": "duel", "friends_start": 0, "friend_dmg": 0.0, "dmg_given": 400.0}
	t.eq(Standing.words(sim, win2).reason, "You won on your own.", "words: win alone")
	var win3 := {"won": true, "scenario": "loop", "friends_start": 2, "friend_dmg": 100.0, "dmg_given": 100.0}
	t.eq(Standing.words(sim, win3).reason, "With friends you beat what you could not alone.", "words: the loop win line")

func _standing_card(t) -> void:
	# a real lost fight carries the words and the numbers they came from
	var made := _fight("duel", 1000, 0)
	var sim = made.sim
	sim.player.hp = 3.0
	var foe = sim.blobs.filter(func(b): return b.team == "foe")[0]
	foe.pos = sim.player.pos + Vector2(0, 1.5)
	var n := 0
	while sim.fight.state == "on" and n < 60 * 20:
		sim.player_ctrl = {}
		sim.step(DT)
		sim.clear_events()
		n += 1
	var c: Dictionary = sim.last_card
	t.eq(sim.fight.state, "lost", "card: the fight was lost")
	t.check(c.has("lead") and c.lead == "You need to get stronger" and str(c.reason) != "", "card: it leads with the plain line and a reason ('%s')" % str(c.get("reason", "")))
	t.check(c.has("foes_start") and c.has("friends_start") and c.has("foe_left_frac") and c.has("hit_k"), "card: it records the numbers behind it")
	t.check(float(c.foe_left_frac) > 0.9 and int(c.friends_start) == 0 and int(c.foes_start) == 1, "card: a foe barely hurt, no friends, one foe (%s)" % str(c.foe_left_frac))
	t.check(LabScript.card_lines(c)[1].begins_with("You need to get stronger"), "card: the panel's first lines carry it")
	# and a win
	var made2 := _fight("duel", 1000, 0)
	var sim2 = made2.sim
	for b in sim2.blobs:
		if b.team == "foe":
			b.hp = 0.5
	sim2.player_ctrl = {}
	var foe2 = sim2.blobs.filter(func(b): return b.team == "foe")[0]
	sim2.resolve_hit(sim2.player, foe2, sim2._snapshot(sim2.tuning.move("bite")), 1.0, false)
	_tick(sim2, {}, 20)
	t.check(sim2.fight.state == "won" and str(sim2.last_card.lead) == "You won", "card: a win leads with 'You won' and one line ('%s')" % str(sim2.last_card.get("reason", "")))

## The pack's foe damage: a player who takes 8 hits in 30 s survives (the owner lost twice at 7-8 hits).
func _standing_pack(t) -> void:
	t.check(absf(float(_fight("pack").sim.tuning.get_f("impact.foe_dmg_k")) - 2.0) < 0.001, "pack: impact.foe_dmg_k is 2.0 (was 2.75)")
	var alive := 0
	var lows := []
	for sd in 6:
		var made := _fight("pack", 1000 + sd, 0)
		var sim = made.sim
		var foes: Array = sim.blobs.filter(func(b): return b.team == "foe" and b.brain_id == "bruiser")
		for f0 in sim.blobs.filter(func(b): return b.team == "foe"):
			sim.set_brain(f0, "dummy")                                   # the hits come from the script below, not from the foes' own play
		var mv: Dictionary = sim._snapshot(sim.tuning.move("bite"))
		for i in 8:
			for k in int(3.75 * 60.0):
				sim.player_ctrl = {}
				sim.step(DT)
				sim.clear_events()
			var f = foes[i % foes.size()]
			sim.player.invuln = 0.0
			f.pos = sim.player.pos + Vector2(0, 1.2)
			sim.resolve_hit(f, sim.player, mv, 1.0, false)
		if sim.player.alive:
			alive += 1
			lows.append(int(sim.player.hp))
	t.eq(alive, 6, "pack: a player hit 8 times in 30 s lives, in 6 of 6 seeds (hp left %s)" % str(lows))

func _standing_lab(t) -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var lab = _lab("x:duel")
	var sim = lab.sim
	t.eq(lab.hud.layout_card().size(), 0, "buttons: none while the fight is on")
	sim.player.hp = 0.0
	sim.player.alive = false
	_lab_ticks(lab, 3)
	t.eq(sim.fight.state, "lost", "buttons: lost")
	var bs: Array = lab.hud.layout_card()
	t.eq(bs.size(), 2, "buttons: a lost fight has two buttons")
	t.check(str(bs[0].id) == "retry" and str(bs[1].id) == "stronger", "buttons: retry and get stronger")
	var count: int = int(sim.fight.count)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = (bs[0].rect as Rect2).get_center()
	lab._input(ev)
	t.eq(int(sim.fight.count), count + 1, "buttons: a click on Retry restarts the fight")
	_lab_ticks(lab, 1)
	sim.player.hp = 0.0
	sim.player.alive = false
	_lab_ticks(lab, 3)
	bs = lab.hud.layout_card()
	ev.position = (bs[1].rect as Rect2).get_center()
	lab._input(ev)
	t.check(sim.bonding.style_id == "copy" and int(sim.config.n_wild) >= 1 and sim.blobs.any(func(b): return b.wild), "buttons: Get stronger turns on copy and a calm creature walks in")
	t.check(bool(sim.config.get("carry", false)), "buttons: ... and what you befriend stays for the retries")
	lab.free()
	_clear_dir()

class FakeHud:
	extends RefCounted
	const WHITE := Color(1, 1, 1)
	const DIM := Color(0.8, 0.82, 0.85)
	var size := Vector2(1280, 720)
	var lines := 0
	var icons := 0
	var rects := 0
	var texts := 0
	func draw_rect(_r, _c, _f = true, _w = -1.0) -> void:
		rects += 1
	func _wrap(text: String, _fs: int, _w: float) -> Array:
		return [text]
	func draw_line(_a, _b, _c, _w = 1.0) -> void:
		lines += 1
	func _text(_p, _s, _c = WHITE, _fs = 15) -> void:
		texts += 1
	func bar(_r, _f, _c, _m = -1.0) -> void:
		pass
