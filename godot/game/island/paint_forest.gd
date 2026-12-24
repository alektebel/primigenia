class_name PaintForest
extends Node3D
## PW-1: the painted forest ring of the alpha valley (the greybox island), style C (DESIGN A189, plan docs/plans/painted-world.md 3.5).
## Visual only: no colliders, no entity ids, not saved. The ring is the foot of the cliff wall (r 95..178 m from the nest), the crest
## shelf and the first outer slope (r 184..262 m); the meadow floor, the lanes of the game and the sight lines stay clear (keep-outs).
## Chunked MultiMeshes (128 m): one per archetype variant per LOD per chunk, with the far quads of an archetype merged per chunk.
## Generation is pure data (`plan`, safe on WorkerThreadPool); `apply_chunk` makes the nodes, one chunk per frame.
const Landmarks := preload("res://game/island/greybox_landmarks.gd")
const CHUNK := 128.0
const CELL_P1 := 5.2      # the lab scatter (fr_veg.gd) spacing: one candidate per 5.2 m cell, pine or broadleaf by a roll
const CELL_B1 := 5.2
const CELL_S1 := 7.75     # 1 per 60 m2
const SNAG_SHARE := 0.02  # X1: 2 % of the trees
const Grounding := preload("res://game/island/grounding.gd")
const MAX_SLOPE_DEG := 38.0
## Keep-outs (brief painted-1 step 5, I1 2.6), metres. Marks are the packed ISL1 marks of the greybox island.
const KEEP_NEST := 15.0
const KEEP_MARK := 12.0
const KEEP_GUARD := 20.0
const KEEP_LANE := 4.0
## The bush mesh (PaintTree S1) does not start at its origin: its lowest vertex is at y = 0.1795 (variant 0) / 0.1988 (variant 1) mesh units (measured by
## test_paint_forest.gd, which fails if the mesh changes). Scaled by sy (3-7 for a 1-2.5 m bush) that is 0.5-1.4 m of air under every bush: the owner's
## "bushes float" note 155114. The planner lowers a bush by this, and onto the lowest ground under its crown (BUSH_RING of the crown half width).
const S1_BOTTOM := [0.1795, 0.1988]
const S1_HALF := 0.6        # the bush mesh's half width in mesh units (aabb -0.59..0.62)
const BUSH_RING := 0.87      # the base of the bush mesh reaches 0.52 mesh units from its axis (grounding.gd base_of)
const STAGE_VIEW_HALF := 17.0      # half width of the open view from the overlook to the pass: the giant (5 m and up) with room on both sides at 40 m
const SIGHT_HALF := 10.0   # the pass corridor to the far needle stays clear this far each side of x = 0

var chunks_total := 0
var chunks_applied := 0
var instances := {}            # archetype -> instance count
var tier := 2
var _jobs: Array = []          # chunks still to apply: [chunk, record]
var _task := -1                # the WorkerThreadPool task id of the plan (always waited for: an unwaited task aborts the engine at exit)
var _results: Array = []
var _mutex := Mutex.new()
var _pending := 0
var _holders := {}
var _kit := {}                 # meshes, materials and textures of PaintTree (owned here, freed with the node)

# ------------------------------------------------------------------ keep-outs and the forest weight (pure functions)

## {discs: [[Vector2 centre, radius]], lanes: [[PackedVector2Array points, half width]]} for a greybox island.
static func keepouts(nest: Vector2) -> Dictionary:
	var meta := Landmarks.read()
	var discs: Array = [[nest, KEEP_NEST]]
	var marks: Dictionary = meta.get("marks", {})
	for name in marks:
		discs.append([marks[name], KEEP_GUARD if name == "Pass guard" else KEEP_MARK])
	var lanes: Array = []
	var features: Dictionary = meta.get("features", {})
	for name in features:
		var pts: Array = features[name].points
		if pts.size() < 2 or (int(features[name].kind) == Landmarks.RANGE):
			continue                                       # ridges and mountains carry trees; channels and the goat path are walked
		var line := PackedVector2Array()
		for p: Vector3 in pts:
			line.append(Vector2(p.x, p.z))
		lanes.append([line, KEEP_LANE])
	var guard: Vector2 = marks.get("Pass guard", Vector2(5, -174))
	var out: Vector2 = marks.get("Pass out", Vector2(0, -250))
	var needle: Vector2 = marks.get("Far grey needle", Vector2(0, -500))
	# the sight corridor: nest -> pass -> far needle, and the walked lines
	lanes.append([PackedVector2Array([nest, guard, out, needle]), SIGHT_HALF])
	if marks.has("Overlook"):
		lanes.append([PackedVector2Array([marks["Overlook"], guard]), STAGE_VIEW_HALF])   # the first sight of the giant (A257): nothing stands in it
	for line in Landmarks.routes(meta):
		lanes.append([line, SIGHT_HALF * 0.5])
	return {"discs": discs, "lanes": lanes}

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := 0.0 if l2 < 1e-6 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

## True when a tree at p (a trunk of radius up to `margin`) would stand in a keep-out.
static func blocked(p: Vector2, keep: Dictionary, margin: float = 0.0) -> bool:
	for d in keep.discs:
		if p.distance_to(d[0]) < float(d[1]) + margin:
			return true
	for ln in keep.lanes:
		var pts: PackedVector2Array = ln[0]
		for i in range(1, pts.size()):
			if _seg_dist(p, pts[i - 1], pts[i]) < float(ln[1]) + margin:
				return true
	return false

## Forest weight 0..1 by distance from the valley centre: the scree slopes under the crags, thinning upwards.
static func ring_weight(r: float) -> float:
	return smoothstep(98.0, 130.0, r) * (1.0 - smoothstep(178.0, 226.0, r))

## Groves on the high ground between the hollows (rise = metres above the nest, nz2 = a slow noise -1..1): the ridges read as ridges from far away.
static func grove_weight(r: float, rise: float, nz2: float) -> float:
	if r < 26.0 or r > 130.0:
		return 0.0
	return smoothstep(3.0, 6.0, rise) * smoothstep(-0.05, 0.35, nz2) * 0.55

static func _cell_rng(world_seed: int, kind: int, i: int, j: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, kind, i, j])
	return rng

static func _slope_deg(data, x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(data.normal(x, z).y, 0.0, 1.0)))

## The tree layout of the whole ring for a seed: {chunk Vector2i: {key: PackedFloat32Array (16 floats per instance), "ymin", "ymax"}}.
## Keys are "P1:0".."X1:1". Deterministic in (data, seed, nest); touches only reads of `data`.
static func plan(data, world_seed: int, nest: Vector2, density: float = 1.0) -> Dictionary:
	var keep := keepouts(nest)
	var noise := FastNoiseLite.new()
	noise.seed = world_seed * 31 + 7
	noise.frequency = 0.011
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var out := {}
	var limit := 230.0
	var floor_y: float = data.ground(nest.x, nest.y)
	for kind in [0, 1, 2]:
		var cell: float = [CELL_P1, CELL_B1, CELL_S1][kind]
		var n := int(ceil(2.0 * limit / cell))
		for j in n:
			for i in n:
				var rng := _cell_rng(world_seed, kind, i, j)
				var x := nest.x - limit + (i + rng.randf()) * cell
				var z := nest.y - limit + (j + rng.randf()) * cell
				var roll := rng.randf()
				var rs := rng.randf()
				var ry := rng.randf()
				var rh := rng.randf()
				var rw := rng.randf()
				var rj := rng.randf()
				var rv := rng.randi()
				var r := Vector2(x - nest.x, z - nest.y).length()
				var w := maxf(ring_weight(r), grove_weight(r, data.ground(x, z) - floor_y, noise.get_noise_2d(x * 2.3 + 500.0, z * 2.3)))
				if w <= 0.01:
					continue
				var nz := noise.get_noise_2d(x, z)
				if nz < -0.8:
					continue                                       # a clearing
				w *= clampf(0.95 + nz * 0.6, 0.0, 1.0)
				var edge := 1.0 - smoothstep(0.45, 0.95, w)        # broadleaf where the forest thins, pines in the dense part
				var p := 0.0
				match kind:
					0: p = minf(1.0, w * 1.3) * 0.42
					1: p = minf(1.0, w * 1.3) * (0.5 + 0.2 * edge)
					2: p = w * 0.7
				if roll > p * density:
					continue
				var pos := Vector2(x, z)
				if blocked(pos, keep, 1.0):
					continue
				var k: int = data.cell_index(x, z)
				if k < 0 or data.is_river(k) or data.is_pond(k) or data.is_sea(k):
					continue
				var slope := _slope_deg(data, x, z)
				if slope > MAX_SLOPE_DEG:
					continue
				var y: float = data.visual_ground(x, z)
				var arch := "P1" if kind == 0 else ("B1" if kind == 1 else "S1")
				var height := 0.0
				var sxz := 1.0
				var sy := 1.0
				var meshh := 1.0
				var snag: bool = kind != 2 and rs < SNAG_SHARE
				if snag:
					arch = "X1"
					height = 4.0 + 8.0 * rh
					meshh = 0.7
					sxz = 1.0 + 0.4 * rw
				elif arch == "P1":
					height = 9.0 + 10.0 * rh   # the lab's 8-19 m
					sxz = 0.85 + 0.35 * rw
				elif arch == "B1":
					height = 9.0 + 8.0 * rh    # the lab's 9-17 m, crown 0.85-1.25 wide
					sxz = 0.85 + 0.4 * rw
				else:
					height = 1.0 + 1.5 * rh
					meshh = 0.37                                   # the lab's bush mesh is 0.37 units tall
					sxz = 1.0 + 0.3 * rw
				sy = height / meshh
				var sxz2 := sy * sxz * (0.5 if arch == "X1" else 1.0)   # a snag is as thin as a trunk, not a crown
				var variant := int(rv % int(PaintTree.VARIANTS[arch]))
				var c := cos(ry * TAU)
				var s := sin(ry * TAU)
				var chunk := Vector2i(floori((x - nest.x + 1000.0) / CHUNK), floori((z - nest.y + 1000.0) / CHUNK))
				if not out.has(chunk):
					out[chunk] = {"ymin": 1e9, "ymax": -1e9}
				var rec: Dictionary = out[chunk]
				var key := "%s:%d" % [arch, variant]
				if not rec.has(key):
					rec[key] = PackedFloat32Array()
				var buf: PackedFloat32Array = rec[key]
				var sink := 0.1 + 0.25 * minf(slope / MAX_SLOPE_DEG, 1.0)   # trunk base sits in the slope
				var up := Vector3.UP
				if arch == "S1":
					# a bush lies along its slope: upright, a 5 m crown was half buried uphill and hung in the air downhill (play note fa00b5)
					up = Grounding.up_at(data, x, z, S1_HALF * sxz2)
					var low: float = float(S1_BOTTOM[variant]) * sy
					var bx := x + up.x * low
					var bz := z + up.z * low
					y = data.visual_ground(bx, bz)
					var base_y := 0.0
					var top_y := 0.0
					var ring := S1_HALF * sxz2 * BUSH_RING
					for q in 16:
						var qa := q * TAU / 16.0
						var qx := cos(qa) * ring
						var qz := sin(qa) * ring
						var off: float = data.visual_ground(bx + qx, bz + qz) - y + (up.x * qx + up.z * qz) / up.y
						base_y = minf(base_y, off)
						top_y = maxf(top_y, off)
					if base_y < -2.0 * Grounding.HANG or top_y > minf(2.0 * Grounding.HANG, 0.3 * height):
						continue                                   # the lip or the foot of a cliff: no bush sits there without hanging or drowning
					y += base_y - up.y * low   # the crown's lowest vertex lands on the lowest ground under it, then 0.1 m into it
					sink = 0.1
				var sx := sxz2
				var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3(c * sx, 0.0, -s * sx), Vector3(0.0, sy, 0.0), Vector3(s * sx, 0.0, c * sx))
				buf.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, y - sink, b.x.z, b.y.z, b.z.z, z, 0.5, 0.5, 0.5, rj])
				rec[key] = buf
				rec["ymin"] = minf(rec.ymin, y - 1.0)
				rec["ymax"] = maxf(rec.ymax, y + height * 1.15)
	return out

# ------------------------------------------------------------------ nodes

func build(data, world_seed: int, nest: Vector2, tier_in: int, threaded: bool = true) -> void:
	tier = clampi(tier_in, 0, 2)
	# the generators and their textures are made on the main thread once (cached); workers only read `data`
	for arch in PaintTree.ARCHETYPES:
		for v in int(PaintTree.VARIANTS[arch]):
			for lod in PaintTree.lods(arch):
				PaintTree.mesh(arch, v, lod, tier, _kit)
	var density := 1.0 if tier == 2 else (0.85 if tier == 1 else 0.6)    # light tier: fewer trees (plan 6)
	if not threaded:
		_accept(plan(data, world_seed, nest, density))
		return
	_pending = 1
	_task = WorkerThreadPool.add_task(func() -> void:
		var res := plan(data, world_seed, nest, density)
		_mutex.lock()
		_results.append(res)
		_mutex.unlock())

func _collect() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _exit_tree() -> void:
	_collect()

func _accept(res: Dictionary) -> void:
	for chunk in res:
		_jobs.append([chunk, res[chunk]])
	chunks_total = _jobs.size()
	# nearest the valley centre first
	_jobs.sort_custom(func(a, b) -> bool: return Vector2(a[0]).length_squared() > Vector2(b[0]).length_squared())

func _process(_dt: float) -> void:
	if _pending > 0:
		_mutex.lock()
		var got := _results.duplicate()
		_results.clear()
		_mutex.unlock()
		for res in got:
			_pending -= 1
			_collect()
			_accept(res)
	if not _jobs.is_empty():
		var job: Array = _jobs.pop_back()
		apply_chunk(job[0], job[1])

## True when the layout is generated and every chunk node exists.
func ready_for_view() -> bool:
	return _pending == 0 and _jobs.is_empty()

## Applies every outstanding chunk now (tests, evidence stills).
func settle() -> void:
	while _pending > 0:
		_mutex.lock()
		var got := _results.duplicate()
		_results.clear()
		_mutex.unlock()
		for res in got:
			_pending -= 1
			_collect()
			_accept(res)
		OS.delay_msec(5)
	while not _jobs.is_empty():
		var job: Array = _jobs.pop_back()
		apply_chunk(job[0], job[1])

func _mmi(mesh: Mesh, buf: PackedFloat32Array, aabb: AABB, shadows: bool, vis_begin: float, vis_end: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = aabb
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = vis_begin
	mi.visibility_range_end = vis_end
	return mi

func apply_chunk(chunk: Vector2i, rec: Dictionary) -> void:
	var x0 := float(chunk.x) * CHUNK - 1000.0
	var z0 := float(chunk.y) * CHUNK - 1000.0
	var aabb := AABB(Vector3(x0 - 12.0, rec.ymin - 4.0, z0 - 12.0), Vector3(CHUNK + 24.0, rec.ymax - rec.ymin + 8.0, CHUNK + 24.0))
	var holder := Node3D.new()
	holder.name = "Forest_%d_%d" % [chunk.x, chunk.y]
	add_child(holder)
	# Node ranges are coarse (a chunk is judged from its centre, half a diagonal of 90 m): the shader's per-instance fade is exact.
	var margin := CHUNK * 0.71
	var far_bufs := {}
	for key in rec:
		if key == "ymin" or key == "ymax":
			continue
		var parts: PackedStringArray = (key as String).split(":")
		var arch := parts[0]
		var v := int(parts[1])
		var buf: PackedFloat32Array = rec[key]
		var count := buf.size() / 16
		instances[arch] = int(instances.get(arch, 0)) + count
		for lod in PaintTree.lods(arch):
			var rg := PaintTree.lod_ranges(arch, lod, tier)
			if lod == PaintTree.FAR:
				if not far_bufs.has(arch):
					far_bufs[arch] = PackedFloat32Array()
				var fb: PackedFloat32Array = far_bufs[arch]
				fb.append_array(buf)
				far_bufs[arch] = fb
				continue
			var vin: Vector2 = rg[0]
			var vout: Vector2 = rg[1]
			holder.add_child(_mmi(PaintTree.mesh(arch, v, lod, tier, _kit), buf, aabb, lod == PaintTree.HI,   # Mid does not cast: the sun's shadows end at 80 m and Mid starts at 60 (draw calls)
			 maxf(vin.x - margin, 0.0) if lod != PaintTree.HI else 0.0, vout.y + margin))
	var far_end: float = PaintTree.RANGES[tier].far
	for arch in far_bufs:
		var rg := PaintTree.lod_ranges(arch, PaintTree.FAR, tier)
		holder.add_child(_mmi(PaintTree.mesh(arch, 0, PaintTree.FAR, tier, _kit), far_bufs[arch], aabb, false, maxf((rg[0] as Vector2).x - margin, 0.0), far_end + margin))
	chunks_applied += 1
	_holders[chunk] = holder
