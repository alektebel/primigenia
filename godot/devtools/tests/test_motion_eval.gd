extends RefCounted
# Movement eval (devtools/zoo/motion_eval_core.gd, docs/briefs/motion-eval.md): the bodies are valid and repeatable, a case has every key,
# and EVERY broken check fires on a planted fault (a real recorded run with one thing broken by hand) and not less than on the clean run.

const CHECKS := ["foot_under", "foot_float", "foot_slide", "knee_flip", "overstretch", "legs_cross", "leg_in_body", "body_in_terrain",
	"accel_spike", "stalled", "far_from_core", "nan"]

func _frames(res: Dictionary, chk: String) -> int:
	return int(res.broken[chk].frames)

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
	t.eq(Bodies.fixed_ids().size(), 22, "fixed = 7 zoo bodies + 15 canon builds")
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
	var plant := func(chk: String, edit: Callable, m_edit: Callable = Callable()) -> void:
		var r: Dictionary = rec.duplicate(true)
		var m: Dictionary = l0.duplicate(true)
		edit.call(r)
		if m_edit.is_valid():
			m_edit.call(m)
		var out: Dictionary = Core.evaluate(r, legs, ground, res._sc, res._cfg, genome, m, "flat_walk")
		t.check(out.broken[chk].broken, "planted fault is caught: %s (%d frames, clean %d)" % [chk, _frames(out, chk), _frames(clean, chk)])
		t.check(_frames(out, chk) > _frames(clean, chk), "planted fault adds frames to %s" % chk)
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
	# ---- the scores
	t.check(Core._in_hull([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)], Vector2(1, 1), 0.0), "a point inside the hull is inside")
	t.check(not Core._in_hull([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)], Vector2(3, 1), 0.0), "a point outside the hull is outside")
	t.check(Core._band(0.04, 0.01, 0.08) == 1.0 and Core._band(0.0, 0.01, 0.08) == 0.0 and Core._band(0.16, 0.01, 0.08) == 0.0, "the band score is 1 inside and falls to 0 outside")
