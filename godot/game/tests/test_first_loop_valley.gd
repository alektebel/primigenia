extends RefCounted
# FL6a: test the generated sim surface, not the high-resolution visual mesh.
# Starting thresholds: docs/briefs/first-loop-6a.md; grip: CP_GRIP_BASE_DEG.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Landmarks := preload("res://game/island/greybox_landmarks.gd")
const GRIP := 1.2617 # tan(51.6 degrees), rounded upward for the escape check.
const EXTENT := 88 # 275m at the 3.125m simulation resolution.
const SIDE := EXTENT * 2 + 1

func run(t) -> void:
	var setup = load("res://game/stage/stage_setup.gd")
	var meta := Landmarks.read()
	var reports := []
	if not t.check(meta.get("marks", {}).has("Pass guard"), "packed guard mark exists"):
		return
	for seed_n in [1, 7, 42]:
		var entry: Dictionary = Cache.get_or_build(Cache.game_params(seed_n, "greybox")).entry
		if not t.eq(entry.get("error", -1), 0, "valley builds seed %d" % seed_n):
			continue
		var data := Data.new()
		data.setup(entry, false)
		var probe := CporeWorld.new()
		probe.set_field(entry)
		probe.reset({"terrain": 2})
		var nest: Vector2 = setup.find_nest(data)
		t.eq(nest, Vector2.ZERO, "flood starts at the actual home nest")
		var guard: Vector2 = meta.marks["Pass guard"]
		var out: Vector2 = meta.marks["Pass out"]
		var lip: Vector2 = meta.marks["Ledge lip"]
		var sink: Vector2 = meta.marks.Sinkhole
		t.check(sink.y - guard.y >= 20.0 and sink.y - guard.y <= 30.0 and absf(sink.x - guard.x) >= 6.0 and absf(sink.x - guard.x) <= 10.0, "sinkhole offset from guard")
		t.check(data.ground(sink.x, sink.y) <= data.ground(guard.x, guard.y) + 4.0, "sinkhole inside FL6 giant height leash (+4m)")
		t.check(probe.can_walk(guard.x, guard.y, sink.x, sink.y, 3.2), "straight guard-to-sinkhole lure route is walkable")
		var rise: float = data.ground(lip.x, lip.y) - data.ground(guard.x, guard.y)
		t.check(rise >= 14.0, "ledge at least 14m above guard (%.2f) seed %d" % [rise, seed_n])
		# A257: each place is found, not seen from the nest. The eye is the chase camera at the nest (measured 5.4 m up; 6 m here).
		for q in [["Grazer hollow", 2.5], ["Raider hollow", 2.5], ["Pass guard", 5.0]]:
			t.check(not sees(data, nest, 6.0, meta.marks[q[0]], q[1]), "%s hidden from the nest seed %d" % [q[0], seed_n])
		var over: Vector2 = meta.marks["Overlook"]
		t.check(sees(data, over, 1.5, guard, 1.0), "the giant's feet show from the overlook seed %d" % seed_n)
		t.check(over.distance_to(guard) >= 40.0 and over.distance_to(guard) <= 80.0 and data.ground(over.x, over.y) >= data.ground(guard.x, guard.y), "overlook 40 to 80 m from the giant and not below it")
		var stage_lo := INF
		var stage_hi := -INF
		for k in 24:
			var p := guard + Vector2(-5.0, 6.0) + Vector2.from_angle(k * TAU / 24.0) * 8.0
			stage_lo = minf(stage_lo, data.ground(p.x, p.y))
			stage_hi = maxf(stage_hi, data.ground(p.x, p.y))
		t.check(stage_hi - stage_lo <= 1.5, "a flat stage 16 m across for the giant (%.2f m) seed %d" % [stage_hi - stage_lo, seed_n])
		_routes(t, setup, data, probe, meta, nest, seed_n)
		var needle: Vector2 = meta.marks["Far grey needle"]
		# Cone apex can fall between grid samples: test the actual summit, not
		# the authored centre on its near/far flank.
		var summit := needle
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var p := needle + Vector2(dx, dz) * data.cell
				if data.ground(p.x, p.y) > data.ground(summit.x, summit.y):
					summit = p
		t.check(setup.in_sight(data, nest, summit, 1.0), "needle summit visible from nest seed %d" % seed_n)
		var hidden := 0
		for k in 360:
			var a := k * TAU / 360.0
			var p := Vector2(sin(a), cos(a)) * 175.0
			if not setup.in_sight(data, p, summit, 1.0):
				hidden += 1
		t.check(hidden >= 252, "needle hidden at >=70%% inner foot (%d/360) seed %d" % [hidden, seed_n])
		var min_face := 90.0
		for k in 360:
			var a := k * TAU / 360.0
			var axis := Vector2(sin(a), cos(a))
			if axis.y < 0 and absf(axis.x) < 0.065:
				continue # only the northern slot
			var steepest := 0.0
			for r in range(150, 251):
				var p := axis * r
				steepest = maxf(steepest, (data.ground(p.x + axis.x, p.y + axis.y) - data.ground(p.x, p.y)))
			min_face = minf(min_face, rad_to_deg(atan(steepest)))
		t.check(min_face >= 55.0, "inner face minimum %.2f degrees seed %d" % [min_face, seed_n])
		var path: Array = meta.features["Goat path"].points.duplicate()
		path.reverse()
		var walkable := true
		var max_grade := 0.0
		for i in range(1, path.size()):
			var a := Vector2(path[i-1].x, path[i-1].z)
			var b := Vector2(path[i].x, path[i].z)
			walkable = walkable and probe.can_walk(a.x, a.y, b.x, b.y, 0.85)
			for j in 40:
				var p := a.lerp(b, j / 40.0)
				var q := a.lerp(b, (j + 1) / 40.0)
				max_grade = maxf(max_grade, absf(data.ground(p.x, p.y) - data.ground(q.x, q.y)) / p.distance_to(q))
		var top: Vector3 = path[-1]
		walkable = walkable and probe.can_walk(top.x, top.z, lip.x, lip.y, 0.85)
		t.check(walkable, "C probe walks goat path seed %d" % seed_n)
		t.check(max_grade <= 0.35, "generated goat path grade %.3f <= .35 seed %d" % [max_grade, seed_n])
		t.check(probe.can_walk(guard.x, guard.y, out.x, out.y, 0.85), "C probe walks pass outward seed %d" % seed_n)

		t.check(probe.can_walk(out.x, out.y, guard.x, guard.y, 0.85), "C probe walks pass inward")
		var props = load("res://game/island/valley_props.gd").new()
		props.build(data)
		t.eq(props.get_child_count(), 11, "guard, hollow, rim and eight boulders")
		t.check(absf(props.guard.mesh.get_aabb().end.y - 5.0) < 0.01, "stand-in silhouette is 5m tall")
		var forage := []
		props.add_home_forage(forage, data, nest)
		t.eq(forage.size(), 1, "missing home food gets one Sweet Straw prop")
		var food: Vector3 = forage[0].p
		t.check(not data.is_pond_at(food.x, food.z) and probe.can_walk(nest.x, nest.y, food.x, food.z, 0.85), "authored home forage is dry and reachable")
		props.add_home_forage(forage, data, nest)
		t.eq(forage.size(), 1, "nearby Sweet Straw is preserved without duplicate props")
		props.free()
		var open := flood(data, probe, false)
		var sealed := flood(data, probe, true)
		var bottom: Vector3 = path[0]
		var bottom_k := (roundi(bottom.z / data.cell) + EXTENT) * SIDE + roundi(bottom.x / data.cell) + EXTENT
		t.check(open.seen[bottom_k] != 0, "goat path connects to nest flood")
		var floor_n := 0
		var floor_seen := 0
		for k in SIDE * SIDE:
			if point(k, data.cell).length() < 150.0:
				floor_n += 1
				floor_seen += open.seen[k]
		t.check(floor_seen >= floor_n * 0.97, "at least 97 %% of the floor inside 150 m is reachable (%.1f %%) seed %d" % [100.0 * floor_seen / floor_n, seed_n])
		t.check(open.outside > 0, "open pass reaches exterior seed %d" % seed_n)
		t.eq(sealed.outside, 0, "sealing slot removes every exterior route seed %d" % seed_n)
		t.check(not open.crossings.is_empty(), "slot has crossing cells seed %d" % seed_n)
		var only_slot := true
		for p in open.crossings:
			only_slot = only_slot and absf(p.x) <= 12.5 and p.y < -225.0
		t.check(only_slot, "every ring crossing lies in northern slot seed %d" % seed_n)
		print("fl6a seed=%d face_min=%.2f ledge=%.2f goat_grade=%.3f needle_hidden=%d/360 open_outside=%d sealed_outside=%d crossings=%s" % [seed_n, min_face, rise, max_grade, hidden, open.outside, sealed.outside, open.crossings])
		_map(data, meta, open, seed_n)
		var marks := {}
		for label in meta.marks:
			var p: Vector2 = meta.marks[label]
			marks[label] = [p.x, p.y]
		var crossings := []
		for p in open.crossings:
			crossings.append([p.x, p.y])
		var sites := []
		for kind in ["grazer", "raider"]:
			var p: Vector2 = setup.loop_site(data, nest, "Grazer hollow" if kind == "grazer" else "Raider hollow", sites, probe)
			sites.append(p)
		var goat := []
		for p in path:
			goat.append([p.x, p.z])
		reports.append({"seed": seed_n, "island_hash": entry.island_hash, "terrain_hash": entry.hash,
			"face_min_deg": min_face, "ledge_rise_m": rise, "goat_max_grade": max_grade,
			"needle_hidden_samples": hidden, "needle_foot_samples": 360,
			"open_exterior_cells": open.outside, "sealed_exterior_cells": sealed.outside,
			"crossings_m": crossings, "marks_m": marks, "goat_path_m": goat,
			"grazer_m": [sites[0].x, sites[0].y], "raider_m": [sites[1].x, sites[1].y],
			"map_cell_m": data.cell, "map_extent_cells": EXTENT})
	var file := FileAccess.open("res://../docs/evidence/first-loop/fl6a-metrics.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(reports, "\t") + "\n")

static func sees(data, a: Vector2, eye: float, b: Vector2, tip: float) -> bool:
	var e: float = data.ground(a.x, a.y) + eye
	var g: float = data.ground(b.x, b.y) + tip
	var n := int(a.distance_to(b))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if data.ground(p.x, p.y) > lerpf(e, g, float(i) / n):
			return false
	return true

# The walked lines: straight, dry enough to wade, and climbable by the weakest body (grip 51.6 degrees); the stream is wadeable along its whole length.
func _routes(t, setup, data, probe, meta: Dictionary, nest: Vector2, seed_n: int) -> void:
	var worst := 0.0
	var at := Vector2.ZERO
	for line in Landmarks.routes(meta):
		for i in range(1, line.size()):
			t.check(edge_ok(data, probe, line[i - 1], line[i]), "walked line %s to %s seed %d" % [line[i - 1], line[i], seed_n])
			var n := int(line[i - 1].distance_to(line[i]) / 0.5)
			for j in n:
				var p: Vector2 = line[i - 1].lerp(line[i], float(j) / n)
				var steep := slope(data, p)
				if steep > worst:
					worst = steep
					at = p
	for name in ["Zanco meadow", "Garfio den"]:
		var p: Vector2 = meta.marks[name]
		t.check(setup.dry(data, p.x, p.y) and probe.can_walk(nest.x, nest.y, p.x, p.y, 0.6), "%s dry and joined to the nest seed %d" % [name, seed_n])
	t.check(rad_to_deg(atan(worst)) <= 48.0, "steepest point of the walked lines %.1f degrees at %s seed %d" % [rad_to_deg(atan(worst)), at, seed_n])
	var stream := 0
	var deepest := 0.0
	for k in data.n * data.n:
		if data.is_river(k):
			stream += 1
			deepest = maxf(deepest, data.water_level[k] - data.height[k])
	t.check(stream > 80 and deepest <= 0.7, "the stream runs (%d cells) and is wadeable (%.2f m) seed %d" % [stream, deepest, seed_n])
	# plants and rocks: nothing taller than a shin on a walked line, nothing standing in the stream
	var Flora := preload("res://game/island/flora_placement.gd")
	var plants: Array = Flora.generate(data, {"nest": nest, "wild": []}, seed_n, 0.87, Flora.recipes())
	var on_line := []
	var in_water := 0
	var near := 0
	for r in plants:
		var p := Vector2(r.p.x, r.p.z)
		if p.length() > 180.0:
			continue
		near += 1
		in_water += 1 if data.is_river(data.cell_index(p.x, p.y)) else 0
		if r.height > Flora.SHIN and not r.id in ["paja_dulce", "pluma_de_sombra", "velilla", "vetirroja", "hierroflor", "trenza_de_ribera", "soga_de_dosel"]:
			for line in Landmarks.routes(meta):
				if Landmarks.seg_dist(p, line) < Flora.ROUTE_CLEAR - 0.6:
					on_line.append([r.id, p])
	t.check(on_line.is_empty(), "no tree, shrub or rock on a walked line seed %d %s" % [seed_n, on_line.slice(0, 4)])
	t.eq(in_water, 0, "no plant stands in the stream seed %d" % seed_n)
	t.check(near > 1500, "the floor is planted (%d plants and rocks) seed %d" % [near, seed_n])
	print("valley seed=%d route_slope_max=%.1f stream_cells=%d stream_depth=%.2f" % [seed_n, rad_to_deg(atan(worst)), stream, deepest])

static func slope(data, p: Vector2) -> float:
	var gx: float = (data.ground(p.x + 0.25, p.y) - data.ground(p.x - 0.25, p.y)) * 2.0
	var gz: float = (data.ground(p.x, p.y + 0.25) - data.ground(p.x, p.y - 0.25)) * 2.0
	return Vector2(gx, gz).length()

# Sample the full 0.5m gradient stencil used by C, including diagonal edges.
# The flood admits grip-limit slopes; C can_walk also checks water and segment rise.
static func edge_ok(data, probe, a: Vector2, b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b) / 0.5)
	for j in steps + 1:
		var p := a.lerp(b, float(j) / steps)
		var gx: float = (data.ground(p.x + 0.25, p.y) - data.ground(p.x - 0.25, p.y)) * 2.0
		var gz: float = (data.ground(p.x, p.y + 0.25) - data.ground(p.x, p.y - 0.25)) * 2.0
		if Vector2(gx, gz).length() > GRIP:
			return false
	return probe.can_walk(a.x, a.y, b.x, b.y, 0.85)

static func point(k: int, cell: float) -> Vector2:
	return Vector2(k % SIDE - EXTENT, k / SIDE - EXTENT) * cell

static func flood(data, probe, sealed: bool) -> Dictionary:
	var seen := PackedByteArray()
	seen.resize(SIDE * SIDE)
	var queue := PackedInt32Array([EXTENT * SIDE + EXTENT])
	seen[queue[0]] = 1
	var head := 0
	var outside := 0
	var crossings := []
	while head < queue.size():
		var k := queue[head]
		head += 1
		var a := point(k, data.cell)
		if a.length() > 245.0:
			outside += 1

			continue # exterior cannot feed back onto the ridge
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nk := k + dz * SIDE + dx
				if nk < 0 or nk >= seen.size() or seen[nk] != 0:
					continue
				var b := point(nk, data.cell)
				if sealed and minf(a.y, b.y) < -210.0 and maxf(a.y, b.y) >= -210.0 and maxf(absf(a.x), absf(b.x)) < 20.0:
					continue
				if not edge_ok(data, probe, a, b):
					continue
				if a.length() <= 235.0 and b.length() > 235.0:
					crossings.append(b)
				seen[nk] = 1
				queue.append(nk)
	return {"outside": outside, "crossings": crossings, "seen": seen}

func _map(data, _meta: Dictionary, reach: Dictionary, seed_n: int) -> void:
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for k in SIDE * SIDE:
		var p := point(k, data.cell)
		var shade := clampf((data.ground(p.x, p.y) - 30.0) / 80.0, 0.05, 0.9)
		img.set_pixel(k % SIDE, k / SIDE, Color(0.1, shade, 0.35) if reach.seen[k] else Color(shade, shade, shade))
	img.resize(885, 885, Image.INTERPOLATE_NEAREST)
	var dir := ProjectSettings.globalize_path("res://../docs/evidence/first-loop")
	img.save_jpg(dir.path_join("fl6a-map-seed%d.jpg" % seed_n), 0.95)
