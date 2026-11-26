extends RefCounted
## Ground of the physics-body lab (A163): flat, a 25 degree ramp, or a deterministic rock field scaled to the body.
## Visual and lab only: the real sim heightfield is the C core's.

const RAMP_DEG := 25.0
const RAMP_X0 := 2.0
var kind := "flat"
var unit := 0.3          # rock scale (m): rock height 0.4 unit, spacing 1.1 unit

func _init(k: String = "flat", u: float = 0.3) -> void:
	kind = k
	unit = u

static func _hash(ix: int, iz: int, salt: int) -> float:
	var h: int = (ix * 73856093) ^ (iz * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

func h(x: float, z: float) -> float:
	match kind:
		"slope":
			return tan(deg_to_rad(RAMP_DEG)) * maxf(0.0, x - RAMP_X0)
		"rocks":
			var cs := 1.1 * unit
			var ix := int(floor(x / cs))
			var iz := int(floor(z / cs))
			var out := 0.0
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var cx := ix + dx
					var cz := iz + dz
					if _hash(cx, cz, 1) < 0.45:
						continue
					var rx := (float(cx) + 0.2 + 0.6 * _hash(cx, cz, 2)) * cs
					var rz := (float(cz) + 0.2 + 0.6 * _hash(cx, cz, 3)) * cs
					var rr := unit * (0.45 + 0.4 * _hash(cx, cz, 4))
					var d2 := ((x - rx) * (x - rx) + (z - rz) * (z - rz)) / (rr * rr)
					if d2 < 1.0:
						out = maxf(out, 0.4 * unit * (0.5 + _hash(cx, cz, 5)) * (1.0 - d2) * (1.0 - d2))
			return out * smoothstep(1.0, 2.5, x)
	return 0.0
