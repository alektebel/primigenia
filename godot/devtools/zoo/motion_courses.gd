extends RefCounted
## Terrain courses of the movement eval (docs/briefs/motion-eval.md). Same shape as zoo_course.gd (the zoo takes either as
## `course_mod`) but every course owns the whole field: one lane, x 0, the creature starts at (0, START_Z) and runs along +z.
## `current` names the course the next field_entry() builds; the eval sets it before building a Zoo. Everything here is a pure
## function of (course, x, z): no random numbers, so a run is the same every time.
##
## flat_walk / flat_trot / flat_run  one long straight (the gait is the Zoo's run_speed / sprint, set by the eval)
## stopgo      start, run 2.5 s, stop, wait, four times (own course; the branch anim/body-first-b1 has a `startstop`: unify at merge)
## slope_up / slope_down  one 15 degree ramp of 5 m rise
## cross_slope  the whole lane tilted 12 degrees across the heading
## rough       ground made of sine bumps, 14 cm amplitude, slopes up to about 10 degrees
## drop        a ledge, as high as the body's leg reach, walked off under a heading order (a go order refuses cliffs; C lets a steered body fall)
## jump        flat; a jump key press every 4 s while running

const LANE_W := 24.0
const N := 256
const SIZE := 256.0
const BASE_H := 5.0
const START_Z := -118.0
const END_Z := 112.0                  # the eval stops recording when the body is past this z
const NAMES := ["flat_walk", "flat_trot", "flat_run", "stopgo", "slope_up", "slope_down", "cross_slope", "rough", "drop", "jump",
	"turn90_walk", "turn90_run", "turn90_sprint", "turn180_walk", "turn180_run", "turn180_sprint", "zigzag_walk", "zigzag_run", "zigzag_sprint",
	"climb_up", "climb_down", "climb_side", "dig",
	"fight_approach", "fight_bite", "fight_guard", "fight_dodge", "fight_retreat", "fight_flee", "befriend_approach"]
## Fight and befriend courses: the foes ring_foes.gd kinds placed ahead of the start ({kind, dx, dz}); C runs them (docs/briefs/motion-eval-result.md)
static func wild(name: String) -> Array:
	match name:
		"fight_approach":
			return [{"kind": "dummy", "dz": 24.0}]
		"fight_bite":
			return [{"kind": "dummy", "dz": 9.0}]
		"fight_guard", "fight_dodge":
			return [{"kind": "charger", "dz": 15.0}]
		"fight_retreat", "fight_flee":
			return [{"kind": "charger", "dz": -START_Z + 15.0}]       # the body is teleported to the middle of the field first (the field has no room behind the start)
		"befriend_approach":
			return [{"kind": "Rondo", "dz": 24.0}]
	return []
const SLOPE_DEG := 15.0
const SLOPE_RISE := 5.0
const SLOPE_Z0 := -30.0
const CROSS_DEG := 12.0
const ROUGH_AMP := 0.14
const CLIMB_RISE := 9.0
const DROP_Z := -40.0
const DROP_H := 0.9

static var current := "flat_walk"
static var grade_deg := 30.0         # the climb courses' ramp: the eval sets it per body from C's climb formula (core/src/steer.c cp_steer_body)
static var drop_h := DROP_H          # the ledge height of the drop course; the eval sets it from the body's leg length (the C safe fall is 1.5 leg lengths)

static func dodge_foe(dir: int) -> Dictionary:
	return {"k": "dodge_foe", "dir": dir, "after": 2, "timeout": 60, "hold": 6}

static func lane_x(i: int, count: int) -> float:
	return (float(i) - float(count - 1) * 0.5) * LANE_W

static func slope_len() -> float:
	return SLOPE_RISE / tan(deg_to_rad(SLOPE_DEG))

static func height_of(name: String, x: float, z: float) -> float:
	match name:
		"slope_up", "slope_down":
			return BASE_H + clampf((z - SLOPE_Z0) * tan(deg_to_rad(SLOPE_DEG)), 0.0, SLOPE_RISE)
		"cross_slope":
			return BASE_H + clampf(x, -12.0, 12.0) * tan(deg_to_rad(CROSS_DEG)) + 12.0 * tan(deg_to_rad(CROSS_DEG))
		"rough":
			return BASE_H + ROUGH_AMP * (0.55 * sin(1.7 * x + 0.6) * cos(1.3 * z + 0.2) + 0.30 * sin(0.9 * z + 1.1 * x + 2.0) + 0.15 * sin(3.1 * z - 2.3 * x))
		"drop":
			return BASE_H + drop_h if z < DROP_Z else BASE_H
		"climb_up", "climb_down":
			return BASE_H + clampf((z - SLOPE_Z0) * tan(deg_to_rad(grade_deg)), 0.0, CLIMB_RISE)
		"climb_side":
			return BASE_H + (clampf(x, -12.0, 12.0) + 12.0) * tan(deg_to_rad(grade_deg))
		_:
			return BASE_H

# Ground height at a world point (the signature of zoo_course.gd: `count` is the number of lanes, always 1 here).
static func height(x: float, z: float, _count: int = 1) -> float:
	return height_of(current, x, z)

static func field_entry(_count: int) -> Dictionary:
	var cell := SIZE / float(N)
	var arr := PackedFloat32Array()
	arr.resize(N * N)
	for j in N:
		var z := (float(j) + 0.5) * cell - SIZE * 0.5
		for i in N:
			arr[j * N + i] = height_of(current, (float(i) + 0.5) * cell - SIZE * 0.5, z)
	return {"n": N, "size_m": SIZE, "height": arr, "hash": "30%02x" % NAMES.find(current), "seed": 0}

static func go(x: float, z: float, r: float = 2.5, mx: int = 1500) -> Dictionary:
	return {"k": "go", "x": x, "z": z, "r": r, "max": mx}

static func head_z(ticks: int) -> Dictionary:
	return {"k": "head", "hx": 0, "hz": 32767, "ticks": ticks}

static func head_xz(x: float, z: float, ticks: int) -> Dictionary:
	return {"k": "head", "hx": int(round(x * 32767.0)), "hz": int(round(z * 32767.0)), "ticks": ticks}

static func wait(ticks: int) -> Dictionary:
	return {"k": "wait", "ticks": ticks}

static func course(name: String, x0: float) -> Array:
	match name:
		"stopgo":
			var s: Array = []
			for q in 4:
				s.append(head_z(25))
				s.append(wait(35))
			return s
		"slope_up":
			return [{"k": "tp", "x": x0, "z": SLOPE_Z0 - 18.0}, go(x0, SLOPE_Z0 - 14.0, 1.5), go(x0, SLOPE_Z0 + slope_len() + 20.0, 2.0)]
		"slope_down":
			var top := SLOPE_Z0 + slope_len() + 12.0
			return [{"k": "tp", "x": x0, "z": top}, wait(8), go(x0, SLOPE_Z0 - 20.0, 2.0)]
		"cross_slope":
			return [go(x0, 110.0, 3.0)]
		"drop":
			return [{"k": "tp", "x": x0, "z": DROP_Z - 9.0}, head_z(150)]       # steered by hand (a heading order): only then does C let a body walk off a ledge and fall
		"turn90_walk", "turn90_run", "turn90_sprint":
			return [head_z(45), head_xz(1.0, 0.0, 60), head_xz(0.0, 1.0, 60)]          # straight, a right-angle left, a right-angle right
		"turn180_walk", "turn180_run", "turn180_sprint":
			return [head_z(45), head_xz(0.0, -1.0, 70), head_z(60)]                      # straight, about-face, about-face
		"zigzag_walk", "zigzag_run", "zigzag_sprint":
			var zz: Array = []
			for q in 5:
				zz.append(head_xz(0.7071 if q % 2 == 0 else -0.7071, 0.7071, 28))        # 45 degrees either side, every 2.8 s
			return zz
		"climb_up":
			return [{"k": "tp", "x": x0, "z": SLOPE_Z0 - 14.0}, head_z(150)]
		"climb_down":
			return [{"k": "tp", "x": x0, "z": SLOPE_Z0 + CLIMB_RISE / tan(deg_to_rad(grade_deg)) + 6.0}, wait(8), head_xz(0.0, -1.0, 150)]
		"climb_side":
			return [{"k": "tp", "x": x0, "z": -40.0}, head_z(130)]       # along z, across the fall line (the ground rises toward +x): the left side is up the slope
		"dig":
			return [wait(1000000)]       # the body stands; the eval drives the dig action itself (devtools/zoo/dig_probe.gd does the same)
		"fight_approach":
			return [{"k": "approach", "ticks": 90}, {"k": "wait", "ticks": 15}]
		"fight_bite":
			return [{"k": "attack", "ticks": 140}]
		"fight_guard":
			return [{"k": "guard", "ticks": 110}]
		"fight_dodge":
			# One dodge press per foe wind-up (zoo.gd "dodge_foe": 2 ticks after the wind-up's first tick, 60-tick time-out, then it presses anyway and
			# records it). The scripted player cannot die: the foe's bite is x1.55 and a KO reset is not a movement fault ("god" op, A223).
			return [{"k": "god"}, {"k": "attack", "ticks": 30}, dodge_foe(2), {"k": "attack", "ticks": 12}, dodge_foe(6), dodge_foe(4), {"k": "guard", "ticks": 30}]
		"fight_retreat":
			# the hurt reaction fires on the foe's first hit on the player (time-out 60 ticks), not on a tick number. No god flag here: with it the player
			# stays in the duel at 1 hp and every cased retreat is "stalled" by the foe's bites (docs/briefs/eval-fight-courses-result.md)
			return [{"k": "tp", "x": x0, "z": 0.0}, {"k": "attack", "ticks": 25}, {"k": "hurt_hit", "share": 0.2, "hx": 0, "hz": -32767, "ticks": 80, "timeout": 60}]
		"fight_flee":
			return [{"k": "tp", "x": x0, "z": 0.0}, {"k": "head", "hx": 0, "hz": -32767, "ticks": 100}]
		"befriend_approach":
			return [{"k": "social", "ticks": 160}]
		"jump":
			var j: Array = []
			for q in 3:
				j.append(head_z(40))
				j.append({"k": "jump"})
			j.append(head_z(40))
			return j
		_:
			return [go(x0, 115.0, 3.0)]
