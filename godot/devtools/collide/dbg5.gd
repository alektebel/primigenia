extends SceneTree
const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
const Motions := preload("res://devtools/collide/collide_motions.gd")
const Exemplars := preload("res://creature/exemplars.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Exemplars.NEW_MOUTH = true
	var bg := Probe.body_genome(a[0])
	var h = H.new()
	h.genome_override = bg.genome
	h.build(root, a[0], H.load_raw())
	var c: Creature = h.c
	c.pose_legs_rest()
	var chk := Check.new()
	chk.build(c)
	var mot := Motions.new(h)
	var cb := func(i: int, _t: float, _inf: Dictionary) -> bool:
		if i == int(a[2]):
			chk.update()
			print("creature origin ", c.global_position, " body_root y ", c.body_root.position.y)
			for u in chk.units:
				if u.name == a[3]:
					print(u.name, " aabb ", u.waabb)
					for cp in u.comps:
						print("  ", cp.name, " waabb ", cp.waabb, " w.origin ", cp.w.origin, " chain ", cp.chain.size(), " mi.global ", cp.mi.global_transform.origin)
			var l: CreatureLegChain = c.legs[int(a[4])]
			print("leg ankle ", l.ankle, " knee ", l.knee, " hip ", l.hip, " foot_target ", l.foot_target, " type ", l.type, " upper g ", l.upper.global_transform.origin, " lower g ", l.lower.global_transform.origin, " foot g ", l.foot.global_transform.origin)
		return i < int(a[2])
	await mot.play(a[1], cb)
	quit()
