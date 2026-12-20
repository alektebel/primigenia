extends RefCounted
## Blob lab, the impact pass (brief docs/briefs/blob-lab-impact.md, LAB-4): hit-stop, knockback, the wind-up interrupt, the opening after a dodge, the hop, foes that move,
## the numbers and the camera, the reacting HUD, the master toggle, and that impact OFF replays the fights of the pointer brief card for card.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_impact

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_impact"

func run(t) -> void:
	_registry(t)
	_hit_stop(t)
	_knockback(t)
	_interrupt(t)
	_bump(t)
	_opening(t)
	_opening_any_means(t)
	_hop_and_cooldown(t)
	_foes_move(t)
	_combo(t)
	_foe_damage(t)
	_fx(t)
	_hud(t)
	_toggle_and_card(t)
	_off_matches_before(t)
	_bots(t)

## A lab-free fight with impact ON: your blob at (0, -7), dummy foes (they stand still, 1000 hp) at the given spots; the old global pause and pushback are left as the pointer
## experience has them (80 ms, 0.6 m), so a test also proves that impact on replaces them.
func _arena(foes: Array, impact := true, seed_value := 5) -> Dictionary:
	var made := Factory.make("pointer", "biter", "ground", seed_value, "bite_only", "dummy", foes.size())
	var sim = made.sim
	sim.auto_reset = false
	sim.tuning.set_value("global.stamina_on", 0)
	sim.tuning.set_value("global.flank_on", 0)
	sim.tuning.set_value("pointer.layout", 0)                  # the impact pass was made on the old layout (the move-dash brief adds the new one)
	sim.tuning.set_value("pointer.aim_cursor", 0)
	sim.tuning.set_value("pointer.charge_on", 0)
	sim.tuning.set_value("pointer.swipe_on", 0)
	sim.tuning.set_value("global.hit_pause_ms", 80)
	sim.tuning.set_value("global.pushback_m", 0.6)
	sim.tuning.set_value("impact.on", 1.0 if impact else 0.0)
	var fl: Array = _foes(sim)
	for i in foes.size():
		fl[i].pos = foes[i]
		fl[i].hp = 1000.0
		fl[i].hp_max = 1000.0
	sim.player.pos = Vector2(0, -7)
	return made

func _foes(sim) -> Array:
	return sim.blobs.filter(func(b): return b.team == "foe")

## One tick; the events of it are appended to `ev`.
func _tick(sim, ctrl := {}, ev: Array = []) -> void:
	sim.player_ctrl = ctrl.duplicate()
	sim.step(DT)
	ev.append_array(sim.events)
	sim.clear_events()

func _run(sim, secs: float, ctrl := {}, ev: Array = []) -> void:
	for i in int(round(secs * 60.0)):
		_tick(sim, ctrl, ev)

func _snap(sim, id: String, dmg: float, heavy := 0.0) -> Dictionary:
	var m: Dictionary = sim._snapshot(sim.tuning.move("bite"))
	m["id"] = id
	m["damage"] = dmg
	m["status"] = "none"
	m["status_ticks"] = 0
	m["flags"] = []
	if heavy > 0.0:
		m["heavy"] = heavy
	return m

func _of(ev: Array, type: String) -> Array:
	return ev.filter(func(e): return e.type == type)

## One lab physics tick after a hit that was made by a direct call (the hit-stop it started would make the lab skip the event pass).
func _poll(lab) -> void:
	lab.sim.freeze = 0.0
	lab._physics_process(DT)

func _key(lab, code: int, shift := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	e.shift_pressed = shift
	lab._input(e)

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

func _registry(t) -> void:
	var made := Factory.make("pointer")
	t.eq(made.registry.errors.size(), 0, "impact: no plug-in fails to load: %s" % str(made.registry.errors))
	t.eq(made.data.errors.size(), 0, "impact: the data files parse: %s" % str(made.data.errors))
	for k in ["on", "hitstop_light_ms", "hitstop_heavy_ms", "hitstop_kill_ms", "kb_light_m", "kb_heavy_m", "kb_lunge_m", "kb_s", "bump_stagger_s", "interrupt_s", "squash", "flash_ms",
			"burst_n", "numbers", "shake", "trauma_light", "trauma_heavy", "trauma_hurt", "trauma_decay", "zoom_punch", "slowmo_s", "slowmo_scale", "volume", "hop_m", "repo_min_s",
			"repo_max_s", "wedge_flash_ms", "opening_s", "opening_dmg_k", "lunge_cd", "hp_drain_s", "vignette_hp", "foe_dmg_k", "open_hang_s", "open_stumble_m"]:
		t.check(made.data.tunables.has("impact." + k), "impact: tunable %s exists" % k)
		t.check(str(made.data.tunables.get("impact." + k, {}).get("note", "")).contains("starting value") or k == "on", "impact: %s is marked a starting value" % k)
	var v := {}
	for k in ["hitstop_light_ms", "hitstop_heavy_ms", "hitstop_kill_ms", "kb_light_m", "kb_heavy_m", "kb_lunge_m", "kb_s", "trauma_light", "trauma_heavy", "trauma_hurt", "trauma_decay",
			"slowmo_s", "slowmo_scale", "hop_m", "opening_s", "lunge_cd", "hp_drain_s", "flash_ms", "wedge_flash_ms"]:
		v[k] = made.tuning.get_f("impact." + k)
	t.eq(v, {"hitstop_light_ms": 60.0, "hitstop_heavy_ms": 110.0, "hitstop_kill_ms": 140.0, "kb_light_m": 1.2, "kb_heavy_m": 2.5, "kb_lunge_m": 4.0, "kb_s": 0.18, "trauma_light": 0.2,
			"trauma_heavy": 0.45, "trauma_hurt": 0.35, "trauma_decay": 1.5, "slowmo_s": 0.25, "slowmo_scale": 0.35, "hop_m": 0.8, "opening_s": 1.2, "lunge_cd": 1.6, "hp_drain_s": 0.4,
			"flash_ms": 80.0, "wedge_flash_ms": 100.0}, "impact: the starting values are the brief's")
	t.eq(made.tuning.get_i("impact.on"), 0, "impact: off by default (other styles and experiences)")
	t.check("impact.on" in made.tuning.keys_for("pointer", "", ["impact"]), "impact: its numbers are in the [ ] list")
	var m2 := Factory.make("melee", "biter", "ground", 3)
	Experience.apply(m2.sim, "pointer")
	t.eq(m2.sim.tuning.get_i("impact.on"), 1, "impact: the pointer experience turns it on")
	for e in ["duelist", "brawler", "hunter", "pack_leader", "jaws"]:
		Experience.apply(m2.sim, e)
		t.eq(m2.sim.tuning.get_i("impact.on"), 0, "impact: the %s experience starts with it off" % e)

func _hit_stop(t) -> void:
	var a := _arena([Vector2(0, -5.2)])
	var sim = a.sim
	var p = sim.player
	var f = _foes(sim)[0]
	var ev: Array = []
	sim.resolve_hit(p, f, _snap(sim, "bite", 11.0), 1.0, false)
	t.check(absf(sim.freeze - 0.06) < 0.001, "hit-stop: a light hit freezes 60 ms, not the old 80 (freeze %.3f)" % sim.freeze)
	# both bodies stay put while it lasts, and time does not move
	f.vel = Vector2.ZERO
	var tm: float = sim.time
	var p0: Vector2 = p.pos
	var f0: Vector2 = f.pos
	var n := 0
	while sim.freeze > 0.0 and n < 30:
		_tick(sim, {"move": Vector2(1, 0), "gait": 2})
		n += 1
		if sim.freeze > 0.0:
			t.check(sim.time == tm and p.pos == p0 and f.pos == f0, "hit-stop: both bodies and the clock stand still on freeze tick %d" % n)
	t.eq(n, 4, "hit-stop: 60 ms is four 60 Hz ticks")
	_tick(sim, {"move": Vector2(1, 0), "gait": 2})
	t.check(sim.time > tm and (p.pos != p0 or f.pos != f0), "hit-stop: and the fight goes on after it")
	# heavy (charged), lunge, kill
	var b := _arena([Vector2(0, -5.2)])
	var s2 = b.sim
	s2.resolve_hit(s2.player, _foes(s2)[0], _snap(s2, "bite", 22.0, 1.0), 1.0, false)
	t.check(absf(s2.freeze - 0.11) < 0.001, "hit-stop: a charged bite freezes 110 ms (%.3f)" % s2.freeze)
	var c := _arena([Vector2(0, -5.2)])
	var s3 = c.sim
	s3.resolve_hit(s3.player, _foes(s3)[0], _snap(s3, "lunge", 12.0), 1.0, false)
	t.check(absf(s3.freeze - 0.11) < 0.001, "hit-stop: a lunge freezes 110 ms (%.3f)" % s3.freeze)
	var d := _arena([Vector2(0, -5.2)])
	var s4 = d.sim
	var f4 = _foes(s4)[0]
	f4.hp = 5.0
	s4.resolve_hit(s4.player, f4, _snap(s4, "bite", 11.0), 1.0, false)
	t.check(absf(s4.freeze - 0.14) < 0.001 and not f4.alive, "hit-stop: the killing blow freezes 140 ms (%.3f)" % s4.freeze)
	# the old numbers still rule with impact off
	var e := _arena([Vector2(0, -5.2)], false)
	var s5 = e.sim
	s5.resolve_hit(s5.player, _foes(s5)[0], _snap(s5, "bite", 11.0), 1.0, false)
	t.check(absf(s5.freeze - 0.08) < 0.001, "hit-stop: impact off keeps global.hit_pause_ms (%.3f)" % s5.freeze)

func _knockback(t) -> void:
	var dist := {}
	for cls in [["bite", 11.0, 0.0], ["charged", 22.0, 1.0], ["lunge", 12.0, 0.0]]:
		var a := _arena([Vector2(0, 0)])
		var sim = a.sim
		var f = _foes(sim)[0]
		sim.player.pos = Vector2(0, -1.4)
		var id: String = "lunge" if cls[0] == "lunge" else "bite"
		sim.resolve_hit(sim.player, f, _snap(sim, id, cls[1], cls[2]), 1.0, false)
		var y0: float = f.pos.y
		_run(sim, 0.2)                                                # the freeze (60 or 110 ms) and then the 0.18 s push
		var mid_k := 0.0
		_run(sim, 1.0)
		dist[cls[0]] = f.pos.y - y0
		t.check(absf(f.pos.x) < 0.01, "knockback: %s pushes along the hit direction (x %.3f)" % [cls[0], f.pos.x])
	t.check(absf(dist.bite - 1.2) < 0.05, "knockback: a light bite pushes 1.2 m (%.2f)" % dist.bite)
	t.check(absf(dist.charged - 2.5) < 0.05, "knockback: a charged bite pushes 2.5 m (%.2f)" % dist.charged)
	t.check(absf(dist.lunge - 4.0) < 0.05, "knockback: a lunge hit pushes 4 m (%.2f)" % dist.lunge)
	# eased out: most of the push in the first half of the 0.18 s
	var b := _arena([Vector2(0, 0)])
	var s2 = b.sim
	var f2 = _foes(s2)[0]
	s2.player.pos = Vector2(0, -1.4)
	s2.resolve_hit(s2.player, f2, _snap(s2, "bite", 11.0), 1.0, false)
	_run(s2, 0.06)                                                    # the freeze
	var base: float = f2.pos.y
	_run(s2, 0.09)
	var half: float = f2.pos.y - base
	_run(s2, 0.2)
	var full: float = f2.pos.y - base
	t.check(half > 0.7 * full and half < 0.85 * full, "knockback: it eases out (%.0f %% of the push in the first half)" % (100.0 * half / full))
	# with impact off the old 0.6 m pushback
	var c := _arena([Vector2(0, 0)], false)
	var s3 = c.sim
	var f3 = _foes(s3)[0]
	s3.player.pos = Vector2(0, -1.4)
	s3.resolve_hit(s3.player, f3, _snap(s3, "bite", 11.0), 1.0, false)
	_run(s3, 1.0)
	t.check(absf(f3.pos.y - 0.6) < 0.05, "knockback: impact off keeps the 0.6 m pushback (%.2f)" % f3.pos.y)

func _interrupt(t) -> void:
	for case in [["a light bite does not interrupt a wind-up", "bite", 11.0, 0.0, false], ["a charged bite interrupts it", "bite", 22.0, 1.0, true], ["a lunge interrupts it", "lunge", 12.0, 0.0, true],
			["a spit does not", "spit", 8.0, 0.0, false]]:
		var a := _arena([Vector2(0, -5.0)])
		var sim = a.sim
		var f = _foes(sim)[0]
		f.yaw = Shapes.yaw_of(sim.player.pos - f.pos)
		sim.start_move(f, "bite")
		_run(sim, 0.05)
		t.eq(f.phase, 1, "interrupt: the foe is winding up")
		sim.resolve_hit(sim.player, f, _snap(sim, str(case[1]), float(case[2]), float(case[3])), 1.0, false)
		if bool(case[4]):
			t.check(f.move == "" and f.stagger >= 0.49, "interrupt: %s (move '%s', stagger %.2f)" % [case[0], f.move, f.stagger])
		else:
			t.check(f.move == "bite" and f.stagger <= 0.0, "interrupt: %s (move '%s')" % [case[0], f.move])
	# only a wind-up: a bite in its active frames is not cancelled
	var b := _arena([Vector2(0, -5.0)])
	var s2 = b.sim
	var f2 = _foes(s2)[0]
	f2.yaw = Shapes.yaw_of(s2.player.pos - f2.pos)
	s2.start_move(f2, "bite")
	_run(s2, 0.31)
	t.check(f2.phase == 2 or f2.phase == 3, "interrupt: the foe is past its wind-up (phase %d)" % f2.phase)
	var mv: String = f2.move
	s2.resolve_hit(s2.player, f2, _snap(s2, "bite", 22.0, 1.0), 1.0, false)
	t.check(f2.move == mv, "interrupt: only a wind-up is cancelled, not the active frames or recovery")
	# impact off: nothing interrupts
	var c := _arena([Vector2(0, -5.0)], false)
	var s3 = c.sim
	var f3 = _foes(s3)[0]
	f3.yaw = Shapes.yaw_of(s3.player.pos - f3.pos)
	s3.start_move(f3, "bite")
	_run(s3, 0.05)
	s3.resolve_hit(s3.player, f3, _snap(s3, "lunge", 12.0), 1.0, false)
	t.check(f3.move == "bite", "interrupt: impact off, a lunge does not cancel a wind-up (as before)")

func _bump(t) -> void:
	var a := _arena([Vector2(0, 0), Vector2(0, 1.6)])
	var sim = a.sim
	var f1 = _foes(sim)[0]
	var f2 = _foes(sim)[1]
	f1.hp = 1000.0
	sim.player.pos = Vector2(0, -1.4)
	f2.yaw = 0.0
	sim.start_move(f2, "bite")
	_run(sim, 0.03)
	sim.resolve_hit(sim.player, f1, _snap(sim, "lunge", 12.0), 1.0, false)
	_run(sim, 0.5)
	t.check(f2.stagger > 0.0 or f2.move == "" , "bump: a foe knocked into another one staggers it (stagger %.2f, move '%s')" % [f2.stagger, f2.move])
	t.check(f2.last_hit_age > 5.0, "bump: the one it hit took no damage")

func _opening(t) -> void:
	# a foe winds up on you, you lunge out of the wedge: DODGE, then it is open for 0.8 s and your next hit is heavy for free
	var a := _arena([Vector2(0, -4.3)])
	var sim = a.sim
	var p = sim.player
	var f = _foes(sim)[0]
	p.pos = Vector2(0, -6.0)
	f.yaw = Shapes.yaw_of(p.pos - f.pos)
	f.kit = ["bite", "", "", ""]
	sim.start_move(f, "bite")
	var ev: Array = []
	_run(sim, 0.05, {}, ev)
	_tick(sim, {"click": {"pos": Vector2(6, -6), "pick": -2}}, ev)         # a lunge sideways, out of the wedge
	_run(sim, 0.9, {}, ev)
	t.eq(_of(ev, "dodge").size(), 1, "opening: leaving the wedge with a lunge is a DODGE")
	t.eq(_of(ev, "opening").size(), 1, "opening: and the foe is open")
	t.eq(p.hits_taken, 0, "opening: the bite missed")
	t.check(sim.impact.n_openings == 1, "opening: counted (%d)" % sim.impact.n_openings)
	# the window: opening_s after the attack's active frames
	var lm: float = sim.impact.opening_left(f)
	t.check(lm > 0.0 and lm <= 1.2, "opening: the window is at most 1.2 s (%.2f left)" % lm)
	var ev2: Array = []
	var before: float = _foes(sim)[0].hp
	var mv := _snap(sim, "bite", 11.0)
	sim.resolve_hit(p, f, mv, 1.0, false)
	var dmg1: float = before - f.hp
	t.check(dmg1 > 11.0 * 1.9 * 0.9 - 0.1, "opening: the next hit is a free heavy hit (x2: %.1f)" % dmg1)
	var e1: Array = _of(sim.events, "impact")
	t.check(not e1.is_empty() and e1[-1].cls == "heavy" and bool(e1[-1].charged), "opening: it is a heavy hit (class %s)" % str(e1[-1].cls if not e1.is_empty() else "none"))
	sim.clear_events()
	var b2: float = f.hp
	sim.resolve_hit(p, f, mv, 1.0, false)
	t.check(b2 - f.hp < 11.0 * 1.1 + 0.1, "opening: and only one (the second is a normal bite: %.1f)" % (b2 - f.hp))
	t.eq(sim.impact.n_opening_hits, 1, "opening: counted as used")
	# it runs out
	var c := _arena([Vector2(0, -4.3)])
	var s3 = c.sim
	var f3 = _foes(s3)[0]
	s3.player.pos = Vector2(0, -6.0)
	f3.yaw = Shapes.yaw_of(s3.player.pos - f3.pos)
	s3.start_move(f3, "bite")
	_run(s3, 0.05)
	_tick(s3, {"click": {"pos": Vector2(6, -6), "pick": -2}})
	_run(s3, 0.5)
	var seen := false
	for i in 120:
		_tick(s3)
		if s3.impact.opening_left(f3) > 0.0:
			seen = true
	_run(s3, 0.9)
	t.check(seen and s3.impact.opening_left(f3) == 0.0, "opening: it closes by itself after opening_s")
	var h0: float = f3.hp
	s3.resolve_hit(s3.player, f3, _snap(s3, "bite", 11.0), 1.0, false)
	t.check(h0 - f3.hp < 12.5, "opening: a bite after the window is a normal one (%.1f)" % (h0 - f3.hp))
	# no dodge when the bite lands: stand in the wedge, lunge a short way that stays inside it
	var d := _arena([Vector2(0, -4.3)])
	var s4 = d.sim
	var f4 = _foes(s4)[0]
	s4.player.pos = Vector2(0, -6.0)
	f4.yaw = Shapes.yaw_of(s4.player.pos - f4.pos)
	s4.start_move(f4, "bite")
	_run(s4, 0.05)
	s4.impact.on_lunge_out(s4.player)                                    # remembered, but you do not leave
	var ev4: Array = []
	_run(s4, 0.9, {}, ev4)
	t.check(s4.player.hits_taken >= 1 and _of(ev4, "dodge").is_empty() and s4.impact.n_openings == 0, "opening: a bite that lands is no dodge and gives no opening")
	# impact off: nothing is remembered
	var e := _arena([Vector2(0, -4.3)], false)
	var s5 = e.sim
	s5.player.pos = Vector2(0, -6.0)
	var f5 = _foes(s5)[0]
	f5.yaw = Shapes.yaw_of(s5.player.pos - f5.pos)
	s5.start_move(f5, "bite")
	_run(s5, 0.05)
	_tick(s5, {"click": {"pos": Vector2(6, -6), "pick": -2}})
	_run(s5, 1.0)
	t.eq(s5.impact.n_openings, 0, "opening: impact off gives no opening")

## Fix 1 (scenarios brief): the opening is earned when you were inside the wedge during the wind-up and are outside when the bite lands, by ANY means.
func _foe_winds_up(sim, f, p) -> void:
	p.pos = Vector2(0, -6.0)
	f.yaw = Shapes.yaw_of(p.pos - f.pos)
	f.kit = ["bite", "", "", ""]
	sim.tuning.set_value("move:bite.windup", 8)                            # a long wind-up (0.8 s): walking out of the wedge is possible
	sim.start_move(f, "bite")

func _opening_any_means(t) -> void:
	# walking out with the movement keys (no lunge): the old rule gave nothing, the new one does
	var a := _arena([Vector2(0, -4.3)])
	var sim = a.sim
	var p = sim.player
	var f = _foes(sim)[0]
	_foe_winds_up(sim, f, p)
	var ev: Array = []
	_run(sim, 0.05, {}, ev)
	_run(sim, 0.6, {"move": Vector2(1, 0), "gait": 2}, ev)
	_run(sim, 1.0, {}, ev)
	t.eq(p.hits_taken, 0, "any means: walking out of the wedge, the bite missed")
	t.eq(sim.impact.n_openings, 1, "any means: walking out of a wedge with WASD earns an opening")
	t.eq(_of(ev, "opening").size(), 1, "any means: and the view hears one opening event")
	t.check(_of(ev, "opening")[0].why == "dodge", "any means: the event says why")
	t.check(f.rs.has("ikb") or f.stagger > 0.0 or sim.impact.opening_left(f) > 0.0, "any means: the foe stumbles and hangs (the open window runs)")
	# the same by a right click move, and by a leap
	var b := _arena([Vector2(0, -4.3)])
	var s2 = b.sim
	var f2 = _foes(s2)[0]
	_foe_winds_up(s2, f2, s2.player)
	_run(s2, 0.05)
	_tick(s2, {"move_to": Vector2(6, -6)})
	_run(s2, 1.6)
	t.eq([s2.player.hits_taken, s2.impact.n_openings], [0, 1], "any means: a right click move out of the wedge earns it")
	var c := _arena([Vector2(0, -4.3)])
	var s3 = c.sim
	s3.tuning.set_value("pointer.ground_move", 2)
	var f3 = _foes(s3)[0]
	_foe_winds_up(s3, f3, s3.player)
	_run(s3, 0.05)
	_tick(s3, {"click": {"pos": Vector2(6, -6), "pick": -2}})
	_run(s3, 1.4)
	t.eq([s3.player.hits_taken, s3.impact.n_openings], [0, 1], "any means: a leap out of the wedge earns it")
	# never inside the wedge: no opening; inside and hit: no opening
	var d := _arena([Vector2(0, -4.3)])
	var s4 = d.sim
	var f4 = _foes(s4)[0]
	_foe_winds_up(s4, f4, s4.player)
	s4.player.pos = Vector2(6, -6)                                         # never in the wedge
	_run(s4, 1.4)
	t.eq(s4.impact.n_openings, 0, "any means: a foe whose wedge never covered you is not open")
	var e := _arena([Vector2(0, -4.3)])
	var s5 = e.sim
	var f5 = _foes(s5)[0]
	_foe_winds_up(s5, f5, s5.player)
	_run(s5, 1.4)
	t.check(s5.player.hits_taken >= 1 and s5.impact.n_openings == 0, "any means: standing in it and being hit gives nothing")
	# a heavy hit that interrupts a wind-up opens the foe too (the free hit is then x2)
	var g := _arena([Vector2(0, -4.3)])
	var s6 = g.sim
	var f6 = _foes(s6)[0]
	_foe_winds_up(s6, f6, s6.player)
	_run(s6, 0.1)
	s6.resolve_hit(s6.player, f6, _snap(s6, "lunge", 12.0), 1.0, false)      # a lunge hit is class "lunge": it interrupts
	t.check(f6.move == "" and s6.impact.n_openings == 1 and s6.impact.opening_left(f6) > 0.0, "any means: a lunge that interrupts a wind-up opens the foe (%d)" % s6.impact.n_openings)
	var hp0: float = f6.hp
	s6.freeze = 0.0
	s6.resolve_hit(s6.player, f6, _snap(s6, "bite", 11.0), 1.0, false)
	t.check(hp0 - f6.hp > 11.0 * 1.9 * 0.9 - 0.1, "any means: the next hit on it is the free heavy one (%.1f)" % (hp0 - f6.hp))
	# a light bite does not interrupt, so it opens nothing
	var h := _arena([Vector2(0, -4.3)])
	var s7 = h.sim
	var f7 = _foes(s7)[0]
	_foe_winds_up(s7, f7, s7.player)
	_run(s7, 0.1)
	s7.resolve_hit(s7.player, f7, _snap(s7, "bite", 11.0), 1.0, false)
	t.eq(s7.impact.n_openings, 0, "any means: a light bite on a wind-up opens nothing")
	# impact off: nothing
	var i := _arena([Vector2(0, -4.3)], false)
	var s8 = i.sim
	_foe_winds_up(s8, _foes(s8)[0], s8.player)
	_run(s8, 0.05)
	_run(s8, 0.6, {"move": Vector2(1, 0), "gait": 2})
	_run(s8, 1.0)
	t.eq(s8.impact.n_openings, 0, "any means: impact off earns nothing")

func _hop_and_cooldown(t) -> void:
	# the auto-bite hops about 0.8 m into the target and back out to reach distance
	var gaps := {}
	for imp in [true, false]:
		var a := _arena([Vector2(0, -3.0)], imp)
		var sim = a.sim
		sim.tuning.set_value("impact.kb_light_m", 0)
		sim.tuning.set_value("global.pushback_m", 0)
		var p = sim.player
		var f = _foes(sim)[0]
		p.pos = Vector2(0, -5.0)                                          # already at reach distance (centre to surface 1.4 m): the bite starts at once
		sim.player.target = f.id
		var g_start := -1.0
		var g_min := 99.0
		var g_end := -1.0
		var bit := false
		var lift_idle := 0.0
		var was_idle := false
		for i in 240:
			_tick(sim)
			if p.move == "" and was_idle:
				lift_idle = maxf(lift_idle, p.lift)
			was_idle = p.move == ""
			var g: float = sim.gap(p, f)
			if p.move == "bite":
				if not bit:
					g_start = g
				bit = true
				g_min = minf(g_min, g)
			elif bit and g_end < 0.0:
				g_end = g
		gaps[imp] = [g_start, g_min, g_end]
		if imp:
			t.check(g_start - g_min > 0.5 and g_start - g_min < 0.85, "hop: the blob moves in about 0.8 m during the bite (%.2f m)" % (g_start - g_min))
			t.check(absf(g_end - g_start) < 0.15, "hop: and eases back out to reach distance (%.2f vs %.2f)" % [g_end, g_start])
			t.check(lift_idle == 0.0 and gaps[true][1] < 99.0, "hop: and it is back on the ground between bites")
		else:
			t.check(g_start - g_min < 0.05, "hop: impact off, the blob stands still while it bites (moved %.2f)" % (g_start - g_min))
	# the lunge cooldown: 1.6 s on, the brief's 2.5 s off
	for imp in [true, false]:
		var a := _arena([Vector2(0, 8)], imp)
		var sim = a.sim
		_tick(sim, {"click": {"pos": Vector2(0, 8), "pick": -2}})
		var st: Dictionary = sim.player.rs["pt"]
		t.check(absf(float(st.cd_max) - (1.6 if imp else 2.5)) < 0.02, "cooldown: the lunge cooldown is %s s (%.2f)" % ["1.6" if imp else "2.5", float(st.cd_max)])

func _foes_move(t) -> void:
	# no foe stands still for more than about a second unless it is winding up (or attacking) or staggered
	var still_max := 0.0
	var repos := 0
	var a := Bots.make("pointer", 1003)
	var sim = a.sim
	var mem := {}
	var still := {}
	var steps := 0
	while sim.fight.state == "on" and sim.fight.t < 40.0:
		sim.player_ctrl = Bots.ctrl(sim, "mash", mem)
		sim.step(DT)
		sim.clear_events()
		steps += 1
		for f in _foes(sim):
			if not f.alive:
				continue
			var idle: bool = f.move == "" and f.stagger <= 0.0 and f.stun <= 0.0 and f.down <= 0.0 and f.vel.length() < 0.3 and (f.pos - f.prev_pos).length() < 0.3 * DT
			still[f.id] = float(still.get(f.id, 0.0)) + DT if idle else 0.0
			still_max = maxf(still_max, float(still[f.id]))
		if sim.freeze > 0.0:
			continue
	for f in _foes(sim):
		if f.brain_mem.has("repo_until"):
			repos += 1
	t.check(steps > 600, "foes move: the fight ran (%d ticks)" % steps)
	t.check(still_max <= 1.05, "foes move: no foe stood still for more than about a second (longest %.2f s)" % still_max)
	t.check(repos >= 1, "foes move: a foe stepped back or circled after an attack (%d foes did)" % repos)
	# the bruiser does not start the next attack while it repositions
	var b := _arena([Vector2(0, -2.0)], true)
	var s2 = b.sim
	var f2 = _foes(s2)[0]
	s2.set_brain(f2, "bruiser")
	var starts: Array = []
	var rep_until := 0.0
	for i in 600:
		_tick(s2)
		if f2.move == "bite" and f2.phase == 1 and f2.t < DT * 1.5:
			var m := float(f2.brain_mem.get("repo_until", 0.0))
			starts.append(s2.time)
			t.check(s2.time >= rep_until - 0.001, "foes move: a new attack waits for the reposition to end (t %.2f, until %.2f)" % [s2.time, rep_until])
		rep_until = maxf(rep_until, float(f2.brain_mem.get("repo_until", 0.0)))
	t.check(starts.size() >= 2, "foes move: the bruiser keeps attacking (%d attacks in 10 s)" % starts.size())
	# impact off: no reposition at all
	var c := _arena([Vector2(0, -2.0)], false)
	var s3 = c.sim
	var f3 = _foes(s3)[0]
	s3.set_brain(f3, "bruiser")
	_run(s3, 8.0)
	t.check(not f3.brain_mem.has("repo_until"), "foes move: impact off, the bruiser never repositions")

func _combo(t) -> void:
	var a := _arena([Vector2(0, -5.2)])
	var sim = a.sim
	var f = _foes(sim)[0]
	for i in 3:
		sim.resolve_hit(sim.player, f, _snap(sim, "bite", 11.0), 1.0, false)
	t.eq(sim.impact.combo, 3, "combo: three hits in a row make x3")
	sim.resolve_hit(f, sim.player, _snap(sim, "bite", 11.0), 1.0, false)
	t.eq(sim.impact.combo, 0, "combo: being hit resets it")
	t.eq(sim.impact.best_combo, 3, "combo: the best is remembered")
	sim.resolve_hit(sim.player, f, _snap(sim, "bite", 11.0), 1.0, false)
	t.eq(sim.impact.combo, 1, "combo: and it counts again")
	sim.reset_fight()
	t.eq([sim.impact.combo, sim.impact.best_combo], [0, 0], "combo: a new fight starts at zero")

func _foe_damage(t) -> void:
	var taken := {}
	for imp in [true, false]:
		var a := _arena([Vector2(0, -5.2)], imp)
		var sim = a.sim
		var f = _foes(sim)[0]
		var h0: float = sim.player.hp
		sim.resolve_hit(f, sim.player, _snap(sim, "bite", 11.0), 1.0, false)
		taken[imp] = h0 - sim.player.hp
	t.check(absf(taken[true] / taken[false] - 1.5) < 0.001, "foe damage: impact on, foes bite x1.5 (%.1f vs %.1f)" % [taken[true], taken[false]])

func _fx(t) -> void:
	_clean()
	var lab = _lab("x:pointer")
	var sim = lab.sim
	t.check(lab.fx != null and lab.view.fx == lab.fx, "fx: the lab owns the impact view and the 3D view knows it")
	var f = _foes(sim)[0]
	for b in _foes(sim):
		b.brain = null
		b.hp = 500.0
		b.hp_max = 500.0
	f.pos = Vector2(0, -5.6)
	sim.player.pos = Vector2(0, -7.0)
	sim.tuning.set_value("pointer.aim_cursor", 0)
	var pops0: int = lab.popups.size()
	sim.resolve_hit(sim.player, f, _snap(sim, "bite", 11.0), 1.0, false)
	_poll(lab)
	lab._process(DT)
	t.check(lab.popups.size() == pops0 + 1, "fx: a damage number pops (%d)" % lab.popups.size())
	var pop: Dictionary = lab.popups[-1]
	t.check(absf(float(pop.life) - 0.6) < 0.001 and int(pop.size) == 18 and pop.color == Color(1, 1, 1), "fx: a light hit's number is small and white, 0.6 s")
	t.check(lab.fx.trauma > 0.15 and lab.fx.trauma <= 0.2, "fx: light hit adds 0.2 trauma (%.2f)" % lab.fx.trauma)
	var parts_n := 0
	for q in lab.fx.parts:
		parts_n += 1
	t.eq(parts_n, 8, "fx: a burst of 8 particles at the contact point")
	t.check(float(lab.fx.springs[f.id].sv[0]) > 0.0 or float(lab.fx.springs[f.id].sv[1]) != 0.0, "fx: the victim's squash spring is kicked")
	t.check(lab.fx.target_pulse > 0.0, "fx: the target ring pulses on a bite")
	# the spring bounces back: two overshoots at most, then rest
	var crossings := 0
	var last := 1.0
	for i in 90:
		lab.fx._frame_springs(DT)
		var x: float = lab.fx.springs[f.id].sv[0]
		if absf(x) > 0.01:                                                  # a wobble you can see (more than 1 % of the body)
			if x * last < 0.0:
				crossings += 1
			last = x
	t.check(crossings <= 4 and crossings >= 2, "fx: the squash wobbles back, two bounces at most (%d visible zero crossings, then still)" % crossings)
	t.check(absf(lab.fx.springs[f.id].sv[0]) < 0.01, "fx: and it is at rest after 1.5 s")
	# a heavy hit: yellow and big when charged, zoom punch, a bigger shake
	lab.fx.trauma = 0.0
	sim.resolve_hit(sim.player, f, _snap(sim, "bite", 22.0, 1.0), 1.0, false)
	_poll(lab)
	pop = lab.popups[-1]
	t.check(int(pop.size) == 30 and pop.color == Color(1.0, 0.9, 0.2), "fx: a charged hit's number is large and yellow")
	t.check(absf(lab.fx.trauma - 0.45) < 0.03, "fx: heavy hit adds 0.45 trauma (%.2f)" % lab.fx.trauma)
	t.check(lab.fx.zoom > 0.9 and lab.fx.camera().fov_add < -2.0, "fx: the zoom punch narrows the view (%.1f deg)" % lab.fx.camera().fov_add)
	# damage to you: red, trauma 0.35
	lab.fx.trauma = 0.0
	sim.resolve_hit(f, sim.player, _snap(sim, "bite", 11.0), 1.0, false)
	_poll(lab)
	pop = lab.popups[-1]
	t.check(pop.color == Color(1.0, 0.25, 0.2), "fx: damage to you is red")
	t.check(absf(lab.fx.trauma - 0.35) < 0.03, "fx: being hit adds 0.35 trauma (%.2f)" % lab.fx.trauma)
	t.check(lab.fx.camera().offset.length() > 0.0 and lab.fx.camera().roll != 0.0, "fx: the camera shakes")
	# trauma decays and is capped
	lab.fx.trauma = 5.0
	lab.fx.on_events([{"type": "impact", "att": f.id, "def": sim.player.id, "pos": Vector2(0, -7), "dir": Vector2(0, -1), "cls": "heavy", "dmg": 10.0, "kill": false, "charged": false, "move": "bite", "to_player": true, "t": 0.0}])
	t.check(lab.fx.trauma <= 1.0, "fx: trauma is capped at 1")
	lab.fx.trauma = 1.0
	lab.fx.frame(1.0)
	t.check(absf(lab.fx.trauma - (1.0 - 1.5)) < 0.001 or lab.fx.trauma == 0.0, "fx: trauma decays 1.5 per second (%.2f after 1 s)" % lab.fx.trauma)
	# impact.shake 0: no shake
	lab.fx.trauma = 1.0
	sim.tuning.set_value("impact.shake", 0)
	t.check(lab.fx.camera().offset == Vector3.ZERO and lab.fx.camera().roll == 0.0, "fx: impact.shake 0 turns the shake off")
	sim.tuning.set_value("impact.shake", 1)
	# the kill: slow motion for 0.25 s at time scale 0.35, restored after
	sim.tuning.set_value("impact.slowmo_s", 0.25)
	f.hp = 1.0
	sim.resolve_hit(sim.player, f, _snap(sim, "bite", 11.0), 1.0, false)
	_poll(lab)
	lab._process(DT)
	t.check(absf(Engine.time_scale - 0.35) < 0.001, "fx: the killing blow slows time to 0.35 (%.2f)" % Engine.time_scale)
	lab.fx.slow_until_ms = Time.get_ticks_msec() - 1
	lab._process(DT)
	t.check(Engine.time_scale == 1.0, "fx: and time comes back")
	# a swing makes the attacker stretch; the wedge goes bright in the last 100 ms
	var g = _foes(sim)[1]
	g.alive = true
	g.hp = 500.0
	g.yaw = Shapes.yaw_of(sim.player.pos - g.pos)
	sim.start_move(g, "bite")
	g.t = float(g.mv.windup_s) * 0.3
	var w1: Dictionary = lab.fx.wedge(g, 0.3)
	g.t = float(g.mv.windup_s) - 0.05
	var w2: Dictionary = lab.fx.wedge(g, 0.9)
	t.check(w2.edge == Color(1, 1, 1, 1.0) and w1.edge != w2.edge and w2.fill.a > w1.fill.a, "wedge: it turns bright in the last 100 ms")
	# sounds: the project's own reused, three generated
	for n in ["hit", "hurt", "death", "dodge", "spit", "click"]:
		t.check(lab.fx.streams.has(n), "sound: the project's %s.ogg is reused" % n)
	for n in ["whoosh", "thump", "ping", "open"]:
		t.check(lab.fx.streams.has(n) and lab.fx.streams[n] is AudioStreamWAV and (lab.fx.streams[n] as AudioStreamWAV).data.size() > 2000, "sound: %s is generated in code" % n)
	# impact off: nothing is drawn or shaken, the old popup is back
	_key(lab, KEY_PERIOD)
	t.eq(sim.tuning.get_i("impact.on"), 0, "toggle: . turns impact off")
	var pn: int = lab.popups.size()
	lab.fx.trauma = 1.0
	sim.resolve_hit(sim.player, g, _snap(sim, "bite", 11.0), 1.0, false)
	_poll(lab)
	t.check(lab.popups.size() == pn + 1 and int(lab.popups[-1].size) == 18 and absf(float(lab.popups[-1].life) - 0.9) < 0.001, "toggle: impact off, the old 0.9 s popup")
	lab._process(DT)
	t.check(lab.fx.trauma == 0.0 and lab.fx.camera().offset == Vector3.ZERO and Engine.time_scale == 1.0, "toggle: impact off, no shake and normal time")
	lab.free()
	Engine.time_scale = 1.0
	_clean()

func _hud(t) -> void:
	var lab = _lab("x:pointer")
	var sim = lab.sim
	var f = _foes(sim)[0]
	for b in _foes(sim):
		b.brain = null
	var p = sim.player
	p.hp_max = 100.0
	p.hp = 100.0
	lab.fx.bars.clear()
	lab._process(DT)
	lab.fx.frame(DT)
	var s0: Dictionary = lab.fx.bar_state(p)
	sim.resolve_hit(f, p, _snap(sim, "bite", 5.0), 1.0, false)               # x2 = about 10
	lab.fx.frame(DT)
	var s1: Dictionary = lab.fx.bar_state(p)
	t.check(s1.trail > s1.frac + 0.05 and s1.trail >= s0.frac - 0.001, "hud: the lost chunk stays white (trail %.2f, bar %.2f)" % [s1.trail, s1.frac])
	for i in 6:
		lab.fx.frame(DT)
	var s2: Dictionary = lab.fx.bar_state(p)
	t.check(s2.trail > s2.frac + 0.05, "hud: it still stands white after 0.1 s (trail %.2f)" % s2.trail)
	for i in int(0.12 / DT) + int(0.2 / DT):
		lab.fx.frame(DT)
	var s3: Dictionary = lab.fx.bar_state(p)
	t.check(s3.trail < s1.trail and s3.trail > s3.frac, "hud: then it drains (trail %.2f)" % s3.trail)
	for i in int(0.4 / DT):
		lab.fx.frame(DT)
	t.check(lab.fx.bar_state(p).trail <= lab.fx.bar_state(p).frac + 0.001, "hud: and is gone after 0.4 s")
	t.check(lab.fx.vignette() == 0.0, "hud: no vignette at high health")
	# a heavy hit shakes the bar
	sim.resolve_hit(sim.player, f, _snap(sim, "bite", 22.0, 1.0), 1.0, false)
	_poll(lab)
	lab.fx.frame(DT)
	t.check(lab.fx.bars[f.id].shake > 0.0, "hud: a heavy hit shakes the foe's bar")
	# low health: the bar pulses, the vignette appears under 25 %
	p.hp = 20.0
	lab.fx.frame(DT)
	t.check(lab.fx.bar_state(p).low and lab.fx.vignette() > 0.0, "hud: under 25 %% the bar pulses and the screen edge reddens (%.2f)" % lab.fx.vignette())
	p.hp = 60.0
	lab.fx.frame(DT)
	t.check(not lab.fx.bar_state(p).low and lab.fx.vignette() == 0.0, "hud: and not above it")
	lab.free()
	Engine.time_scale = 1.0

func _toggle_and_card(t) -> void:
	_clean()
	var lab = _lab("x:pointer")
	var sim = lab.sim
	t.eq(sim.tuning.get_i("impact.on"), 1, "toggle: the pointer experience starts with impact on")
	_key(lab, KEY_PERIOD)
	t.eq(sim.tuning.get_i("impact.on"), 0, "toggle: . turns it off")
	t.check(lab.last_mark.contains("off"), "toggle: and says so (%s)" % lab.last_mark)
	_key(lab, KEY_PERIOD)
	t.eq(sim.tuning.get_i("impact.on"), 1, "toggle: and on again")
	t.eq(lab.combo_ctx().impact, 1, "marks: the mark records impact 1")
	_key(lab, KEY_PERIOD)
	t.eq(lab.combo_ctx().impact, 0, "marks: and impact 0")
	_key(lab, KEY_PERIOD)
	sim.player.hits_given = 3
	var card: Dictionary = sim.stats.finish(sim)
	t.eq(card.impact, 1, "card: the fight card records impact 1")
	_key(lab, KEY_PERIOD)
	sim.stats.done = false
	t.eq(sim.stats.finish(sim).impact, 0, "card: and impact 0")
	t.check(not lab.hint_lines().filter(func(l): return str(l).contains(". impact")).is_empty(), "toggle: the key is on the key lines")
	lab.free()
	# any experience and style can switch it on
	var made := Factory.make("duel", "biter", "ground", 3)
	made.sim.tuning.set_value("impact.on", 1)
	var f = _foes(made.sim)[0]
	f.pos = Vector2(0, -5.0)
	made.sim.resolve_hit(made.sim.player, f, _snap(made.sim, "bite", 11.0), 1.0, false)
	t.check(made.sim.freeze > 0.0 and f.rs.has("ikb"), "toggle: it applies to the duel style too")
	_clean()

## Impact OFF replays the pointer brief's fights card for card (the fixture was made with the code before the impact pass).
func _off_matches_before(t) -> void:
	var f := FileAccess.open("res://lab/blobs/tests/fixture/impact_off_cards.json", FileAccess.READ)
	var want = JSON.parse_string(f.get_as_text())
	f.close()
	OS.set_environment("EXP_TUNE", "impact.on=0;pointer.layout=0")
	var same := 0
	for key in want:
		var kind: String = key.get_slice("_", 0)
		var seed_value: int = int(key.get_slice("_", 1))
		var got: Dictionary = Bots.run("pointer", kind, seed_value, 130.0)
		var ok := true
		for k in want[key]:
			if str(got[k]) != str(want[key][k]) and not (typeof(got[k]) in [TYPE_FLOAT, TYPE_INT] and absf(float(got[k]) - float(want[key][k])) < 0.0001):
				ok = false
				t.check(false, "off: %s %s differs: %s, was %s" % [key, k, str(got[k]), str(want[key][k])])
		if ok:
			same += 1
		t.eq(got.impact, 0, "off: %s ran with impact off" % key)
	OS.set_environment("EXP_TUNE", "")
	t.eq(same, want.size(), "off: impact off reproduces all %d fight cards of the pointer brief (mash and careful, 3 seeds)" % want.size())
	# and with it on the same bots fight differently
	var on_card: Dictionary = Bots.run("pointer", "mash", 1000, 130.0)
	t.eq(on_card.impact, 1, "on: the pointer experience runs with impact on")
	t.check(str(on_card.seconds) != str(want["mash_1000"].seconds) or str(on_card.dmg_taken) != str(want["mash_1000"].dmg_taken), "on: and the fight is a different one")

func _bots(t) -> void:
	Bots.tune = {"pointer.layout": 0}                          # the impact pass's bot table was made on the old layout (on layout 1 an idle runner survives: the foes give up)
	var taken := {"mash": 0.0, "careful": 0.0, "opening": 0.0}
	var wins := {"mash": 0, "careful": 0, "opening": 0}
	var idle_lost := 0
	var idle_max := 0.0
	var any_over := false
	var openings := 0
	var opening_hits := 0
	for s in 6:
		for kind in ["mash", "careful", "opening", "idle"]:
			var c: Dictionary = Bots.run("pointer", kind, 1000 + s, 130.0)
			if float(c.seconds) > 120.0 or c.timeout:
				any_over = true
			if kind == "idle":
				if not c.won and not c.timeout:
					idle_lost += 1
				idle_max = maxf(idle_max, float(c.seconds))
				continue
			taken[kind] += float(c.dmg_taken)
			wins[kind] += 1 if c.won else 0
			if kind == "opening":
				openings += int(c.get("openings", 0))
				opening_hits += int(c.get("opening_hits", 0))
	t.check(taken.careful < taken.mash, "bots: careful takes less damage than mash with impact on (%.0f vs %.0f over 6 seeds)" % [taken.careful, taken.mash])
	t.check(wins.careful >= wins.mash, "bots: careful wins at least as often (%d vs %d of 6)" % [wins.careful, wins.mash])
	t.check(wins.opening >= 4, "bots: the opening bot wins most fights (%d of 6)" % wins.opening)
	t.check(openings >= 3 and opening_hits >= 1, "bots: the opening bot earns openings and uses them (%d earned, %d used in 6 fights)" % [openings, opening_hits])
	t.check(idle_lost >= 5, "bots: idle dies (%d of 6 lost)" % idle_lost)
	t.check(not any_over, "bots: no fight runs over 120 s")
	Bots.tune = {}

func _clean() -> void:
	var d := DirAccess.open(TEST_DIR)
	if d != null:
		for f in d.get_files():
			DirAccess.remove_absolute("%s/%s" % [TEST_DIR, f])
	DirAccess.remove_absolute(TEST_DIR)
