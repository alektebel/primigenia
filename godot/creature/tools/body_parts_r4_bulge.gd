extends SceneTree
## fair.gd <out_dir> : bulge counted two ways for the 14 bodies (and the old root at level 0), plus the starter B cross-section picture.
const Creatures := preload("res://creature/tools/realism_creatures.gd")
const SEEDS := [101, 102, 103, 104, 105, 106, 107, 108, 109, 110]
func _initialize() -> void:
	_run.call_deferred()

# bulge exactly as CreatureFit.measure computes it (all vertices), and with only vertices outside the body skin (sdf > 0)
func _bulge(c: Creature, ring: PackedVector3Array, l, outside_only: bool) -> float:
	var ms := []
	CreatureFit._meshes(l.upper, ms)
	var bins := PackedFloat32Array()
	bins.resize(20)
	for mi in ms:
		var geo: CreatureGeo = mi.get_meta("geo")
		var vs := CreatureFit._verts(c, mi)
		for i in geo.pos.size():
			var v: Vector3 = geo.pos[i]
			var u := clampf(-v.y / l.upper_length, 0.0, .999)
			if u < .1:
				continue
			if outside_only and CreatureFit.body_sdf(c, ring, vs[i]) < 0.0:
				continue
			var k := int(u * 20)
			bins[k] = maxf(bins[k], Vector2(v.x, v.z).length())
	var top := 0.0
	for k in range(2, 12):
		top = maxf(top, bins[k])
	return top / maxf(bins[19], 1e-5)

func _genome(i: int) -> Array:
	var ids := Creatures.ids()
	if i < ids.size():
		return [ids[i], Creatures.genome(ids[i])]
	return ["seed%d" % SEEDS[i - ids.size()], CreatureFit.random_genome(SEEDS[i - ids.size()])]

var a_ball := 0.0
func _table(level: int, label: String) -> void:
	CreatureJoints.level = level
	print("== ", label)
	for i in 14:
		var e := _genome(i)
		var c := Creature.new()
		root.add_child(c)
		var r := c.load_genome(JSON.stringify(e[1]))
		var ring := CreatureFit.body_ring_positions(c)
		var worst_all := 0.0
		var worst_out := 0.0
		if a_ball > 0.0:
			var l0 = c.legs[0]
			var rj := CreatureParts.knee_end_radius(l0.width)
			var g := CreatureGeo.sphere(1.0, 20, 12).scale(a_ball * rj, a_ball * rj, a_ball * rj)
			var bm := MeshInstance3D.new()
			bm.set_meta("geo", g)
			l0.upper.add_child(bm)
			worst_all = _bulge(c, ring, l0, false)
			worst_out = _bulge(c, ring, l0, true)
			print("%-8s all %.2f  outside-skin-only %.2f   (ball %.1f x knee end at the hip, leg 0)" % [e[0], worst_all, worst_out, a_ball])
			c.queue_free()
			continue
		for l in c.legs:
			worst_all = maxf(worst_all, _bulge(c, ring, l, false))
			worst_out = maxf(worst_out, _bulge(c, ring, l, true))
		print("%-8s all %.2f  outside-skin-only %.2f" % [e[0], worst_all, worst_out])
		c.queue_free()
	CreatureJoints.level = 3

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	_table(3, "40% (game default), " + a[0])
	a_ball = 3.6
	_table(3, "synthetic old ball root")
	quit()
