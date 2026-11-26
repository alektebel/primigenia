extends RefCounted
## The lab's world: an analytic heightfield (fixed seed) and the rule fields that place every layer. Pure functions of (x, z), so the CPU
## placement, the baked rule map and the terrain mesh all agree. Visual lab only: it is NOT the C terrain (the extension is not built in
## this worktree); the rules (slope, moisture, distance to water, light gaps) are the ones that will read the Star massif fields later.
##
## Metres. Origin = the meadow patch centre (60 x 60 m). A stream runs N-S along the clearing's east edge. Forest beyond ~46 m, hills to
## ~100 m inside 600 m, a distant ridge line (the night look) at 1.5-3 km.

const SEED := 1121
const PATCH := 60.0                 # the lab patch edge, m
const MAP_HALF := 800.0             # the baked rule map covers +-800 m
const MAP_N := 1024

var n_roll := FastNoiseLite.new()
var n_hill := FastNoiseLite.new()
var n_ridge := FastNoiseLite.new()
var n_edge := FastNoiseLite.new()
var n_moist := FastNoiseLite.new()
var n_gap := FastNoiseLite.new()
var n_flower := FastNoiseLite.new()
var n_flower2 := FastNoiseLite.new()
var n_patch := FastNoiseLite.new()
var n_hue := FastNoiseLite.new()

func _init() -> void:
	_cfg(n_roll, SEED, 0.011, 3)
	_cfg(n_hill, SEED + 1, 0.0042, 4)
	_cfg(n_ridge, SEED + 2, 0.00075, 5)
	n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_cfg(n_edge, SEED + 3, 0.022, 2)
	_cfg(n_moist, SEED + 4, 0.006, 3)
	_cfg(n_gap, SEED + 5, 0.018, 2)
	_cfg(n_flower, SEED + 6, 0.045, 2)
	_cfg(n_flower2, SEED + 7, 0.06, 2)
	_cfg(n_patch, SEED + 8, 0.03, 2)
	_cfg(n_hue, SEED + 9, 0.02, 2)

func _cfg(n: FastNoiseLite, s: int, f: float, oct: int) -> void:
	n.seed = s
	n.frequency = f
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = oct

static func sstep(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

# ---------------------------------------------------------------- water

## x of the stream centre line at z.
static func stream_x(z: float) -> float:
	return 47.0 + 11.0 * sin(z / 52.0 + 1.0) + 5.0 * sin(z / 19.0)

## Distance to the stream centre line, m (approximate, horizontal).
func water_dist(x: float, z: float) -> float:
	return absf(x - stream_x(z)) * 0.92

# ---------------------------------------------------------------- terrain

## Height without the stream channel.
func height_base(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var roll := n_roll.get_noise_2d(x, z) * 2.2 * (1.0 - 0.55 * sstep(60.0, 200.0, r))
	var hills := sstep(65.0, 340.0, r) * (38.0 + 70.0 * (0.5 + 0.5 * n_hill.get_noise_2d(x * 1.0 + 300.0, z * 1.0)))
	var rid := 0.5 + 0.5 * n_ridge.get_noise_2d(x, z)
	var mount := sstep(420.0, 2300.0, r) * (160.0 + 780.0 * rid * rid)
	return roll + hills + mount

func height(x: float, z: float) -> float:
	var h := height_base(x, z)
	var dx := x - stream_x(z)
	var chan := exp(-(dx * dx) / (2.0 * 2.6 * 2.6)) * 1.7
	# a gentle bed: the whole valley dips a little toward the stream
	var bed := exp(-(dx * dx) / (2.0 * 30.0 * 30.0)) * 1.4
	return h - chan - bed

func water_level_at(z: float) -> float:
	return height_base(stream_x(z), z) - 1.25 - 1.4

func normal(x: float, z: float) -> Vector3:
	var e := 0.8
	var hl := height(x - e, z)
	var hr := height(x + e, z)
	var hd := height(x, z - e)
	var hu := height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()

func slope(x: float, z: float) -> float:
	return 1.0 - normal(x, z).y     # 0 flat .. ~0.3 steep

# ---------------------------------------------------------------- rule fields

## Clearing radius around the patch centre (the meadow), irregular.
func clear_radius(x: float, z: float) -> float:
	return 47.0 + 9.0 * n_edge.get_noise_2d(x * 0.8, z * 0.8)

## Canopy cover 0..1: 0 in the meadow, a wall ~12 m wide at its edge, light gaps and a tree line at altitude.
func canopy(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var f := sstep(0.0, 11.0, r - clear_radius(x, z))
	var h := height_base(x, z)
	f *= 1.0 - sstep(420.0, 560.0, h)                       # tree line
	f *= 1.0 - 0.7 * sstep(0.18, 0.34, slope(x, z))         # cliffs
	var gap := sstep(0.28, 0.5, n_gap.get_noise_2d(x + 90.0, z - 40.0))
	f *= 1.0 - 0.8 * gap * sstep(70.0, 110.0, r)           # light gaps (the meadow edge stays a wall)
	return f

func gap_light(x: float, z: float) -> float:
	return sstep(0.12, 0.5, n_gap.get_noise_2d(x + 90.0, z - 40.0))

## Moisture 0..1 (stand-in for the climate M1 field): wet near the stream and low ground, dry on ridges.
func moisture(x: float, z: float) -> float:
	var dw := water_dist(x, z)
	var h := height_base(x, z)
	var m := 0.62 * exp(-dw / 28.0) + 0.38 * (1.0 - sstep(0.0, 160.0, h)) + 0.34 * n_moist.get_noise_2d(x, z)
	return clampf(m, 0.0, 1.0)

## Hue jitter of a crown 0..1 smooth in space (neighbouring trees share a mood) plus the tree's own random number.
func crown_mood(x: float, z: float) -> float:
	return 0.5 + 0.5 * n_hue.get_noise_2d(x, z)

# ---------------------------------------------------------------- baked rule map

## RGBA8 map over +-MAP_HALF: R canopy, G moisture, B stream bed / rock, A meadow grass. Sampled by the ground shader.
func bake_map() -> Image:
	var data := PackedByteArray()
	data.resize(MAP_N * MAP_N * 4)
	var cell := 2.0 * MAP_HALF / float(MAP_N)
	var k := 0
	for j in MAP_N:
		var z := -MAP_HALF + (float(j) + 0.5) * cell
		for i in MAP_N:
			var x := -MAP_HALF + (float(i) + 0.5) * cell
			var cn := canopy(x, z)
			var mo := moisture(x, z)
			var dw := water_dist(x, z)
			var bed := (1.0 - sstep(2.0, 5.5, dw)) * 0.8 + sstep(0.2, 0.4, slope(x, z)) * 0.7
			var mead := (1.0 - cn) * sstep(1.5, 4.0, dw)
			data[k] = int(clampf(cn, 0.0, 1.0) * 255.0)
			data[k + 1] = int(clampf(mo, 0.0, 1.0) * 255.0)
			data[k + 2] = int(clampf(bed, 0.0, 1.0) * 255.0)
			data[k + 3] = int(clampf(mead, 0.0, 1.0) * 255.0)
			k += 4
	return Image.create_from_data(MAP_N, MAP_N, false, Image.FORMAT_RGBA8, data)

# ---------------------------------------------------------------- placement

## Jittered-grid candidates of a layer inside [-half, half]^2: calls `accept` with (x, z, rng) and returns the accepted Vector2 positions.
static func scatter(half: float, cell: float, seed: int, accept: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array = []
	var n := int(ceil(2.0 * half / cell))
	for j in n:
		for i in n:
			var x := -half + (float(i) + rng.randf()) * cell
			var z := -half + (float(j) + rng.randf()) * cell
			if accept.call(x, z, rng):
				out.append(Vector2(x, z))
	return out
