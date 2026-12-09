extends RefCounted
# Movement eval (devtools/zoo/motion_eval_core.gd, docs/briefs/motion-eval.md): the bodies are valid and repeatable, a case has every key,
# and EVERY broken check fires on a planted fault (a real recorded run with one thing broken by hand) and not less than on the clean run.

const CHECKS := ["foot_under", "foot_float", "foot_slide", "knee_flip", "overstretch", "legs_cross", "leg_in_body", "body_in_terrain",
	"accel_spike", "stalled", "far_from_core", "nan", "hover", "dig_still", "dig_no_reach", "face_foe", "fight_slide", "windup_plant"]

func _frames(res: Dictionary, chk: String) -> int:
	return int(res.broken[chk].frames)

# A stand-in for the zoo's StageWorld: only what the course ops call.
class FakeSw:
	extends RefCounted
	var orders: Array = []
	var cur: Dictionary = {}
	var world := FakeWorld.new()
	func queue_order(o: Dictionary) -> void:
		orders.append(o)
	func debug_now(_d: Dictionary) -> int:
		orders.append({"debug": true})
		return 0

class FakeWorld:
	extends RefCounted
	func state() -> Dictionary:
		return {}

static func _state(foe_phase: int, foe_tick: int, hit := false) -> Dictionary:
	return {"entities": [{"x": 0.0, "z": 0.0}], "combat": {
		"fighters": [{"world_id": 0, "alive": true, "phase": 0, "phase_tick": 0}, {"world_id": 1, "alive": true, "phase": foe_phase, "phase_tick": foe_tick}],
		"events": [{"type": 1, "a": 1, "b": 0}] if hit else []}}

static func _presses(sw: FakeSw, verb: int) -> int:
	var n := 0
	for o in sw.orders:
		if int(o.get("verb", -1)) == verb:
			n += 1
	return n

func run(t) -> void:
	var Bodies = load("res://devtools/zoo/motion_bodies.gd")
	var Core = load("res://devtools/zoo/motion_eval_core.gd")
	# ---- bodies
	var bad := 0
	for k in 200:
		var g: Dictionary = Bodies.make(1000 + 37 * k)
		if not Bodies.validate(g).ok:
			bad += 1
		if k < 20 and Bodies.make(1000 + 37 * k) != g:
			bad += 1000
	t.eq(bad, 0, "200 generated bodies pass the creator's validator and repeat from their seed")
	t.eq(Bodies.bank_ids().size(), Bodies.BANK_COUNT, "the bank has its 60 bodies")
	t.eq(Bodies.bank_ids(), Bodies.bank_ids(), "the bank is a fixed list")
	t.eq(Bodies.fixed_ids().size(), 24, "fixed = 2 starters + 7 zoo bodies + 15 canon builds")
	var lens := {}
	for s in Bodies.bank_seeds():
		var g2: Dictionary = Bodies.make(int(s))
		var legs := 0
		for p in g2.parts:
			if str(p.type) in ["pata", "zanca", "pezuna"]:
				legs += 2
		lens[legs] = true
	t.check(lens.has(0) and lens.has(2) and lens.has(4) and lens.has(8), "the bank covers 0, 2, 4 and 8 legs")
	t.eq(Core.run_case(t.root, "zoo:hero", "death").get("not_covered", ""), "A213 ragdoll does not exist yet", "death is reported as not covered")
	# ---- one real case
	var res: Dictionary = Core.run_case(t.root, "bank:20261207", "flat_walk", 120, [1])
	for key in ["broken", "n_broken", "plausible", "plausibility", "l0", "frames", "body", "course", "_rec"]:
		t.check(res.has(key), "case has %s" % key)
	if not res.has("_rec"):
		return
	for chk in CHECKS:
		t.check(res.broken.has(chk), "broken check %s is reported" % chk)
	var rec: Dictionary = res._rec
	var legs: Array = res._legs
	var l0: Dictionary = res._l0
	var genome: Dictionary = res._genome
	var ground := func(x: float, z: float) -> float: return 5.0         # the flat_walk course
	var n: int = rec.states.size()
	t.check(n > 100 and legs.size() >= 2, "the recorded case has frames and legs (%d, %d)" % [n, legs.size()])
	var clean: Dictionary = Core.evaluate(rec.duplicate(true), legs, ground, res._sc, res._cfg, genome, l0.duplicate(true), "flat_walk")
	# ---- planted faults: each one on a fresh copy of the clean run
	var plant := func(chk: String, edit: Callable, m_edit: Callable = Callable(), course := "flat_walk") -> void:
		var r: Dictionary = rec.duplicate(true)
		var m: Dictionary = l0.duplicate(true)
		edit.call(r)
		if m_edit.is_valid():
			m_edit.call(m)
		var out: Dictionary = Core.evaluate(r, legs, ground, res._sc, res._cfg, genome, m, course)
		t.check(out.broken[chk].broken, "planted fault is caught: %s (%d frames, clean %d)" % [chk, _frames(out, chk), _frames(clean, chk)])
		t.check(_frames(out, chk) > _frames(clean, chk) or course != "flat_walk", "planted fault adds frames to %s" % chk)
		if out.broken[chk].frames > 0:
			t.check(int(out.broken[chk].first) >= 0 and str(out.broken[chk].leg) != "" and out.broken[chk].ranges.size() > 0, "the fault timeline of %s has first frame, leg and runs" % chk)
	plant.call("foot_under", func(r):
		for i in range(20, 40):
			var a: PackedFloat32Array = r.pen[i]
			a[0] = 0.15
			r.pen[i] = a)
	plant.call("foot_float", func(r):
		for i in range(20, 40):
			var c: PackedByteArray = r.contact[i]
			c[0] = 1
			r.contact[i] = c
			var f: PackedVector3Array = r.foot[i]
			f[0] = Vector3(f[0].x, 5.4, f[0].z)
			r.foot[i] = f)
	plant.call("foot_slide", func(r):
		for i in range(48, 82):
			var c: PackedByteArray = r.contact[i]
			c[0] = 1 if (i >= 50 and i < 80) else 0
			r.contact[i] = c
			var f: PackedVector3Array = r.foot[i]
			f[0] = Vector3(f[0].x + float(i - 65) * 0.01, f[0].y, f[0].z)
			r.foot[i] = f)
	plant.call("knee_flip", func(r):
		for i in range(20, 40):
			var c: PackedByteArray = r.contact[i]
			c[0] = 1
			r.contact[i] = c
			var fl: PackedByteArray = r.flip[i]
			fl[0] = 1
			r.flip[i] = fl)
	plant.call("overstretch", func(r):
		for i in range(20, 40):
			var h: PackedVector3Array = r.hip[i]
			h[0] = h[0] + Vector3(0, 2.0 * float(legs[0].full), 0)
			r.hip[i] = h)
	plant.call("legs_cross", func(r):
		for i in range(20, 40):
			var b: Basis = r.root_basis[i]
			var f: PackedVector3Array = r.foot[i]
			f[0] = (r.root[i] as Vector3) + b.x * (-float(legs[0].side) * float(legs[0].full) * 0.6)
			r.foot[i] = f)
	plant.call("leg_in_body", func(r):
		for i in range(20, 40):
			var sp: PackedVector3Array = r.spine[i]
			var f: PackedVector3Array = r.foot[i]
			f[0] = sp[sp.size() / 2]
			r.foot[i] = f)
	plant.call("body_in_terrain", func(r):
		for i in range(20, 40):
			var sp: PackedVector3Array = r.spine[i]
			sp[3] = Vector3(sp[3].x, 4.5, sp[3].z)
			r.spine[i] = sp)
	plant.call("accel_spike", func(r):
		r.root[100] = (r.root[100] as Vector3) + Vector3(0, 0.5, 0))
	plant.call("stalled", func(r):
		pass, func(m): m.metrics["stuck_frac"] = 0.6)
	plant.call("far_from_core", func(r):
		for i in range(20, 40):
			r.core[i] = (r.core[i] as Vector3) + Vector3(20.0, 0, 0))
	plant.call("nan", func(r):
		r.root[50] = Vector3(NAN, 0, 0))
	# new checks of the second pass
	plant.call("hover", func(r):
		for i in range(20, 70):
			var c: PackedByteArray = r.contact[i]
			c.fill(0)
			r.contact[i] = c
			r.falling[i] = false
			r.jumping[i] = false)
	var dig_edit := func(r):
		for i in range(20, 120):
			r.dig[i] = true
			r.root[i] = r.root[20]
			r.head_p[i] = Vector3((r.root[20] as Vector3).x, 7.5, (r.root[20] as Vector3).z)
			r.foot[i] = r.foot[20]
	plant.call("dig_still", dig_edit, Callable(), "dig")
	plant.call("dig_no_reach", dig_edit, Callable(), "dig")
	plant.call("face_foe", func(r):
		for i in range(20, 50):
			var rp: Vector3 = r.root[i]
			r.foe[i] = rp - (r.root_basis[i] as Basis).z * 5.0, Callable(), "fight_bite")
	plant.call("fight_slide", func(r):
		for i in range(30, 60):
			r.speed[i] = 0.0 if i < 45 else 5.0
			var c: PackedByteArray = r.contact[i]
			c.fill(1)
			r.contact[i] = c
			var f: PackedVector3Array = r.foot[i]
			f[0] = f[0] + Vector3(0.1 * float(i - 30), 0, 0)
			r.foot[i] = f, Callable(), "fight_bite")
	plant.call("windup_plant", func(r):
		for i in range(30, 50):
			r.phase[i] = 1
			var c: PackedByteArray = r.contact[i]
			c[0] = 0
			r.contact[i] = c, Callable(), "fight_bite")
	# face_foe skips a dodge and the 3 ticks after it (tests/test_faceoff.c excluded()): a body 45 degrees off the foe is a fault outside a dodge only
	var off45 := func(r: Dictionary) -> void:
		for i in range(20, 80):
			var rp: Vector3 = r.root[i]
			var dir: Vector3 = Basis(Vector3.UP, deg_to_rad(45.0)) * (r.root_basis[i] as Basis).z
			r.foe[i] = rp + dir * 5.0
	var rd: Dictionary = rec.duplicate(true)
	off45.call(rd)
	var plain: Dictionary = Core.evaluate(rd, legs, ground, res._sc, res._cfg, genome, l0.duplicate(true), "fight_bite")
	t.eq(_frames(plain, "face_foe"), 60, "face_foe: 45 degrees off the foe for 60 frames outside a dodge is 60 fault frames")
	var rd2: Dictionary = rec.duplicate(true)
	off45.call(rd2)
	rd2["dodge"] = rd2.root.map(func(_x): return false)
	for i in range(20, 50):
		rd2.dodge[i] = true
	var dodged: Dictionary = Core.evaluate(rd2, legs, ground, res._sc, res._cfg, genome, l0.duplicate(true), "fight_bite")
	t.eq(_frames(dodged, "face_foe"), 21, "face_foe: the same 45 degrees is not counted in a dodge (frames 20-49) nor the 9 frames after it (21 of 60 left, from frame 59)")
	t.eq(int(dodged.broken.face_foe.first), 59, "face_foe: the first counted frame is the one after the 3 ticks")
	# the fight course ops wait on the foe and time out (zoo.gd "dodge_foe", "hurt_hit")
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var Courses = load("res://devtools/zoo/motion_courses.gd")
	var zoo = Zoo.new()
	var mk := func(step: Dictionary) -> Dictionary:
		return {"sw": FakeSw.new(), "steps": [step, {"k": "wait", "ticks": 1000}], "si": -1, "t": 0, "press_t": -1, "hit_seen": false, "timeouts": [], "laps": 0}
	var d1: Dictionary = mk.call(Courses.dodge_foe(2))
	zoo._advance(d1)
	for k in 10:
		zoo._on_tick(d1, _state(0, 0))
	t.eq(_presses(d1.sw, 9), 0, "dodge_foe: no press while the foe does not wind up (10 ticks)")
	zoo._on_tick(d1, _state(1, 0))
	zoo._on_tick(d1, _state(1, 1))
	t.eq(_presses(d1.sw, 9), 0, "dodge_foe: no press on the wind-up's first 2 ticks")
	zoo._on_tick(d1, _state(1, 2))
	t.eq(_presses(d1.sw, 9), 1, "dodge_foe: one press 2 ticks after the wind-up's first tick")
	for k in 12:
		zoo._on_tick(d1, _state(1, 3 + k))
	t.eq([_presses(d1.sw, 9), int(d1.si), d1.timeouts.size()], [1, 1, 0], "dodge_foe: one press only, then the course moves on, no time-out recorded")
	var d3: Dictionary = mk.call(Courses.dodge_foe(2))
	zoo._advance(d3)
	zoo._on_tick(d3, _state(1, 5))
	t.eq(_presses(d3.sw, 9), 0, "dodge_foe: a wind-up already past its 3rd tick is not pressed late, it waits for the next one")
	zoo._on_tick(d3, _state(1, 3))
	t.eq(_presses(d3.sw, 9), 1, "dodge_foe: 3 ticks after the first is still on time")
	var d2: Dictionary = mk.call(Courses.dodge_foe(6))
	zoo._advance(d2)
	for k in 59:
		zoo._on_tick(d2, _state(0, 0))
	t.eq(_presses(d2.sw, 9), 0, "dodge_foe: a foe that never winds up: no press before the time-out")
	zoo._on_tick(d2, _state(0, 0))
	t.eq([_presses(d2.sw, 9), d2.timeouts.size()], [1, 1], "dodge_foe: at the time-out one press goes out and the miss is recorded")
	for k in 10:
		zoo._on_tick(d2, _state(0, 0))
	t.eq(int(d2.si), 1, "dodge_foe: the course does not hang on a foe that never winds up")
	var h1: Dictionary = mk.call({"k": "hurt_hit", "share": 0.2, "hx": 0, "hz": -32767, "ticks": 5, "timeout": 60})
	zoo._advance(h1)
	for k in 20:
		zoo._on_tick(h1, _state(1, 1))
	t.eq(h1.sw.orders.size(), 0, "hurt_hit: nothing fires while the foe has not hit")
	zoo._on_tick(h1, _state(2, 1, true))
	t.eq([h1.sw.orders.size() > 0, h1.timeouts.size()], [true, 0], "hurt_hit: fires on the foe's first hit, no time-out")
	var h2: Dictionary = mk.call({"k": "hurt_hit", "share": 0.2, "hx": 0, "hz": -32767, "ticks": 5, "timeout": 60})
	zoo._advance(h2)
	for k in 59:
		zoo._on_tick(h2, _state(0, 0))
	t.eq(h2.sw.orders.size(), 0, "hurt_hit: no hit, no fire before the time-out")
	zoo._on_tick(h2, _state(0, 0))
	t.eq([h2.sw.orders.size() > 0, h2.timeouts.size()], [true, 1], "hurt_hit: a foe that never hits: fires at the time-out and records it")
	t.check(Courses.course("fight_dodge", 0.0)[0].k == "god", "fight_dodge starts with the god flag (the scripted player survives the x1.55 bites)")
	var steps_r: Array = Courses.course("fight_retreat", 0.0)
	t.check(steps_r.any(func(st): return st.k == "hurt_hit") and not steps_r.any(func(st): return st.k == "hurt"), "fight_retreat fires its hurt on the foe's hit, not on a tick")
	zoo.free()
	# ---- the scores
	t.check(Core._in_hull([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)], Vector2(1, 1), 0.0), "a point inside the hull is inside")
	t.check(not Core._in_hull([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)], Vector2(3, 1), 0.0), "a point outside the hull is outside")
	t.check(Core._band(0.04, 0.01, 0.08) == 1.0 and Core._band(0.0, 0.01, 0.08) == 0.0 and Core._band(0.16, 0.01, 0.08) == 0.0, "the band score is 1 inside and falls to 0 outside")
