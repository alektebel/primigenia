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
