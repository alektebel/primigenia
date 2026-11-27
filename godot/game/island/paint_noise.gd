extends RefCounted
## CPU twin of the integer-hash noise in shaders/paint_ground.gdshaderinc (pm_hash, pm_cell, pm_noise and the patch and flower-drift masks), exact in the
## integer part. Lets tests and evidence tools find where the painted patches and flower drifts are without a GPU, and pins the same pattern on every GPU.

const MASK := 0xFFFFFFFF
const WIND := Vector2(0.8, 0.6)
const DRIFT := 0.3
const PATCH_SCALE := 0.012
const PATCH_OFFSET := Vector2(53.0, 732.0)   # = PM_PATCH_OFFSET in paint_ground.gdshaderinc

static func pm_hash(x: int, y: int) -> int:
	var h := ((x & MASK) * 1597334677 & MASK) ^ ((y & MASK) * 3812015801 & MASK)
	h = ((h ^ (h >> 16)) * 2246822519) & MASK
	h = ((h ^ (h >> 13)) * 3266489917) & MASK
	return h ^ (h >> 16)

static func cell(ix: int, iy: int) -> float:
	return float(pm_hash(ix + 32768, iy + 32768)) / 4294967295.0

static func noise(p: Vector2) -> float:
	var ix := floori(p.x)
	var iy := floori(p.y)
	var f := Vector2(p.x - ix, p.y - iy)
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var a := lerpf(cell(ix, iy), cell(ix + 1, iy), f.x)
	var b := lerpf(cell(ix, iy + 1), cell(ix + 1, iy + 1), f.x)
	return lerpf(a, b, f.y)

static func patch_noise(xz: Vector2, t: float) -> float:
	var q := xz + PATCH_OFFSET - WIND * (DRIFT * t)
	var w := Vector2(noise(q * 0.02 + Vector2(5.2, 1.3)), noise(q * 0.02 + Vector2(1.7, 9.2))) - Vector2(0.5, 0.5)
	q += w * 70.0
	return noise(q * PATCH_SCALE) * 0.55 + noise(q * PATCH_SCALE * 2.6 + Vector2(13.0, 7.0)) * 0.45

## Flower drift noise before the threshold (the shader's pm_flower_mask is smoothstep(0.685, 0.715, this)).
static func flower_noise(xz: Vector2) -> float:
	return noise(xz * 0.021 + Vector2(31.0, 17.0)) * 0.65 + noise(xz * 0.047 + Vector2(3.0, 41.0)) * 0.35

static func in_flower_drift(xz: Vector2) -> bool:
	return flower_noise(xz) >= 0.70
