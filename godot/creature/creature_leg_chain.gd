class_name CreatureLegChain
extends RefCounted
## One leg: hip -> knee -> foot, solved with the two-bone IK of
## web/creature/rig.js update() (law of cosines plus a pole vector).
## No gait here: a locomotion module sets `foot_target` (the point on the
## ground under the sole, global space), optionally `foot_yaw` / `foot_pitch`,
## and calls solve(). Positions are in the Creature node's local space unless
## the method name says global.

const DOWN := Vector3(0, -1, 0)

var creature: Node3D          ## the Creature (world placement node)
var part: Dictionary          ## genome part that made this leg
var part_index := -1          ## index in genome.parts
var type := ""                ## part id (pata, zanca, leg_sprinter, ...)
var side := 1                 ## +1 or -1 (mirror across the spine)
var hip_marker: Node3D        ## follows the spine bone; its origin is the hip
var hip_bone := -1            ## skeleton bone that carries the hip
var upper: Node3D             ## thigh segment, local -Y points to the knee
var lower: Node3D             ## shin segment, local -Y points to the ankle
var foot: Node3D              ## foot, origin on the sole
var upper_length := 1.0       ## a
var lower_length := 1.0       ## b
var width := .2               ## w (segment girth; the sole sits w*.6 under the ankle)
var rest_knee := Vector3()    ## knee offset from hip at rest (rk, side applied)
var rest_foot := Vector3()    ## ankle offset from hip at rest (rf, side applied)
var pole := Vector3(0, 0, 1)  ## knee pole direction (creature space)
var hinge := Vector3()        ## knee hinge axis (creature space, unit): rest foot direction x pole. The knee bends about it, so it never
                              ## flips when the leg lines up with the pole (a trailing hind leg, A54); zero = fall back to the pole
var home := Vector3()         ## rest sole point on the ground (creature space, y=0)
var hang := 0.0               ## sole height above ground at rest (0 for grounded legs)
var mirrored_mesh := false    ## fitted G48 legs mirror their meshes by side
var pair_index := 0           ## index of this leg's mount t among the sorted leg mounts
var front := false            ## mount in the front half of the leg mounts
var toe_out := .18            ## toe-out of the planted foot per side (rad); the running foot (zanca) points forward
var toe_reach := 0.0          ## > 0: length of the foot ahead of the ankle; the heel-off pitch is capped so the toe tip sinks at most TOE_SINK
const TOE_SINK := .008

## Inputs written by locomotion.
var foot_target := Vector3()  ## GLOBAL point under the sole
var foot_yaw := 0.0           ## GLOBAL yaw of the foot (rig.js uses the facing)
var foot_pitch := 0.0         ## toe pitch (rig.js lifts -.5*sin during swing)
var foot_tilt := Vector2()    ## ground slope under the planted foot: x along the foot's heading (rise per metre), y to its left (A54)
var allow_stretch := false    ## stretch bones when the target is out of reach (terrain)
var floor_y := -1e9           ## GLOBAL height of the ground near this leg (set by the locomotion adapter); the knee never goes under it. -1e9 = off
const KNEE_CLEAR := .5        ## share of the segment girth the knee keeps above floor_y

## Outputs of the last solve (creature space).
var upper_mat: ShaderMaterial ## skin copies of the two segments (flex uniform), null without the realism shader
var lower_mat: ShaderMaterial
var _flex := -1.0
var hip := Vector3()
var knee := Vector3()
var ankle := Vector3()


func total_length() -> float:
	return upper_length + lower_length


## Hip position in Creature-local space (follows body_root and the spine pose).
func hip_local() -> Vector3:
	var t := Transform3D.IDENTITY
	var n: Node = hip_marker
	while n and n != creature:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t.origin


func hip_global() -> Vector3:
	return creature.global_transform * hip_local() if creature.is_inside_tree() else hip_local()


## Rest pose: knee and ankle at their authored offsets (rig.js non-test branch).
func pose_rest() -> void:
	hip = hip_local()
	knee = hip + rest_knee
	ankle = hip + rest_foot
	_apply(0.0, 0.0, 1.0)
	if creature.is_inside_tree():
		foot_target = creature.global_transform * (ankle - Vector3(0, width * .6, 0))
	else:
		foot_target = ankle - Vector3(0, width * .6, 0)
	foot_yaw = _creature_yaw()


func _creature_yaw() -> float:
	if creature.is_inside_tree():
		var f := creature.global_transform.basis.z
		return atan2(f.x, f.z)
	return creature.rotation.y


## Two-bone IK towards foot_target (global). Returns the clamped hip-ankle
## distance ratio (1 = fully extended).
func solve() -> float:
	var to_local := creature.global_transform.affine_inverse() if creature.is_inside_tree() else Transform3D.IDENTITY
	var target := to_local * foot_target
	var yaw := foot_yaw - _creature_yaw()
	var cb := creature.global_transform.basis.orthonormalized() if creature.is_inside_tree() else Basis()
	return solve_local(target, yaw, foot_pitch, cb)


## IK in creature space. `sole` is the ground point under the sole,
## `yaw_local` the foot yaw relative to the creature.
func solve_local(sole: Vector3, yaw_local := 0.0, pitch := 0.0, body_basis := Basis()) -> float:
	hip = hip_local()
	# the ankle sits width*.6 above the sole along WORLD up (A54: it used to be the body's up, which tilts with the body's pitch and roll;
	# the foot is now laid on the ground, not on the body, so the two must agree or the planted sole slides as the body rocks)
	var up_local := body_basis.inverse() * Vector3(0, 1, 0) if body_basis != Basis() else Vector3(0, 1, 0)
	var a_pt := sole + up_local * (width * .6)
	if not body_pts.is_empty():
		var moved := _ankle_out(a_pt, yaw_local + side * toe_out, pitch, body_basis)
		if not allow_stretch:
			# a leg stretched to its reach cannot take the sidestep without lifting the sole off the ground: keep the largest part of it that is reachable
			var reach := upper_length + lower_length - 0.012
			if (moved - hip).length() > reach:
				var lo := 0.0
				var hi := 1.0
				for _i in 8:
					var mid := 0.5 * (lo + hi)
					if (a_pt.lerp(moved, mid) - hip).length() <= reach:
						lo = mid
					else:
						hi = mid
				moved = a_pt.lerp(moved, lo)
		if swinging:     # a planted foot is a point of the world: it is never moved sideways (the sole would slide); only a foot in the air takes the sidestep
			a_pt = moved
	var dv := a_pt - hip
	var d := dv.length()
	dv = dv / d if d > 1e-6 else DOWN
	var extension := maxf(1.0, (d + .01) / total_length()) if allow_stretch else 1.0
	var la := upper_length * extension
	var lb := lower_length * extension
	d = clampf(d, .08, la + lb - .01)
	var x := (la * la - lb * lb + d * d) / (2 * d)
	var h := sqrt(maxf(la * la - x * x, 0.0))
	var pl := hinge.cross(dv) if hinge.length_squared() > .5 else pole - dv * pole.dot(dv)
	if pl.length_squared() < 1e-4:
		pl = pole - dv * pole.dot(dv)
	if pl.length_squared() < 1e-4:
		pl = Vector3(0, 0, 1)
	pl = pl.normalized()
	knee = hip + dv * x + pl * h
	if h > 1e-4 and ((floor_y > -1e8 and creature.is_inside_tree()) or not body_pts.is_empty()):
		knee = _lift_knee(hip + dv * x, dv, pl, h, hip + dv * d)
	ankle = hip + dv * d
	_apply(yaw_local, pitch, extension, body_basis)
	return d / (la + lb)


var _thigh_r := -1.0

## Radius of the thigh mesh about the hip-knee line, haunch included (creature space, measured once on the built meshes): the girth the leg keeps off the ground.
func thigh_radius() -> float:
	if _thigh_r >= 0.0:
		return _thigh_r
	_thigh_r = 0.5 * width
	if upper == null:
		return _thigh_r
	var r := 0.0
	for mi in upper.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf: Transform3D = upper.global_transform.affine_inverse() * m.global_transform if upper.is_inside_tree() else Transform3D.IDENTITY
		for si in m.mesh.get_surface_count():
			for v in (m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q := xf * v
				r = maxf(r, Vector2(q.x, q.z).length())
	if r > 0.0:
		_thigh_r = r
	return _thigh_r

const ANKLE_BODY := 0.9          ## share of the segment girth the ankle keeps outside the body's capsule chain
const ANKLE_SLACK := 0.02        ## m the ankle may be short of clear before it is moved sideways

## COLL-1: a foot target (a swing foot tucked high in a gallop, a turn that crosses the legs) that falls inside the body is moved sideways, out of the
## capsule chain, along the body's lateral axis (creature space). Visual only: the gait and the root motion are the controller's.
func _ankle_out(p: Vector3, yaw: float, pitch: float, body_basis: Basis) -> Vector3:
	var need := ANKLE_BODY * width
	var fb := Basis(Vector3(0, 1, 0), yaw) * Basis(Vector3(1, 0, 0), pitch - atan(foot_tilt.x)) * Basis(Vector3(0, 0, 1), atan(foot_tilt.y))
	if body_basis != Basis():       # as _apply: the foot lies on the ground, the body's own rotation is taken out
		var yaw_c := atan2(body_basis.z.x, body_basis.z.z)
		fb = body_basis.inverse() * Basis(Vector3(0, 1, 0), yaw_c + yaw) * (Basis(Vector3(1, 0, 0), pitch - atan(foot_tilt.x)) * Basis(Vector3(0, 0, 1), atan(foot_tilt.y)))
	var toe := fb * Vector3(0.0, 0.0, foot_length())
	# a foot target that crossed the midline (a turn in place, legs crossing under the belly) goes back to this leg's own side
	var own := float(side)
	if swinging and p.x * own < 0.6 * absf(hip.x):
		p.x = own * 0.6 * absf(hip.x)
	if swinging:
		p = _clear_of_peers(p, toe)
	var dist := minf(body_clearance(p), body_clearance(p + toe))
	if dist >= need - ANKLE_SLACK:
		return p
	var dir := Vector3(own, 0.0, 0.0)
	if body_basis != Basis():
		# the push stays level with the ground: with the body rolled (death, a dodge) the creature's own sideways axis points up or down
		var wd: Vector3 = body_basis * dir
		wd.y = 0.0
		if wd.length() < 0.5:
			var c := Vector3.ZERO
			for q in body_pts:
				c += q
			c /= float(body_pts.size())
			wd = body_basis * (p - c)
			wd.y = 0.0
		if wd.length() > 1e-4:
			dir = body_basis.inverse() * wd.normalized()
	for _i in 6:
		p += dir * (need - dist + 0.005)
		dist = minf(body_clearance(p), body_clearance(p + toe))
		if dist >= need:
			break
	return p

var _foot_len := -1.0

## Reach of the foot mesh from the ankle along the ground (creature space, measured once on the built meshes).
func foot_length() -> float:
	if _foot_len >= 0.0:
		return _foot_len
	_foot_len = 1.5 * width
	if foot == null or not foot.is_inside_tree():
		return _foot_len
	var r := 0.0
	for mi in foot.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf: Transform3D = foot.global_transform.affine_inverse() * m.global_transform
		for si in m.mesh.get_surface_count():
			for v in (m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q := xf * v
				r = maxf(r, maxf(q.z, 0.0))
	if r > 0.0:
		_foot_len = r
	return _foot_len

const PEER_GAP := 0.9            ## share of the two segment girths two legs keep between their foot, shin and ankle lines

## COLL-1: a swinging foot that would pass through another leg of its own side (fore and hind feet in a gallop, crossing legs in a turn) is moved
## outward, away from the body, until the two keep PEER_GAP of their girths. The other leg is where it was solved last (this frame or the one before).
func _clear_of_peers(p: Vector3, toe: Vector3) -> Vector3:
	var own := float(side)
	for _i in 3:
		var worst := 0.0
		for o in peers:
			if o == self or int(o.side) != side:
				continue
			var gap: float = PEER_GAP * (width + float(o.width))
			# the foot (ankle to toe tip) against the other leg's shin and foot (knee to ankle, ankle to its toe)
			var d := minf(_seg_dist(p, p + toe, o.knee, o.ankle), _seg_dist(p, p + toe, o.ankle, o.foot_tip()))
			worst = maxf(worst, gap - d)
		if worst <= 0.0:
			break
		p.x += own * (worst + 0.005)
	return p

## Tip of the foot as last placed (creature space).
func foot_tip() -> Vector3:
	return ankle + foot.transform.basis * Vector3(0.0, 0.0, foot_length())

static func _seg_dist(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> float:
	# distance between two segments (sampled: five points on each, enough for girth-scale gaps)
	var best := 1e9
	for i in 5:
		var pa := a0.lerp(a1, i / 4.0)
		var ab := b1 - b0
		var t := clampf((pa - b0).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, (pa - (b0 + ab * t)).length())
	return best

const KNEE_TURN_MAX := 1.4       ## rad: the most the knee swings about the hip-ankle line to clear the ground or the body (past it the leg would bend the wrong way)
const KNEE_STEP := 0.2           ## rad between the knee positions tried
const KNEE_SLACK := 0.02         ## m the pole position may be short of clear before the knee is moved (the rest pose stays as authored)
const KNEE_BODY := 0.8           ## share of the segment girth the knee (and mid-shin) keeps outside the body's capsule chain

## Capsule chain of the body in creature space (bone heads and their ring radii), written by Creature.solve_legs once per frame for every leg.
var swinging := false         ## set by the locomotion adapter: this foot is in the air
var peers: Array = []         ## the other legs of the creature (set by Creature.solve_legs)
var body_pts := PackedVector3Array()
var body_rad := PackedFloat32Array()

## Distance from `p` (creature space) to the body capsule chain minus the local radius: negative = inside the body.
func body_clearance(p: Vector3) -> float:
	var best := 1e9
	for k in body_pts.size() - 1:
		var a := body_pts[k]
		var e := body_pts[k + 1]
		var ab := e - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, (p - (a + ab * t)).length() - lerpf(body_rad[k], body_rad[k + 1], t))
	return best

## COLL-1: the knee is free to turn about the hip-ankle line (two-bone IK has that one degree of freedom). The pole puts it where a leg normally
## bends, but a pitched or rolled body (pounce, bite, death) or a tucked swing leg (gallop) can put it under the floor or inside the body:
## then take the position nearest the pole that clears both, never turning more than KNEE_TURN_MAX; if none does, the one that clears most.
## `centre` is the point of the hip-ankle line the knee circle is centred on, `pl` the pole (unit, perpendicular to `dv`), `h` the circle radius.
func _lift_knee(centre: Vector3, dv: Vector3, pl: Vector3, h: float, ankle_pt: Vector3) -> Vector3:
	var g := creature.global_transform
	var use_floor := floor_y > -1e8 and creature.is_inside_tree()
	var need := floor_y + KNEE_CLEAR * width
	var body_need := KNEE_BODY * width
	var best := centre + pl * h
	var best_score := -1e9
	var tried := [0.0]
	var n := int(KNEE_TURN_MAX / KNEE_STEP)
	for k in range(1, n + 1):
		tried.append(k * KNEE_STEP)
		tried.append(-k * KNEE_STEP)
	for phi in tried:
		var kn: Vector3 = centre + (Basis(dv, phi) * pl) * h
		var sc := 1e9
		if use_floor:
			sc = minf(sc, (g * kn).y - need)
		if not body_pts.is_empty():
			sc = minf(sc, body_clearance(kn) - body_need)
			sc = minf(sc, body_clearance(0.5 * (kn + ankle_pt)) - body_need)
			sc = minf(sc, body_clearance(0.75 * kn + 0.25 * ankle_pt) - body_need)
		if sc >= (-KNEE_SLACK if phi == 0.0 else 0.0):
			return kn
		if sc > best_score:
			best_score = sc
			best = kn
	return best

func _apply(yaw_local: float, pitch: float, extension: float, body_basis := Basis()) -> void:
	_update_flex()
	var sx := float(side) if mirrored_mesh else 1.0
	upper.position = hip
	upper.transform.basis = Basis(_arc(DOWN, (knee - hip).normalized())) * Basis.from_scale(Vector3(sx, extension, 1))
	lower.position = knee
	lower.transform.basis = Basis(_arc(DOWN, (ankle - knee).normalized())) * Basis.from_scale(Vector3(sx, extension, 1))
	var y := yaw_local + side * toe_out
	if toe_reach > 0.0 and pitch > 0.0:   # look only: the foot turns about the ankle, so a long toe would dig in during heel-off
		pitch = minf(pitch, atan2(TOE_SINK, toe_reach))
	var fb := Basis(Vector3(0, 1, 0), y) * Basis(Vector3(1, 0, 0), pitch - atan(foot_tilt.x)) * Basis(Vector3(0, 0, 1), atan(foot_tilt.y))
	# A54: the foot lies on the ground, not on the body: when the body pitches, rolls or rocks (gallop) the foot is expressed in the
	# creature's frame through the body's own rotation, so the toe does not dig in (1-2.4 cm on starter B's hooves before)
	if body_basis != Basis():
		var yaw_c := atan2(body_basis.z.x, body_basis.z.z)
		fb = body_basis.inverse() * Basis(Vector3(0, 1, 0), yaw_c + y) * (Basis(Vector3(1, 0, 0), pitch - atan(foot_tilt.x)) * Basis(Vector3(0, 0, 1), atan(foot_tilt.y)))
	# the sole point sits width*.6 under the ankle ALONG THE FOOT'S OWN UP AXIS: with the heel raised the foot pivots about the ankle,
	# so hanging it straight below (as before A54) sank the toe by width*.6*(1-cos(pitch)) (1.5 cm on starter B at 60 deg of heel-off)
	foot.position = ankle - fb * Vector3(0, width * .6, 0)
	foot.transform.basis = fb * Basis.from_scale(Vector3(sx, 1, 1))


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	# THREE.Quaternion.setFromUnitVectors
	var r := from.dot(to) + 1.0
	var q: Quaternion
	if r < 1e-6:
		if abs(from.x) > abs(from.z):
			q = Quaternion(-from.y, from.x, 0, 0)
		else:
			q = Quaternion(0, -from.z, from.y, 0)
	else:
		var c := from.cross(to)
		q = Quaternion(c.x, c.y, c.z, r)
	return q.normalized()


## Knee bend 0 (straight) .. 1: the muscle belly of the limb swells with it (skin.gdshader, muscle actuation).
func _update_flex() -> void:
	if upper_mat == null:
		return
	var a := (knee - hip).normalized()
	var b := (ankle - knee).normalized()
	var f := clampf((1.0 - a.dot(b)) * 1.2, 0.0, 1.0)
	if absf(f - _flex) < .01:
		return
	_flex = f
	upper_mat.set_shader_parameter("flex", f)
	lower_mat.set_shader_parameter("flex", f)
