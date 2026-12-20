extends RefCounted
## Blob lab, the move-dash brief (LAB-4): the new mouse layout of the pointer style (left click moves or attacks the foe clicked, right click dashes, hold right charges),
## the escape rules (two dash charges, the invulnerable start, the chase give-up, no body trap, no slow on hit) and the friends that fight.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_move_dash

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_move_dash"

func run(t) -> void:
	_layout_tunables(t)
	_left_moves(t)
	_left_foe(t)
	_target_kept(t)
	_hold_follows(t)
	_right_dash(t)
	_right_charge(t)
	_mouse_and_key(t)
	_charges(t)
	_invuln(t)
	_opening(t)
	_giveup(t)
	_no_trap(t)
	_no_slow(t)
	_escape_speed(t)
	_escapes_card(t)
	_runner(t)
	_layout0_replays(t)
	_friend_focus(t)
	_friend_tie(t)
	_friend_weak(t)
	_friend_card(t)

## A lab-free fight, layout 1: your blob at (0, -7), foes of the dummy brain (they stand still, 1000 hp) at the given spots.
func _arena(foes: Array, brain := "dummy", seed_value := 5) -> Dictionary:
	var made := Factory.make("pointer", "biter", "ground", seed_value, "bite_only", brain, foes.size())
	var sim = made.sim
	sim.auto_reset = false
	sim.tuning.set_value("global.hit_pause_ms", 0)
	sim.tuning.set_value("global.pushback_m", 0)
	sim.tuning.set_value("global.stamina_on", 0)
	sim.tuning.set_value("pointer.aim_cursor", 0)
	sim.tuning.set_value("pointer.charge_on", 0)
	sim.tuning.set_value("pointer.swipe_on", 0)
	var fl: Array = _foes(sim)
	for i in foes.size():
		fl[i].pos = foes[i]
		fl[i].hp = 1000.0
		fl[i].hp_max = 1000.0
	sim.player.pos = Vector2(0, -7)
	return made

func _foes(sim) -> Array:
	return sim.blobs.filter(func(b): return b.team == "foe")

func _tick(sim, ctrl := {}) -> void:
	sim.player_ctrl = ctrl.duplicate()
	sim.step(DT)
	sim.clear_events()

func _run(sim, secs: float, ctrl := {}) -> void:
	for i in int(secs * 60.0):
		_tick(sim, ctrl)

func _key(lab, code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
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

# ---------------------------------------------------------------------------------------------------------------------------

func _layout_tunables(t) -> void:
	var made := Factory.make("pointer")
	t.eq(made.tuning.get_i("pointer.layout"), 1, "layout: the new layout is the default")
	for k in ["layout", "resume_bite", "dash_charges", "dash_refill_s", "dash_invuln_s", "escape_k", "escape_reach_m", "escape_s", "giveup_chase_s", "giveup_s", "giveup_ring_m", "soft_push", "hit_slow"]:
		t.check(made.data.tunables.has("pointer." + k), "layout: tunable %s exists" % k)
		t.check(str(made.data.tunables.get("pointer." + k, {}).get("note", "")).contains("starting value"), "layout: %s is marked a starting value" % k)
	t.eq([made.tuning.get_i("pointer.dash_charges"), made.tuning.get_f("pointer.dash_refill_s"), made.tuning.get_f("pointer.dash_invuln_s"), made.tuning.get_f("pointer.escape_k")], [2, 1.6, 0.15, 1.1], "layout: brief numbers (2 charges, 1.6 s, 0.15 s, +10 %)")
	t.eq(made.tuning.get_f("pointer.giveup_chase_s"), 4.0, "layout: the chase give-up is 4 s")
	t.eq(made.tuning.get_f("pointer.giveup_s"), 2.0, "layout: and it lasts 2 s")
	t.eq(made.sim.style.card_extra(made.sim).layout, 1, "layout: the card records layout 1")
	made.tuning.set_value("pointer.layout", 0)
	t.eq(made.sim.style.card_extra(made.sim).layout, 0, "layout: the card records layout 0")
	var m := Factory.make("melee")
	t.check(not m.sim.style.card_extra(m.sim).has("layout"), "layout: other styles add no layout field")

func _left_moves(t) -> void:
	var a := _arena([Vector2(0, 9)])
	var sim = a.sim
	var f = _foes(sim)[0]
	var p = sim.player
	_tick(sim, {"click": {"pos": Vector2(4, -7), "pick": -2}})
	t.check(p.target == -1 and sim.player.rs.pt.dest != null, "left ground: a click sets a move point, not an attack")
	_run(sim, 2.5)
	t.check(p.pos.distance_to(Vector2(4, -7)) < 0.7, "left ground: the blob walks to the point (at %s)" % str(p.pos))
	t.eq(f.hp, 1000.0, "left ground: no damage to anyone")
	t.check(sim.player.rs.pt.act == null and p.move == "", "left ground: no attack started")
	t.eq(int(sim.player.rs.pt.dash_used), 0, "left ground: no dash used")
	t.check(sim.player.rs.pt.dest == null, "left ground: the point is dropped on arrival")

func _left_foe(t) -> void:
	var a := _arena([Vector2(0, -3.5)])
	var sim = a.sim
	var f = _foes(sim)[0]
	_tick(sim, {"click": {"pos": f.pos, "pick": f.id}})
	t.eq(sim.player.target, f.id, "left foe: the click targets it")
	_run(sim, 3.0)
	t.check(f.hp < 1000.0, "left foe: and the blob bites it (hp %.0f)" % f.hp)

func _target_kept(t) -> void:
	var a := _arena([Vector2(0, -3.5)])
	var sim = a.sim
	var f = _foes(sim)[0]
	_tick(sim, {"click": {"pos": f.pos, "pick": f.id}})
	_run(sim, 1.5)
	t.check(f.hp < 1000.0, "target kept: it bites at first (%.0f)" % f.hp)
	_tick(sim, {"click": {"pos": Vector2(8, -7), "pick": -2}})
	t.eq(sim.player.target, f.id, "target kept: moving keeps the target (the ring stays)")
	_run(sim, 0.6)                                            # a bite that had started before the click still lands
	var hits0: int = sim.player.hits_given                    # (the bite makes the foe bleed, so count hits, not health)
	_run(sim, 0.5)
	t.eq(sim.player.hits_given, hits0, "target kept: no new bite while it moves")
	var hp0: float = f.hp
	# resume_bite 1: it comes to rest within reach -> it bites again, without the foe being clicked
	f.pos = Vector2(8, -5.6)
	_run(sim, 4.0)
	t.check(sim.player.hits_given > hits0, "target kept: at rest within reach the bites resume (resume_bite 1)")
	# resume_bite 0: only a new click on the foe resumes them
	var b := _arena([Vector2(0, -3.5)])
	var s2 = b.sim
	s2.tuning.set_value("pointer.resume_bite", 0)
	var f2 = _foes(s2)[0]
	_tick(s2, {"click": {"pos": f2.pos, "pick": f2.id}})
	_run(s2, 1.0)
	_tick(s2, {"click": {"pos": Vector2(2, -3.5), "pick": -2}})
	_run(s2, 1.5)
	var h1: int = s2.player.hits_given
	_run(s2, 3.0)
	t.eq(s2.player.hits_given, h1, "resume_bite 0: standing in reach after a move does not bite")
	_tick(s2, {"click": {"pos": f2.pos, "pick": f2.id}})
	_run(s2, 3.0)
	t.check(s2.player.hits_given > h1, "resume_bite 0: clicking the foe again does")

func _hold_follows(t) -> void:
	var a := _arena([Vector2(0, 12)])
	var sim = a.sim
	var p = sim.player
	_tick(sim, {"lmb_down": {"pos": Vector2(5, -7), "pick": -2}, "cursor": Vector2(5, -7)})
	_run(sim, 0.5, {"cursor": Vector2(6, -7)})
	_run(sim, 1.0, {"cursor": Vector2(6, -2)})
	t.check(p.pos.y > -6.0, "hold: while the left button is held the blob follows the cursor (y %.1f)" % p.pos.y)
	_tick(sim, {"lmb_up": {"pos": Vector2(6, -2)}, "cursor": Vector2(6, -2)})
	_run(sim, 0.3, {"cursor": Vector2(-8, 3)})
	var after: Vector2 = p.pos
	_run(sim, 0.3, {"cursor": Vector2(-8, 3)})
	t.check(not (p.pos.x < after.x - 1.5), "hold: after the release it no longer follows the cursor")

func _right_dash(t) -> void:
	var a := _arena([Vector2(0, -3.0)])
	var sim = a.sim
	var f = _foes(sim)[0]
	var p = sim.player
	_tick(sim, {"rclick": {"pos": Vector2(0, 5)}})
	_run(sim, 0.5)
	t.check(is_equal_approx(p.pos.y, -2.0) or absf(p.pos.y - (-7.0 + 5.0)) < 0.2, "right click: dashes lunge_len (5 m) along the line (y %.2f)" % p.pos.y)
	t.check(absf(f.hp - (1000.0 - 12.0)) < 2.0, "right click: it hurts what it crosses for lunge_dmg 12 (%.1f)" % (1000.0 - f.hp))
	t.eq(int(sim.player.rs.pt.dash_used), 1, "right click: counted as a dash")
	t.eq(int(sim.player.rs.pt.charges), 1, "right click: one of two charges is spent")
	# a left click on the ground right after is a move, not a dash
	var used := int(sim.player.rs.pt.dash_used)
	_tick(sim, {"click": {"pos": Vector2(3, 0), "pick": -2}})
	t.eq(int(sim.player.rs.pt.dash_used), used, "right click: the left click never dashes")

func _right_charge(t) -> void:
	var a := _arena([Vector2(8, 8)])
	a.sim.tuning.set_value("pointer.charge_on", 1)
	var sim = a.sim
	var p = sim.player
	_tick(sim, {"rmb_down": {"pos": Vector2(0, 10)}, "cursor": Vector2(0, 10)})
	_run(sim, 0.7, {"cursor": Vector2(0, 10)})
	t.check(sim.player.rs.pt.rpress != null, "hold right: the press waits (the ring grows)")
	t.eq(int(sim.player.rs.pt.dash_used), 0, "hold right: nothing happens until the release")
	_tick(sim, {"rmb_up": {"pos": Vector2(0, 10)}, "cursor": Vector2(0, 10)})
	var y0: float = p.pos.y
	_run(sim, 0.6)
	t.check(p.pos.y - y0 > 7.0, "hold right: a full charge dashes 5 m x 1.6 = 8 m (%.1f m)" % (p.pos.y - y0))
	# a tap is the normal dash
	var b := _arena([Vector2(8, 8)])
	b.sim.tuning.set_value("pointer.charge_on", 1)
	_tick(b.sim, {"rmb_down": {"pos": Vector2(0, 10)}})
	_run(b.sim, 0.05, {})
	_tick(b.sim, {"rmb_up": {"pos": Vector2(0, 10)}})
	var y1: float = b.sim.player.pos.y
	_run(b.sim, 0.6)
	t.check(absf((b.sim.player.pos.y - y1) - 5.0) < 0.6, "hold right: a tap is the normal 5 m dash (%.1f m)" % (b.sim.player.pos.y - y1))

func _mouse_and_key(t) -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var lab = _lab("x:pointer")
	t.eq(lab.tuning.get_i("pointer.layout"), 1, "keys: the lab starts on layout 1")
	var vp: Vector2 = lab.get_viewport().get_visible_rect().size
	var r := InputEventMouseButton.new()
	r.position = vp * 0.5
	r.button_index = MOUSE_BUTTON_RIGHT
	r.pressed = true
	lab._input(r)
	t.check(lab.edges.has("rmb_down") and not lab.edges.has("move_to") and lab._orbit_btn == 0, "mouse: layout 1 right press = rmb_down (no move_to, no camera drag)")
	r = r.duplicate()
	r.pressed = false
	lab._input(r)
	t.check(lab.edges.has("rmb_up"), "mouse: the right release = rmb_up")
	lab.edges.clear()
	_key(lab, KEY_L)
	t.eq(lab.tuning.get_i("pointer.layout"), 0, "keys: L switches to the old layout")
	var r2 := InputEventMouseButton.new()
	r2.position = vp * 0.5
	r2.button_index = MOUSE_BUTTON_RIGHT
	r2.pressed = true
	lab._input(r2)
	t.check(lab.edges.has("move_to") and not lab.edges.has("rmb_down"), "mouse: layout 0 right click is move_to again")
	_key(lab, KEY_L)
	t.eq(lab.tuning.get_i("pointer.layout"), 1, "keys: L switches back")
	var mid := InputEventMouseButton.new()
	mid.position = vp * 0.5
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.pressed = true
	lab._input(mid)
	t.check(lab._orbit_btn == 2, "mouse: the middle button drags the camera")
	t.check(lab.style.help()[0].begins_with("Left click: move, or attack the foe you click. Right click: dash"), "help: the first line")
	lab.free()
	var d := DirAccess.open(TEST_DIR)
	if d != null:
		for f in d.get_files():
			DirAccess.remove_absolute("%s/%s" % [TEST_DIR, f])
	DirAccess.remove_absolute(TEST_DIR)

# ---- part 2: escaping is easy ---------------------------------------------------------------------------------------------

func _charges(t) -> void:
	var a := _arena([Vector2(15, 15)])
	var sim = a.sim
	var st = null
	_tick(sim, {"rclick": {"pos": Vector2(0, 10)}})
	st = sim.player.rs.pt
	t.eq(int(st.charges), 1, "charges: the first dash leaves one")
	_run(sim, 0.4)
	_tick(sim, {"rclick": {"pos": Vector2(0, 10)}})
	t.eq(int(st.charges), 0, "charges: the second dash leaves none")
	_run(sim, 0.4)
	var used := int(st.dash_used)
	_tick(sim, {"rclick": {"pos": Vector2(0, 10)}})
	t.eq(int(st.dash_used), used, "charges: a third dash with none left does nothing")
	_run(sim, 0.7)
	t.eq(int(st.charges), 0, "charges: still none before the first refill (1.6 s)")
	_run(sim, 0.5)
	t.eq(int(st.charges), 1, "charges: one comes back after 1.6 s")
	_run(sim, 1.0)
	t.eq(int(st.charges), 1, "charges: they come back one at a time (the second is not there yet)")
	_run(sim, 0.9)
	t.eq(int(st.charges), 2, "charges: the second comes back 1.6 s after the first")
	_run(sim, 3.0)
	t.eq(int(st.charges), 2, "charges: never more than the maximum")

func _invuln(t) -> void:
	var a := _arena([Vector2(0, -4.0)])
	var sim = a.sim
	var f = _foes(sim)[0]
	var p = sim.player
	var mv: Dictionary = sim._snapshot(sim.tuning.move("bite"))
	_tick(sim, {"rclick": {"pos": Vector2(8, -7)}})
	var hp0: float = p.hp
	var r1: Dictionary = sim.resolve_hit(f, p, mv, 1.0, false)
	t.eq(r1.effect, "invulnerable", "invulnerable start: a hit in the first 0.15 s of a dash is swallowed")
	t.eq(p.hp, hp0, "invulnerable start: no damage")
	_run(sim, 0.25)
	var r2: Dictionary = sim.resolve_hit(f, p, mv, 1.0, false)
	t.check(bool(r2.hit) and p.hp < hp0, "invulnerable start: after 0.15 s the blob can be hit again")
	var b := _arena([Vector2(0, -4.0)])
	b.sim.tuning.set_value("pointer.dash_invuln_s", 0.0)
	_tick(b.sim, {"rclick": {"pos": Vector2(8, -7)}})
	var r3: Dictionary = b.sim.resolve_hit(_foes(b.sim)[0], b.sim.player, mv, 1.0, false)
	t.check(bool(r3.hit), "invulnerable start: 0 turns it off")

## A foe winds up on you, you dash out sideways: it is an opening (impact on), also when the dash's start swallowed the hit.
func _opening(t) -> void:
	var a := _arena([Vector2(0, -5.2)])
	var sim = a.sim
	sim.tuning.set_value("impact.on", 1)
	var f = _foes(sim)[0]
	f.yaw = PI                                              # faces the player (south)
	sim.start_move(f, "bite")
	_run(sim, 0.18)
	t.check(f.move == "bite" and f.phase == 1, "opening: the foe is winding up on the player")
	_tick(sim, {"rclick": {"pos": Vector2(6, -7)}})
	_run(sim, 1.6)
	t.eq(sim.impact.n_openings, 1, "opening: a dash out of a wind-up that ends outside the wedge opens the foe")
	t.check(sim.player.hp >= sim.player.hp_max - 0.01, "opening: and no hit landed")

func _giveup(t) -> void:
	var a := _arena([Vector2(0, 17)], "bruiser")
	var sim = a.sim
	sim.tuning.set_value("pointer.giveup_chase_s", 4.0)
	var f = _foes(sim)[0]
	var gave := -1.0
	var back := -1.0
	for i in int(12.0 * 60.0):
		f.slow = 100.0                                      # half speed: a chase of more than 4 s over 24 m
		_tick(sim)
		if gave < 0.0 and sim.time < 1e9 and float(f.brain_mem.get("giveup_until", 0.0)) > 0.0:
			gave = sim.time
		if gave >= 0.0 and back < 0.0 and sim.time >= float(f.brain_mem.giveup_until):
			back = sim.time
		if gave >= 0.0 and sim.time < float(f.brain_mem.giveup_until):
			t.check(f.move == "", "give-up: it does not attack while it circles")
	t.check(gave > 3.5 and gave < 4.6, "give-up: after about 4 s of chase (at %.2f s)" % gave)
	t.check(back > 0.0 and absf((back - gave) - 2.0) < 0.1, "give-up: it lasts 2 s (%.2f s)" % (back - gave))
	var b := _arena([Vector2(0, 17)], "bruiser")
	b.sim.tuning.set_value("pointer.giveup_chase_s", 0.0)
	var f2 = _foes(b.sim)[0]
	for i in int(6.0 * 60.0):
		f2.slow = 100.0
		_tick(b.sim)
	t.check(float(f2.brain_mem.get("giveup_until", 0.0)) == 0.0, "give-up: 0 turns it off")
	var c := _arena([Vector2(0, 17)], "bruiser")
	c.sim.tuning.set_value("pointer.layout", 0)
	var f3 = _foes(c.sim)[0]
	for i in int(6.0 * 60.0):
		f3.slow = 100.0
		_tick(c.sim)
	t.check(float(f3.brain_mem.get("giveup_until", 0.0)) == 0.0, "give-up: layout 0 has none")

func _ring(sim, n: int, rad: float) -> void:
	var fl := _foes(sim)
	for i in fl.size():
		var ang := TAU * float(i) / float(n)
		fl[i].pos = sim.player.pos + Vector2(sin(ang), cos(ang)) * rad

func _no_trap(t) -> void:
	var ys := []
	for soft in [0.1, 1.0]:
		var a := _arena([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		var sim = a.sim
		sim.tuning.set_value("pointer.soft_push", soft)
		sim.player.pos = Vector2(0, 0)
		_ring(sim, 6, 1.25)
		_tick(sim, {"click": {"pos": Vector2(0, 14), "pick": -2}})
		_run(sim, 3.0)
		ys.append(sim.player.pos.y)
	t.check(ys[0] > 6.0, "no body trap: a ring of six does not pin a moving blob (y %.1f)" % ys[0])
	t.check(ys[0] > ys[1] + 0.5, "no body trap: the soft push gets it further than the old half-and-half push (%.1f vs %.1f m)" % [ys[0], ys[1]])

func _no_slow(t) -> void:
	var a := _arena([Vector2(0, 5)])
	var sim = a.sim
	var mv: Dictionary = sim._snapshot(sim.tuning.move("bite"))
	mv["status"] = "slow"
	mv["status_ticks"] = 30
	sim.resolve_hit(_foes(sim)[0], sim.player, mv, 1.0, false)
	t.eq(sim.player.slow, 0.0, "no slow: a hit with a slow status does not slow you (layout 1)")
	sim.tuning.set_value("pointer.hit_slow", 1)
	sim.resolve_hit(_foes(sim)[0], sim.player, mv, 1.0, false)
	t.check(sim.player.slow > 0.0, "no slow: hit_slow 1 brings it back")
	var b := _arena([Vector2(0, 5)])
	b.sim.tuning.set_value("pointer.layout", 0)
	b.sim.resolve_hit(_foes(b.sim)[0], b.sim.player, mv, 1.0, false)
	t.check(b.sim.player.slow > 0.0, "no slow: layout 0 is as before")
	# a hit does not root or stun either: a bite on a walking blob leaves it walking
	var c := _arena([Vector2(0, -5.5)])
	var f = _foes(c.sim)[0]
	_tick(c.sim, {"click": {"pos": Vector2(0, -12), "pick": -2}})
	c.sim.resolve_hit(f, c.sim.player, c.sim._snapshot(c.sim.tuning.move("bite")), 1.0, false)
	t.check(c.sim.player.controllable(), "no slow: a hit does not stagger or stun the blob")

func _escape_speed(t) -> void:
	var a := _arena([Vector2(15, 0)])
	var sim = a.sim
	sim.player.pos = Vector2(-10, -18)
	_tick(sim, {"click": {"pos": Vector2(-10, 18), "pick": -2}})
	var sp := 0.0
	for i in 240:
		_tick(sim)
		sp = maxf(sp, sim.player.vel.length())
	t.check(absf(sp - 9.9) < 0.3, "escape speed: out of every foe's reach the click-move is 10 %% above the sprint (%.2f m/s)" % sp)
	var b := _arena([Vector2(-10, -16)])
	b.sim.player.pos = Vector2(-10, -18)
	_tick(b.sim, {"click": {"pos": Vector2(-10, 18), "pick": -2}})
	var sp2 := 0.0
	for i in 36:
		_tick(b.sim)
		sp2 = maxf(sp2, b.sim.player.vel.length())
	t.check(sp2 <= 9.01, "escape speed: not above the sprint inside a foe's reach (%.2f m/s)" % sp2)

func _escapes_card(t) -> void:
	var a := _arena([Vector2(0, -5.0)])
	var sim = a.sim
	sim.player.pos = Vector2(0, -7)
	_run(sim, 0.5)
	_tick(sim, {"click": {"pos": Vector2(-15, -14), "pick": -2}})
	_run(sim, 5.0)
	var c: Dictionary = sim.style.card_extra(sim)
	t.eq(c.escapes, 1, "card: escapes counts the move from inside a foe's reach to outside all for 1.5 s")
	t.eq(c.dash_used, 0, "card: dash_used counts dashes")
	_tick(sim, {"rclick": {"pos": Vector2(0, 10)}})
	t.eq(sim.style.card_extra(sim).dash_used, 1, "card: a dash is counted")

func _runner(t) -> void:
	var ok := 0
	var n := 5
	OS.set_environment("RUNNER_T", "6")
	for s in n:
		var r: Dictionary = Bots.run("swarm", "runner", 1000 + s, 40.0)
		ok += 1 if r.runner_ok else 0
	OS.set_environment("RUNNER_T", "")
	t.check(ok >= 4, "runner: it leaves the ring of six small foes (swarm) and survives 15 s more in %d of %d fights" % [ok, n])

func _layout0_replays(t) -> void:
	var f := FileAccess.open("res://lab/blobs/tests/fixture/impact_off_cards.json", FileAccess.READ)
	var want = JSON.parse_string(f.get_as_text())
	f.close()
	OS.set_environment("EXP_TUNE", "impact.on=0;pointer.layout=0")
	var same := 0
	for key in want:
		var got: Dictionary = Bots.run("pointer", key.get_slice("_", 0), int(key.get_slice("_", 1)), 130.0)
		var ok := true
		for k in want[key]:
			if str(got[k]) != str(want[key][k]) and not (typeof(got[k]) in [TYPE_FLOAT, TYPE_INT] and absf(float(got[k]) - float(want[key][k])) < 0.0001):
				ok = false
		same += 1 if ok else 0
		t.eq(got.layout, 0, "layout 0: %s ran on the old layout" % key)
	OS.set_environment("EXP_TUNE", "")
	t.eq(same, want.size(), "layout 0: replays all %d fixture fight cards of the pointer brief exactly" % want.size())

# ---- part 3: friends that fight -------------------------------------------------------------------------------------------

func _friends_arena(foes: Array, brain := "dummy") -> Dictionary:
	var a := _arena(foes, brain)
	a.sim.config.n_friends = 2
	Experience.apply(a.sim, "pack")
	a.sim.tuning.set_value("global.pushback_m", 0)
	a.sim.tuning.set_value("global.hit_pause_ms", 0)
	a.sim.tuning.set_value("impact.on", 0)
	return a

func _friend_focus(t) -> void:
	var made := Factory.make("pointer", "biter", "ground", 7, "bite_only", "dummy", 1)
	var sim = made.sim
	sim.auto_reset = false
	sim.config.n_friends = 2
	Experience.apply(sim, "pack")
	for f in _foes(sim):
		sim.remove_foe() if false else null
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].brain = null
		foes[i].hp = 5000.0
		foes[i].hp_max = 5000.0
		foes[i].pos = Vector2(-6 + 4 * i, 9)
	var tgt = foes[0]
	var friends: Array = sim.blobs.filter(func(b): return b.team == "friend")
	var hits := 0
	var times: Array = []
	sim.player.pos = Vector2(0, -7)
	sim.call_state = {"mode": "focus", "target": tgt.id, "until": 0.0}
	for i in 600:
		sim.player_ctrl = {}
		sim.call_state = {"mode": "focus", "target": tgt.id, "until": 0.0}
		sim.step(DT)
		for e in sim.events:
			if e.type == "hit" and sim.blob_by_id(int(e.att)) != null and sim.blob_by_id(int(e.att)).team == "friend" and int(e.def) == tgt.id:
				hits += 1
				times.append([e.att, sim.time])
		sim.clear_events()
	t.check(hits >= 10, "friends: two friends ordered onto a foe land at least 10 hits in 10 s (%d; before: 6 focus calls gave 4 hits)" % hits)
	var gaps_ok := true
	for i in range(1, times.size()):
		for j in range(i - 1, -1, -1):
			if times[j][0] == times[i][0]:
				if float(times[i][1]) - float(times[j][1]) < 0.85:
					gaps_ok = false
				break
	t.check(gaps_ok, "friends: each bites on a steady rhythm (never faster than player bite_s x 1.1 = 0.88 s)")
	t.check(friends[0].brain_mem.get("tgt", -1) == tgt.id, "friends: the ordered friend's target is the called foe")

func _friend_tie(t) -> void:
	var made := Factory.make("pointer", "biter", "ground", 7, "bite_only", "bruiser", 2)
	var sim = made.sim
	sim.auto_reset = false
	sim.config.n_friends = 2
	Experience.apply(sim, "pack")
	sim.tuning.set_value("pointer.giveup_chase_s", 0)
	var foes := _foes(sim)
	foes.resize(2)
	for b in _foes(sim).slice(2):
		b.alive = false
	foes[0].pos = Vector2(-5, 2)
	foes[1].pos = Vector2(5, 2)
	sim.call_state = {"mode": "free", "target": -1, "until": 0.0}
	sim.player.pos = Vector2(0, -12)
	var friends: Array = sim.blobs.filter(func(b): return b.team == "friend")
	for b in friends:
		b.hp_max = 10000.0
		b.hp = 10000.0
	for i in 240:
		sim.player_ctrl = {}
		sim.step(DT)
		sim.clear_events()
	var t0 = friends[0].brain_mem.get("tie", -1)
	var t1 = friends[1].brain_mem.get("tie", -1)
	t.check(t0 != -1 and t1 != -1 and t0 != t1, "tie: with no order each friend picks a different foe (%s, %s)" % [str(t0), str(t1)])
	var tied_ok := 0
	for f in friends:
		var foe = sim.blob_by_id(int(f.brain_mem.tie))
		if foe != null and sim.gap(foe, f) <= 2.5:
			t.eq(sim.nearest_enemy(foe), f, "tie: the foe it ties up attacks it, not the player")
			tied_ok += 1
	t.check(tied_ok >= 1, "tie: at least one friend was within reach of its foe")
	# out of reach the foe goes for the nearest enemy as before
	friends[0].pos = Vector2(-18, -18)
	t.check(sim.nearest_enemy(sim.blob_by_id(int(friends[0].brain_mem.tie))) != friends[0] or sim.gap(sim.blob_by_id(int(friends[0].brain_mem.tie)), friends[0]) <= 2.5, "tie: a friend out of reach does not draw the foe")

func _friend_weak(t) -> void:
	var made := Factory.make("pointer", "biter", "ground", 7, "bite_only", "dummy", 1)
	var sim = made.sim
	sim.auto_reset = false
	sim.config.n_friends = 1
	Experience.apply(sim, "pack")
	for b in _foes(sim):
		b.brain = null
		b.hp = 9000.0
		b.hp_max = 9000.0
	var f = sim.blobs.filter(func(b): return b.team == "friend")[0]
	f.hp = f.hp_max * 0.26
	var weak_events := 0
	_tick(sim)
	f.hp = f.hp_max * 0.24
	for i in 30:
		sim.player_ctrl = {}
		sim.step(DT)
		for e in sim.events:
			if e.type == "friend_weak":
				weak_events += 1
		sim.clear_events()
	t.check(bool(f.brain_mem.get("resting", false)), "weak: a friend under 25 % breaks off")
	t.eq(weak_events, 1, "weak: one friend_weak event (the HUD shows a pulsing ! and the lab plays a sound)")
	var hp0: float = f.hp
	_run(sim, 1.0)
	t.check(f.hp > hp0 + 10.0, "weak: it rests and heals (friend.rest_hps)")
	t.check(f.move == "", "weak: and does not fight while it rests")
	_run(sim, 6.0)
	t.check(not bool(f.brain_mem.get("resting", false)) and f.hp >= f.hp_max * 0.5, "weak: it comes back at 50 %% health (%.0f of %.0f)" % [f.hp, f.hp_max])

func _friend_card(t) -> void:
	var a := Bots.run("pack", "careful", 1000)
	t.check(a.has("friend_hits") and a.has("friend_dmg") and a.has("friends_lost"), "card: friend_hits, friend_dmg and friends_lost are on the card")
	t.check(int(a.friend_hits) >= 8, "card: the friends land hits in a pack fight (%d)" % int(a.friend_hits))
	t.check(float(a.friend_dmg) > 50.0, "card: and damage (%.0f)" % float(a.friend_dmg))
	var d := Bots.run("duel", "careful", 1000)
	t.eq(d.friend_hits, 0, "card: no friends, no friend hits")
