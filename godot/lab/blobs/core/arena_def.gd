extends RefCounted
## The arena's layout, shared by the sim (collision, water, slope) and the view (meshes). Flat ground 40 m across, a few rocks that break line
## of sight, a slope (east side), a shallow pond (west side), and four empty anchors where stage 2 adds the canopy, soft ground, cliff and air.

const HALF := 20.0                                   # the ground is 40 m across (brief)
const ROCKS := [                                     # [x, z, radius] (circles, 2.5 m tall in the view)
	[-5.0, 1.5, 1.3], [4.5, -2.0, 1.1], [1.0, 8.0, 1.5], [-9.0, -8.0, 1.0], [8.0, 11.0, 1.2],
]
const POND := [-10.0, 6.0, 4.0]                      # [x, z, radius]; shallow: CB_WATER_SPEED 0.6 and no-water moves cannot start
const SLOPE_X0 := 10.0                               # the ground rises east of this x ...
const SLOPE_RISE := 0.22                             # ... by this many metres per metre (about 12 degrees), up to SLOPE_MAX
const SLOPE_MAX := 2.6
const ANCHORS := {                                   # empty named nodes for stage 2 (the view creates them under the root)
	"Canopy": Vector3(-14.0, 0.0, -14.0), "DigGround": Vector3(14.0, 0.0, -14.0), "Cliff": Vector3(-14.0, 0.0, 15.0), "Air": Vector3(0.0, 8.0, 0.0),
}

static func ground_y(x: float, z: float) -> float:
	if x <= SLOPE_X0:
		return 0.0
	var h := minf((x - SLOPE_X0) * SLOPE_RISE, SLOPE_MAX)
	return h

static func in_water(p: Vector2) -> bool:
	return p.distance_to(Vector2(POND[0], POND[1])) < float(POND[2])

static func rocks() -> Array:
	var out: Array = []
	for r in ROCKS:
		out.append({"pos": Vector2(r[0], r[1]), "r": float(r[2])})
	return out

## Is the straight line a-b blocked by a rock?
static func line_blocked(a: Vector2, b: Vector2) -> bool:
	for r in ROCKS:
		var c := Vector2(r[0], r[1])
		var ab := b - a
		var l2 := ab.length_squared()
		var t := clampf((c - a).dot(ab) / maxf(l2, 1e-9), 0.0, 1.0)
		if c.distance_to(a + ab * t) < float(r[2]):
			return true
	return false
