extends RefCounted
## Slip presentation (docs/briefs/slope-posture-2.md item 9; visual only). C owns the slide (A66: grip limit per body, `sliding`, `grip_deg`);
## this reads those and post-processes the controller pose once per frame, like loco_jump.gd. F10 option "slip": off | A scrabble | B sit.
##   warning  within WARN_DEG of the grip limit one foot loses its purchase and scrabbles, the body shivers a little;
##   slide    the legs splay, the body drops low and turns to face uphill, the feet rake the slope (A, light bodies) or the hind end sits down and
##            the forelegs brace ahead (B, and heavy bodies in A), the tail goes up as a counterweight;
##   recover  once C stops sliding the body stands up again, with a shaky stand that dies out in about a second.
## A body that is adapted (its grip is above the slope) never reaches `sliding`, so none of this runs for it. Tumbling stays with actor_driver's
## fall pose (C `falling`, airborne slip), which this does not touch.

const WARN_DEG := 3.0           # degrees under the grip limit where the warning starts (owner brief)
const DROP := 0.24              # body drop at a full slide, in hip heights
const SPLAY := 0.32             # lateral foot spread at a full slide, in hip heights
const RAKE := 0.30              # how far a scrabbling foot rakes along the slope, in hip heights
const TURN_MAX := 1.1           # rad the body turns to face uphill at most
const SIT_PITCH := 0.55         # rad, nose up, the sit version at a full slide

static var mode: StringName = &"A"      # off | A | B, set by the F10 option "slip"

var k := 0.0                    # slide blend 0..1 (eased)
var warn := 0.0                 # warning blend 0..1
var shake := 0.0                # shaky stand after a slide, 1 -> 0
var active := false
var t := 0.0
var _turn := 0.0
var _was_sliding := false

## sliding: C's flag. slope_tan: tan of the slope under the body; grip_deg: C's limit for this body. uphill: world unit vector (horizontal), yaw: the
## body's heading. mass: 0 light .. 1 heavy. Returns true when the pose was modified.
func apply(dt: float, sliding: bool, slope_tan: float, grip_deg: float, uphill: Vector3, yaw: float, mass: float, pose: Dictionary, ref_h: float, hip_loc: Array) -> bool:
	if dt <= 0.0 or not pose.has("root") or mode == &"off":
		k = 0.0
		warn = 0.0
		shake = 0.0
		active = false
		return false
	var deg := rad_to_deg(atan(slope_tan))
	var warn_t := smoothstep(grip_deg - WARN_DEG, grip_deg, deg) if grip_deg > 0.0 else 0.0
	warn = lerpf(warn, 0.0 if sliding else warn_t, 1.0 - exp(-dt / 0.12))
	k = move_toward(k, 1.0 if sliding else 0.0, dt / (0.16 if sliding else 0.45))
	if _was_sliding and not sliding:
		shake = 1.0
	_was_sliding = sliding
	shake = maxf(0.0, shake - dt / 1.1) if not sliding else 0.0
	if k < 0.002 and warn < 0.01 and shake <= 0.0:
		active = false
		_turn = 0.0
		return false
	active = true
	t += dt
	var hh := maxf(ref_h, 0.05)
	var sit := mode == &"B" or mass > 0.8          # a heavy body sits back even in version A
	# the body: lower, turn to face uphill, pitch (sit: nose up), shiver
	var yaw_err := wrapf(atan2(uphill.x, uphill.z) - yaw, -PI, PI)
	_turn = lerpf(_turn, clampf(yaw_err, -TURN_MAX, TURN_MAX) * k * 0.8, 1.0 - exp(-dt / 0.18))
	var tremor := shake * sin(t * 38.0) + 0.35 * warn * sin(t * 31.0)
	var off_y := -DROP * k * hh - 0.03 * warn * hh + 0.012 * hh * tremor
	var pitch_t := -SIT_PITCH * k * (0.5 + 0.5 * mass) if sit else -0.12 * k        # rotation about +X is nose down
	var old_root: Transform3D = pose.root
	var root := old_root
	var com: Vector3 = pose.get("com", root.origin)
	var pivot := Vector3(com.x, com.y + off_y, com.z)
	root.origin.y += off_y
	var rot := Basis(Vector3.UP, _turn) * Basis(old_root.basis * Vector3.RIGHT, pitch_t) * Basis(old_root.basis * Vector3.BACK, 0.04 * tremor)
	root = Transform3D(rot, pivot - rot * pivot) * root
	var xf := root * old_root.affine_inverse()
	pose.root = root
	if pose.has("hips"):
		var hips: PackedVector3Array = pose.hips
		for i in hips.size():
			hips[i] = xf * hips[i]
		pose.hips = hips
	pose.com = xf * com
	# the feet
	if pose.has("feet"):
		var feet: PackedVector3Array = (pose.feet as PackedVector3Array).duplicate()
		var contact: Array = (pose.contact as Array).duplicate()
		var swing_u: PackedFloat32Array = (pose.swing_u as PackedFloat32Array).duplicate()
		var left_v: Vector3 = root.basis * Vector3.RIGHT
		var fwd_v: Vector3 = root.basis * Vector3.BACK
		var n := feet.size()
		# the foot that loses its grip first in the warning: the one farthest down the slope
		var weak := 0
		var low := 1e9
		for j in n:
			var d := feet[j].dot(uphill)
			if d < low:
				low = d
				weak = j
		for j in n:
			var hl: Vector3 = hip_loc[j] if j < hip_loc.size() else Vector3.ZERO
			var sgn := signf(hl.x) if absf(hl.x) > 1e-4 else 1.0
			var f: Vector3 = feet[j]
			f += left_v * sgn * SPLAY * hh * k              # away from the body's middle (rig: +x is the body's left)
			if sit and k > 0.0:
				if hl.z > 0.0:
					f += fwd_v * 0.18 * hh * k * (0.5 + 0.5 * mass)       # forelegs braced ahead
				else:
					f -= fwd_v * 0.10 * hh * k                             # hind legs trailing, flat
			var scr := 0.0 if sit else k
			if j == weak:
				scr = maxf(scr, warn)
			if scr > 0.01:
				var ph := t * 15.0 + float(j) * 2.1
				f += uphill * RAKE * hh * scr * 0.5 * sin(ph)
				f.y += 0.07 * hh * scr * maxf(0.0, cos(ph))
				if cos(ph) > 0.3:
					contact[j] = false
					swing_u[j] = 0.5
			feet[j] = f
		pose.feet = feet
		pose.contact = contact
		pose.swing_u = swing_u
	if pose.has("tail"):
		(pose.tail as Dictionary).pitch = float((pose.tail as Dictionary).pitch) - 0.4 * k - 0.08 * warn
	return true
