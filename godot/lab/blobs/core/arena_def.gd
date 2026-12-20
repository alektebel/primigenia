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

# ---- stage 2 pieces (all starting values: lab dimensions, not the game's) ----------------------------------------------------------------
const TREE_POS := Vector2(-14.0, -14.0)               # the Canopy anchor: a trunk and five branches 4 to 7.5 m up
const TREE_R := 0.9
const TREE_H := 8.5                                    # the trunk is a column this high (collision)
const BRANCHES := [                                    # a, b: ends (x, z); h: top height (m); w: width (m). Wide = forgiving, narrow = balance
	{"a": Vector2(-13.1, -14.0), "b": Vector2(-6.0, -14.0), "h": 4.0, "w": 1.8},       # 0 low and wide, east
	{"a": Vector2(-13.35, -13.35), "b": Vector2(-9.5, -9.5), "h": 5.0, "w": 1.1},      # 1 a step up, north-east
	{"a": Vector2(-14.0, -13.1), "b": Vector2(-14.0, -7.0), "h": 6.2, "w": 0.6},       # 2 narrow, north
	{"a": Vector2(-14.9, -14.0), "b": Vector2(-18.6, -14.0), "h": 7.0, "w": 0.55},     # 3 narrow and high, west
	{"a": Vector2(-3.8, -14.0), "b": Vector2(-0.8, -14.0), "h": 4.6, "w": 0.9},        # 4 across a 2.2 m gap from the end of branch 0
	{"a": Vector2(-7.5, -8.0), "b": Vector2(-3.0, -5.0), "h": 5.4, "w": 0.5},          # 5 across a 2.5 m gap from the end of branch 1
]
const SOFT := [14.0, -14.0, 8.0]                      # the DigGround anchor: soft ground [x, z, radius]; dig-in only here
const WALL_Z := 18.0                                   # the Cliff anchor: a wall along x at this z, from WALL_X0 to WALL_X1, WALL_H high
const WALL_X0 := -19.0
const WALL_X1 := -9.0
const WALL_H := 8.0

static func in_soft(p: Vector2) -> bool:
	return p.distance_to(Vector2(SOFT[0], SOFT[1])) < float(SOFT[2])

## Height of the top of the highest branch under p that is at most `from_z + tol` (m above the ground), or -1 if none.
static func branch_top(p: Vector2, from_z: float, tol := 0.3) -> float:
	var best := -1.0
	for br in BRANCHES:
		var h := float(br.h)
		if h <= from_z + tol and h > best and seg_d(p, br.a, br.b) <= float(br.w) * 0.5:
			best = h
	return best

## Index of the branch whose top is `h` (+-0.05) under p, or -1.
static func branch_index(p: Vector2, h: float) -> int:
	for i in BRANCHES.size():
		var br: Dictionary = BRANCHES[i]
		if absf(float(br.h) - h) < 0.05 and seg_d(p, br.a, br.b) <= float(br.w) * 0.5:
			return i
	return -1

static func seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := clampf((p - a).dot(ab) / maxf(l2, 1e-9), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func on_wall_zone(p: Vector2) -> bool:
	return p.x >= WALL_X0 and p.x <= WALL_X1

static func ground_y(x: float, z: float) -> float:
	if x <= SLOPE_X0:
		return 0.0
	var h := minf((x - SLOPE_X0) * SLOPE_RISE, SLOPE_MAX)
	return h

static func in_water(p: Vector2) -> bool:
	return p.distance_to(Vector2(POND[0], POND[1])) < float(POND[2])

## A scenario (experiences/<id>.json "arena") may replace the rocks and make the ground longer north-south: `set_layout({"rocks": [[x, z, r]...], "half_z": 40})`.
## sim.reset_fight() sets it from the preset every time, so a fight without a scenario always has the default layout. `rev` bumps when it changes (the view rebuilds).
static var layout_rocks: Array = ROCKS
static var layout_half_z := HALF
static var rev := 0

static func set_layout(d: Dictionary) -> void:
	var rk: Array = d.get("rocks", ROCKS)
	var hz := float(d.get("half_z", HALF))
	if str(rk) != str(layout_rocks) or hz != layout_half_z:
		layout_rocks = rk.duplicate(true)
		layout_half_z = hz
		rev += 1

static func rock_rows() -> Array:
	return layout_rocks

static func rocks() -> Array:
	var out: Array = []
	for r in rock_rows():
		out.append({"pos": Vector2(r[0], r[1]), "r": float(r[2])})
	return out

## Is the straight line a-b blocked by a rock?
static func line_blocked(a: Vector2, b: Vector2) -> bool:
	for r in rock_rows():
		var c := Vector2(r[0], r[1])
		var ab := b - a
		var l2 := ab.length_squared()
		var t := clampf((c - a).dot(ab) / maxf(l2, 1e-9), 0.0, 1.0)
		if c.distance_to(a + ab * t) < float(r[2]):
			return true
	return false
