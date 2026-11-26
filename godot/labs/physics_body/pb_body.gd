extends RefCounted
## One lab creature (A163), two modes over the same scripted sim target:
##  "today"   stand-in for the current approach: the body is rigid in the sim frame (no lag, no collision), feet cycle on a
##            distance-driven gait table.
##  "physics" Rain World style: every body node is a verlet point mass pulled toward its place in the sim frame by a spring,
##            joined to its parent by a distance constraint, colliding with the ground; feet are reactive footholds
##            (step when the foot falls behind its home, never leave the ground while the other group swings).
## Visual only: the target arrays are the sim's, nothing here feeds back into it.

const DT := 1.0 / 60.0
const SUB := 2
const GRAV := 9.8
const ITER := 2

class Limb:
	var node := 0
	var off := Vector3.ZERO      # hip offset from its node, in the sim frame
	var home := Vector3.ZERO     # resting foothold, in the sim frame (y ignored)
	var segs := PackedFloat32Array()
	var ltot := 0.0
	var group := 0
	var side := 1.0
	var foot := Vector3.ZERO
	var from := Vector3.ZERO
	var planted := true
	var t := 0.0
	var hip := Vector3.ZERO
	var joints := PackedVector3Array()
	var phase0 := 0.0
	var slide := 0.0             # measured by the lab: horizontal drag of the foot while planted this stance

var def: Dictionary
var mode := "physics"
var terrain
var tgt
var nn := 0
var par := PackedInt32Array()
var rest := PackedVector3Array()
var rad := PackedFloat32Array()
var invm := PackedFloat32Array()
var kpose := PackedFloat32Array()
var cdamp := PackedFloat32Array()
var rlen := PackedFloat32Array()
var pos := PackedVector3Array()
var prev := PackedVector3Array()
var tpos := PackedVector3Array()
var tprev := PackedVector3Array()
var ff := 0.85                    # share of the target velocity the node damping tracks (1 = no steady-state lag)
var limbs: Array = []
var step_i := 0
var unit := 0.3
var length := 1.0
var walk := 1.0
var runv := 2.0
var fric := 0.2
var wave: Dictionary = {}
var gait: Dictionary = {}
var tune_k := 1.0                 # global multipliers the lab can change live
var tune_zeta := 1.0
var dtrav := 0.0
# sim frame of the current step
var origin := Vector3.ZERO
var fwd3 := Vector3.FORWARD
var left := Vector3.LEFT
var up3 := Vector3.UP
var vel := Vector3.ZERO
var speed := 0.0
var _waving := false

func _init(body_def: Dictionary, mode_name: String, terr, target, lane_z: float = 0.0) -> void:
	def = body_def
	mode = mode_name
	terrain = terr
	tgt = target
	unit = float(def.unit)
	length = float(def.length)
	walk = float(def.walk)
	runv = float(def.run)
	fric = float(def.get("friction", 0.2))
	wave = def.get("wave", {})
	gait = def.get("gait", {})
	var zeta: float = float(def.get("zeta", 0.4))
	var ns: Array = def.nodes
	nn = ns.size()
	for k in nn:
		var nd: Dictionary = ns[k]
		par.append(int(nd.p))
		rest.append(Vector3(float(nd.x), float(nd.y), float(nd.z)))
		rad.append(float(nd.r))
		invm.append(1.0 / float(nd.m))
		kpose.append(float(nd.k))
		cdamp.append(2.0 * zeta * sqrt(float(nd.k)))
		rlen.append(0.0 if int(nd.p) < 0 else (rest[k] - rest[int(nd.p)]).length())
	pos.resize(nn)
	prev.resize(nn)
	tpos.resize(nn)
	tprev.resize(nn)
	ff = float(def.get("ff", 0.85))
	_waving = not wave.is_empty()
	var ng := 1
	for ld in def.limbs:
		ng = maxi(ng, int(ld.group) + 1)
	for ld in def.limbs:
		var L := Limb.new()
		L.node = int(ld.node)
		L.off = Vector3(ld.off[0], ld.off[1], ld.off[2])
		L.home = Vector3(ld.home[0], 0.0, ld.home[2])
		L.home.x = float(ld.home[0])
		L.segs = PackedFloat32Array(ld.segs)
		for s in L.segs:
			L.ltot += s
		L.group = int(ld.group)
		L.side = float(ld.side)
		L.phase0 = float(L.group) / float(ng)
		L.joints.resize(L.segs.size() + 1)
		limbs.append(L)
	reset()

func reset() -> void:
	step_i = 0
	dtrav = 0.0
	_frame(0)
	_targets(0.0)
	for k in nn:
		pos[k] = tpos[k]
		prev[k] = tpos[k]
		tprev[k] = tpos[k]
	for L in limbs:
		L.planted = true
		L.foot = _home_world(L, Vector3.ZERO)
		L.hip = _hip(L)
		_solve(L)

# ---------------------------------------------------------------- frame
func _frame(i: int) -> void:
	var th: float = tgt.yaw[i]
	var ph: float = tgt.pitch[i]
	var f := Vector3(cos(th), 0.0, sin(th))
	left = Vector3.UP.cross(f)
	fwd3 = f * cos(ph) + Vector3.UP * sin(ph)
	up3 = -f * sin(ph) + Vector3.UP * cos(ph)
	origin = Vector3(tgt.px[i], tgt.gy[i], tgt.pz[i])
	vel = Vector3(tgt.vx[i], 0.0, tgt.vz[i])
	speed = tgt.spd[i]

func _to_world(l: Vector3) -> Vector3:
	return origin + left * l.x + up3 * l.y + fwd3 * l.z

func sim_root() -> Vector3:
	return _to_world(rest[0])

func _targets(t: float) -> void:
	var ramp := clampf(speed / walk, 0.0, 1.0)
	for k in nn:
		var l := rest[k]
		if _waving:
			var s: float = float(wave.amp) * ramp * sin(TAU * (float(wave.freq) * t + l.z / float(wave.wl)))
			l.x += s * (0.15 + 0.85 * clampf(-l.z / length, 0.0, 1.0))
		tpos[k] = _to_world(l)

# ---------------------------------------------------------------- step
func step() -> void:
	var i := step_i
	if i >= tgt.n:
		return
	_frame(i)
	var t := i * DT
	_targets(t)
	if mode == "today":
		for k in nn:
			pos[k] = tpos[k]
			prev[k] = tpos[k]
		_feet_today()
	else:
		var kk := tune_k
		var cz := tune_zeta
		var h := DT / SUB
		if i == tgt.hit_step:
			for k in nn:
				var w := 0.5 + 0.5 * float(k) / float(maxi(nn - 1, 1))
				prev[k] -= left * (tgt.hit_speed * w * invm[k] / invm[0] * 0.5) * h
		for _s in SUB:
			for k in nn:
				var p := pos[k]
				var v := p - prev[k]
				var vt: Vector3 = (tpos[k] - tprev[k]) * (ff / DT)
				var a := kpose[k] * kk * (tpos[k] - p) - cdamp[k] * cz * sqrt(kk) * (v / h - vt)
				a.y -= GRAV
				prev[k] = p
				pos[k] = p + v + a * h * h
			for _it in ITER:
				for k in range(1, nn):
					var pk: int = par[k]
					if pk < 0:
						continue
					var d := pos[k] - pos[pk]
					var ln := d.length()
					if ln < 0.00001:
						continue
					var c := d * ((ln - rlen[k]) / ln)
					var wsum := invm[k] + invm[pk]
					pos[k] -= c * (invm[k] / wsum)
					pos[pk] += c * (invm[pk] / wsum)
			for k in nn:
				var p := pos[k]
				var gh: float = terrain.h(p.x, p.z) + rad[k]
				if p.y < gh:
					p.y = gh
					var v := p - prev[k]
					v.x *= 1.0 - fric
					v.z *= 1.0 - fric
					v.y = maxf(v.y, 0.0)
					pos[k] = p
					prev[k] = p - v
		_feet_phys()
	for k in nn:
		tprev[k] = tpos[k]
	for L in limbs:
		_solve(L)
	step_i += 1

# ---------------------------------------------------------------- feet
func _hip(L: Limb) -> Vector3:
	return pos[L.node] + left * L.off.x + up3 * L.off.y + fwd3 * L.off.z

func _home_world(L: Limb, lead: Vector3) -> Vector3:
	var p := origin + left * L.home.x + fwd3 * L.home.z + lead
	p.y = terrain.h(p.x, p.z)
	return p

func _clamp_reach(L: Limb) -> void:
	var hz := L.hip
	var mx: float = L.ltot * float(gait.get("reach_frac", 0.97))
	if L.planted:
		# the foot stays on the ground: limit the horizontal radius so the 3D distance stays within the leg
		var dh := Vector2(L.foot.x - hz.x, L.foot.z - hz.z)
		var gf: float = terrain.h(L.foot.x, L.foot.z)
		var rmax := sqrt(maxf(mx * mx - (hz.y - gf) * (hz.y - gf), 0.0))
		var dn := dh.length()
		if dn > rmax:
			var nh := Vector2(hz.x, hz.z) + dh * (rmax / maxf(dn, 0.0001))
			L.slide += dn - rmax
			L.foot = Vector3(nh.x, terrain.h(nh.x, nh.y), nh.y)
	else:
		var d := L.foot - hz
		var dl := d.length()
		if dl > mx:
			L.foot = hz + d * (mx / dl)

func _feet_phys() -> void:
	if limbs.is_empty():
		return
	var swing_group := -1
	for L in limbs:
		if not L.planted:
			swing_group = L.group
	var swing_t: float = float(gait.swing)
	var lead := vel * float(gait.lead)
	for L in limbs:
		L.hip = _hip(L)
		var home := _home_world(L, lead)
		if L.planted:
			var behind := Vector2(L.foot.x - home.x, L.foot.z - home.z).length()
			var forced: bool = L.foot.distance_to(L.hip) > L.ltot * 0.9
			var want: bool = behind > float(gait.trig) * L.ltot
			if forced or (want and (swing_group == -1 or swing_group == L.group)):
				L.planted = false
				L.t = 0.0
				L.from = L.foot
				swing_group = L.group
				L.slide = 0.0
		else:
			L.t += DT / swing_t
			var s := smoothstep(0.0, 1.0, minf(L.t, 1.0))
			var f: Vector3 = L.from.lerp(home, s)
			var hh: float = terrain.h(f.x, f.z)
			f.y = hh + float(gait.arc) * sin(PI * minf(L.t, 1.0)) + lerpf(maxf(L.from.y - hh, 0.0), 0.0, s)
			L.foot = f
			if L.t >= 1.0:
				L.planted = true
				L.foot = home
				L.slide = 0.0
		_clamp_reach(L)

func _feet_today() -> void:
	var stride: float = float(gait.get("stride", 0.5))
	var walkr := clampf((speed / walk - 1.0) / maxf(runv / walk - 1.0, 0.1), 0.0, 1.0)
	var duty: float = lerpf(float(gait.get("duty", 0.6)), float(gait.get("duty_run", 0.5)), walkr)
	if limbs.is_empty():
		return
	var inswing := false
	for L in limbs:
		if fposmod(dtrav / stride + L.phase0, 1.0) >= duty:
			inswing = true
	if speed < 0.1 and inswing:
		dtrav += stride * DT / (stride / walk)
	else:
		dtrav += speed * DT
	var dir := vel.normalized() if speed > 0.05 else Vector3.ZERO
	var lead := dir * (0.5 * duty * stride)
	for L in limbs:
		L.hip = _hip(L)
		var ph := fposmod(dtrav / stride + L.phase0, 1.0)
		var home := _home_world(L, lead)
		if ph < duty:
			if not L.planted:
				L.planted = true
				L.foot = home
				L.slide = 0.0
		else:
			if L.planted:
				L.planted = false
				L.from = L.foot
				L.slide = 0.0
			var s := smoothstep(0.0, 1.0, (ph - duty) / (1.0 - duty))
			var f: Vector3 = L.from.lerp(home, s)
			var hh: float = terrain.h(f.x, f.z)
			f.y = hh + float(gait.arc) * sin(PI * s) + lerpf(maxf(L.from.y - hh, 0.0), 0.0, s)
			L.foot = f
		_clamp_reach(L)

# ---------------------------------------------------------------- limb pose (visual)
func _solve(L: Limb) -> void:
	var hz := L.hip
	var ft := L.foot
	var n := L.segs.size()
	L.joints[0] = hz
	L.joints[n] = ft
	var d := ft - hz
	var dl := maxf(d.length(), 0.001)
	var dir := d / dl
	if n == 2:
		var l1: float = L.segs[0]
		var l2: float = L.segs[1]
		var dd := clampf(dl, absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
		var a := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
		var hgt := sqrt(maxf(l1 * l1 - a * a, 0.0))
		var pole := up3 + left * (0.6 * L.side)
		pole -= dir * pole.dot(dir)
		pole = pole.normalized() if pole.length() > 0.001 else up3
		L.joints[1] = hz + dir * a + pole * hgt
	else:
		var ltot := L.ltot
		var arch := minf(sqrt(maxf(3.0 * dl * (ltot - dl) / 8.0, 0.0)), 0.6 * ltot)
		var pole := up3 - dir * up3.dot(dir)
		pole = pole.normalized() if pole.length() > 0.001 else up3
		var acc := 0.0
		for j in range(1, n):
			acc += L.segs[j - 1]
			var u := acc / ltot
			L.joints[j] = hz + d * u + pole * (arch * 4.0 * u * (1.0 - u))

func lag_cm() -> float:
	var r := sim_root()
	var d := pos[0] - r
	return Vector2(d.x, d.z).length() * 100.0

func penetration_cm() -> float:
	var worst := 0.0
	for k in nn:
		var p := pos[k]
		var gh: float = terrain.h(p.x, p.z)
		worst = maxf(worst, gh - (p.y - rad[k]))
	return worst * 100.0
