extends RefCounted
## Blob lab, the pointer style (LAB-4): click a foe = target and auto-bite, click the ground = lunge / spit / leap, right click = move, the live switches (cursor aim,
## charge, swipe), the mouse picking, the card and marks fields, the pointer bots, and the no-input fight card guard.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_pointer

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_pointer"

func run(t) -> void:
	_registry(t)
	_foe_click(t)
	_lunge(t)
	_variants(t)
	_move_and_keys(t)
	_avoid(t)
	_charge(t)
	_swipe(t)
	_cursor(t)
	_picking(t)
	_marks_and_card(t)
	_bots(t)
	_idle_guard(t)
	_lab_mouse(t)

## A lab-free fight: your blob at (0, -7), foes of the dummy brain (they stand still) at the given spots.
func _arena(foes: Array, brain := "dummy", seed_value := 5) -> Dictionary:
	var made := Factory.make("pointer", "biter", "ground", seed_value, "bite_only", brain, foes.size())
	var sim = made.sim
	sim.auto_reset = false
	sim.tuning.set_value("global.hit_pause_ms", 0)
	sim.tuning.set_value("global.pushback_m", 0)
	sim.tuning.set_value("global.stamina_on", 0)
	sim.tuning.set_value("pointer.layout", 0)                  # these tests are about the old layout (the new one is test_blob_lab_move_dash.gd)
	sim.tuning.set_value("pointer.aim_cursor", 0)
	sim.tuning.set_value("pointer.charge_on", 0)
	sim.tuning.set_value("pointer.swipe_on", 0)
	var fl: Array = sim.blobs.filter(func(b): return b.team == "foe")
	for i in foes.size():
		fl[i].pos = foes[i]
		fl[i].hp = 1000.0
		fl[i].hp_max = 1000.0
	sim.player.pos = Vector2(0, -7)
	return made

func _tick(sim, ctrl := {}) -> void:
	sim.player_ctrl = ctrl.duplicate()
	sim.step(DT)
	sim.clear_events()

func _run(sim, secs: float, ctrl := {}) -> void:
	for i in int(secs * 60.0):
		_tick(sim, ctrl)

func _foes(sim) -> Array:
	return sim.blobs.filter(func(b): return b.team == "foe")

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
	lab.tuning.set_value("pointer.layout", 0)                  # the old layout (these tests predate the move-dash brief)
	return lab

func _clean() -> void:
	var d := DirAccess.open(TEST_DIR)
	if d != null:
		for f in d.get_files():
			DirAccess.remove_absolute("%s/%s" % [TEST_DIR, f])
	DirAccess.remove_absolute(TEST_DIR)

# ---------------------------------------------------------------------------------------------------------------------------

func _registry(t) -> void:
	var made := Factory.make("pointer")
	t.eq(made.registry.errors.size(), 0, "pointer: no plug-in fails to load: %s" % str(made.registry.errors))
	t.eq(made.data.errors.size(), 0, "pointer: the data files parse: %s" % str(made.data.errors))
	t.check(made.registry.get_item("styles", "pointer") != null, "pointer: the style is registered")
	for k in ["bite_s", "pick_m", "ground_move", "lunge_len", "lunge_speed", "lunge_dmg", "lunge_cd", "spit_dmg", "spit_cd", "spit_speed", "leap_range", "leap_dmg", "leap_radius", "leap_cd",
			"aim_cursor", "charge_on", "swipe_on", "charge_max_s", "charge_dmg_k", "charge_lunge_len_k", "charge_move_k", "swipe_s", "swipe_dmg", "swipe_cd"]:
		t.check(made.data.tunables.has("pointer." + k), "pointer: tunable %s exists" % k)
		t.check(str(made.data.tunables.get("pointer." + k, {}).get("note", "")).contains("starting value"), "pointer: %s is marked a starting value" % k)
	t.eq([made.tuning.get_i("pointer.aim_cursor"), made.tuning.get_i("pointer.charge_on"), made.tuning.get_i("pointer.swipe_on")], [1, 1, 0], "pointer: cursor aim and charge are on, swipe is off by default")
	t.eq(made.data.experience_order[5], "pointer", "pointer: the experience is the sixth (F12)")
	var m2 := Factory.make("melee", "biter", "ground", 3)
	t.check(Experience.apply(m2.sim, "pointer"), "pointer: the experience applies")
	t.eq(m2.sim.style.id, "pointer", "pointer: the experience sets the style")
	var fl := _foes(m2.sim)
	t.eq(fl.map(func(b): return b.brain_id), ["bruiser", "skirmisher"], "pointer: two foes, a bruiser and a skirmisher")
	t.eq(m2.sim.style.help()[0].substr(0, 60), "Left click: move, or attack the foe you click. Right click: ", "pointer: the first help line")
	t.check("pointer.ground_move" in made.tuning.keys_for("pointer", "", []), "pointer: its numbers are in the [ ] list")

func _foe_click(t) -> void:
	var a := _arena([Vector2(0, 7), Vector2(7, 4)])
	var sim = a.sim
	var f1 = _foes(sim)[0]
	var f2 = _foes(sim)[1]
	_run(sim, 0.5)
	t.eq(sim.player.hits_given, 0, "foe click: nothing happens before a click")
	_tick(sim, {"click": {"pos": f1.pos, "pick": -1}})
	t.eq(sim.player.target, f1.id, "foe click: the foe is the target")
	_run(sim, 6.0)
	t.check(sim.cs(sim.player, f1) < 1.8, "foe click: the blob ran up to it (gap %.2f)" % sim.cs(sim.player, f1))
	t.check(sim.player.hits_given >= 4, "foe click: it bites on its own rhythm (%d hits in 6 s, bite_s 0.8)" % sim.player.hits_given)
	var n0: int = sim.player.hits_given
	_tick(sim, {"click": {"pos": f2.pos, "pick": f2.id}})
	t.eq(sim.player.target, f2.id, "foe click: clicking another foe switches the target")
	_run(sim, 4.0)
	t.check(f2.hp < 1000.0 and sim.player.hits_given > n0, "foe click: the new target is bitten (hp %.0f)" % f2.hp)
	_tick(sim, {"move_to": Vector2(-8, -8)})
	t.eq(sim.player.target, -1, "foe click: a right click drops the target")

func _lunge(t) -> void:
	var a := _arena([Vector2(0, -3.0), Vector2(0, 0.0)])
	var sim = a.sim
	var p = sim.player
	var f1 = _foes(sim)[0]
	var f2 = _foes(sim)[1]
	f1.pos = Vector2(0, -3.0)
	f2.pos = Vector2(0, -0.5)
	_tick(sim, {"click": {"pos": Vector2(0, 10), "pick": -2}})
	_run(sim, 0.6)
	t.check(absf(p.pos.y - (-7.0 + 5.0)) < 0.7 and absf(p.pos.x) < 0.3, "lunge: it goes lunge_len (5 m) along the line to the click (at %s)" % str(p.pos))
	t.check(f1.hp < 1000.0 and f2.hp < 1000.0, "lunge: every foe it crosses is hurt (%.0f, %.0f)" % [f1.hp, f2.hp])
	t.check(absf((1000.0 - f1.hp) - 12.0) < 1.6, "lunge: damage is lunge_dmg 12 (%.1f)" % (1000.0 - f1.hp))
	var y0: float = p.pos.y
	_tick(sim, {"click": {"pos": Vector2(0, -10), "pick": -2}})
	_run(sim, 0.5)
	t.check(absf(p.pos.y - y0) < 0.3, "lunge: a second click inside the cooldown does nothing (moved %.2f)" % absf(p.pos.y - y0))
	_run(sim, 2.5)
	_tick(sim, {"click": {"pos": Vector2(0, -10), "pick": -2}})
	_run(sim, 0.5)
	t.check(p.pos.y < y0 - 3.0, "lunge: after the cooldown it lunges again (y %.1f -> %.1f)" % [y0, p.pos.y])
	# it breaks the auto-bite, the target is kept, and the bite comes back
	var b := _arena([Vector2(0, -5.0)])
	var s2 = b.sim
	var f = _foes(s2)[0]
	s2.player.target = f.id
	_run(s2, 1.5)
	t.check(s2.player.hits_given >= 1, "lunge: the auto-bite runs first")
	_tick(s2, {"click": {"pos": Vector2(8, -7), "pick": -2}})
	t.check(s2.player.move == "", "lunge: it breaks the bite in progress")
	t.eq(s2.player.target, f.id, "lunge: the target is kept")
	var h: int = s2.player.hits_given
	_run(s2, 3.0)
	t.check(s2.player.hits_given > h, "lunge: the blob goes back to biting after it")

func _variants(t) -> void:
	var a := _arena([Vector2(0, 3.0)])
	var sim = a.sim
	var p = sim.player
	var f = _foes(sim)[0]
	sim.tuning.set_value("pointer.ground_move", 1)
	_tick(sim, {"click": {"pos": Vector2(0, 8), "pick": -2}})
	t.check(sim.projs.size() == 1, "spit: a ball is out")
	_run(sim, 1.2)
	t.check(p.pos.distance_to(Vector2(0, -7)) < 0.1, "spit: the blob does not move")
	t.check(absf((1000.0 - f.hp) - 8.0) < 1.0, "spit: it hits for spit_dmg 8 (%.1f)" % (1000.0 - f.hp))
	var b := _arena([Vector2(0, 0)])
	var s2 = b.sim
	s2.tuning.set_value("pointer.ground_move", 1)
	_tick(s2, {"click": {"pos": Vector2(0, -3), "pick": -2}})
	var pr: Dictionary = s2.projs[0]
	t.check(absf(float(pr.left) - 3.05) < 0.1, "spit: the ball stops at the clicked point when it is nearer than the range (left %.1f)" % float(pr.left))
	var c := _arena([Vector2(0.0, 0.5)])
	var s3 = c.sim
	var pp = s3.player
	var ff = _foes(s3)[0]
	s3.tuning.set_value("pointer.ground_move", 2)
	_tick(s3, {"click": {"pos": Vector2(0, 5), "pick": -2}})
	_run(s3, 0.2)
	t.check(pp.lift > 0.2, "leap: the body is raised in the air (lift %.2f)" % pp.lift)
	_run(s3, 0.6)
	t.check(pp.pos.distance_to(Vector2(0, -1)) < 0.3, "leap: it lands at the clicked point, clamped to leap_range 6 m (at %s)" % str(pp.pos))
	t.check(pp.lift == 0.0 and absf((1000.0 - ff.hp) - 14.0) < 1.6, "leap: area damage on landing (%.1f)" % (1000.0 - ff.hp))
	# the live switch
	var lab = _lab("x:pointer")
	t.eq(lab.style.variant(lab.sim), "lunge", "variants: the experience starts with the lunge")
	_key(lab, KEY_F)
	t.eq(lab.style.variant(lab.sim), "spit", "variants: F switches to spit")
	_key(lab, KEY_F)
	t.eq(lab.style.variant(lab.sim), "leap", "variants: F again: leap")
	_key(lab, KEY_F)
	t.eq(lab.style.variant(lab.sim), "lunge", "variants: and back to lunge")
	lab.free()

func _move_and_keys(t) -> void:
	var a := _arena([Vector2(0, 12)])
	var sim = a.sim
	var p = sim.player
	_tick(sim, {"move_to": Vector2(0, 1)})
	_run(sim, 2.5)
	t.check(p.pos.distance_to(Vector2(0, 1)) < 1.0, "right click: the blob runs to the point (at %s)" % str(p.pos))
	var y0: float = p.pos.y
	_run(sim, 0.8)
	t.check(absf(p.pos.y - y0) < 0.5, "right click: it stops there")
	var b := _arena([Vector2(0, 12)])
	var s2 = b.sim
	_tick(s2, {"move_to": Vector2(0, 3)})
	_run(s2, 0.3)
	_run(s2, 1.0, {"move": Vector2(1, 0), "gait": 1})
	var y1: float = s2.player.pos.y
	t.check(s2.player.pos.x > 2.0 and y1 < 1.0, "WASD cancels the run to the point and moves by hand (x %.1f, y %.1f)" % [s2.player.pos.x, y1])
	_run(s2, 1.5)
	t.check(s2.player.pos.y - y1 < 0.8, "WASD: the cancelled run does not resume (y %.1f -> %.1f)" % [y1, s2.player.pos.y])

func _avoid(t) -> void:
	var a := _arena([Vector2(0, -5.0)], "dummy")
	var sim = a.sim
	sim.tuning.set_value("telegraph.windup_s", 0.6)
	sim.rules = [sim.registry.get_item("rules", "telegraph")]
	var f = _foes(sim)[0]
	f.pos = Vector2(0, -5.2)
	f.yaw = PI
	f.pos = Vector2(0, -5.0)
	sim.player.pos = Vector2(0, -6.4)
	sim.player.target = -1
	sim.start_move(f, "bite")
	t.check(f.mv.windup_s >= 0.55, "avoid: the foe's bite winds up long enough to read (%.2f)" % f.mv.windup_s)
	_run(sim, 0.2)
	_tick(sim, {"click": {"pos": Vector2(-8, -6.4), "pick": -2}})
	_run(sim, 1.5)
	t.check(sim.stats.avoidable >= 1 and sim.stats.avoided >= 1, "avoid: a lunge that leaves the wind-up arc is an avoided hit on the card (avoidable %d, avoided %d)" % [sim.stats.avoidable, sim.stats.avoided])
	t.eq(sim.player.hits_taken, 0, "avoid: and no hit landed")

func _charge(t) -> void:
	var a := _arena([Vector2(0, -3.5)])
	var sim = a.sim
	sim.tuning.set_value("pointer.charge_on", 1)
	var p = sim.player
	var f = _foes(sim)[0]
	_tick(sim, {"lmb_down": {"pos": f.pos, "pick": f.id}})
	_run(sim, 0.7, {"lmb": true})
	t.eq(p.hits_given, 0, "charge: no bite while the button is held on a foe")
	_tick(sim, {"lmb_up": {"pos": f.pos, "pick": f.id}})
	var seen := false
	var dmg := 0.0
	for i in 120:
		_tick(sim)
		if p.move == "bite" and p.mv.get("heavy", 0.0) > 0.0:
			seen = true
			dmg = p.mv.damage
			break
	var base: float = sim.tuning.move("bite").damage
	t.check(seen and absf(dmg - base * 2.0) < base * 0.15, "charge: a full charge makes a heavy bite with about x2 damage (%.1f vs bite %.1f)" % [dmg, base])
	t.check(absf(float(p.mv.rec_s) - sim.tuning.move("bite").recovery * 0.1 * 1.8) < 0.08, "charge: and a longer recovery (%.2f s)" % float(p.mv.rec_s))
	# a tap is the normal bite
	var b := _arena([Vector2(0, -3.5)])
	var s2 = b.sim
	s2.tuning.set_value("pointer.charge_on", 1)
	var f2 = _foes(s2)[0]
	_tick(s2, {"lmb_down": {"pos": f2.pos, "pick": f2.id}})
	_run(s2, 0.05)
	_tick(s2, {"lmb_up": {"pos": f2.pos, "pick": f2.id}})
	var heavy := 0.0
	for i in 120:
		_tick(s2)
		if s2.player.move == "bite":
			heavy = float(s2.player.mv.get("heavy", 0.0))
			break
	t.eq(heavy, 0.0, "charge: a tap is the normal bite")
	# ground: a held click is a longer, stronger lunge, and slows the blob
	var c := _arena([Vector2(0, 20)])
	var s3 = c.sim
	s3.tuning.set_value("pointer.charge_on", 1)
	var q = s3.player
	_tick(s3, {"lmb_down": {"pos": Vector2(0, 10), "pick": -2}})
	var y0: float = q.pos.y
	_run(s3, 1.2, {"move": Vector2(0, 1), "gait": 1})
	var slow_d: float = q.pos.y - y0
	var d := _arena([Vector2(0, 20)])
	_run(d.sim, 1.2, {"move": Vector2(0, 1), "gait": 1})
	var free_d: float = d.sim.player.pos.y - (-7.0)
	t.check(slow_d < free_d * 0.8, "charge: the blob is slower while charging (%.2f m vs %.2f m in 1.2 s)" % [slow_d, free_d])
	var y1: float = q.pos.y
	_tick(s3, {"lmb_up": {"pos": Vector2(0, 15), "pick": -2}})
	_run(s3, 0.8)
	t.check(absf((q.pos.y - y1) - 8.0) < 0.8, "charge: a full charge lunges 5 m x 1.6 = 8 m (%.2f m)" % (q.pos.y - y1))
	# the charge does not stop a foe from hitting you
	var e := _arena([Vector2(0, -5.6)], "dummy")
	var s4 = e.sim
	s4.tuning.set_value("pointer.charge_on", 1)
	var f4 = _foes(s4)[0]
	f4.yaw = PI
	_tick(s4, {"lmb_down": {"pos": Vector2(0, 5), "pick": -2}})
	s4.start_move(f4, "bite")
	_run(s4, 0.5, {})
	t.check(s4.player.hits_taken >= 1, "charge: you can be hit while charging")

func _swipe(t) -> void:
	var a := _arena([Vector2(-1.5, -4.0), Vector2(1.5, -4.0), Vector2(0, 8)])
	var sim = a.sim
	sim.tuning.set_value("pointer.swipe_on", 1)
	var fl := _foes(sim)
	var path := [Vector2(-3, -4), Vector2(0, -4), Vector2(3, -4)]
	_tick(sim, {"lmb_down": {"pos": path[0], "pick": -2}})
	_tick(sim, {"cursor": path[1]})
	_tick(sim, {"cursor": path[2]})
	_tick(sim, {"lmb_up": {"pos": path[2], "pick": -2}})
	t.check(absf((1000.0 - fl[0].hp) - 6.0) < 1.0 and absf((1000.0 - fl[1].hp) - 6.0) < 1.0, "swipe: a stroke across two foes hits both for swipe_dmg 6 (%.1f, %.1f)" % [1000.0 - fl[0].hp, 1000.0 - fl[1].hp])
	t.check(fl[2].hp == 1000.0, "swipe: a foe the stroke did not cross is not hit")
	t.check(sim.player.pos.distance_to(Vector2(0, -7)) < 0.2, "swipe: the blob does not travel (a swipe is not a lunge)")
	var hp0: float = fl[0].hp
	_run(sim, 0.4)
	_tick(sim, {"lmb_down": {"pos": path[0], "pick": -2}})
	_tick(sim, {"lmb_up": {"pos": path[2], "pick": -2}})
	t.check(fl[0].hp == hp0, "swipe: it has a cooldown")
	# no foe crossed: a ground click
	var b := _arena([Vector2(0, 15)])
	var s2 = b.sim
	s2.tuning.set_value("pointer.swipe_on", 1)
	_tick(s2, {"lmb_down": {"pos": Vector2(2, -4), "pick": -2}})
	_run(s2, 0.1)
	_tick(s2, {"lmb_up": {"pos": Vector2(2, -4), "pick": -2}})
	_run(s2, 0.5)
	t.check(s2.player.pos.x > 0.5, "swipe: a press and release that crosses no foe stays a ground click (lunged to x %.1f)" % s2.player.pos.x)
	# too slow: a ground click (the blob lunges, nobody is swiped for 6)
	var c := _arena([Vector2(-3.0, -4.0)])
	var s3 = c.sim
	s3.tuning.set_value("pointer.swipe_on", 1)
	_tick(s3, {"lmb_down": {"pos": Vector2(-4.5, -4), "pick": -2}})
	_run(s3, 0.5, {"cursor": Vector2(-3, -4)})
	_tick(s3, {"lmb_up": {"pos": Vector2(-1.5, -4), "pick": -2}})
	_run(s3, 0.5)
	var loss: float = 1000.0 - _foes(s3)[0].hp
	t.check(s3.player.pos.distance_to(Vector2(0, -7)) > 2.0 and absf(loss - 6.0) > 1.0, "swipe: a slow stroke (over swipe_s) is not a swipe: it lunged (moved %.1f m, foe lost %.0f)" % [s3.player.pos.distance_to(Vector2(0, -7)), loss])
	# off: the same stroke is a ground click
	var d := _arena([Vector2(-1.5, -4.0), Vector2(1.5, -4.0)])
	var s4 = d.sim
	_tick(s4, {"lmb_down": {"pos": path[0], "pick": -2}})
	_tick(s4, {"lmb_up": {"pos": path[2], "pick": -2}})
	_run(s4, 0.5)
	var l0: float = 1000.0 - _foes(s4)[0].hp
	var l1: float = 1000.0 - _foes(s4)[1].hp
	t.check(s4.player.pos.distance_to(Vector2(0, -7)) > 2.0 and not (absf(l0 - 6.0) < 1.0 and absf(l1 - 6.0) < 1.0), "swipe: with the switch off the stroke is a ground click (lunged %.1f m, foes lost %.0f and %.0f)" % [s4.player.pos.distance_to(Vector2(0, -7)), l0, l1])

func _cursor(t) -> void:
	var a := _arena([Vector2(0, 14)])
	var sim = a.sim
	sim.tuning.set_value("pointer.aim_cursor", 1)
	var p = sim.player
	_run(sim, 1.2, {"cursor": Vector2(-8, -7)})
	t.check(absf(Shapes.angle_diff(p.yaw, Shapes.yaw_of(Vector2(-1, 0)))) < 0.2, "cursor: with no target the blob faces the cursor (yaw %.2f)" % p.yaw)
	var f = _foes(sim)[0]
	p.target = f.id
	_run(sim, 0.3, {"cursor": Vector2(-8, -7), "move": Vector2.ZERO})
	t.check(absf(Shapes.angle_diff(p.yaw, Shapes.yaw_of((f.pos - p.pos).normalized()))) < 0.3, "cursor: with a target it faces the target")
	var b := _arena([Vector2(0, 14)])
	var s2 = b.sim
	s2.tuning.set_value("pointer.aim_cursor", 0)
	_run(s2, 1.0, {"cursor": Vector2(-8, -7)})
	t.check(absf(Shapes.angle_diff(s2.player.yaw, Shapes.yaw_of(Vector2(-1, 0)))) > 0.5, "cursor: switched off, it does not turn to the cursor")

func _picking(t) -> void:
	var a := _arena([Vector2(0, 0)])
	var sim = a.sim
	var f = _foes(sim)[0]
	var o := Vector3(0, 8, -10)
	var n := (Vector3(0, 0.9, 0) - o).normalized()                 # a ray through the foe's body
	t.eq(LabScript.ray_pick(sim, o, n), f.id, "picking: a ray through the foe's body picks it")
	var n2 := (Vector3(8, 0, 0) - o).normalized()
	t.eq(LabScript.ray_pick(sim, o, n2), -1, "picking: a ray at empty ground picks nothing")
	# the ground behind a tall body is not the body: a ray through the head reaches the ground far behind the foe
	var n3 := (Vector3(0, 1.7, 0) - o).normalized()
	t.eq(LabScript.ray_pick(sim, o, n3), f.id, "picking: a ray through the head picks it too (the ground point is behind the foe)")

func _marks_and_card(t) -> void:
	var a := _arena([Vector2(0, 0)])
	var sim = a.sim
	sim.tuning.set_value("pointer.ground_move", 2)
	sim.tuning.set_value("pointer.swipe_on", 1)
	sim.tuning.set_value("pointer.charge_on", 0)
	sim.player.hp = 0.1
	sim.exp_id = "pointer"
	sim.reset_fight()
	sim._die(sim.player, 2)
	sim.step(DT)
	var c: Dictionary = sim.last_card
	t.eq([c.get("style"), c.get("ground_move"), c.get("aim_cursor"), c.get("charge"), c.get("swipe")], ["pointer", "leap", 0, 0, 1], "card: style, ground_move and the three switches are recorded")
	var lab = _lab("x:pointer")
	var ctx: Dictionary = lab.combo_ctx()
	t.eq([ctx.get("style"), ctx.get("ground_move"), ctx.get("swipe")], ["pointer", "lunge", 0], "marks: style pointer and ground_move are recorded")
	_key(lab, KEY_7)
	_key(lab, KEY_8)
	_key(lab, KEY_9)
	t.eq([lab.tuning.get_i("pointer.aim_cursor"), lab.tuning.get_i("pointer.charge_on"), lab.tuning.get_i("pointer.swipe_on")], [0, 0, 1], "keys: 7 8 9 flip cursor aim, charge and swipe")
	var m := Factory.make("melee")
	t.check(not m.sim.style.card_extra(m.sim).has("ground_move"), "card: other styles add no pointer fields")
	lab.free()

func _bots(t) -> void:
	Bots.tune = {"pointer.layout": 0}
	var mash_taken := 0.0
	var careful_taken := 0.0
	var wins_m := 0
	var wins_c := 0
	var idle_won := 0
	for s in 4:
		var m := Bots.run("pointer", "mash", 1000 + s)
		var c := Bots.run("pointer", "careful", 1000 + s)
		var i := Bots.run("pointer", "idle", 1000 + s)
		mash_taken += float(m.dmg_taken)
		careful_taken += float(c.dmg_taken)
		wins_m += 1 if m.won else 0
		wins_c += 1 if c.won else 0
		idle_won += 1 if i.won else 0
		t.eq(m.style, "pointer", "bots: the pointer card carries the style")
		t.check(float(i.dmg_given) == 0.0, "bots: idle never hurts a foe (given %.1f)" % float(i.dmg_given))
		t.check(not i.timeout or not i.won, "bots: idle does not win")
	t.check(wins_m >= 3, "bots: pointer_mash (clicks the foe only) wins most fights (%d of 4)" % wins_m)
	t.check(wins_c >= 3, "bots: pointer_careful wins most fights (%d of 4)" % wins_c)
	t.check(careful_taken < mash_taken, "bots: pointer_careful takes less damage than pointer_mash (%.0f vs %.0f over 4 seeds)" % [careful_taken, mash_taken])
	t.eq(idle_won, 0, "bots: idle never wins")
	Bots.tune = {}

func _idle_guard(t) -> void:
	_clean()
	var lab = _lab("x:pointer")
	var path: String = lab.marks.fights_path()
	t.check(not FileAccess.file_exists(path), "idle guard: starts with no fights file")
	lab.sim.tuning.set_value("global.auto_reset_s", 1)
	var f0: int = lab.sim.fight.count
	lab.sim._die(lab.sim.player, 2)                                # a fight nobody played ends
	for i in 5:
		lab._physics_process(DT)
	t.check(not FileAccess.file_exists(path), "idle guard: a fight with no player input writes no card")
	t.check(lab.card_shown, "idle guard: but the result card is shown")
	for i in 90:
		lab._physics_process(DT)
	t.eq(lab.sim.fight.count, f0 + 1, "idle guard: the first idle fight restarts by itself once")
	lab.sim._die(lab.sim.player, 2)
	for i in 200:
		lab._physics_process(DT)
	t.eq(lab.sim.fight.count, f0 + 1, "idle guard: the second idle fight in a row waits (no auto restart)")
	t.check(not FileAccess.file_exists(path), "idle guard: still no card written")
	_key(lab, KEY_G)                                               # a key: input (it also marks the combination)
	for i in 90:
		lab._physics_process(DT)
	t.eq(lab.sim.fight.count, f0 + 2, "idle guard: any key and the lab restarts again")
	lab.sim._die(lab.sim.player, 2)
	lab.note_input()                                               # the player played this one
	for i in 5:
		lab._physics_process(DT)
	t.check(FileAccess.file_exists(path), "idle guard: a fight with input is written")
	if FileAccess.file_exists(path):
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).strip_edges().split("\n")
		t.eq(lines.size(), 1, "idle guard: exactly one card in fights.jsonl")
		var rec = JSON.parse_string(lines[0])
		t.eq(str(rec.get("style", "")) + "/" + str(rec.get("ground_move", "")), "pointer/lunge", "idle guard: the saved card says pointer and lunge")
	# R is not input
	var lab2 = _lab("x:pointer")
	_key(lab2, KEY_R)
	t.check(lab2.input_fight != int(lab2.sim.fight.count), "idle guard: R (a restart) is not player input")
	lab.free()
	lab2.free()
	_clean()

func _lab_mouse(t) -> void:
	var lab = _lab("x:pointer")
	var vp: Vector2 = lab.get_viewport().get_visible_rect().size
	var ev := InputEventMouseButton.new()
	ev.position = vp * 0.5
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	lab._input(ev)
	t.check(lab.edges.has("lmb_down") and lab.edges.lmb_down.pos is Vector2, "mouse: a left press makes an lmb_down edge with a ground point")
	ev = ev.duplicate()
	ev.pressed = false
	lab._input(ev)
	t.check(lab.edges.has("lmb_up"), "mouse: the release makes an lmb_up edge")
	lab.edges.clear()
	var r := InputEventMouseButton.new()
	r.position = vp * 0.5
	r.button_index = MOUSE_BUTTON_RIGHT
	r.pressed = true
	lab._input(r)
	t.check(lab.edges.has("move_to") and lab._orbit_btn == 0, "mouse: a right click is move_to, not a camera drag")
	var mid := InputEventMouseButton.new()
	mid.position = vp * 0.5
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.pressed = true
	lab._input(mid)
	t.check(lab._orbit_btn == 2, "mouse: the middle button drags the camera")
	lab.free()
