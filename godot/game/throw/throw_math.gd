extends RefCounted
## Throwing arm to try out (docs/briefs/throw-test.md, A147), dev prototype ahead of artillery A1. Delete this folder when A1 lands.
## Exact GDScript port of core/src/launch.c (branch sim/launch-a0, read only): integer maths, int64 intermediates, truncating
## divisions as in C. Units: grams, millimetres, mm/s, permille. Nothing here touches the C world.

const SUBSTEP_HZ := 80
const G_MMS2 := 9810
const MAX_STEPS := 2400
const SIN_Q14 := [0,286,572,857,1143,1428,1713,1997,2280,2563,2845,3126,3406,3686,3964,4240,4516,4790,5063,5334,5604,5872,6138,6402,6664,6924,7182,7438,7692,7943,8192,8438,8682,8923,9162,9397,9630,9860,10087,10311,10531,10749,10963,11174,11381,11585,11786,11982,12176,12365,12551,12733,12911,13085,13255,13421,13583,13741,13894,14044,14189,14330,14466,14598,14726,14849,14968,15082,15191,15296,15396,15491,15582,15668,15749,15826,15897,15964,16026,16083,16135,16182,16225,16262,16294,16322,16344,16362,16374,16382,16384]
const TIP_STEADY := 0
const TIP_STUMBLES := 1
const TIP_FALLS := 2

static func isqrt(n: int) -> int:
	# float seed, then exact integer correction (same result as the bisection it replaces, much cheaper)
	if n <= 0:
		return 0
	var r := int(sqrt(float(n)))
	while r * r > n:
		r -= 1
	while (r + 1) * (r + 1) <= n:
		r += 1
	return mini(r, 4294967295)

static func icbrt(n: int) -> int:
	var lo := 0
	var hi := 2097151
	while lo < hi:
		var mid := lo + (hi - lo + 1) / 2
		if mid * mid * mid <= n:
			lo = mid
		else:
			hi = mid - 1
	return lo

static func sin_q14(deg: int) -> int:
	return SIN_Q14[clampi(deg, 0, 90)]

static func cos_q14(deg: int) -> int:
	return SIN_Q14[90 - clampi(deg, 0, 90)]

## in: {body_g, stance_mm, height_mm, limb_mm, muscle_g, rock_g, arms, brace_pm}. Returns CpLaunchOut as a Dictionary.
static func calc(inp: Dictionary) -> Dictionary:
	var M := clampi(int(inp.body_g), 1000, 2000000)
	var b := clampi(int(inp.stance_mm), 100, 1200)
	var h := clampi(int(inp.height_mm), 0, 6000)
	var L := clampi(int(inp.limb_mm), 200, 4000)
	var mt := clampi(int(inp.muscle_g), 0, M / 2)
	var m := clampi(int(inp.rock_g), 1, 20000)
	var nA := clampi(int(inp.arms), 1, 2)
	var br := clampi(int(inp.brace_pm), 0, 900)
	var l15 := isqrt(L * L * L * 1000)
	var mA := (M * l15 + 6000000 * mt) / 50000
	var sz5 := icbrt(M * 14285714286)
	var tau := nA * mt * sz5 * 2250000 / (159 * 100000)
	var stat := (2000 * m + mA) * L * 981 / 200000
	var lift := (stat * 1000 + tau / 2) / tau if tau > 0 else 100000
	if lift > 100000:
		lift = 100000
	var can := tau > 0 and stat <= tau
	var o := {"limb_mass_g": mA / 1000, "lift_pm": lift, "can_lift": 1 if can else 0, "v_energy": 0, "v_joint": 0, "v": 0,
		"tip_wind_pm": 0, "tip_rel_pm": 0, "tip_pm": 0, "tip_state": TIP_STEADY}
	var m3 := 3000 * m + mA
	var ve := isqrt(216000000000 * mt / m3)
	var vj := 28 * L * (1000 - lift) / 1000 if can else 0
	o.v_energy = mini(ve, 2000000)
	o.v_joint = vj
	if not can:
		return o
	var v := mini(ve, vj)
	if v > 65535:
		v = 65535
	o.v = v
	var xcom_um := ((2000 * m + mA) * L * 9) / (20 * (M + m))
	var twd := b * (1000 + br)
	var tw := (xcom_um * 1000 + twd / 2) / twd
	var arc100 := 6 * sz5 / 10 + 280 * L
	var a1k := 50000 * v * v / arc100
	var t1 := (m3 * a1k + 3 * M * 500) / (3 * M * 1000)
	var trd := G_MMS2 * b * (1000 + br)
	var tr := (t1 * h * 1000 + trd / 2) / trd
	o.tip_wind_pm = mini(tw, 1000000)
	o.tip_rel_pm = mini(tr, 1000000)
	var tip := mini(maxi(tw, tr), 1000000)
	o.tip_pm = tip
	o.tip_state = TIP_FALLS if tip >= 1000 else (TIP_STUMBLES if tip >= 800 else TIP_STEADY)
	return o

static func radius_mm(rock_g: int) -> int:
	var m := clampi(rock_g, 1, 20000)
	return maxi(icbrt(m * 10381 / 100), 1)

static func drag_k(rock_g: int) -> int:
	var m := clampi(rock_g, 1, 20000)
	var c := icbrt(m * 1000000000000)
	return (208158187 + c / 2) / c

static func rdiv(n: int, d: int) -> int:
	return (n + d / 2) / d if n >= 0 else (n - d / 2) / d

## A body: {x, y, z (mm), fx, fy, fz (1/64 mm), vx, vy, vz (mm/s * 64)}. hx, hz Q15 heading.
static func start(x: int, y: int, z: int, v: int, elev: int, hx: int, hz: int) -> Dictionary:
	var vv := clampi(v, 0, 200000)
	var vh := (vv * cos_q14(elev) + 8192) >> 14
	var vy := (vv * sin_q14(elev) + 8192) >> 14
	return {"x": x, "y": y, "z": z, "fx": 0, "fy": 0, "fz": 0,
		"vx": (((vh * hx + 16384) >> 15) * 64), "vz": (((vh * hz + 16384) >> 15) * 64), "vy": vy * 64}

static func speed_mms(b: Dictionary) -> int:
	var s: int = int(b.vx) * int(b.vx) + int(b.vy) * int(b.vy) + int(b.vz) * int(b.vz)
	return isqrt(s) / 64

static func _adv(b: Dictionary, p: String, f: String, vo: int, vn: int) -> void:
	var q: int = int(b[p]) * 64 + int(b[f]) + rdiv(vo + vn, 160)
	var fl := q / 64 if q >= 0 else -((-q + 63) / 64)
	b[p] = fl
	b[f] = q - fl * 64

## One 12.5 ms sub-step: gravity and quadratic drag, then the trapezoid position update.
static func step(b: Dictionary, k: int) -> void:
	var kk := clampi(k, 0, 30000)
	var vx: int = b.vx
	var vy: int = b.vy
	var vz: int = b.vz
	var s := vx * vx + vy * vy + vz * vz
	var sp := isqrt(s)
	const D := 5120000000000
	var nx := vx - kk * sp * vx / D
	var nz := vz - kk * sp * vz / D
	var ny := vy - kk * sp * vy / D - G_MMS2 * 64 / SUBSTEP_HZ
	_adv(b, "x", "fx", vx, nx)
	_adv(b, "y", "fy", vy, ny)
	_adv(b, "z", "fz", vz, nz)
	b.vx = nx
	b.vy = ny
	b.vz = nz

## Flat ground at y = 0 from (0, h, 0): the lab flight. Returns {landed, land_x, land_z, apex_y, speed, steps}.
static func fly(v: int, elev: int, h: int, rock_g: int, hx: int, hz: int) -> Dictionary:
	var k := drag_k(rock_g)
	var o := {"landed": 0, "land_x": 0, "land_z": 0, "apex_y": h, "speed": 0, "steps": 0}
	var b := start(0, h, 0, v, elev, hx, hz)
	for i in MAX_STEPS:
		var px: int = int(b.x) * 64 + int(b.fx)
		var py: int = int(b.y) * 64 + int(b.fy)
		var pz: int = int(b.z) * 64 + int(b.fz)
		step(b, k)
		o.steps = i + 1
		var qx: int = int(b.x) * 64 + int(b.fx)
		var qy: int = int(b.y) * 64 + int(b.fy)
		var qz: int = int(b.z) * 64 + int(b.fz)
		if int(b.y) > int(o.apex_y):
			o.apex_y = b.y
		if qy <= 0 and int(b.vy) < 0:
			var den := py - qy
			o.land_x = rdiv(px * den + (qx - px) * py, den * 64)
			o.land_z = rdiv(pz * den + (qz - pz) * py, den * 64)
			o.speed = speed_mms(b)
			o.landed = 1
			return o
	return o

## Release speed (mm/s) whose flat-ground range is `range_mm`, by bisection on fly() (elevation fixed, heading +x). Range grows with v.
static func speed_for_range(range_mm: int, elev: int, h: int, rock_g: int) -> int:
	var lo := 1000
	var hi := 65535
	while hi - lo > 8:
		var mid := (lo + hi) / 2
		var f := fly(mid, elev, h, rock_g, 32768, 0)
		if f.landed == 1 and int(f.land_x) < range_mm:
			lo = mid
		else:
			hi = mid
	return hi
