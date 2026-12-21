extends SceneTree
const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var bg := Probe.body_genome(a[0])
	var h = H.new()
	h.genome_override = bg.genome
	h.build(root, a[0], H.load_raw())
	h.run(0.5)
	var chk := Check.new()
	chk.build(h.c)
	chk.update()
	var l: CreatureLegChain = h.c.legs[0]
	print("w ", l.width, " knee ", chk._joint_world(l, "knee"), " ankle ", chk._joint_world(l, "ankle"), " hip ", chk._joint_world(l, "hip"))
	for u in chk.units:
		if u.leg == l: print(u.name, " aabb ", u.waabb, " ncomp ", u.comps.size())
	var low: Variant = null
	var foot: Variant = null
	for u in chk.units:
		if u.name == "pata_1.lower": low = u
		if u.name == "pata_1.foot": foot = u
	for cf in foot.comps:
		for cl in low.comps:
			if not cl.closed: print("lower comp open ", cl.name); continue
			for q in cf.pts:
				var p: Vector3 = cf.w * q
				var lq: Vector3 = cl.wi * p
				if chk._inside(cl.tm, cl.faces, cl.fsign, lq):
					print("foot ", cf.name, " pt ", p, " in lower ", cl.name, " depth ", chk._depth(cl.tm, cl.faces, lq), " dist ankle ", p.distance_to(chk._joint_world(l, "ankle")))
	quit()
