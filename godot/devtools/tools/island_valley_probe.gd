extends SceneTree
## ISL-B step 5 (docs/briefs/isl-b.md): does the nest valley survive at the draft's 7.8 m cells? Measure only, nothing is fixed here.
## The same questions as test_first_loop_valley.gd (FL6a), asked of any island by its marks (never a hard-coded north): the pass floor in
## cells, the C walk rule through the pass, the flood from the nest at the plain grip with the pass open and sealed, the inner face,
## the ledge rise, the goat path and the nest sites. Reads the island's own blob for its marks.
## Run: godot --headless --path godot --script res://devtools/tools/island_valley_probe.gd -- island=draft seeds=1,7,42 cache_dir=<dir>
## Writes docs/evidence/island/isl-b/valley-probe-<island>.json (+ flood maps as JPG). Does not change test_first_loop_valley.gd (ISL-C ports it).
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Landmarks := preload("res://game/island/greybox_landmarks.gd")
const Setup := preload("res://game/stage/stage_setup.gd")
const GRIP := 1.2617          # tan(51.6 degrees): CP_GRIP_BASE_DEG, rounded upward as test_first_loop_valley.gd does
const BLOBS := {"draft": "res://game/data/islands/primigenia-draft.isl", "greybox": "res://game/data/islands/greybox.isl"}
const GOAT := {"draft": "V Goat path", "greybox": "Goat path"}
## The ring the pass cuts through, in metres from the nest: the greybox's cliff ring (FL6a uses 210 m) and the draft's "V Cliff crest shelf"
## (r_dm 1571 x 0.156 m per dm = 245.1 m; its cliff, 20 m wide, is the valley's inner face). Taken from the authored features, not guessed from a mark.
const RING_M := {"draft": 245.1, "greybox": 210.0}
## The inner face is scanned from RING - FACE_FROM to RING + FACE_TO (greybox: the 170..220 m of FL6a). The draft's plateau radius carries +-14 % noise
## (topography.md section 1), +-34 m at 245 m, so its band is wider.
const FACE_FROM := {"draft": 70.0, "greybox": 40.0}
const FACE_TO := {"draft": 45.0, "greybox": 10.0}
const SEAL_HALF := 20.0       # metres either side of the pass line that a sealed flood may not cross
const OUTSIDE := 35.0         # metres beyond the pass radius that count as exterior

## Terrain parameter variants (merged over TerrainCache.game_params): "default" is what the game loads (the draft's erosion block is 0, which the C
## generator reads as "the caller's tuning": stream 48, droplets 80000, thermal 8, coordinate warp 240 m, rivers, caves, sea cliffs). "nowarp" only
## switches the warp off (topography.md section 1: a warped channel "does not stay where it was drawn"). "shape" is the greybox's recipe on any
## island: warp, rivers, caves, sea cliffs and every erosion pass off, so only the grid resolution is under test.
const VARIANTS := {
	"default": {},
	"nowarp": {"warp_m": 0.0},
	"shape": {"stream_iters": 0, "droplets": 0, "thermal_iters": 0, "warp_m": 0.0, "rivers": 0.0, "caves": 0.0, "sea_cliffs": 0.0},
}
var variant := "default"
var island_id := "draft"
var seeds := [1, 7, 42]
var cache_dir := "user://terrain"
var out_dir := "res://../docs/evidence/island/isl-b"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("island="):
			island_id = "greybox" if a.trim_prefix("island=") == "greybox" else "draft"
		elif a.begins_with("seeds="):
			seeds = []
			for s in a.trim_prefix("seeds=").split(","):
				seeds.append(int(s))
		elif a.begins_with("variant="):
			variant = a.trim_prefix("variant=") if VARIANTS.has(a.trim_prefix("variant=")) else "default"
		elif a.begins_with("cache_dir="):
			cache_dir = a.trim_prefix("cache_dir=")
		elif a.begins_with("out="):
			out_dir = a.trim_prefix("out=")
	var meta := Landmarks.read(BLOBS[island_id])
	var marks: Dictionary = meta.get("marks", {})
	for need in ["Pass guard", "Pass out", "Ledge lip"]:
		if not marks.has(need):
			printerr("probe: mark missing: ", need)
			quit(1)
			return
	var guard: Vector2 = marks["Pass guard"]
	var pout: Vector2 = marks["Pass out"]
	var lip: Vector2 = marks["Ledge lip"]
	var dir := pout.normalized()                                 # the pass direction: from the nest (the origin on both islands) to the Pass out mark
	var perp := Vector2(-dir.y, dir.x)
	var radius: float = RING_M[island_id]                        # the ring the pass crosses
	var reports: Array = []
	var failures := 0
	var absolute := ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(absolute)
	for seed_n in seeds:
		var params := Cache.game_params(seed_n, island_id)
		params.merge(VARIANTS[variant], true)
		var res := Cache.get_or_build(params, cache_dir)
		var entry: Dictionary = res.entry
		if entry.get("error", -1) != 0:
			printerr("probe: generation failed for seed ", seed_n)
			failures += 1
			continue
		var data := Data.new()
		data.setup(entry, false)
		var probe := CporeWorld.new()
		probe.set_field(entry)
		probe.reset({"terrain": 2})
		var r := {"seed": seed_n, "island": island_id, "variant": variant, "cell_m": data.cell, "terrain_hash": entry.hash, "generated_ms": res.ms, "cache_hit": res.hit}
		var nest: Vector2 = Setup.find_nest(data)
		r["nest_m"] = [nest.x, nest.y]
		r["pass_direction"] = [dir.x, dir.y]
		r["pass_radius_m"] = radius
		# 1. pass floor width in cells: walkable run (grade <= grip between neighbouring cell samples) across the pass at stations between the marks
		var stations: Array = []
		for k in 7:
			var c := guard.lerp(pout, float(k) / 6.0)
			stations.append(_floor_width(data, c, perp))
		var widths: Array = stations.map(func(s): return s.cells)
		widths.sort()
		r["pass_floor_cells_per_station"] = widths
		r["pass_floor_cells_min"] = widths[0]
		r["pass_floor_cells_median"] = widths[widths.size() / 2]
		r["pass_floor_m_min"] = stations.map(func(s): return s.metres).min()
		# 2. the C walk rule through the pass, radius 0.85
		r["can_walk_guard_to_out"] = probe.can_walk(guard.x, guard.y, pout.x, pout.y, 0.85)
		r["can_walk_out_to_guard"] = probe.can_walk(pout.x, pout.y, guard.x, guard.y, 0.85)
		# 3. flood from the nest at the plain grip: open and sealed
		var ctx := {"radius": radius, "dir": dir, "perp": perp, "extent": ceili((radius + OUTSIDE + 15.0) / data.cell)}
		var open := _flood(data, probe, ctx, nest, false)
		var sealed := _flood(data, probe, ctx, nest, true)
		r["flood_open_exterior_cells"] = open.outside
		r["flood_sealed_exterior_cells"] = sealed.outside
		r["flood_open_reached_cells"] = open.reached
		r["flood_crossings_m"] = open.crossings.map(func(p): return [snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
		var off_pass := 0
		for p in open.crossings:
			if absf((p as Vector2).dot(perp)) > SEAL_HALF + data.cell:
				off_pass += 1
		r["flood_crossings_off_pass"] = off_pass
		# 4. inner face minimum: the steepest 1 m rise on any ray from the nest around the ring radius, the pass window excluded
		var min_face := 90.0
		var worst_az := 0.0
		for k in 360:
			var a := k * TAU / 360.0
			var axis := Vector2(sin(a), cos(a))
			if absf(axis.dot(perp)) < 0.065 and axis.dot(dir) > 0.0:
				continue
			var steepest := 0.0
			for rr in range(int(radius) - int(FACE_FROM[island_id]), int(radius) + int(FACE_TO[island_id]) + 1):
				var p := axis * rr
				steepest = maxf(steepest, data.ground(p.x + axis.x, p.y + axis.y) - data.ground(p.x, p.y))
			var deg := rad_to_deg(atan(steepest))
			if deg < min_face:
				min_face = deg
				worst_az = rad_to_deg(a)
		r["inner_face_min_deg"] = min_face
		r["inner_face_worst_azimuth_deg"] = worst_az
		# 5. ledge rise and the goat path
		r["ledge_rise_m"] = data.ground(lip.x, lip.y) - data.ground(guard.x, guard.y)
		var path: Array = meta.features.get(GOAT[island_id], {}).get("points", []).duplicate()
		if path.size() >= 2:
			if data.ground(path[0].x, path[0].z) > data.ground(path[-1].x, path[-1].z):
				path.reverse()                                   # bottom first
			var walkable := true
			var max_grade := 0.0
			for i in range(1, path.size()):
				var a2 := Vector2(path[i - 1].x, path[i - 1].z)
				var b2 := Vector2(path[i].x, path[i].z)
				walkable = walkable and probe.can_walk(a2.x, a2.y, b2.x, b2.y, 0.85)
				for j in 40:
					var p1 := a2.lerp(b2, j / 40.0)
					var p2 := a2.lerp(b2, (j + 1) / 40.0)
					max_grade = maxf(max_grade, absf(data.ground(p1.x, p1.y) - data.ground(p2.x, p2.y)) / p1.distance_to(p2))
			var top: Vector3 = path[-1]
			walkable = walkable and probe.can_walk(top.x, top.z, lip.x, lip.y, 0.85)
			r["goat_path_walkable"] = walkable
			r["goat_path_max_grade"] = max_grade
			r["goat_path_points"] = path.size()
		else:
			r["goat_path_walkable"] = null
		# nest sites (the grazer and the raider hollow), as the first loop's setup finds them
		var sites: Array = []
		var found := 0
		for kind in 2:
			var s = Setup.find_nest_site(data, nest, sites, probe)
			if s != null:
				found += 1
				sites.append(s)
		r["nest_sites_found"] = found
		r["nest_sites_m"] = sites.map(func(p): return [p.x, p.y])
		for key in ["Grazer hollow", "Raider hollow"]:
			if marks.has(key):
				r["mark_" + key.to_lower().replace(" ", "_")] = [marks[key].x, marks[key].y]
		_map(data, open, ctx, absolute.path_join("flood-%s-%s-seed%d.jpg" % [island_id, variant, seed_n]), marks)
		print("PROBE ", JSON.stringify(r))
		reports.append(r)
	var file := FileAccess.open(absolute.path_join("valley-probe-%s-%s.json" % [island_id, variant]), FileAccess.WRITE)
	file.store_string(JSON.stringify({"island": island_id, "variant": variant, "grip_tan": GRIP, "seal_half_m": SEAL_HALF, "outside_beyond_m": OUTSIDE, "reports": reports}, "\t") + "\n")
	file.close()
	quit(failures)

## The walkable run across `perp` through `centre`, sampled at the sim cell spacing: neighbouring samples must differ by at most grip * cell.
func _floor_width(data, centre: Vector2, perp: Vector2) -> Dictionary:
	var step: float = data.cell
	var cells := 1
	for sign_f in [-1.0, 1.0]:
		var prev: Vector2 = centre
		for i in range(1, 40):
			var p: Vector2 = centre + perp * (sign_f * i * step)
			if absf(data.ground(p.x, p.y) - data.ground(prev.x, prev.y)) / step > GRIP:
				break
			cells += 1
			prev = p
	return {"cells": cells, "metres": cells * step}

static func _edge_ok(data, probe, a: Vector2, b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b) / 0.5)
	for j in steps + 1:
		var p := a.lerp(b, float(j) / steps)
		var gx: float = (data.ground(p.x + 0.25, p.y) - data.ground(p.x - 0.25, p.y)) * 2.0
		var gz: float = (data.ground(p.x, p.y + 0.25) - data.ground(p.x, p.y - 0.25)) * 2.0
		if Vector2(gx, gz).length() > GRIP:
			return false
	return probe.can_walk(a.x, a.y, b.x, b.y, 0.85)

func _flood(data, probe, ctx: Dictionary, nest: Vector2, sealed: bool) -> Dictionary:
	var extent: int = ctx.extent
	var side := extent * 2 + 1
	var cell: float = data.cell
	var seen := PackedByteArray()
	seen.resize(side * side)
	var start := extent * side + extent
	var queue := PackedInt32Array([start])
	seen[start] = 1
	var head := 0
	var outside := 0
	var crossings: Array = []
	var radius: float = ctx.radius
	var dir: Vector2 = ctx.dir
	var perp: Vector2 = ctx.perp
	while head < queue.size():
		var k := queue[head]
		head += 1
		var a := nest + Vector2(k % side - extent, k / side - extent) * cell
		if a.length() > radius + OUTSIDE:
			outside += 1
			continue                    # the exterior cannot feed back onto the ring
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx := k % side + dx
				var nz := k / side + dz
				if nx < 0 or nx >= side or nz < 0 or nz >= side:
					continue
				var nk := nz * side + nx
				if seen[nk] != 0:
					continue
				var b := nest + Vector2(nx - extent, nz - extent) * cell
				if sealed and minf(a.dot(dir), b.dot(dir)) < radius and maxf(a.dot(dir), b.dot(dir)) >= radius and maxf(absf(a.dot(perp)), absf(b.dot(perp))) < SEAL_HALF:
					continue
				if not _edge_ok(data, probe, a, b):
					continue
				if a.length() <= radius and b.length() > radius:
					crossings.append(b)
				seen[nk] = 1
				queue.append(nk)
	return {"outside": outside, "crossings": crossings, "seen": seen, "side": side, "reached": queue.size()}

func _map(data, reach: Dictionary, ctx: Dictionary, path: String, marks: Dictionary) -> void:
	var side: int = reach.side
	var extent: int = ctx.extent
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	var lo := 1e9
	var hi := -1e9
	for k in side * side:
		var p: Vector2 = Vector2(k % side - extent, k / side - extent) * float(data.cell)
		var h: float = data.ground(p.x, p.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	for k in side * side:
		var p: Vector2 = Vector2(k % side - extent, k / side - extent) * float(data.cell)
		var shade := clampf((data.ground(p.x, p.y) - lo) / maxf(hi - lo, 1.0) * 0.8 + 0.1, 0.05, 0.95)
		img.set_pixel(k % side, k / side, Color(0.1, shade, 0.35) if reach.seen[k] else Color(shade, shade, shade))
	for key in ["Pass guard", "Pass out", "Ledge lip", "Grazer hollow", "Raider hollow"]:
		if marks.has(key):
			var m: Vector2 = marks[key] / data.cell + Vector2(extent, extent)
			if m.x >= 0 and m.y >= 0 and m.x < side and m.y < side:
				img.set_pixel(int(m.x), int(m.y), Color(1, 0.2, 0.2))
	var scale := maxi(1, 800 / side)
	img.resize(side * scale, side * scale, Image.INTERPOLATE_NEAREST)
	img.save_jpg(path, 0.92)
