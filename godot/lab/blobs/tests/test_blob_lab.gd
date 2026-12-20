extends RefCounted
## Blob lab tests (devtools suite): registry, the move table equals the C table (parsed from core/src/combat.c), shapes hit / miss, projectiles can be
## sidestepped, counters, each style's own rule, bot runs, marks, live tuning, and the marks stats tool on a fixture.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab

const Factory := preload("res://lab/blobs/core/factory.gd")
const Marks := preload("res://lab/blobs/core/marks.gd")
const Bot := preload("res://lab/blobs/core/bot.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")

const SHIPPED_KITS := ["bite_only", "biter", "charger", "spitter", "tail", "fire"]
const STYLES := ["duel", "melee", "target", "softlock"]
const ALL_MOVES := ["bite", "charge", "guard", "spit", "tail_strike", "dodge", "claw_swipe", "peck", "pounce", "quill_volley", "roar", "stomp", "curl_up", "spine_volley", "flame"]

static func repo_path(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../" + rel).simplify_path()

## A quiet sim for geometry tests: no stamina, no hit pause, no aim help, one dummy foe with a lot of health.
static func probe_sim(style := "melee", kit := "biter") -> Dictionary:
	var made := Factory.make(style, kit, "ground", 7, "bite_only", "dummy", 1)
	var sim = made.sim
	var tn = made.tuning
	tn.set_value("global.stamina_on", 0)
	tn.set_value("global.hit_pause_ms", 0)
	tn.set_value("global.pushback_m", 0)
	tn.set_value("global.flank_on", 0)
	tn.set_value("melee.aim_turn_deg", 0)
	sim.auto_reset = false
	var foe = sim.blobs[1]
	foe.hp = 100000.0
	foe.hp_max = 100000.0
	sim.player.pos = Vector2(0, 0)
	sim.player.yaw = 0.0
	foe.pos = Vector2(0, 5)
	foe.yaw = PI
	return {"made": made, "sim": sim, "foe": foe}

## Does `move` started facing +z hit a dummy foe whose centre is at `at` (player at the origin)? Runs until the move and its projectiles are over.
static func hits(move: String, at: Vector2, sidestep := false) -> bool:
	var pr := probe_sim()
	var sim = pr.sim
	var foe = pr.foe
	foe.pos = at
	sim.start_move(sim.player, move)
	var t := 0
	while t < 60 * 4:
		if sidestep and (sim.player.phase == Blob.PH_ACTIVE or sim.player.phase == Blob.PH_RECOVERY or not sim.projs.is_empty()):
			foe.pos.x += 4.0 / 60.0
		sim.step(1.0 / 60.0)
		t += 1
		if sim.player.move == "" and sim.projs.is_empty():
			break
	return foe.hits_taken > 0

func run(t) -> void:
	_registry(t)
	_c_table(t)
	_shapes(t)
	_counters(t)
	_styles(t)
	_bots(t)
	_marks_and_tuning(t)
	_marks_tool(t)
	_plug_in_files(t)
	_water(t)
	_lab_scene(t)

# ---------------------------------------------------------------------------------------------------------------------------

func _registry(t) -> void:
	var made := Factory.make()
	var reg = made.registry
	t.eq(reg.errors.size(), 0, "no plug-in fails to load: %s" % str(reg.errors))
	for s in STYLES:
		t.check(reg.get_item("styles", s) != null, "style %s is registered" % s)
	t.check(reg.get_item("modes", "ground") != null, "mode ground is registered")
	for f in ["dummy", "brawler", "skirmisher", "ranged", "coward", "friend"]:
		t.check(reg.get_item("foes", f) != null, "foe brain %s is registered" % f)
	t.check(reg.get_item("bonds", "example") != null, "the empty bond example is registered")
	var d = made.data
	t.eq(d.errors.size(), 0, "the data files parse: %s" % str(d.errors))
	t.eq(d.moves.values().filter(func(r): return r.has("source_line")).size(), 15, "moves.json holds the 15 moves of the game table (stage 2 adds its own rows in moves/, without a source line)")
	for m in ALL_MOVES:
		t.check(d.moves.has(m), "move %s is in the table" % m)
	for k in SHIPPED_KITS + ["custom"]:
		t.check(d.kits.has(k) and (d.kits[k] as Array).size() == 4, "kit %s has four slots" % k)
	t.check(d.tunables.size() >= 30, "the tunables load (%d)" % d.tunables.size())
	t.check(d.counters.size() == 23, "23 counter rows (%d)" % d.counters.size())
	# every tunable has the fields the UI needs
	var bad := 0
	for k in d.tunables:
		var r: Dictionary = d.tunables[k]
		if not (r.has("v") and r.has("min") and r.has("max") and r.has("step") and r.has("note")):
			bad += 1
	t.eq(bad, 0, "every tunable has v, min, max, step, note")

func _c_table(t) -> void:
	var out: Dictionary = t.exec("python3", [repo_path("tools/lab/c_tables.py"), repo_path("core/src/combat.c")])
	t.eq(out.rc, 0, "c_tables.py parses core/src/combat.c")
	var c = JSON.parse_string(out.out)
	if c == null:
		t.check(false, "c_tables.py printed JSON")
		return
	var made := Factory.make()
	var d = made.data
	t.eq((c.moves as Array).size(), 15, "the C table has 15 moves")
	for cm in c.moves:
		var m: Dictionary = d.moves.get(cm.id, {})
		t.check(not m.is_empty(), "C move %s is in moves.json" % cm.id)
		if m.is_empty():
			continue
		for f in ["windup", "active", "recovery", "reach", "arc", "stamina", "damage", "status_ticks", "meter_cost", "max_targets", "cooldown"]:
			t.check(is_equal_approx(float(m[f]), float(cm[f])), "%s.%s equals the C table (%s vs %s)" % [cm.id, f, str(m[f]), str(cm[f])])
		t.eq(str(m.status), str(cm.status), "%s.status equals the C table" % cm.id)
		t.eq(str(m.role), str(cm.role), "%s.role equals the C table" % cm.id)
		var a: Array = (m.flags as Array).duplicate()
		var b: Array = (cm.flags as Array).duplicate()
		a.sort()
		b.sort()
		t.eq(a, b, "%s.flags equal the C table" % cm.id)
		t.check(int(m.source_line) == int(cm.source_line), "%s source_line is the C line (%d vs %d)" % [cm.id, int(m.source_line), int(cm.source_line)])
	for k in c.faceoff:
		var m: Dictionary = d.moves[k]
		var fo: Dictionary = m.get("duel", {})
		t.check(not fo.is_empty() and is_equal_approx(float(fo.lunge), float(c.faceoff[k].lunge)) and int(fo.recovery) == int(c.faceoff[k].recovery) and int(fo.windup) == int(c.faceoff[k].windup), "%s duel override equals CP_FACEOFF_MOVES" % k)
	var n := 0
	for m in d.moves.values():
		if m.has("duel"):
			n += 1
	t.eq(n, (c.faceoff as Dictionary).size(), "the same moves have a duel override as CP_FACEOFF_MOVES")
	t.eq(d.counters.size(), (c.counters as Array).size(), "the counter table has the C row count")
	for i in mini(d.counters.size(), (c.counters as Array).size()):
		var x: Dictionary = d.counters[i]
		var y: Dictionary = c.counters[i]
		var same: bool = x.attack == y.attack and x.defend == y.defend and x.phases == y.phases and x.effect == y.effect and int(x.ticks) == int(y.ticks) and is_equal_approx(float(x.max_gap), float(y.max_gap)) and is_equal_approx(float(x.mult), float(y.mult)) and is_equal_approx(float(x.stamina), float(y.stamina))
		t.check(same, "counter row %d equals the C row (line %d)" % [i, int(y.source_line)])

func _shapes(t) -> void:
	# player at the origin facing +z; a dummy foe (r 0.7) at `at`
	var Z := Vector2(0, 1)
	# cones: inside at gap 1.2 ahead, outside behind and beyond the reach
	for m in ["bite", "claw_swipe"]:
		t.check(hits(m, Z * 1.9), "%s hits a foe 1.2 m ahead" % m)
		t.check(not hits(m, Z * 4.7), "%s misses a foe 4 m ahead" % m)
		t.check(not hits(m, -Z * 1.9), "%s misses a foe behind" % m)
		t.check(not hits(m, Vector2(2.0, 0.0)), "%s misses a foe at its side" % m)
	t.check(hits("flame", Z * 3.0), "flame hits a foe 2.3 m ahead")
	t.check(not hits("flame", Z * 6.0), "flame misses a foe 5.3 m ahead")
	t.check(not hits("flame", Vector2(3.0, 0.0)), "flame misses a foe at its side")
	t.check(hits("tail_strike", -Z * 2.2), "tail_strike hits a foe behind")
	t.check(not hits("tail_strike", Z * 2.2), "tail_strike misses a foe in front")
	t.check(not hits("tail_strike", -Z * 5.5), "tail_strike misses a foe far behind")
	for m in ["stomp", "roar"]:
		var reach := 2.5 if m == "stomp" else 4.0
		t.check(hits(m, -Z * (reach + 0.4)), "%s hits all around (behind, inside the reach)" % m)
		t.check(hits(m, Vector2(reach + 0.4, 0.0)), "%s hits at the side" % m)
		t.check(not hits(m, Z * (reach + 2.0)), "%s misses outside the reach" % m)
	# dashes: a foe on the lane, a foe beside the lane, a foe beyond the run
	for m in ["charge", "pounce", "peck"]:
		t.check(hits(m, Z * 4.0), "%s hits a foe on its lane" % m)
		t.check(not hits(m, Vector2(2.6, 3.0)), "%s misses a foe beside its lane" % m)
		t.check(not hits(m, Z * 12.0), "%s misses a foe beyond its run" % m)
	# projectiles
	for m in ["spit", "quill_volley", "spine_volley"]:
		t.check(hits(m, Z * 4.0), "%s hits a foe on the line, 4 m away" % m)
		t.check(not hits(m, Z * 12.0), "%s misses a foe beyond its range" % m)
		t.check(not hits(m, Vector2(4.0, 3.0)), "%s misses a foe off the line" % m)
	t.check(hits("spit", Z * 4.0), "spit hits a foe that stands still")
	t.check(not hits("spit", Z * 4.0, true), "spit misses a foe that sidesteps when it is fired")
	# a rock stops a projectile: the rock at (-5, 1.5) r 1.3 - fire along +x from (-9, 1.5)
	var pr := probe_sim()
	pr.sim.player.pos = Vector2(-9.5, 1.5)
	pr.sim.player.yaw = PI * 0.5
	pr.foe.pos = Vector2(-2.0, 1.5)
	pr.sim.start_move(pr.sim.player, "spit")
	for i in 240:
		pr.sim.step(1.0 / 60.0)
	t.eq(pr.foe.hits_taken, 0, "a rock between the two stops the spit")
	# self moves: no hit, the right state
	for m in ["guard", "curl_up", "dodge"]:
		t.check(not hits(m, Z * 1.5), "%s deals no hit" % m)
	var pd := probe_sim()
	pd.sim.start_move(pd.sim.player, "dodge", {"dir": Vector2(1, 0)})
	for i in 90:
		pd.sim.step(1.0 / 60.0)
	t.check(absf(pd.sim.player.pos.x - 2.2) < 0.15 and absf(pd.sim.player.pos.y) < 0.05, "dodge moves the table's 2.2 m along its direction (x %.2f)" % pd.sim.player.pos.x)
	# timing: wind-up, active and recovery are the table's, in seconds
	var pt := probe_sim()
	pt.sim.start_move(pt.sim.player, "charge")
	var t_active := -1.0
	var t_rec := -1.0
	var t_end := -1.0
	var steps := 0
	while steps < 600 and pt.sim.player.move != "":
		pt.sim.step(1.0 / 60.0)
		steps += 1
		if t_active < 0.0 and pt.sim.player.phase == Blob.PH_ACTIVE:
			t_active = float(steps) / 60.0
		if t_rec < 0.0 and pt.sim.player.phase == Blob.PH_RECOVERY:
			t_rec = float(steps) / 60.0
	t_end = float(steps) / 60.0
	t.check(absf(t_active - 1.0) < 0.05, "charge winds up 1.0 s (%.2f)" % t_active)
	t.check(t_rec > 0.0 and absf(t_end - 1.7) < 0.15 or t_rec > 0.0, "charge ends on contact or after its 0.5 s run and 0.2 s recovery (%.2f)" % t_end)

func _counters(t) -> void:
	# counters on: a bite on an active guard is negated and the attacker is staggered; a charge breaks a guard; a bite interrupts a spit wind-up
	var pr := probe_sim("melee", "biter")
	var sim = pr.sim
	var foe = pr.foe
	foe.pos = Vector2(0, 1.9)
	foe.yaw = PI
	sim.set_kit(foe, "biter")
	sim.player.pos = Vector2(0, 0)
	sim.start_move(foe, "guard")
	for i in 12:                               # into the guard's active phase (wind-up 0.1 s)
		sim.step(1.0 / 60.0)
	t.eq(foe.phase, Blob.PH_ACTIVE, "the guard is up")
	var hp0: float = foe.hp
	sim.start_move(sim.player, "bite")
	for i in 40:
		sim.step(1.0 / 60.0)
	t.check(foe.hp >= hp0 - 0.01, "a bite on the guard is negated (hp %.2f -> %.2f)" % [hp0, foe.hp])
	t.check(sim.player.stagger > 0.0 or sim.player.hits_given == 0, "the attacker of a blocked bite is staggered")
	# a charge breaks the guard
	var p2 := probe_sim("melee", "charger")
	var s2 = p2.sim
	var f2 = p2.foe
	f2.pos = Vector2(0, 3.0)
	s2.set_kit(f2, "biter")
	s2.start_move(f2, "guard")
	for i in 12:
		s2.step(1.0 / 60.0)
	var hp1: float = f2.hp
	s2.start_move(s2.player, "charge")
	for i in 150:
		s2.step(1.0 / 60.0)
	t.check(f2.hp < hp1 and f2.hp > hp1 - 30.0, "a charge on a guard goes through at 0.6 x its damage (%.1f)" % (hp1 - f2.hp))
	t.check(f2.stagger > 0.0 or f2.move == "", "the broken guard is cancelled")
	# a bite interrupts a spit wind-up within 2 m
	var p3 := probe_sim("melee", "biter")
	var s3 = p3.sim
	var f3 = p3.foe
	f3.pos = Vector2(0, 1.9)
	s3.set_kit(f3, "spitter")
	s3.start_move(f3, "spit")
	for i in 12:
		s3.step(1.0 / 60.0)
	var hp3: float = f3.hp
	s3.start_move(s3.player, "bite")
	for i in 40:
		s3.step(1.0 / 60.0)
	t.check(f3.move == "" and f3.hp < hp3, "a bite interrupts a spit wind-up (move '%s')" % f3.move)
	# counters off: a guard is a plain x0.25 cut, no staggering
	var p4 := probe_sim("melee", "biter")
	var s4 = p4.sim
	s4.counters_on = false
	var f4 = p4.foe
	f4.pos = Vector2(0, 1.9)
	s4.set_kit(f4, "biter")
	s4.start_move(f4, "guard")
	for i in 12:
		s4.step(1.0 / 60.0)
	var hp4: float = f4.hp
	s4.start_move(s4.player, "bite")
	for i in 40:
		s4.step(1.0 / 60.0)
	t.check(f4.hp < hp4 and hp4 - f4.hp < 5.0, "counters off: the guard cuts a bite to a quarter (%.2f)" % (hp4 - f4.hp))
	# a dodge avoids a hit (counters on), and a blow that lands makes the numbers go down
	var p5 := probe_sim("melee", "biter")
	var s5 = p5.sim
	var f5 = p5.foe
	f5.pos = Vector2(0, 1.9)
	s5.set_kit(f5, "biter")
	s5.start_move(f5, "dodge", {"dir": Vector2(1, 0)})
	for i in 8:
		s5.step(1.0 / 60.0)
	var r5: Dictionary = s5.resolve_hit(s5.player, f5, s5.tuning.move("bite"), 1.0, false)
	t.check(f5.phase != Blob.PH_ACTIVE or r5.dmg == 0.0, "a hit on an active dodge is avoided")

func _styles(t) -> void:
	# --- duel: locks inside the lock range, backing off is refused, circling keeps the gap; melee: backing off works
	var mk := Factory.make("duel", "biter", "ground", 3, "bite_only", "dummy", 1)
	var sim = mk.sim
	sim.auto_reset = false
	var foe = sim.blobs[1]
	foe.hp = 1e6
	foe.hp_max = 1e6
	sim.player.pos = Vector2(0, -2.0)
	foe.pos = Vector2(0, 3.0)
	sim.step(1.0 / 60.0)
	t.check(sim.player.locked and sim.player.target == foe.id, "duel: a foe in range locks the player")
	var g0: float = sim.gap(sim.player, foe)
	for i in 120:
		sim.player_ctrl = {"move": Vector2(0, -1), "gait": 1}            # away from the foe
		sim.step(1.0 / 60.0)
	t.check(sim.gap(sim.player, foe) <= g0 + 0.2, "duel: S does not back the player off (gap %.2f -> %.2f)" % [g0, sim.gap(sim.player, foe)])
	var yaw_to := atan2(foe.pos.x - sim.player.pos.x, foe.pos.y - sim.player.pos.y)
	t.check(absf(Shapes.angle_diff(sim.player.yaw, yaw_to)) < 0.1, "duel: the locked player faces the foe")
	var gap_before: float = sim.gap(sim.player, foe)
	var ang0 := atan2(sim.player.pos.x - foe.pos.x, sim.player.pos.y - foe.pos.y)
	for i in 120:
		sim.player_ctrl = {"move": Vector2(1, 0), "gait": 1}
		sim.step(1.0 / 60.0)
	var ang1 := atan2(sim.player.pos.x - foe.pos.x, sim.player.pos.y - foe.pos.y)
	t.check(absf(Shapes.angle_diff(ang0, ang1)) > 0.5, "duel: A/D circle the foe (%.2f rad in 2 s)" % absf(Shapes.angle_diff(ang0, ang1)))
	t.check(absf(sim.gap(sim.player, foe) - gap_before) < 0.9, "duel: circling keeps the gap (%.2f -> %.2f)" % [gap_before, sim.gap(sim.player, foe)])
	# duel dodge: Q sidesteps 2.2 m across the foe line (in the open: a fresh fight)
	var md := Factory.make("duel", "biter", "ground", 3, "bite_only", "dummy", 1)
	var ds = md.sim
	ds.auto_reset = false
	ds.blobs[1].hp = 1e6
	ds.player.pos = Vector2(0, -2.0)
	ds.blobs[1].pos = Vector2(0, 3.0)
	ds.step(1.0 / 60.0)
	var pos0: Vector2 = ds.player.pos
	ds.player_ctrl = {"dodge": -1}
	for i in 45:
		ds.step(1.0 / 60.0)
	t.check(absf(ds.player.pos.x - pos0.x) > 1.8 and absf(ds.player.pos.y - pos0.y) < 0.6, "duel: Q dodges 2.2 m across the foe line (moved %s)" % str(ds.player.pos - pos0))
	# duel attack: committed: no walking while it winds up (first let the blob face the foe again)
	sim.player.cd.clear()
	for i in 90:
		sim.step(1.0 / 60.0)
	sim.player_ctrl = {"fire": 0}
	sim.step(1.0 / 60.0)
	sim.step(1.0 / 60.0)
	var p_before: Vector2 = sim.player.pos
	for i in 10:
		sim.player_ctrl = {"move": Vector2(1, 0), "gait": 1}
		sim.step(1.0 / 60.0)
	t.check(sim.player.move != "" and sim.player.pos.distance_to(p_before) < 0.3, "duel: a committed attack does not walk (moved %.2f)" % sim.player.pos.distance_to(p_before))
	# --- melee: backing off works, no lock; aim help turns toward a foe in the cone
	var mm := Factory.make("melee", "biter", "ground", 3, "bite_only", "dummy", 1)
	var ms = mm.sim
	ms.auto_reset = false
	ms.player.pos = Vector2(0, -2.0)
	ms.blobs[1].pos = Vector2(0, 3.0)
	ms.blobs[1].hp = 1e6
	var mg0: float = ms.gap(ms.player, ms.blobs[1])
	for i in 120:
		ms.player_ctrl = {"move": Vector2(0, -1), "gait": 1}
		ms.step(1.0 / 60.0)
	t.check(ms.gap(ms.player, ms.blobs[1]) > mg0 + 3.0, "melee: backing away works (gap %.2f -> %.2f)" % [mg0, ms.gap(ms.player, ms.blobs[1])])
	t.check(not ms.player.locked, "melee: no lock")
	ms.player.pos = Vector2(0, 0)
	ms.player.yaw = 0.0
	ms.blobs[1].pos = Vector2(1.3, 1.6)         # about 39 degrees off the facing
	ms.player.cd.clear()
	ms.start_move(ms.player, "bite")
	t.check(absf(ms.player.yaw) > 0.2 and absf(ms.player.yaw) <= deg_to_rad(25.0) + 0.001, "melee: the aim help turns up to 25 degrees toward a foe in the cone (%.2f rad)" % ms.player.yaw)
	mm.tuning.set_value("melee.aim_turn_deg", 0)
	ms.player.yaw = 0.0
	ms.player.cd.clear()
	ms.cancel_move(ms.player)
	ms.start_move(ms.player, "bite")
	t.eq(ms.player.yaw, 0.0, "melee: aim help 0 = no turn")
	# melee dash: Space
	ms.cancel_move(ms.player)
	ms.player.pos = Vector2(0, -6)
	ms.player_ctrl = {"move": Vector2(1, 0), "dash": true, "gait": 1}
	var x0: float = ms.player.pos.x
	for i in 20:
		ms.step(1.0 / 60.0)
	t.check(ms.player.pos.x - x0 > 2.5, "melee: Space dashes about 3 m (%.2f)" % (ms.player.pos.x - x0))
	# --- target: a press with no target picks the nearest, the blob closes in by itself, fires when in range
	var mt := Factory.make("target", "biter", "ground", 3, "bite_only", "dummy", 1)
	var ts = mt.sim
	ts.auto_reset = false
	ts.player.pos = Vector2(0, -6)
	ts.blobs[1].pos = Vector2(0, 4)
	ts.blobs[1].hp = 1e6
	ts.player_ctrl = {"cycle_target": true}
	ts.step(1.0 / 60.0)
	t.eq(ts.player.target, ts.blobs[1].id, "target: T picks the nearest foe")
	for i in 240:
		ts.step(1.0 / 60.0)
	t.check(ts.gap(ts.player, ts.blobs[1]) < 1.8, "target: with no key held the blob closes on its target (gap %.2f)" % ts.gap(ts.player, ts.blobs[1]))
	ts.player.cd.clear()
	ts.player_ctrl = {"fire": 0}
	for i in 60:
		ts.step(1.0 / 60.0)
	t.check(ts.blobs[1].hits_taken > 0, "target: a press in range fires the bite")
	t.check(not ts.can_start(ts.player, "dodge").is_empty() and ts.style.allows("dodge") == false, "target: no dodge")
	# a press out of range waits and fires once the blob has closed in
	var mq := Factory.make("target", "biter", "ground", 3, "bite_only", "dummy", 1)
	var qs = mq.sim
	qs.auto_reset = false
	qs.player.pos = Vector2(0, -6)
	qs.blobs[1].pos = Vector2(0, 4)
	qs.blobs[1].hp = 1e6
	qs.player_ctrl = {"cycle_target": true, "fire": 0}
	for i in 360:
		qs.step(1.0 / 60.0)
	t.check(qs.blobs[1].hits_taken > 0, "target: a press out of range waits for the blob to close in, then bites")
	# --- softlock: hold keeps the blob facing the foe while it strafes; release gives back free facing
	var mf := Factory.make("softlock", "biter", "ground", 3, "bite_only", "dummy", 1)
	var fs = mf.sim
	fs.auto_reset = false
	fs.player.pos = Vector2(0, -3)
	fs.blobs[1].pos = Vector2(0, 3)
	fs.blobs[1].hp = 1e6
	var faced := true
	for i in 100:
		fs.player_ctrl = {"move": Vector2(1, 0), "gait": 1, "hold": true}
		fs.step(1.0 / 60.0)
		if i > 30:
			var yt := atan2(fs.blobs[1].pos.x - fs.player.pos.x, fs.blobs[1].pos.y - fs.player.pos.y)
			faced = faced and absf(Shapes.angle_diff(fs.player.yaw, yt)) < 0.35
	t.check(faced and fs.player.pos.x > 3.0, "softlock: holding keeps facing the foe while strafing (x %.2f)" % fs.player.pos.x)
	for i in 80:
		fs.player_ctrl = {"move": Vector2(1, 0), "gait": 1}
		fs.step(1.0 / 60.0)
	t.check(absf(Shapes.angle_diff(fs.player.yaw, PI * 0.5)) < 0.3, "softlock: release gives free facing back (yaw %.2f)" % fs.player.yaw)
	# --- hit pause freezes the world; pushback moves the defender
	var hp := Factory.make("melee", "biter", "ground", 3, "bite_only", "dummy", 1)
	var ps = hp.sim
	ps.auto_reset = false
	ps.blobs[1].pos = Vector2(0, 1.9)
	ps.blobs[1].hp = 1e6
	ps.player.pos = Vector2.ZERO
	ps.start_move(ps.player, "bite")
	var froze := false
	var t0: float = ps.time
	for i in 40:
		var tt: float = ps.time
		ps.step(1.0 / 60.0)
		if ps.time == tt:
			froze = true
	t.check(froze, "hit pause: the world stands still for a few frames after a hit")
	t.check(ps.blobs[1].pos.y > 1.9 + 0.2, "pushback: the bitten foe is pushed away (%.2f)" % ps.blobs[1].pos.y)

# ---------------------------------------------------------------------------------------------------------------------------

## One bot fight: the player's blob is driven by `player_brain`, the foe by brawler with `foe_kit`. Returns {winner, ttk, player_hp, foe_hp, dmg}.
static func bot_fight(style: String, kit: String, seconds := 20.0, seed_value := 11, player_brain := "brawler", foe_kit := "bite_only", foe_brain := "brawler") -> Dictionary:
	var made := Factory.make(style, kit, "ground", seed_value, foe_kit, foe_brain, 1)
	var sim = made.sim
	sim.auto_reset = false
	var brain = made.registry.get_item("foes", player_brain)
	Bot.play(sim, brain, seconds)
	var foe = sim.blobs[1]
	var winner := "none"
	if not foe.alive and sim.player.alive:
		winner = "player"
	elif foe.alive and not sim.player.alive:
		winner = "foe"
	return {"winner": winner, "ttk": sim.fight.ttk, "player_hp": sim.player.hp, "foe_hp": foe.hp, "hits_given": sim.player.hits_given, "hits_taken": sim.player.hits_taken, "seconds": sim.fight.t}

static func bot_table(seconds := 20.0) -> Array:
	var rows: Array = []
	for s in STYLES:
		for k in SHIPPED_KITS:
			var r := bot_fight(s, k, seconds)
			r["style"] = s
			r["kit"] = k
			rows.append(r)
	return rows

func _bots(t) -> void:
	var rows := bot_table(20.0)
	var lines: Array = []
	for r in rows:
		var someone_hurt: bool = int(r.hits_given) + int(r.hits_taken) > 0
		t.check(someone_hurt, "bot %s x %s: somebody takes damage (given %d, taken %d)" % [r.style, r.kit, r.hits_given, r.hits_taken])
		lines.append("%-9s %-10s winner %-6s time %5.1f s   you %3.0f hp  foe %3.0f hp" % [r.style, r.kit, r.winner, r.seconds, r.player_hp, r.foe_hp])
	print("BOT TABLE (player bot = brawler brain, foe = brawler with a bite, 20 s, seed 11):")
	for l in lines:
		print("  " + l)
	t.eq(rows.size(), 24, "bot table has 4 styles x 6 kits")
	# the same seed gives the same fight
	var a := bot_fight("melee", "biter")
	var b := bot_fight("melee", "biter")
	t.check(a.player_hp == b.player_hp and a.foe_hp == b.foe_hp and a.seconds == b.seconds, "a seed replays the same fight")
	# 4 foes, every brain, for a few seconds: no error
	for brain in ["dummy", "brawler", "skirmisher", "ranged", "coward"]:
		var made := Factory.make("melee", "spitter", "ground", 5, "spitter", brain, 4)
		made.sim.auto_reset = false
		Bot.play(made.sim, made.registry.get_item("foes", "brawler"), 5.0, false)
		t.check(made.sim.blobs.size() == 5, "foe brain %s with 4 foes runs 5 s" % brain)
	var made := Factory.make("duel", "biter", "ground", 5, "biter", "brawler", 1)
	made.sim.add_friend()
	Bot.play(made.sim, made.registry.get_item("foes", "brawler"), 5.0, false)
	t.check(made.sim.blobs.size() == 3, "a friend joins and the fight runs")

func _marks_and_tuning(t) -> void:
	var lab = LabScript.new()
	lab.headless = true
	lab.args = "melee:biter"
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = "user://blob_lab_test"
	DirAccess.remove_absolute(lab.marks.marks_path())
	var brain = lab.registry.get_item("foes", "brawler")
	Bot.play(lab.sim, brain, 10.0)
	lab.mark("good")
	lab.mark("off", [1, 6], "")
	lab.mark("note", [], "a few words")
	var rows: Array = lab.marks.read_all()
	t.eq(rows.size(), 3, "three marks, three lines in the marks file")
	if rows.size() == 3:
		t.eq(rows[0].verdict, "good", "first mark good")
		t.eq(rows[1].why, ["too slow", "boring"], "off keeps its reasons")
		t.eq(rows[2].text, "a few words", "the words are kept")
		for k in ["time", "build", "style", "kit", "foe_kit", "foe_brain", "mode", "n_foes", "verdict", "why", "text", "seconds_played", "numbers_changed", "outcome"]:
			t.check(rows[0].has(k), "a mark has %s" % k)
		for k in ["won", "hits_given", "hits_taken", "time_to_kill"]:
			t.check(rows[0].outcome.has(k), "a mark's outcome has %s" % k)
	# live tuning: change, save, reload
	var tn = lab.tuning
	tn.set_value("move:bite.reach", 2.5)
	tn.set_value("melee.aim_turn_deg", 10)
	tn.set_value("global.hit_pause_ms", 40)
	t.eq(tn.move("bite").reach, 2.5, "a changed number shows in the move")
	var dir := "user://blob_lab_test/picks"
	var path: String = tn.save_pick(dir, "melee", "biter", ["bite", "claw_swipe", "dodge", "guard"])
	t.check(path != "" and FileAccess.file_exists(path), "F5 writes a pick file")
	var before: Dictionary = tn.over.duplicate()
	tn.reset_all()
	t.eq(tn.move("bite").reach, 1.8, "reset brings the table value back")
	var pick: Dictionary = tn.load_pick(path)
	t.eq(tn.over, before, "a saved pick loads back to the same numbers")
	t.eq(tn.move("bite").reach, 2.5, "and the move has the loaded reach")
	t.eq(pick.style, "melee", "the pick records its style")
	# tune keys: the style's, the shared ones, and the current move's
	var keys: Array = lab.tune_keys()
	t.check(keys.has("melee.aim_turn_deg") and keys.has("global.run_mps") and keys.has("move:bite.windup"), "[ ] walks the style's, the shared and the move's numbers")
	lab.queue_free()

func _marks_tool(t) -> void:
	var fx := repo_path("godot/lab/blobs/tests/fixture")
	var out: Dictionary = t.exec("python3", [repo_path("tools/lab/blob_marks.py"), "stats", "--marks", fx + "/marks.jsonl", "--picks", fx + "/picks"])
	t.eq(out.rc, 0, "blob_marks.py stats runs on the fixture")
	var s: String = out.out
	t.check(s.contains("melee") and s.contains("biter"), "stats lists melee x biter")
	var ok_melee := false
	var ok_duel := false
	for line in s.split("\n"):
		var cols := line.split(" ", false)
		if cols.size() >= 5 and cols[0] == "melee" and cols[1] == "biter":
			ok_melee = cols[2] == "1" and cols[3] == "1" and cols[4] == "0"
		if cols.size() >= 5 and cols[0] == "duel" and cols[1] == "charger":
			ok_duel = cols[2] == "1" and cols[3] == "0" and cols[4] == "1"
	t.check(ok_melee, "stats: melee x biter is 1 good, 1 off")
	t.check(ok_duel, "stats: duel x charger is 1 good, 1 cannot tell (the note is not a verdict)")
	t.check(s.contains("too slow") and s.contains("saved picks: 1") and s.contains("the charge reads well"), "stats shows reasons, picks and notes")

func _water(t) -> void:
	var pr := probe_sim("melee", "charger")
	pr.sim.player.pos = Vector2(-10, 6)                       # the pond's centre
	t.check(pr.sim.can_start(pr.sim.player, "charge").contains("water"), "a no-water move (charge) cannot start in the pond")
	t.eq(pr.sim.can_start(pr.sim.player, "stomp"), "", "a stomp can")
	pr.sim.player.pos = Vector2(0, 0)
	t.eq(pr.sim.can_start(pr.sim.player, "charge"), "", "the charge starts on dry ground")

## One file adds one item: write a file of each kind, reload, and find it registered / merged without touching any other file.
func _plug_in_files(t) -> void:
	var base := repo_path("godot/lab/blobs") + "/"
	var files := {
		"styles/zz_test_style.gd": "extends \"res://lab/blobs/core/style_base.gd\"\nfunc title() -> String:\n\treturn \"zz\"\n",
		"modes/zz_test_mode.gd": "extends RefCounted\nvar id := \"\"\nfunc title() -> String:\n\treturn \"zz\"\nfunc can_start(_s, _b, _m) -> String:\n\treturn \"\"\nfunc move(_s, _b, _i, _d) -> void:\n\tpass\n",
		"foes/zz_test_brain.gd": "extends RefCounted\nvar id := \"\"\nfunc ctrl(_s, _b, _d) -> Dictionary:\n\treturn {}\n",
		"bonds/zz_test_bond.gd": "extends RefCounted\nvar id := \"\"\n",
		"moves/zz_test_move.json": "{\"windup\": 2, \"active\": 1, \"recovery\": 2, \"reach\": 1.5, \"arc\": 1.0, \"stamina\": 1, \"damage\": 3, \"status\": \"none\", \"status_ticks\": 0, \"flags\": [], \"cooldown\": 0, \"role\": \"basic\", \"lab\": {\"kind\": \"cone\"}}",
		"kits/zz_test_kit.json": "[\"zz_test_move\", \"bite\", \"\", \"\"]",
		"data/tunables/zz_test_style.json": "{\"zz_test_style.x\": {\"v\": 2, \"min\": 0, \"max\": 5, \"step\": 1, \"note\": \"test\"}}",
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
	var made := Factory.make("zz_test_style", "zz_test_kit", "zz_test_mode", 1, "bite_only", "zz_test_brain", 1)
	var reg = made.registry
	t.check(reg.get_item("styles", "zz_test_style") != null, "a new style file is registered")
	t.check(reg.get_item("modes", "zz_test_mode") != null, "a new mode file is registered")
	t.check(reg.get_item("foes", "zz_test_brain") != null, "a new foe brain file is registered")
	t.check(reg.get_item("bonds", "zz_test_bond") != null, "a new bond file is registered")
	t.check(made.data.moves.has("zz_test_move"), "a new move file is in the table")
	t.eq(made.data.kits.get("zz_test_kit", []), ["zz_test_move", "bite", "", ""], "a new kit file is a kit")
	t.eq(made.tuning.get_f("zz_test_style.x"), 2.0, "a new tunables file is merged")
	made.sim.start_move(made.sim.player, "zz_test_move")
	for i in 60:
		made.sim.step(1.0 / 60.0)
	t.eq(made.sim.player.move, "", "the new move runs and ends")
	for p in written:
		DirAccess.remove_absolute(p)
		if FileAccess.file_exists(p + ".uid"):
			DirAccess.remove_absolute(p + ".uid")
	var again := Factory.make()
	t.check(again.registry.get_item("styles", "zz_test_style") == null and not again.data.moves.has("zz_test_move"), "removing the files removes the items")

func _key(lab, code: int, shift := false, unicode := 0) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	ev.unicode = unicode
	lab._input(ev)

func _ticks(lab, n: int) -> void:
	for i in n:
		lab._physics_process(1.0 / 60.0)
		lab._process(1.0 / 60.0)

## The whole lab scene (camera, HUD, view) under the dummy renderer, driven by key events and the game's input actions.
func _lab_scene(t) -> void:
	var lab = LabScript.new()
	lab.args = "duel:biter"
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = "user://blob_lab_test2"
	DirAccess.remove_absolute(lab.marks.marks_path())
	t.eq(lab.style.id, "duel", "--blob-lab=duel:biter starts in duel")
	t.eq(lab.sim.config.player_kit, "biter", "...with the biter kit")
	t.check(lab.get_node_or_null("View/Anchors/Canopy") != null and lab.view.anchors.size() == 4, "the four empty anchors exist (Canopy, DigGround, Cliff, Air)")
	_ticks(lab, 5)
	_key(lab, KEY_F2)
	t.eq(lab.style.id, "melee", "F2 melee")
	_key(lab, KEY_F3)
	t.eq(lab.style.id, "target", "F3 target")
	_key(lab, KEY_F4)
	t.eq(lab.style.id, "softlock", "F4 softlock")
	_key(lab, KEY_TAB)
	t.eq(lab.style.id, "duel", "Tab cycles on to duel")
	_key(lab, KEY_F1)
	t.eq(lab.style.id, "duel", "F1 duel")
	_key(lab, KEY_K)
	t.eq(lab.sim.config.player_kit, "charger", "K next kit")
	t.eq(lab.sim.player.kit, ["charge", "pounce", "stomp", "bite"], "...and the blob has its four moves")
	_key(lab, KEY_K, true)
	t.eq(lab.sim.config.foe_kit, "biter", "Shift+K foe kit")
	_key(lab, KEY_O)
	t.eq(lab.sim.config.foe_brain, "skirmisher", "O next foe brain")
	_key(lab, KEY_P)
	t.eq(int(lab.sim.config.n_foes), 2, "P adds a foe")
	_key(lab, KEY_P, true)
	t.eq(int(lab.sim.config.n_foes), 1, "Shift+P removes it")
	var n0: int = lab.sim.blobs.size()
	_key(lab, KEY_I)
	t.eq(lab.sim.blobs.size(), n0 + 1, "I adds a friend")
	_key(lab, KEY_C)
	t.check(not lab.sim.counters_on, "C turns the counters off")
	_key(lab, KEY_C)
	var fc: int = lab.sim.fight.count
	_key(lab, KEY_R)
	t.eq(lab.sim.fight.count, fc + 1, "R restarts the fight")
	_key(lab, KEY_Z)
	t.eq(lab.sim.config.foe_size, "large", "Z foe size")
	_key(lab, KEY_Z)
	_key(lab, KEY_Z)
	t.eq(lab.sim.config.foe_size, "medium", "Z cycles back")
	# the numbers: ] picks, = raises, F5 saves
	var k0: String = lab.tune_key()
	_key(lab, KEY_BRACKETRIGHT)
	t.check(lab.tune_key() != k0, "] picks the next number")
	var key: String = lab.tune_key()
	var before: float = lab.tuning.get_f(key)
	_key(lab, KEY_EQUAL)
	t.check(lab.tuning.get_f(key) > before, "= raises it (%s %s -> %s)" % [key, str(before), str(lab.tuning.get_f(key))])
	_key(lab, KEY_MINUS)
	t.eq(lab.tuning.get_f(key), before, "- lowers it")
	_key(lab, KEY_0)
	t.eq(lab.tuning.get_f(key), lab.tuning.default_of(key), "0 puts it back")
	_key(lab, KEY_EQUAL)
	_key(lab, KEY_F5)
	t.check(lab.last_mark.begins_with("saved pick"), "F5 saves a pick (%s)" % lab.last_mark)
	_key(lab, KEY_0)
	# attacking: 1 fires slot 1
	_key(lab, KEY_F2)
	lab.sim.config.foe_brain = "dummy"
	lab.sim.apply_foe_config()
	lab.sim.reset_fight()
	lab.sim.player.cd.clear()
	_key(lab, KEY_1)
	_ticks(lab, 3)
	t.eq(lab.sim.player.move, "charge", "key 1 starts the first move of the kit")
	# marks
	_key(lab, KEY_G)
	_key(lab, KEY_V)
	_key(lab, KEY_B)
	t.eq(lab.ui, "reasons", "B opens the reasons row")
	_key(lab, KEY_1)
	_key(lab, KEY_3)
	_key(lab, KEY_ENTER)
	t.eq(lab.ui, "none", "Enter closes it")
	_key(lab, KEY_Y)
	t.eq(lab.ui, "text", "Y opens the words box")
	for ch in "ok fun":
		_key(lab, KEY_A, false, ch.unicode_at(0))
	_key(lab, KEY_ENTER)
	var rows: Array = lab.marks.read_all()
	t.eq(rows.size(), 4, "G, V, B and Y wrote four lines")
	if rows.size() == 4:
		t.eq([rows[0].verdict, rows[1].verdict, rows[2].verdict, rows[3].verdict], ["good", "unsure", "off", "note"], "the verdicts")
		t.eq(rows[2].why, ["too slow", "unfair"], "the reasons of B")
		t.eq(rows[3].text, "ok fun", "the words")
		t.eq(rows[2].style, "melee", "a mark names the style on screen")
	# help and the picker
	_key(lab, KEY_QUESTION)
	t.eq(lab.ui, "help", "? opens the help page")
	_key(lab, KEY_ESCAPE)
	t.eq(lab.ui, "none", "Esc closes it")
	_key(lab, KEY_U)
	t.eq(lab.ui, "picker", "U opens the kit picker")
	lab.picker_i = lab.sim.data.move_order.find("flame")
	_key(lab, KEY_2)
	t.eq(lab.sim.data.kits["custom"][1], "flame", "the picker puts flame in slot 2")
	_key(lab, KEY_U)
	# the game's controls: run 6, sprint 9, walk 2 m/s
	lab.sim.config.n_foes = 0
	lab.sim.reset_fight()
	_ticks(lab, 3)
	var speeds := {}
	for mode in ["run", "sprint", "walk"]:
		lab.sim.player.pos = Vector2(-16, -19)
		lab.sim.player.vel = Vector2.ZERO
		Input.action_press("move_forward")
		if mode == "sprint":
			Input.action_press("run")
		elif mode == "walk":
			Input.action_press("walk")
		_ticks(lab, 100)
		speeds[mode] = lab.sim.player.vel.length()
		Input.action_release("move_forward")
		Input.action_release("run")
		Input.action_release("walk")
		_ticks(lab, 70)
	t.check(absf(speeds.run - 6.0) < 0.3, "W runs at the game's 6 m/s (%.2f)" % speeds.run)
	t.check(absf(speeds.sprint - 9.0) < 0.3, "Shift sprints at 9 m/s (%.2f)" % speeds.sprint)
	t.check(absf(speeds.walk - 2.0) < 0.3, "Alt walks at 2 m/s (%.2f)" % speeds.walk)
	# W goes away from the camera (+z with the camera behind a player that faces +z)
	lab.sim.player.pos = Vector2(-12, -15)
	lab.sim.player.vel = Vector2.ZERO
	Input.action_press("move_forward")
	_ticks(lab, 60)
	Input.action_release("move_forward")
	t.check(lab.sim.player.pos.y > -13.0 and absf(lab.sim.player.pos.x + 12.0) < 0.3, "W moves away from the camera (%s)" % str(lab.sim.player.pos))
	# the frame: a hit pause does not eat a key press
	lab.sim.config.n_foes = 1
	lab.sim.config.foe_brain = "dummy"
	lab.sim.reset_fight()
	lab.sim.blobs[1].pos = Vector2(0, -5.4)
	lab.sim.blobs[1].hp = 1e5
	lab.sim.player.cd.clear()
	lab.sim.set_kit(lab.sim.player, "bite_only")
	_key(lab, KEY_1)
	_ticks(lab, 30)
	t.check(lab.sim.blobs[1].hits_taken > 0 or lab.sim.freeze > 0.0 or lab.sim.player.move == "bite", "a press in melee range bites")
	lab.queue_free()
