extends RefCounted
# PW-1: the painted forest ring of the greybox valley (paint_forest.gd): no tree in a keep-out, none on a steep face or in water,
# deterministic, in budget. Seeds 1 / 7 / 42, as the FL1 valley test.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Landmarks := preload("res://game/island/greybox_landmarks.gd")

const FLOAT_TOL := 0.25         # metres a base may stand above the ground under its origin (trunks and bushes sink 0.1 m)
const FLOAT_TOL_CROWN := 0.3

func _test_bush_bottom(t) -> void:
	for v in 2:
		var m: ArrayMesh = PaintTree.build("S1", v, 1)
		t.check(absf(m.get_aabb().position.y - PaintForest.S1_BOTTOM[v]) < 0.002, "S1 variant %d: its lowest vertex (%.4f) is PaintForest.S1_BOTTOM" % [v, m.get_aabb().position.y])

func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var tt := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * tt)

func run(t) -> void:
	_test_bush_bottom(t)
	var meta := Landmarks.read()
	var marks: Dictionary = meta.marks
	for seed_n in [1, 7, 42]:
		var entry: Dictionary = Cache.get_or_build(Cache.game_params(seed_n, "greybox")).entry
		if not t.eq(entry.get("error", -1), 0, "valley builds seed %d" % seed_n):
			continue
		var data := Data.new()
		data.setup(entry, false)
		var t0 := Time.get_ticks_msec()
		var res := PaintForest.plan(data, seed_n, Vector2.ZERO)
		var ms := Time.get_ticks_msec() - t0
		var again := PaintForest.plan(data, seed_n, Vector2.ZERO)
		t.check(res.hash() == again.hash(), "the layout is deterministic, seed %d" % seed_n)
		var counts := {}
		var inside := 0
		var steep := 0
		var wet := 0
		var corridor := 0
		var out_of_ring := 0
		var total := 0
		var worst_gap := {}      # archetype -> largest height of the lowest mesh vertex above the drawn ground under the origin
		var worst_foot := {}     # archetype -> same against the lowest ground under the crown (0.35 of the half width)
		for chunk in res:
			for key in res[chunk]:
				if key == "ymin" or key == "ymax":
					continue
				var buf: PackedFloat32Array = res[chunk][key]
				var arch: String = key.split(":")[0]
				counts[arch] = int(counts.get(arch, 0)) + buf.size() / 16
				for i in range(0, buf.size(), 16):
					total += 1
					var p := Vector2(buf[i + 3], buf[i + 11])
					# Floating check (owner note 155114, "so this can't happen without us knowing"): the lowest vertex of the mesh instance in the world.
					var at := Transform3D(Basis(Vector3(buf[i], buf[i + 4], buf[i + 8]), Vector3(buf[i + 1], buf[i + 5], buf[i + 9]), Vector3(buf[i + 2], buf[i + 6], buf[i + 10])), Vector3(buf[i + 3], buf[i + 7], buf[i + 11]))
					# the lowest point of the mesh's axis (a bush lies along its slope), and the ground under it
					var foot := at * Vector3(0.0, PaintForest.S1_BOTTOM[int(key.split(":")[1])] if arch == "S1" else 0.0, 0.0)
					worst_gap[arch] = maxf(float(worst_gap.get(arch, -1e9)), foot.y - data.visual_ground(foot.x, foot.z))
					var half := at.basis.x.length() * (PaintForest.S1_HALF if arch == "S1" else 0.5)
					var hang := -1e9
					for q in 6:
						var qa := q * TAU / 6.0
						var rim := foot + at.basis.orthonormalized() * Vector3(cos(qa), 0.0, sin(qa)) * half * 0.35
						hang = maxf(hang, rim.y - data.visual_ground(rim.x, rim.z))
					worst_foot[arch] = maxf(float(worst_foot.get(arch, -1e9)), hang)
					if p.length() < 15.0:
						inside += 1
					for name in marks:
						if p.distance_to(marks[name]) < (20.0 if name == "Pass guard" else 12.0):
							inside += 1
					for name in meta.features:
						if int(meta.features[name].kind) == Landmarks.RANGE:
							continue
						var pts: Array = meta.features[name].points
						for q in range(1, pts.size()):
							if _seg(p, Vector2(pts[q - 1].x, pts[q - 1].z), Vector2(pts[q].x, pts[q].z)) < 4.0:
								inside += 1
					if absf(p.x) < 10.0 and p.y < -150.0:
						corridor += 1
					var r := p.length()
					if r < 26.0 or r > 232.0:
						out_of_ring += 1
					var n: Vector3 = data.normal(p.x, p.y)
					if rad_to_deg(acos(n.y)) > PaintForest.MAX_SLOPE_DEG + 0.01:
						steep += 1
					var k: int = data.cell_index(p.x, p.y)
					if data.is_river(k) or data.is_pond(k) or data.is_sea(k):
						wet += 1
		for a in worst_gap:
			t.check(worst_gap[a] <= FLOAT_TOL, "no %s base floats: lowest vertex at most %.2f m over the ground under it (worst %.2f m) seed %d" % [a, FLOAT_TOL, worst_gap[a], seed_n])
			if a == "S1":
				t.check(worst_foot[a] <= FLOAT_TOL_CROWN, "no bush crown floats over its own footprint: at most %.2f m (worst %.2f m) seed %d" % [FLOAT_TOL_CROWN, worst_foot[a], seed_n])
		t.eq(inside, 0, "no tree stands in a keep-out (nest 15, marks 12, guard 20, lanes 4) seed %d" % seed_n)
		t.eq(corridor, 0, "the pass corridor to the far needle is clear seed %d" % seed_n)
		t.eq(steep, 0, "no tree on a face steeper than %d degrees seed %d" % [int(PaintForest.MAX_SLOPE_DEG), seed_n])
		t.eq(wet, 0, "no tree in water seed %d" % seed_n)
		t.eq(out_of_ring, 0, "every tree is inside the forest ring seed %d" % seed_n)
		t.check(total > 1500 and total < 30000, "tree count %d is a ring, not a field or a handful (seed %d, %d ms, %s)" % [total, seed_n, ms, str(counts)])
		t.check(int(counts.get("B1", 0)) > 400 and int(counts.get("P1", 0)) > 400, "a pine and broadleaf mix, like the lab (seed %d)" % seed_n)
		t.check(ms < 20000, "planning takes %d ms" % ms)
		print("PAINT_FOREST seed=%d trees=%d %s plan_ms=%d chunks=%d worst_float=%s worst_crown=%s" % [seed_n, total, str(counts), ms, res.size(), str(worst_gap), str(worst_foot)])
