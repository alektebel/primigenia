extends SceneTree
const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Exemplars.NEW_MOUTH = true
	var bg := Probe.body_genome(a[0])
	var h = H.new()
	h.genome_override = bg.genome
	Fauces.look_override = str(bg.get("look", ""))
	h.build(root, a[0], H.load_raw())
	Fauces.look_override = ""
	h.c.pose_legs_rest()
	var chk := Check.new()
	chk.build(h.c)
	chk.update()
	var ua: Variant = null
	var ub: Variant = null
	for u in chk.units:
		if u.name == "ojo_1": ua = u
		if u.name == "cuerno_2": ub = u
	for ca in ua.comps:
		for cb in ub.comps:
			if not cb.closed: continue
			var n := 0
			var mx := 0.0
			for q in ca.pts:
				var p: Vector3 = ca.w * q
				var l: Vector3 = cb.wi * p
				if chk._inside(cb.tm, cb.faces, cb.fsign, l):
					n += 1
					mx = maxf(mx, chk._depth(cb.tm, cb.faces, l))
			if n > 0:
				print("EYE ", ca.name, " in ", cb.name, " n=", n, " maxdepth=", mx, " cb.aabb=", cb.waabb, " ca aabb=", ca.waabb)
	var bad := []
	for i in Creature.NS:
		if not chk._inside(chk.b_tm, chk.b_faces, chk.b_fsign, chk.ring_c[i]):
			bad.append(i)
	print("ring centres NOT inside: ", bad, " fsign ", chk.b_fsign, " tris ", chk.b_faces.size() / 3)
	for u in chk.units:
		if u.name != a[1]:
			continue
		print("unit ", u.name, " origin ", chk._unit_world(u).origin, " aabb ", u.waabb)
		for cp in u.comps:
			var ins := 0
			var out := 0
			for i in cp.pts.size():
				var p: Vector3 = cp.w * cp.pts[i]
				var inside: bool = chk._inside(chk.b_tm, chk.b_faces, chk.b_fsign, p)
				if inside: ins += 1
				else: out += 1
			print(" comp ", cp.name, " closed=", cp.closed, " tooth=", cp.tooth, " smax=", cp.smax, " base_r=", cp.base_r, " slab=", cp.slab.size(), " pts=", cp.pts.size(), " inside_body=", ins, " outside=", out, " rootflags=", Array(cp.root).count(1))
			for q in cp.slab:
				var p: Vector3 = cp.w * q
				var inside: bool = chk._inside(chk.b_tm, chk.b_faces, chk.b_fsign, p)
				print("    slab ", p, " inside ", inside, " gap ", chk._gap(chk.b_tm, chk.b_faces, p) if not inside else 0.0)
	quit()
