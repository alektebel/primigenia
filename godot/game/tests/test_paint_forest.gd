extends RefCounted
# PW-1: the painted forest ring of the greybox valley (paint_forest.gd): no tree in a keep-out, none on a steep face or in water,
# deterministic, in budget. Seeds 1 / 7 / 42, as the FL1 valley test.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Landmarks := preload("res://game/island/greybox_landmarks.gd")

func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var tt := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * tt)

func run(t) -> void:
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
					if p.length() < 15.0:
						inside += 1
					for name in marks:
						if p.distance_to(marks[name]) < (20.0 if name == "Pass guard" else 12.0):
							inside += 1
					for name in meta.features:
						var pts: Array = meta.features[name].points
						for q in range(1, pts.size()):
							if _seg(p, Vector2(pts[q - 1].x, pts[q - 1].z), Vector2(pts[q].x, pts[q].z)) < 4.0:
								inside += 1
					if absf(p.x) < 10.0 and p.y < -150.0:
						corridor += 1
					var r := p.length()
					if r < 118.0 or r > 265.0:
						out_of_ring += 1
					var n: Vector3 = data.normal(p.x, p.y)
					if rad_to_deg(acos(n.y)) > PaintForest.MAX_SLOPE_DEG + 0.01:
						steep += 1
					var k: int = data.cell_index(p.x, p.y)
					if data.is_river(k) or data.is_pond(k) or data.is_sea(k):
						wet += 1
		t.eq(inside, 0, "no tree stands in a keep-out (nest 15, marks 12, guard 20, lanes 4) seed %d" % seed_n)
		t.eq(corridor, 0, "the pass corridor to the far needle is clear seed %d" % seed_n)
		t.eq(steep, 0, "no tree on a face steeper than %d degrees seed %d" % [int(PaintForest.MAX_SLOPE_DEG), seed_n])
		t.eq(wet, 0, "no tree in water seed %d" % seed_n)
		t.eq(out_of_ring, 0, "every tree is inside the forest ring seed %d" % seed_n)
		t.check(total > 1500 and total < 30000, "tree count %d is a ring, not a field or a handful (seed %d, %d ms, %s)" % [total, seed_n, ms, str(counts)])
		t.check(int(counts.get("B1", 0)) > 400 and int(counts.get("P1", 0)) > 400, "a pine and broadleaf mix, like the lab (seed %d)" % seed_n)
		t.check(ms < 20000, "planning takes %d ms" % ms)
		print("PAINT_FOREST seed=%d trees=%d %s plan_ms=%d chunks=%d" % [seed_n, total, str(counts), ms, res.size()])
