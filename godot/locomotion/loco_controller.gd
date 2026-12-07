extends RefCounted

const FrameProfile := preload("res://devtools/frame_profile.gd")
## Locomotion controller (G73): the visual and physical interpretation of the
## C world's position, heading and speed for one creature.
##
## Pure maths, no nodes. Feed it the interpolated world pose every frame with
## step(); read `pose` and hand it to the creature rig.
##
##   var loco = LocoController.new(LocoMorphology.analyse(rig.loco_describe()), ground_fn)
##   loco.step(delta, world_pos, heading_yaw, world_velocity)
##   rig.loco_apply(loco.pose)
##
## Frames: +Y up; a body with yaw 0 faces +Z and yaw 90 degrees faces +X
## (the C world's bearing convention). Body-local +X is the creature's left.

const Gait = preload("loco_gait.gd")
const G := 9.81
const MAX_DT := 1.0 / 90.0
const BANK_K := {&"quadruped": 0.35, &"horizontal_biped": 0.5, &"upright_biped": 0.6, &"multi": 0.2, &"legless": 0.0, &"monopod": 0.4}
const BANK_MAX := {&"quadruped": 0.20, &"multi": 0.20, &"horizontal_biped": 0.30, &"upright_biped": 0.30, &"monopod": 0.30, &"legless": 0.0}
const LAUNCH_K := 0.5           # A54: a quadruped leans into its first steps (nose down) with this share of the acceleration lean it used to show nose up
const GALLOP_LEAN := 0.10       # A54: extra forward lean (rad, nose down) of the bold gallop at Fr >= 2.4, on top of the lab's run lean
const LEAN_ZETA := 0.55         # A54: the acceleration/braking lean is underdamped, so a stop dips and rocks back once instead of freezing
const STRIDE_ATTACK := 0.04     # s: the stride length follows a rising target this fast (it used to lag 0.15 s, so the first steps shuffled at 2.6 Hz)
## The world's speed multiplier M (A164, Gait.game_k) reaches the legs as: gait from the physical Froude number (v / M)^2 / (g h), stride length x M^GAME_STRIDE_EXP,
## so cadence = v / stride grows by M^(1 - GAME_STRIDE_EXP). The plan (faceoff.md section 3) started at 0.5 (sqrt M each); the L0 scorecard (7 zoo bodies, walk and
## gallop, docs/evidence/speeds/l0-scorecard.md) shows foot slip p95 rising with the exponent (giant gallop 2.3 cm at 0, 3.5 at 0.1, 5.0 at 0.5, against the gate of 3 cm),
## because the legs' reach is physical and a longer stride overruns it. 0 keeps the feet planted; try 0.5 only with longer legs.
const GAME_STRIDE_EXP := 0.0
const SWING_VMAX_SPEED := 2.0   # A54: a swinging foot moves at most this many times the body speed...
const SWING_VMAX_BASE := 3.5    # ...plus this many times sqrt(g h) (m/s); steady gallops peak near 9 m/s at 2.8 m/s, the start of a run was 24
const BURST_ACC := 2.2          # A54: m/s2 of forward acceleration (smoothed) that makes a run burst
const BURST_LEAN := 0.07        # rad of extra nose-down lean at full burst
const BURST_CROUCH := 0.10      # share of hip height the body gathers down at full burst (the push-off crouch)
# Face-off legs (A164, faceoff-4): the body moves sideways or backwards while it faces the foe. Starting values; the check is
# locomotion/test/run_tests.gd test_sidestep (no foot crossing through another, legs never stretched, stance slide not above forward).
const CROSS_Z := 0.26           # of hip height: a trailing-side foot lands this far in front of (hind legs: behind) its mirror foot, so a sidestep crosses instead of colliding
const LAT_STRIDE := 0.8        # share of the stride a sidestep takes (the crossing foot lands beside the other one, so the leg reaches further than in a straight step)
const BACK_STRIDE := 0.75       # share of the stride a backward walk takes (a retreat is a short step, not a stride)
const GAIT_DWELL := 0.3         # s: shortest time between gait changes
const FORCE_GAP := 0.0        # s: at most one forced lift-off per gap
const STRAIGHT := 0.985         # longest a leg is allowed to get, as a share of its length
const STRAIGHT_QUAD := 0.958     # M1 starting value: spring/IK reach margin; checked by walk slip and steps knee-flip scorecards
const PLANE_CADENCE_K := 3.0    # the hip plane spring is at least this many times the stride frequency
const CADENCE_MAX_F := 7.0      # stride frequency cap for quadrupeds, in units of the natural frequency 0.25 sqrt(g/h)
## Gait roll amplitude (rad) per plan: the trunk rolls toward the planted front foot, peaking soon after its touchdown
## (Spore gorilla knuckle-walk reference ~7 deg, docs/canon/MOTION.md section 1); scaled by gait below.
const GAIT_ROLL := {&"quadruped": 0.15, &"horizontal_biped": 0.06, &"upright_biped": 0.05, &"multi": 0.04, &"monopod": 0.0, &"legless": 0.0}
const GAIT_ROLL_K := {&"walk": 1.0, &"amble": 1.0, &"tripod": 1.0, &"ripple": 1.0, &"run": 0.7, &"trot": 0.8, &"hop": 0.5, &"gallop": 0.55}
const TOUCHDOWN_REACH := 0.97  # a foot lands within this share of its leg length from where the hip will be (a late touchdown overstretches the leg: heel-off pop = slip)
const TALL := 1.0               # share of the pendulum rise a bouncing gait still takes (1 = straight stance legs in any gait)
const ERECT_FLOOR := 1.0        # sprawled legs vault like straight ones (their lateral offset is part of the leg length)
const REACH_K_QUAD := 0.60      # quadrupeds: stance legs stay within this share of their length from vertical (hips ride high, legs ~0.9+ of full length)
const REACH_K_OTHER := 0.6
const REACH_K_FLIGHT := 0.78    # froude rules, gaits with a flight phase (starting value; checked by slip, leg extension and knee flips in the scorecard)
const CROUCH_MAX_FROUDE := 0.14  # gait lab rule 3 + owner 2026-11-22: when the reach caps the stride, lower the body (and lengthen the flight) instead of raising the cadence
const CROUCH_MAX_QUAD := 0.03   # quadrupeds hardly crouch (size rule, docs/canon/MOTION.md section 2): the stride is clipped instead

## Body-first transients (B1, A215; Gait.body_first). All values are starting values; the tests that check them are in docs/briefs/body-first-b1.md.
const BF_LAG_MAX := 0.25        # A215.3: the visible body never lags the C root by more than this share of its length
const BF_A_LO := 0.12           # fore-aft acceleration (share of g_eff) where the feet start to aim at the capture point...
const BF_A_HI := 0.25           # ...and where they fully do. Steady gaits stay below it (acceleration noise and the walk-run change are about 0.05).
const BF_HOLD := 0.25           # s: the capture-point aiming outlasts the acceleration, so the braking foot in the air keeps its target
const BF_BRACE := 0.15          # share of girdle height the trunk dips under a hard fore-aft acceleration (brace), times the variant's pitch gain
const BF_PITCH_MAX := 0.45      # rad: largest nose-down target of the trunk link (today's lean clamps at 0.3; the bold strengths need the room)
const BF_EARLY_MARGIN := 0.15   # plan 2.3: a foot lifts early when the girdle's capture point is this far (share of girdle height) beyond the front edge of its support
const BF_DROP_MAX := 0.125      # starting value: a girdle dips or rises at most this share of its height per unit of the variant pitch gain (clear 0.25 h, bold 0.375 h) (hero steps knee flips with 0.45 rad); checked by knee_flip
const BF_LAG_REACH := 0.05      # starting value: the lag also stays within this share of the girdle height per unit of the variant lag gain (clear 0.33 h); checked by the knee_flip verdicts of the scorecard
const BF_SLOPE_LO := 0.08       # ground slope (rise per metre) where the trunk model starts to fade out...
const BF_SLOPE_HI := 0.18       # ...and where it is off
const BF_EARLY_GAP := 0.2       # s: a leg is asked to step early at most this often

signal push_off(position: Vector3, strength: float)   # A54: a hind foot leaves the ground in a burst (dust)
signal footfall(leg: int, position: Vector3)
signal liftoff(leg: int, position: Vector3)
signal gait_changed(from: StringName, to: StringName, froude: float)

var morph
var ground: Callable            # func(x: float, z: float) -> float (metres)

# --- readable state
var gait: StringName = &"walk"
var fr := 0.0
var duty := 0.8
var stride := 1.0
var cadence := 0.0              # strides per second
var phase := 0.0                # master stride phase (unbounded)
var bounce := 0.0               # 0 inverted pendulum .. 1 spring-mass
var crouch := 0.0
var time := 0.0
var pose := {}

# --- tunables (dimensionless)
var vault_gain := 1.0           # share of the rigid-leg pendulum arc the hips follow
var leg_axis_torque := 0.25     # share of leg force that pitches the body
var bank_gain := 0.7            # scale of the per-plan bank_k (0.7 = the table as written)
var stability_gain := 0.9
var girdle_gain := 0.085         # girdle yaw per radian of leading-foot offset

var _leap := 0.0                # 0..1: inside a long gallop leap (stride, flight, rise and spine extension grow)
var _burst := 0.0               # 0..1: a run burst (hard forward acceleration into a gallop)
var _legs: Array = []
var _off := PackedFloat32Array()
var _off_cur := PackedFloat32Array()   # footfall offsets in use: they blend to _off over one stride (rule 8)
var _sd := {}                           # parameters of the style in use (Gait.style_params)
var _style: StringName = &""          # the owner move style in use (starter B only, Gait.STYLES), or empty
var _spacing := 1e9                    # shortest distance between neighbouring hips of one side (rule 3 spacing cap)
var _ready_ok := false
var _pos := Vector3.ZERO
var _yaw := 0.0
var _vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _yawrate := 0.0
var _speed_f := 0.0
var _slope_f := 0.0
var _slope_l := 0.0
var _moving := 0.0
# springs: value, velocity
var _a := Vector2.ZERO          # ground-following height of the body origin
var _b := Vector2.ZERO          # fore-aft slope of the hip plane (+ = nose up)
var _c := Vector2.ZERO          # lateral slope of the hip plane (+ = left side up)
var _sx := Vector2.ZERO         # lateral balance shift
var _sz := Vector2.ZERO         # fore-aft balance shift
var _y := Vector2.ZERO          # spring-mass vertical bounce
var _p := Vector2.ZERO          # spring-mass pitch
var _lean := Vector2.ZERO       # pitch from acceleration
var _bank := Vector2.ZERO       # roll from turning
var _gr := Vector2.ZERO         # roll from the weight moving onto the planted front foot (gorilla-style sway)
var _neck_p := Vector2.ZERO
var _neck_y := Vector2.ZERO
var _tail_p := Vector2.ZERO
var _tail_y := Vector2.ZERO
var _drop := 0.0
var _flex := Vector2.ZERO        # spine arch (rad), gallop
var _hip_loc: Array = []          # hips in body space after the girdle yaw
var _st_yaw := PackedFloat32Array()
var _st_x := PackedFloat32Array()
var forced_lifts := 0           # lift-offs caused by the reach guard (quality metric)
var _f_avg := 1.0
var _y_amp := 0.0
var _t_avg := 0.0
var _wave_phase := 0.0
var _omega := 10.0
var _zeta := 0.8
var _ref_h := 0.3
var _stride_mult := 1.0
var _r_feet := 0.5               # mean horizontal distance of the leg homes from the centre of mass
var _gait_t := -1.0              # time of the last gait change (dwell)
var _force_t := -1.0             # time of the last forced lift-off (at most one per 0.05 s)
var intent_yaw = null            # world yaw the player is asking for (head and shoulders lead the body), or null
var lat := 0.0                  # 0..1 how sideways the body moves in its own frame (smoothed); 1 = a pure sidestep
var back := 0.0                 # 0..1 how backwards it moves (smoothed)
var pivoting := false            # turning on the spot: stepping around, half the legs down
# --- body-first state (Gait.body_first != "off"): per girdle (station) lag behind the C root and height, one pitch
var _bf_h := PackedFloat32Array()      # girdle height (mean rest height of the station's legs)
var _bf_lag: Array = []                # Vector2 per station: lag behind the C root along the heading (m, + = behind), rate
var _bf_dy: Array = []                 # Vector2 per station: height offset (m), rate (the trunk pitch comes from the first and last station's)
var _bf_pitch1 := Vector2.ZERO         # trunk pitch of a one-girdle body (a biped): it has no height difference to take it from
var _bf_gate := 0.0                    # 0..1 instant: the acceleration is hard enough to move the trunk
var _bf_slope := 0.0                   # trunk pitch from the link (rise per metre, + = nose up)
var _bf_lagm := 0.0                    # mean fore-aft lag of the girdles (+ = behind the C root)
var bf_early := 0                      # early lift-offs asked for by the support check
var _bf_a := 0.0                       # fore-aft acceleration of the C root, light filter (m/s2)
var _bf_trans := 0.0                   # 0..1 how much the feet aim at the capture point
var _bf_on := false
var bf_lag_frac := 0.0                 # current lag / body length (largest girdle)
var bf_lag_max := 0.0                  # largest lag / body length seen since the last reset (the scorecard's lag_frac)
var bf_clamped := 0                    # sub-steps in which the 0.25 body length clamp was binding
var bf_steps := 0                      # sub-steps run with the model on

func _init(morphology = null, ground_fn: Callable = Callable()) -> void:
	if morphology != null:
		setup(morphology, ground_fn)

func setup(morphology, ground_fn: Callable = Callable()) -> void:
	morph = morphology
	ground = ground_fn
	_ref_h = morph.hip_height
	# Heavier bodies: lower natural frequency and more damping than dynamic
	# similarity alone gives (stocky bodies ride lower and settle slower).
	var rob: float = clamp(morph.robustness, 0.2, 8.0)
	_omega = 12.0 * sqrt(G / _ref_h) * pow(rob, -0.15)
	_zeta = clamp(0.7 + 0.15 * log(max(morph.mass, 1.0) / 10.0) / log(10.0), 0.6, 1.3)
	_stride_mult = clamp(pow(rob, 0.06), 0.9, 1.15)
	gait = Gait.base_gait(morph)
	_off = Gait.offsets(gait, morph)
	_off_cur = _off.duplicate()
	duty = Gait.duty(gait, 0.0)
	bounce = 0.0
	_legs = []
	for i in range(morph.legs.size()):
		_legs.append({"theta": -float(_off[i]), "swing": false, "th0": 0.0, "th1": 1.0,
			"foot": Vector3.ZERO, "from": Vector3.ZERO, "target": Vector3.ZERO, "g_to": 0.0,
			"lift": 0.0, "load": 1.0, "s": 0.5, "u": 0.0, "force": false, "err": 0.0, "rate": 0.0, "t_td": 0.0,
			"phi": 0.0, "dir": Vector3.BACK * -1.0, "ball": Vector3.ZERO, "miss": 0})
	_hip_loc = []
	_r_feet = 0.0
	for m in morph.legs:
		_hip_loc.append(m.hip)
		_r_feet += Vector2(m.home.x - morph.com.x, m.home.z - morph.com.z).length()
	_r_feet = _r_feet / max(float(morph.legs.size()), 1.0)
	_spacing = 1e9
	for a in range(morph.legs.size()):
		for b in range(a + 1, morph.legs.size()):
			var la: Dictionary = morph.legs[a]
			var lb2: Dictionary = morph.legs[b]
			if la.side == lb2.side and la.station != lb2.station:
				_spacing = minf(_spacing, absf(la.hip.z - lb2.hip.z))
	_gait_t = -1.0
	_st_yaw = PackedFloat32Array()
	_st_x = PackedFloat32Array()
	_bf_h = PackedFloat32Array()
	_bf_lag = []
	_bf_dy = []
	for st in morph.stations:
		_st_yaw.append(0.0)
		_st_x.append(0.0)
		var hs := 0.0
		for idx in st.legs:
			hs += float(morph.legs[idx].rest_h)
		_bf_h.append(hs / float(st.legs.size()) if st.legs.size() > 0 else _ref_h)
		_bf_lag.append(Vector2.ZERO)
		_bf_dy.append(Vector2.ZERO)
	_ready_ok = false

func _gy(x: float, z: float) -> float:
	return float(ground.call(x, z)) if ground.is_valid() else 0.0

static func _wrap(x: float) -> float:
	return x - round(x)

static func _spring(s: Vector2, target: float, omega: float, zeta: float, h: float) -> Vector2:
	# implicit damped spring: stable for any omega * h
	var v := (s.y + h * omega * omega * (target - s.x)) / (1.0 + 2.0 * zeta * omega * h + omega * omega * h * h)
	return Vector2(s.x + v * h, v)

static func _lp(tau: float, h: float) -> float:
	return 1.0 - exp(-h / max(tau, 1e-5))

## The world yaw the player is asking for (null: none). The head and the front of the spine start turning
## towards it at once, before the C world's heading has followed.
func set_intent(yaw) -> void:
	intent_yaw = yaw

## Place the creature at rest (also used after a teleport).
func reset(pos: Vector3, yaw: float) -> void:
	_pos = Vector3(pos.x, 0.0, pos.z)
	_yaw = yaw
	_vel = Vector3.ZERO
	_acc = Vector3.ZERO
	_yawrate = 0.0
	_speed_f = 0.0
	_moving = 0.0
	lat = 0.0
	back = 0.0
	var basis := Basis(Vector3.UP, yaw)
	for i in range(_legs.size()):
		var m: Dictionary = morph.legs[i]
		var f: Vector3 = _pos + basis * Vector3(m.home.x, 0.0, m.home.z)
		f.y = _gy(f.x, f.z) + m.ankle
		var l: Dictionary = _legs[i]
		l.foot = f
		l.swing = false
		l.theta = -float(_off[i])
		l.force = false
		l.g_to = f.y - m.ankle
		l.phi = 0.0
		l.dir = basis.z
		l.ball = Vector3(f.x, l.g_to, f.z) + basis.z * m.toe
	for s in ["_flex", "_b", "_c", "_sx", "_sz", "_y", "_p", "_lean", "_bank", "_gr", "_neck_p", "_neck_y", "_tail_p", "_tail_y"]:
		set(s, Vector2.ZERO)
	_a = Vector2(_gy(pos.x, pos.z), 0.0)
	_drop = 0.0
	_bf_zero()
	bf_lag_max = 0.0
	bf_clamped = 0
	bf_steps = 0
	bf_early = 0
	for k in range(_st_yaw.size()):
		_st_yaw[k] = 0.0
		_st_x[k] = 0.0
	for k in range(_hip_loc.size()):
		_hip_loc[k] = morph.legs[k].hip
	_f_avg = 1.0
	_t_avg = 0.0
	_ready_ok = true
	_sub(1e-4, _pos, yaw, Vector3.ZERO, true)

## Advance by dt seconds. `pos` is the interpolated world position (y is
## ignored: height comes from the ground function), `yaw` the heading in
## radians, `vel` the world velocity (derived from positions when omitted).
func step(dt: float, pos: Vector3, yaw: float, vel = null) -> Dictionary:
	if not FrameProfile.enabled:
		return _profile_step(dt, pos, yaw, vel)
	FrameProfile.begin()
	var result = _profile_step(dt, pos, yaw, vel)
	FrameProfile.end(&"locomotion gait/support")
	return result

func _profile_step(dt: float, pos: Vector3, yaw: float, vel = null) -> Dictionary:
	if not _ready_ok or Vector2(pos.x - _pos.x, pos.z - _pos.z).length() > 4.0 * max(morph.body_length, _ref_h) + 12.0 * dt:
		reset(pos, yaw)
		return pose
	if dt <= 0.0:
		return pose
	var p1 := Vector3(pos.x, 0.0, pos.z)
	var v: Vector3 = (p1 - _pos) / dt if vel == null else Vector3(vel.x, 0.0, vel.z)
	var n: int = max(1, int(ceil(dt / MAX_DT)))
	var h := dt / n
	var p0 := _pos
	var y0 := _yaw
	var dy := wrapf(yaw - y0, -PI, PI)
	for k in range(1, n + 1):
		var t := float(k) / n
		_sub(h, p0.lerp(p1, t), y0 + dy * t, v, false)
	return pose

func _sub(h: float, p: Vector3, yaw: float, v: Vector3, settle: bool) -> void:
	time += h
	var basis := Basis(Vector3.UP, yaw)
	var fwd := basis.z
	var left := basis.x
	# --- 1. kinematics of the driving pose
	var a_raw: Vector3 = (v - _vel) / h
	_acc = _acc.lerp(a_raw, _lp(0.18, h))
	_vel = v
	_yawrate = lerpf(_yawrate, wrapf(yaw - _yaw, -PI, PI) / h, _lp(0.1, h))
	_pos = p
	_yaw = yaw
	var speed := v.length()
	_speed_f = lerpf(_speed_f, speed, _lp(0.12, h))
	_bf_step(h, fwd, a_raw, settle)
	var gk: float = Gait.game_k    # the C world's speed multiplier M: the gait follows the physical speed v / M (A164)
	fr = Gait.froude(_speed_f / gk, _ref_h)
	var v_eps := 0.03 * sqrt(G * _ref_h)
	var moving := _speed_f > v_eps
	# plant and pivot: a fast turn on the spot steps around on the lowest gait with half the legs down
	var v_rot := absf(_yawrate) * _r_feet
	pivoting = not _legs.is_empty() and absf(_yawrate) > 1.2 and _speed_f < 0.25 * sqrt(G * _ref_h)
	if pivoting:
		moving = true
	var fr_g := Gait.froude(maxf(_speed_f, v_rot) / gk, _ref_h) if pivoting else fr
	_moving = lerpf(_moving, 1.0 if moving else 0.0, _lp(0.15, h))
	# --- 2. terrain under the body
	var ell: float = max(0.35 * morph.body_length, 0.5 * _ref_h)
	var sf := (_gy(p.x + fwd.x * ell, p.z + fwd.z * ell) - _gy(p.x - fwd.x * ell, p.z - fwd.z * ell)) / (2.0 * ell)
	var sl := (_gy(p.x + left.x * ell, p.z + left.z * ell) - _gy(p.x - left.x * ell, p.z - left.z * ell)) / (2.0 * ell)
	var kt := 1.0 if settle else _lp(0.15, h)
	_slope_f = lerpf(_slope_f, sf, kt)
	_slope_l = lerpf(_slope_l, sl, kt)
	var dir := v / speed if speed > 1e-4 else fwd
	# body-frame velocity (faceoff-4): feet follow where the body goes, not where it faces
	var vl_s := v.dot(left)
	var lat_raw := smoothstep(0.35, 0.75, absf(vl_s) / maxf(speed, 1e-3)) if moving else 0.0
	var back_raw := smoothstep(0.35, 0.75, -v.dot(fwd) / maxf(speed, 1e-3)) * (1.0 - lat_raw) if moving else 0.0
	lat = lerpf(lat, lat_raw, 1.0 if settle else _lp(0.12, h))
	back = lerpf(back, back_raw, 1.0 if settle else _lp(0.12, h))
	var grade := _slope_f * dir.dot(fwd) + _slope_l * dir.dot(left)
	# --- 3. gait and timing
	var g := Gait.select(morph, gait, 0.0 if pivoting else fr)
	var sty: Dictionary = {}
	if Gait.uses_styles(morph):
		var cls := Gait.style_class(morph)
		var names := Gait.style_names(cls, Gait.is_starter_b(morph))
		# A54: a burst goes walk -> gallop in one or two launch strides: the style follows the speed the creature is about to have
		var a_f := _acc.dot(fwd)
		var burst_now: bool = cls == "quad" and a_f > BURST_ACC
		_burst = lerpf(_burst, clampf((a_f - 1.0) / 3.0, 0.0, 1.0) if cls == "quad" else 0.0, _lp(0.12, h))
		var fr_sel := maxf(fr, Gait.froude((speed + 0.4 * a_f) / gk, _ref_h)) if burst_now else fr
		var sn := Gait.style_select(_style, fr_sel, names)
		if sn != _style and (time - _gait_t >= GAIT_DWELL or _style == &"" or (burst_now and sn == &"gallop")):
			_style = sn
			_sd = Gait.style_params(cls, _style, Gait.variant_for(cls))
			_off = Gait.style_offsets(_sd, morph)
			gait = _sd.gait
			_gait_t = time
		if _style != &"":
			sty = _sd
			g = sty.gait
	elif _style != &"":
		_style = &""
		_sd = {}
		_off = Gait.offsets(g, morph)
	if g != gait and time - _gait_t >= GAIT_DWELL:
		var old := gait
		gait = g
		_gait_t = time
		Gait.fr_hint = fr_g
		_off = Gait.offsets(gait, morph)
		gait_changed.emit(old, gait, fr)
	if Gait.froude_mode and gait == &"ripple" and _style == &"":
		# the metachronal lag falls with Fr (rule 4): recompute the target offsets; they blend in over a stride
		Gait.fr_hint = fr_g
		_off = Gait.offsets(gait, morph)
	var legless: bool = _legs.is_empty()
	var f_nat_c := 0.25 * sqrt(G / _ref_h)
	var duty_t := Gait.duty(gait, fr_g, Gait.heavy(morph), morph.stations.size() >= 4)
	var stride_k := pow(gk, GAME_STRIDE_EXP)
	var leap := 0.0
	var stride_t := Gait.stride_length(gait, fr_g, _ref_h) * _stride_mult * stride_k
	if _style != &"":
		duty_t = _sd.duty
		stride_t = Gait.style_stride(_sd, fr_g, _ref_h) * _stride_mult * stride_k
		if Gait.is_bound(Gait.style_class(morph), _style) and not pivoting:
			# gallop: fewer, longer strides (cadence near constant, Heglund and Taylor 1988) and an occasional long leap
			stride_t = maxf(stride_t, Gait.bound_stride(_speed_f, fr_g, _ref_h, _style) * _stride_mult * stride_k)
			if _style == &"gallop" and fr_g >= Gait.LEAP_FR:
				leap = Gait.leap_bump(phase)
				stride_t *= 1.0 + (Gait.LEAP_STRIDE - 1.0) * leap
	_leap = lerpf(_leap, leap, _lp(0.05, h))
	if Gait.froude_mode and not pivoting:
		# turning on a long stance drags the feet sideways: shorten the stride with the path curvature (starting value)
		stride_t /= 1.0 + 1.5 * minf(absf(_yawrate) / maxf(_speed_f, 0.5), 1.5) * morph.track_width
	if Gait.froude_mode and _legs.size() > 4 and _spacing < 1e8:
		# rule 3: stance travel (stride x duty) stays under 0.9 x the spacing of neighbouring legs, so grounded feet never cross
		stride_t = minf(stride_t, 0.9 * _spacing / maxf(duty_t, 0.3))
	# slopes: shorter strides uphill (more) and downhill (less)
	stride_t *= 1.0 / (1.0 + 1.6 * grade) if grade > 0.0 else 1.0 / (1.0 - 0.6 * grade)
	stride_t *= lerpf(1.0, BACK_STRIDE, back) * lerpf(1.0, LAT_STRIDE, lat)
	var bounce_t := Gait.bounce(gait)
	var style_drop := 0.0
	if not sty.is_empty():
		# owner style (A42/A43): flight styles bounce, a lower body in the sprawl walks
		bounce_t = 1.0 if sty.flight else 0.0
		style_drop = maxf(1.0 - float(sty.height) / Gait.REST_HEIGHT, 0.0)
	var guard := duty_t >= 0.5          # walking gaits keep at least half the legs down
	var need_stance := maxi(1, int(ceil(_legs.size() / 2.0)))
	# Reach. A walking leg stays straight and the hip vaults over it (step 8),
	# so only the leg angle limits the stride. A bouncing gait needs the hips
	# low enough for a straight leg to reach touchdown and lift-off: crouch,
	# then clip the stride to what the legs allow.
	var crouch_max := (CROUCH_MAX_FROUDE if Gait.froude_mode else CROUCH_MAX_QUAD) if morph.plan == &"quadruped" else (0.2 if Gait.froude_mode else 0.18)
	var crouch_t := 0.0
	_y_amp = max(abs(_y.x), _y_amp * exp(-h * max(cadence, f_nat_c)))
	for i in range(_legs.size()):
		var m: Dictionary = morph.legs[i]
		var lr: float = (STRAIGHT_QUAD if morph.plan == &"quadruped" else STRAIGHT) * m.length
		var lr_e: float = lr + 0.6 * m.toe     # toe-off adds reach
		var off_x: float = abs(m.home.x - m.hip.x)     # sprawl
		var off: float = abs(m.home.z - m.hip.z)       # feet carried ahead of or behind the hip
		var reach_k: float = REACH_K_QUAD if morph.plan == &"quadruped" else REACH_K_OTHER
		if Gait.froude_mode and duty_t < 0.5:
			reach_k = REACH_K_FLIGHT      # a running leg swings through a wider arc: lengthen the stride, not the cadence (owner 2026-11-22)
		var d_lim: float = sqrt(max(reach_k * reach_k * lr * lr - off_x * off_x, 0.0)) - off
		if lat > 0.01:
			# a sidestep spreads the leg outwards: the outer end of the step is what the leg can reach
			var off_c: float = off + CROSS_Z * _ref_h      # the crossing foot also lands this far fore or aft
			var d_lim_l: float = maxf(sqrt(max(reach_k * reach_k * lr * lr - off_c * off_c, 0.0)) - off_x, 0.05 * _ref_h)
			d_lim = lerpf(d_lim, d_lim_l, lat)
		var d_half: float = 0.5 * duty_t * stride_t / 0.92
		if d_half > d_lim and duty_t > Gait.GALLOP_DUTY_FLOOR and Gait.is_bound(Gait.style_class(morph), _style):
			# a bound gives the stance less of the stride rather than a shorter stride: the legs push for a shorter time and the flight grows
			duty_t = maxf(Gait.GALLOP_DUTY_FLOOR, 2.0 * 0.92 * d_lim / stride_t)
			d_half = 0.5 * duty_t * stride_t / 0.92
		if d_half > d_lim:
			stride_t = max(2.0 * 0.92 * d_lim, 0.1 * _ref_h) / duty_t
			d_half = 0.5 * duty_t * stride_t / 0.92
		var d_req: float = sqrt((off_x + d_half * lat) * (off_x + d_half * lat) + (off + d_half * (1.0 - lat)) * (off + d_half * (1.0 - lat)))
		var need: float = bounce_t * (1.0 - (sqrt(max(lr_e * lr_e - d_req * d_req, 0.0)) - _y_amp) / m.rest_h)
		if need > crouch_max:
			var hh: float = m.rest_h * (1.0 - crouch_max / max(bounce_t, 0.05)) + _y_amp
			var d_max: float = sqrt(max(lr_e * lr_e - hh * hh - off_x * off_x, 0.0))
			if d_max - off < d_half:
				stride_t = max(2.0 * 0.92 * (d_max - off), 0.1 * _ref_h) / duty_t
			need = crouch_max
		crouch_t = max(crouch_t, need)
	if morph.plan == &"quadruped":
		stride_t = maxf(stride_t, (_speed_f / (CADENCE_MAX_F * f_nat_c)))      # never faster than a few natural frequencies: a frantic scurry is worse than a bent leg
	crouch_t = maxf(crouch_t, style_drop) + BURST_CROUCH * _burst
	if pivoting:
		crouch_t = min(crouch_t + 0.05, maxf(crouch_max, style_drop))
	var f_nat := f_nat_c
	var kg := 1.0 if settle else _lp(0.35 / max(cadence, f_nat), h)
	duty = lerpf(duty, duty_t, kg)
	bounce = lerpf(bounce, bounce_t, kg)
	crouch = lerpf(crouch, crouch_t, kg)
	stride = stride_t if settle else lerpf(stride, stride_t, _lp(STRIDE_ATTACK if stride_t > stride else 0.15, h))
	cadence = (maxf(_speed_f, v_rot) if pivoting else _speed_f) / max(stride, 1e-4)
	if Gait.froude_mode:
		# rule 8: the footfall offsets blend (circularly) to the new gait's over about one stride of phase
		var kb: float = 1.0 if settle else clampf(f_eff_pre(cadence, f_nat) * h * 2.5, 0.0, 1.0)
		for i in range(_off_cur.size()):
			_off_cur[i] = fposmod(_off_cur[i] + _wrap(_off[i] - _off_cur[i]) * kb, 1.0)
	# --- 4. clock: keep stepping while a foot is in the air or out of place
	var need_fix := false
	for l in _legs:
		if l.swing or (l.err > 0.12 * _ref_h and (l.miss < 2 or not Gait.froude_mode)):
			need_fix = true
	var f_eff: float = cadence if moving else (max(f_nat, cadence) if need_fix else 0.0)
	phase += f_eff * h
	# --- 5/6. leg oscillators and footsteps
	var hip_w: Array = []
	var root_prev: Transform3D = pose.get("root", Transform3D(basis, p))
	for i in range(_legs.size()):
		var l: Dictionary = _legs[i]
		var m: Dictionary = morph.legs[i]
		var rate: float = f_eff * clamp(1.0 + 3.0 * _wrap(phase - _off_cur[i] - l.theta), 0.5, 1.8)
		if l.swing and Gait.froude_mode:
			# A54: a foot left far behind (a leg held down while the body took off) used to cross a metre in two frames when it finally
			# swung (24 m/s, a 105 degree knee swing at the start of a gallop): a swing that would be faster than the legs can
			# move takes longer instead and lands a little late.
			var u_s: float = clamp((l.theta - l.th0) / max(l.th1 - l.th0, 1e-5), 0.0, 1.0)
			var d_e: float = 30.0 * u_s * u_s * (1.0 - u_s) * (1.0 - u_s)
			var need_v: float = (l.target - l.from).length() * maxf(d_e, 0.3) * rate / maxf(l.th1 - l.th0, 1e-3)
			var v_cap: float = SWING_VMAX_SPEED * _speed_f + SWING_VMAX_BASE * sqrt(G * _ref_h)
			if need_v > v_cap:
				rate *= v_cap / need_v
		l.theta += rate * h
		l.rate = rate
		var home_l := Vector3(m.home.x, 0.0, m.home.z)
		var home_now: Vector3 = p + basis * home_l
		var hip_now: Vector3 = root_prev * (_hip_loc[i] as Vector3)
		hip_w.append(hip_now)
		var frac: float = l.theta - floor(l.theta)
		if not l.swing:
			l.err = Vector2(l.foot.x - home_now.x, l.foot.z - home_now.z).length()
			var in_window: bool = frac >= duty and frac < duty + 0.4 * (1.0 - duty)
			var want: bool = moving or (l.err > 0.12 * _ref_h and (l.miss < 2 or not Gait.froude_mode))
			var forced := false
			if l.force and (moving or l.err > 0.05 * _ref_h):
				if time - _force_t >= FORCE_GAP:
					l.theta = floor(l.theta) + duty
					in_window = true
					want = true
					forced = true
					_force_t = time
					l.force = false
				# else: keep the request, one forced lift per FORCE_GAP
			else:
				l.force = false
			if _bf_on and _bf_trans > 0.3 and morph.plan == &"quadruped" and not in_window and not forced and speed > 0.4 and l.get("bf_t", -9.0) + BF_EARLY_GAP < time and frac > 0.3 * duty:
				# B1, plan 2.3 "when": the girdle's capture point has left the front edge of its support: the rearmost grounded foot of that girdle steps now
				var ks: int = m.station
				var w0s: float = sqrt(G * gk * gk / maxf(_bf_h[ks], 1e-3))
				var gps: Vector3 = p - Vector3(fwd.x, 0.0, fwd.z) * float((_bf_lag[ks] as Vector2).x)
				var cps: Vector3 = gps + v / w0s
				var d2 := Vector2(dir.x, dir.z)
				var edge := -1e9
				var rear := 1e9
				for j in range(_legs.size()):
					if morph.legs[j].station == ks and not _legs[j].swing:
						var aj: float = Vector2(_legs[j].foot.x, _legs[j].foot.z).dot(d2)
						edge = maxf(edge, aj)
						rear = minf(rear, aj)
				var ai: float = Vector2(l.foot.x, l.foot.z).dot(d2)
				var down_e := 0
				for j in range(_legs.size()):
					if j != i and not _legs[j].swing:
						down_e += 1
				# the support check also keeps enough feet down (a trot has a flight phase, so the walking guard does not apply here)
				if down_e >= need_stance and Vector2(cps.x, cps.z).dot(d2) - edge > BF_EARLY_MARGIN * _bf_h[ks] and ai <= rear + 1e-4:
					in_window = true
					want = true
					l.theta = floor(l.theta) + duty
					l.bf_t = time
					l.bf_pend = true
			if in_window and want and guard and not forced:
				var down := 0
				for j in range(_legs.size()):
					if j != i and not _legs[j].swing:
						down += 1
				if down < need_stance:
					in_window = false           # deferred: it lifts in a later substep, when others are down
			if in_window and want:
				l.swing = true
				l.th0 = l.theta
				l.th1 = floor(l.theta) + 1.0
				l.from = _ankle_at(l, m, l.phi)
				l.tgt_ok = false
				l.foot = l.from
				l.phi = 0.0
				l.lift = 0.0
				l.u = 0.0
				if l.get("bf_pend", false):
					bf_early += 1
					l.bf_pend = false
				liftoff.emit(i, l.foot)
				if _burst > 0.35 and morph.legs[i].station == 0:
					push_off.emit(l.foot, _burst)
		if l.swing:
			var u: float = clamp((l.theta - l.th0) / max(l.th1 - l.th0, 1e-5), 0.0, 1.0)
			l.u = u
			var t_td: float = (1.0 - u) * (l.th1 - l.th0) / max(rate, 1e-4)
			l.t_td = t_td
			var t_mid: float = t_td
			if moving:
				t_mid += 0.5 * duty / max(f_eff, 1e-4)
			t_mid = min(t_mid, 2.0)
			var yaw_p: float = yaw + clamp(_yawrate * t_mid, -1.2, 1.2)
			var target: Vector3 = p + v * t_mid + Basis(Vector3.UP, yaw_p) * home_l
			if lat > 0.01 and m.home.x * vl_s < 0.0:
				# sidestep: the trailing-side foot crosses to the far side past its mirror foot, in front (hind legs: behind)
				target += Basis(Vector3.UP, yaw_p).z * (CROSS_Z * _ref_h * lat * (-1.0 if m.home.z < -0.05 * _ref_h else 1.0))
			if _bf_trans > 0.0:
				# body-first transient (B1): aim at the girdle's capture point x + v / w0, measured from where the visible girdle is
				# (it lags the C root: behind it in a start, ahead of it in a stop). Steady gaits keep today's target.
				var kst: int = m.station
				var gp: Vector3 = p - Vector3(fwd.x, 0.0, fwd.z) * float((_bf_lag[kst] as Vector2).x)
				var w0: float = sqrt(G * gk * gk / maxf(_bf_h[kst], 1e-3))
				var cap: Vector3 = gp + v / w0 + Basis(Vector3.UP, yaw_p) * home_l
				cap.y = target.y
				target = target.lerp(cap, _bf_trans)
			# keep the touchdown inside the leg's reach from where the hip will be
			var hip_td: Vector3 = hip_now + v * t_td
			var lr: float = TOUCHDOWN_REACH * m.length
			# hip height at touchdown: rest height less the crouch, less the
			# pendulum sag of a straight leg half a step from vertical
			var lstr: float = (STRAIGHT_QUAD if morph.plan == &"quadruped" else STRAIGHT) * m.length
			var half_step: float = 0.5 * duty * stride
			var vault_td: float = (lstr - sqrt(max(lstr * lstr - half_step * half_step, 0.0))) * (1.0 - bounce)
			var hh: float = max(m.rest_h * (1.0 - crouch) - vault_td, 0.5 * m.rest_h)
			var d_max: float = sqrt(max(lr * lr - hh * hh, 0.0))
			var dv := Vector2(target.x - hip_td.x, target.z - hip_td.z)
			if dv.length() > d_max:
				dv = dv.normalized() * d_max
				target.x = hip_td.x + dv.x
				target.z = hip_td.z + dv.y
			l.g_to = _gy(target.x, target.z)
			target.y = l.g_to + m.ankle
			l.target = target
			# A54: the touchdown target jumps when the stride, duty or offsets change (the gait changes while a run starts), and the
			# swing used to chase it in one frame (24 m/s foot, 105 degree knee swing): the swing follows a smoothed target that
			# converges on the real one over the last quarter of the swing, so the foot always lands exactly on `target`.
			if not l.get("tgt_ok", false):
				l.tgt_f = target
				l.tgt_ok = true
			else:
				l.tgt_f = (l.tgt_f as Vector3).lerp(target, _lp(0.06, h))
			var tgt_use: Vector3 = (l.tgt_f as Vector3).lerp(target, smoothstep(0.7, 1.0, u))
			var e := u * u * u * (10.0 - 15.0 * u + 6.0 * u * u)   # minimum jerk
			var q: Vector3 = l.from.lerp(tgt_use, e)
			var gq: float = _gy(q.x, q.z) + m.ankle
			# swing arc: grows with speed, with step length and with what is in the way
			var dist := Vector2(target.x - l.from.x, target.z - l.from.z).length()
			var base_h: float = (0.05 + 0.09 * min(1.0, fr / 1.5)) * m.rest_h * m.lift
			if Gait.froude_mode:
				base_h = (float(_sd.lift) if _style != &"" else Gait.lift_share(gait, fr)) * m.rest_h * m.lift
			base_h *= clamp(dist / (0.25 * m.rest_h), 0.0, 1.0)
			if l.lift == 0.0:
				var need_h := 0.0
				for k in range(1, 6):
					var uk := k / 6.0
					var ek := uk * uk * uk * (10.0 - 15.0 * uk + 6.0 * uk * uk)
					var qk: Vector3 = l.from.lerp(target, ek)
					var over: float = _gy(qk.x, qk.z) + m.ankle + 0.02 * m.rest_h - lerpf(l.from.y, target.y, ek)
					need_h = max(need_h, over / sin(PI * uk))
				l.lift = max(need_h, 1e-4)
			var shape := sin(PI * u)
			if u > 0.08 and u < 0.92:
				l.lift = max(l.lift, (gq + 0.01 * m.rest_h - q.y) / shape)
			var lift: float = min(max(base_h, l.lift), 0.7 * m.length)
			q.y = max(q.y + lift * shape, gq)
			l.foot = q
			if u >= 1.0:
				l.swing = false
				l.foot = target
				# a foot that lands more than the tolerance from home twice in a row (the reach cannot do better) stops asking for fixes
				l.miss = l.miss + 1 if (not moving and Vector2(target.x - home_now.x, target.z - home_now.z).length() > 0.12 * _ref_h) else 0
				l.err = 0.0
				l.phi = 0.0
				l.dir = Vector3(basis.z.x, 0.0, basis.z.z)
				l.ball = Vector3(target.x, l.g_to, target.z) + l.dir * m.toe
				footfall.emit(i, target)
		# load taken by this leg (ramps in after touchdown, out before lift-off)
		if l.swing:
			l.s = 0.0
			l.load = 0.0
		else:
			frac = l.theta - floor(l.theta)
			l.s = clamp(frac / max(duty, 1e-3), 0.0, 1.0)
			var ramp: float = smoothstep(0.0, 0.2, l.s) * (1.0 - smoothstep(0.8, 1.0, l.s))
			l.load = lerpf(1.0, ramp, _moving)
	# --- 8. support plane through the hips (terrain + inverted-pendulum vault)
	var kp: float = {&"upright_biped": 0.25, &"horizontal_biped": 0.5}.get(morph.plan, 1.0)
	var bt := _slope_f * kp
	var ct := _slope_l * (0.35 if kp >= 1.0 else 0.15)
	var a_t := _gy(p.x, p.z)
	var b_t := bt
	var c_t := ct
	var cx := 0.0
	var cz := 0.0
	var cw := 0.0
	var f_sum := 0.0
	var tq := 0.0
	if legless:
		var gsum := 0.0
		for k in range(5):
			var o: float = (k / 4.0 - 0.5) * morph.body_length * 0.8
			gsum += _gy(p.x + fwd.x * o, p.z + fwd.z * o) / 5.0
		a_t = gsum
	else:
		var sw := 0.0; var swz := 0.0; var swx := 0.0; var swzz := 0.0; var swxx := 0.0; var swzx := 0.0
		var swe := 0.0; var swze := 0.0; var swxe := 0.0
		var nl := float(_legs.size())
		var caps := PackedFloat32Array()      # highest the plane may be at each hip (NAN: free)
		var scs := PackedFloat32Array()
		caps.resize(_legs.size())
		scs.resize(_legs.size())
		for i in range(_legs.size()):
			var l: Dictionary = _legs[i]
			var m: Dictionary = morph.legs[i]
			var e: float = l.g_to
			var w := 0.12 if not l.swing else 0.04
			var at: Vector3 = basis.inverse() * (l.target - p) if l.swing else basis.inverse() * (l.foot - p)
			caps[i] = NAN
			scs[i] = 0.0
			var cap_e := 0.0
			var walk_w := 0.0
			if l.swing:
				# a swinging leg anticipates its touchdown: the hip has to be low enough
				# by then for the leg to reach, so the cap fades in over the late swing
				var ramp_s: float = smoothstep(0.5, 1.0, l.u)
				if ramp_s > 0.0:
					var hn_s: Vector3 = p + basis * Vector3(_hip_loc[i].x, 0.0, _hip_loc[i].z) + left * _sx.x + fwd * _sz.x + v * l.t_td
					var lp_s: float = (STRAIGHT_QUAD if morph.plan == &"quadruped" else STRAIGHT) * m.length
					var d_s: float = min(Vector2(l.target.x - hn_s.x, l.target.z - hn_s.z).length(), 0.95 * lp_s)
					caps[i] = l.g_to + sqrt(lp_s * lp_s - d_s * d_s) - m.rest_h
					scs[i] = ramp_s
			if not l.swing:
				# inverted pendulum: the hip may not be higher than a straight leg
				# allows (sprawled legs are not pendulums: they vault less)
				var hn: Vector3 = p + basis * Vector3(_hip_loc[i].x, 0.0, _hip_loc[i].z) + left * _sx.x + fwd * _sz.x
				var lp: float = (STRAIGHT_QUAD if morph.plan == &"quadruped" else STRAIGHT) * m.length
				var d: float = min(Vector2(l.foot.x - hn.x, l.foot.z - hn.z).length(), 0.95 * lp)
				var erect: float = lerpf(1.0 - clamp(abs(m.home.x - m.hip.x) / (0.5 * lp), 0.0, 1.0), 1.0, ERECT_FLOOR if morph.plan == &"quadruped" else 0.0)
				cap_e = sqrt(lp * lp - d * d) - m.rest_h
				e = l.foot.y - m.ankle
				caps[i] = e + cap_e
				scs[i] = (1.0 - bounce) * erect + bounce
				walk_w = lerpf(1.0 - bounce, 1.0, TALL if morph.plan == &"quadruped" else 0.0) * vault_gain * erect
				w += m.share * l.load * nl
				var wl: float = m.share * l.load
				cx += at.x * wl
				cz += at.z * wl
				cw += wl
				var force: float = m.share * (PI / (2.0 * max(duty, 0.05))) * sin(PI * l.s)
				f_sum += force
				tq += force * (m.hip.z - morph.com.z)
			# the plane is fitted at the feet's neutral positions; a foot away
			# from neutral is brought back along the local terrain slope
			var z: float = m.home.z
			var x: float = m.home.x
			e -= _slope_f * (at.z - z) + _slope_l * (at.x - x)
			# a walking leg is held straight: the hip is lifted to the pendulum
			# height, so the stance knee stays nearly extended at mid-stance
			e += walk_w * cap_e
			sw += w; swz += w * z; swx += w * x; swzz += w * z * z; swxx += w * x * x; swzx += w * z * x
			swe += w * e; swze += w * z * e; swxe += w * x * e
		var lb: float = 0.02 * sw * morph.body_length * morph.body_length
		var lc: float = 0.6 * sw * morph.track_width * morph.track_width
		var mat := Basis(Vector3(sw, swz, swx), Vector3(swz, swzz + lb, swzx), Vector3(swx, swzx, swxx + lc))
		if abs(mat.determinant()) > 1e-12:
			var sol: Vector3 = mat.inverse() * Vector3(swe, swze + lb * bt, swxe + lc * ct)
			var dd := _cap_fix(Vector3(sol.x, sol.y, sol.z), caps, scs, _y.x - crouch * _ref_h)
			var da: float = dd.x
			var db: float = dd.y
			var dc: float = dd.z
			a_t = sol.x + da
			b_t = clamp(sol.y + db, -1.2, 1.2)
			c_t = clamp(sol.z + dc, -0.6, 0.6)
	if settle:
		_a = Vector2(a_t, 0.0); _b = Vector2(b_t, 0.0); _c = Vector2(c_t, 0.0)
	else:
		var w_pl: float = maxf(_omega, PLANE_CADENCE_K * TAU * f_eff) if morph.plan == &"quadruped" else _omega       # the hips must follow the legs' vault at this cadence
		_a = _spring(_a, a_t, w_pl, _zeta, h)
		_b = _spring(_b, b_t, w_pl, _zeta, h)
		_c = _spring(_c, c_t, w_pl * 0.7, _zeta, h)
	var a_o: float = _a.x
	var b_o: float = _b.x
	var c_o: float = _c.x
	# --- 10. balance: shift the centre of mass toward the loaded feet when slow
	var tx := 0.0
	var tz := 0.0
	if cw > 0.05:
		var biped: bool = morph.plan == &"upright_biped" or morph.plan == &"horizontal_biped"
		var ks: float = stability_gain / (1.0 + pow(fr / 0.12, 2.0))
		var klat: float = 0.55 / (1.0 + fr / 0.15) if biped else ks
		var kfa: float = 0.0 if biped else ks
		tx = clamp(klat * (cx / cw - morph.com.x), -0.45 * morph.track_width, 0.45 * morph.track_width)
		tz = clamp(kfa * (cz / cw - morph.com.z), -0.15 * morph.body_length, 0.15 * morph.body_length)
	var ws: float = max(0.6 * sqrt(G / _ref_h) * 2.0, TAU * f_eff * 3.0)
	_sx = _spring(_sx, tx, ws, 1.0, h)
	_sz = _spring(_sz, tz, ws, 1.0, h)
	# --- 11. spring-mass: vertical bounce and pitch from the leg forces
	var wc: float = 0.45 * TAU * max(f_eff, f_nat)
	# a real bounce is never the same twice: slow, incommensurate modulation of the drive (+-7 %)
	var irregular := 1.0 + 0.045 * sin(TAU * phase * 0.5 + 1.3) + 0.03 * sin(TAU * phase * 0.31 + 0.4)
	var drive := bounce * _moving * irregular * (0.5 if Gait.heavy(morph) else 1.0)       # heavy bodies bob less (canon: the ground takes the hit, the body does not float)
	var zc: float = clamp(_zeta * 0.7, 0.4, 1.0)
	var den := 1.0 + 2.0 * zc * wc * h + wc * wc * h * h
	# only the fluctuation of the leg forces about their running mean moves the
	# body: in a steady gait that mean is body weight (f_sum = 1)
	var kf := _lp(1.0 / max(f_eff, f_nat), h)
	_f_avg = lerpf(_f_avg, f_sum, kf)
	_t_avg = lerpf(_t_avg, tq, kf)
	if Gait.froude_mode and bounce > 0.5:
		# rule 6: hip height = h (a0 + a1 W), W = the highest sin(pi x stance progress) of the grounded legs (flight: W = 0)
		var wmax := 0.0
		for lg in _legs:
			if not lg.swing:
				wmax = maxf(wmax, sin(PI * lg.s))
		var ba: Vector2 = Gait.bob_coeffs(gait)
		var y_t: float = (ba.x + ba.y * wmax - 1.0) * _ref_h * _moving
		if _style != &"":
			y_t = float(_sd.bob) * (0.5 - wmax) * (1.0 + 0.6 * _leap) * _ref_h * _moving
		_y = _spring(_y, y_t, maxf(TAU * f_eff * 5.0, 8.0), 0.8, h)
	else:
		_y.y = (_y.y + h * (drive * G * (f_sum - _f_avg) - wc * wc * _y.x)) / den
		_y.x = clamp(_y.x + _y.y * h, -0.3 * _ref_h, 0.3 * _ref_h)
	_p.y = (_p.y + h * (drive * leg_axis_torque * morph.mass * G * (tq - _t_avg) / morph.inertia.x - wc * wc * _p.x)) / den
	_p.x = clamp(_p.x + _p.y * h, -0.22, 0.22)
	# --- 12. lean from acceleration, bank from turning
	var a_fwd := _acc.dot(fwd)
	var lean_t := 0.0
	match morph.plan:
		&"upright_biped": lean_t = -0.8 * a_fwd / G * (1.0 - _bf_gate)      # B1: a hard acceleration is the trunk link's (the gate is 0 in steady gaits and with the model off)
		&"horizontal_biped": lean_t = -0.5 * a_fwd / G * (1.0 - _bf_gate)
		&"legless": lean_t = 0.0
		_:
			var wb: float = max(morph.body_length * 0.5, 0.1)
			if morph.stations.size() >= 2:
				wb = max(morph.stations[-1].z - morph.stations[0].z, 0.1)
			# braking dips the nose (weight onto the front legs); launching leans into the stride (nose down too, less)
			lean_t = -(LAUNCH_K if a_fwd > 0.0 else 0.6) * absf(a_fwd) * morph.com.y / (G * wb) * (1.0 - _bf_gate)
	lean_t -= Gait.run_lean(morph.plan, gait, fr) * _moving + BURST_LEAN * _burst
	if _style != &"" and gait == &"gallop" and float(_sd.get("flex", 0.0)) > 0.0:
		lean_t -= GALLOP_LEAN * smoothstep(0.8, 2.4, fr) * _moving      # A54: the bold gallop leans into the stride
	lean_t = clamp(lean_t, -0.3, 0.25)
	var bank_k: float = float(BANK_K.get(morph.plan, 0.35)) * bank_gain / 0.7
	var bank_max: float = float(BANK_MAX.get(morph.plan, 0.2))
	var bank_t: float = clamp(-atan(_speed_f * _yawrate / G) * bank_k, -bank_max, bank_max)
	_lean = _spring(_lean, lean_t, _omega * 0.4, LEAN_ZETA if morph.plan == &"quadruped" else 1.0, h)
	_bank = _spring(_bank, bank_t, _omega * 0.4, 1.0, h)
	# gait roll: each front foot, soon after touchdown (stance share 0..0.5), pulls the trunk toward its own side
	var gr_t := 0.0
	if not legless and not pivoting:
		var front_st: int = morph.stations.size() - 1
		for i in range(_legs.size()):
			var lg: Dictionary = _legs[i]
			if morph.legs[i].station == front_st and not lg.swing and morph.legs[i].side != 0:
				# M1 starting value: amble lean peaks 0.10 stride after each
				# plant, independently of its longer contact (scorecard roll lag).
				var pulse: float = lg.s * duty / 0.20 if gait == &"amble" else lg.s / 0.5
				gr_t -= float(morph.legs[i].side) * sin(PI * clampf(pulse, 0.0, 1.0))
		gr_t *= (float(_sd.roll) if _style != &"" else float(GAIT_ROLL.get(morph.plan, 0.0)) * float(GAIT_ROLL_K.get(gait, 0.6))) * _moving
	# the gait roll plus the turning bank never exceed the plan's bank limit (the roll is one-sided only while banking hard)
	var bmax: float = float(BANK_MAX.get(morph.plan, 0.2))
	_gr = _spring(_gr, clampf(gr_t, -bmax - _bank.x, bmax - _bank.x), maxf(TAU * f_eff * 4.0, _omega), 0.9, h)
	# --- 13. compose the body transform
	var slope_b := b_o + _p.x + _lean.x + (_bf_slope if _bf_on else 0.0)
	if _style != &"":
		var sd: Dictionary = _sd
		slope_b += tan(float(sd.pitch) + float(sd.rock) * sin(TAU * phase)) * _moving
	var pitch := -atan(slope_b)                    # rotation about +X (left)
	var roll := atan(c_o) + _bank.x + _gr.x               # rotation about +Z (forward)
	var piv := Vector3(0.0, morph.com.y, morph.com.z)
	var height: float = a_o + b_o * morph.com.z + _y.x - crouch * _ref_h
	if legless:
		height = _a.x
	# B1: the trunk takes the girdles' mean lag and the height at the centre of mass; each girdle keeps its own offset from that in _hip_loc below
	var bf_lag := 0.0
	var bf_dy := 0.0
	var bf_res_y := PackedFloat32Array()
	var bf_res_l := PackedFloat32Array()
	if _bf_on and not legless:
		var nst := _bf_lag.size()
		var zm := 0.0
		for k in range(nst):
			bf_lag += (_bf_lag[k] as Vector2).x
			bf_dy += (_bf_dy[k] as Vector2).x
			zm += float(morph.stations[k].z)
		bf_lag /= float(nst)
		bf_dy /= float(nst)
		zm /= float(nst)
		if nst >= 2:
			bf_dy += _bf_slope * (morph.com.z - zm)
		for k in range(nst):
			bf_res_l.append((_bf_lag[k] as Vector2).x - bf_lag)
			bf_res_y.append((_bf_dy[k] as Vector2).x - (bf_dy + (_bf_slope * (float(morph.stations[k].z) - morph.com.z) if nst >= 2 else 0.0)))
	var origin: Vector3 = p + left * (_sx.x - morph.com.y * sin(_bank.x) * 0.5) + fwd * (_sz.x - bf_lag) + Vector3.UP * (height + bf_dy)
	var rot := Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var root := Transform3D(basis, origin) * Transform3D(Basis(), piv) * Transform3D(rot, Vector3.ZERO) * Transform3D(Basis(), -piv)
	# --- 14a. girdles: each pair of hips turns toward its leading foot, the
	# spine bends between stations (rigs read pose.hips and spine_at())
	var kappa: float = _yawrate / max(_speed_f, 0.5)          # path curvature, 1/m
	var d_int: float = wrapf(float(intent_yaw) - yaw, -PI, PI) if intent_yaw != null else 0.0
	for k in range(morph.stations.size()):
		var st: Dictionary = morph.stations[k]
		var zl := 0.0; var zr := 0.0; var nl2 := 0; var nr := 0
		for idx in st.legs:
			var fl: Vector3 = basis.inverse() * (_legs[idx].foot - p)
			if morph.legs[idx].side >= 0:
				zl += fl.z; nl2 += 1
			else:
				zr += fl.z; nr += 1
		var yw := 0.0
		if nl2 > 0 and nr > 0:
			yw = -girdle_gain * atan2(zl / nl2 - zr / nr, max(morph.track_width, 0.05) * 2.0)
		# the spine follows the path: stations ahead of the centre of mass yaw into the turn and those
		# behind yaw out of it, so a long body bends along the arc instead of swinging like a door
		yw += clamp(kappa * (float(st.z) - morph.com.z), -0.35, 0.35)
		if intent_yaw != null and float(st.z) > morph.com.z:
			yw += clamp(0.25 * d_int, -0.3, 0.3) * (float(st.z) - morph.com.z) / (0.5 * max(morph.body_length, 0.1))
		if _style != &"":
			# the travelling lateral spine wave (lab: spine x h of lateral displacement), one wave per stride
			var sdy: Dictionary = _sd
			var half: float = maxf(0.5 * morph.body_length, 0.2)
			yw += clampf(float(sdy.spine) * _ref_h / half, 0.0, 0.3) * sin(TAU * phase - 2.0 * (float(st.z) - morph.com.z) / half) * _moving
		_st_yaw[k] = lerpf(_st_yaw[k], yw, _lp(0.04, h))
	var flex_t: float = Gait.spine_flex(gait, phase, fr) * _moving
	if _style != &"" and float(_sd.get("flex", 0.0)) > 0.0:
		# the gallop look: a bold gallop or canter gathers and extends the spine (the canter's gait is a trot, so it asks for the gallop curve)
		flex_t = Gait.spine_flex(&"gallop", phase, maxf(fr, 1.2), float(_sd.flex) * (1.0 + 0.5 * _leap)) * _moving
	_flex = _spring(_flex, flex_t, 45.0, 0.8, h)
	for k in range(morph.stations.size()):
		_st_x[k] = _spine_x(morph.stations[k].z)
	for i in range(_legs.size()):
		var ms: Dictionary = morph.legs[i]
		var zs: float = morph.stations[ms.station].z
		var dloc: Vector3 = Basis(Vector3.UP, _st_yaw[ms.station]) * (ms.hip - Vector3(0.0, 0.0, zs))
		_hip_loc[i] = Vector3(_st_x[ms.station], _flex_y(zs), zs) + dloc
		if not bf_res_y.is_empty():
			_hip_loc[i] = (_hip_loc[i] as Vector3) + Vector3(0.0, bf_res_y[ms.station], -bf_res_l[ms.station])
	# --- 14. legs must reach: pull the body down, lift a foot that cannot
	var drop := 0.0
	for i in range(_legs.size()):
		var l: Dictionary = _legs[i]
		if l.swing:
			continue
		var m: Dictionary = morph.legs[i]
		var hw: Vector3 = root * (_hip_loc[i] as Vector3)
		var lmax: float = 0.995 * m.length
		# heel-off: raise the heel just as far as the leg needs to reach the ball
		var phi_need := 0.0
		# The amble keeps its sole planted; reach is resolved by body drop.
		# Heel rotation here adds a second contact motion and reads as a hitch.
		if gait != &"amble" and not (Gait.froude_mode and morph.plan == &"quadruped" and duty >= 0.5) and hw.distance_to(_ankle_at(l, m, 0.0)) > lmax:
			var lo := 0.0
			var hi := deg_to_rad(60.0)
			if hw.distance_to(_ankle_at(l, m, hi)) > lmax:
				# the heel cannot fix it (for a foot whose ankle is higher than its toe is long a heel raise even moves the
				# ankle away): do not pop the heel 60 deg at touchdown (a 15 cm foot slip), the body drop below handles it
				phi_need = 0.0
			else:
				for _k in range(8):
					var mid := 0.5 * (lo + hi)
					if hw.distance_to(_ankle_at(l, m, mid)) > lmax:
						lo = mid
					else:
						hi = mid
				phi_need = hi
		l.phi = max(phi_need, l.phi * exp(-h / 0.03))
		var ank: Vector3 = _ankle_at(l, m, l.phi)
		var dh := Vector2(hw.x - ank.x, hw.z - ank.z).length()
		var dyv: float = hw.y - ank.y
		if dh * dh + dyv * dyv > lmax * lmax:
			var need: float = dyv - sqrt(max(lmax * lmax - dh * dh, 0.0))
			if need > 0.3 * _ref_h or dh > 0.9 * lmax:
				l.force = true
			drop = max(drop, min(need, 0.6 * _ref_h))
	_drop = max(drop, _drop * exp(-h / 0.12))
	root.origin.y -= _drop
	# --- 15. neck and tail
	var st_yaw := _st_yaw
	var hind_yaw: float = st_yaw[0] if st_yaw.size() > 0 else 0.0
	var vy := _y.y + _a.y
	var nose_up := slope_b - bt
	# tail: counter-rotates against the pelvis and lags behind turns and bounces
	var tl: float = max(morph.tail.length, 0.05)
	var wt: float = clamp(1.6 * sqrt(G / tl), 3.0, 25.0)
	_tail_y = _spring(_tail_y, clamp(-0.9 * hind_yaw - 1.4 * _yawrate / wt, -0.9, 0.9), wt, 0.45, h)
	_tail_p = _spring(_tail_p, clamp(0.8 * nose_up * 0.5 - 1.2 * vy / (tl * wt) + 0.15 * min(1.0, fr), -0.7, 0.7), wt, 0.5, h)
	# neck: keeps the head level, looks into the turn, lags the bounce
	var nk: float = max(morph.neck.length, 0.05)
	var wn: float = clamp(2.2 * sqrt(G / nk), 4.0, 30.0)
	var stretch: float = -0.25 * min(1.0, fr / 2.0) if morph.plan != &"upright_biped" else 0.0
	_neck_p = _spring(_neck_p, clamp(-(0.9 if Gait.froude_mode else 0.7) * (slope_b - bt * 0.5) - 0.8 * vy / (nk * wn) + stretch, -0.8, 0.8), wn, 0.7, h)
	_neck_y = _spring(_neck_y, clamp(0.35 * _yawrate, -0.6, 0.6) + (float(_sd.head) * sin(TAU * phase + 0.7) * _moving if _style != &"" else 0.0) + (clamp(0.6 * d_int, -0.6, 0.6) if intent_yaw != null else 0.0), wn, 0.8, h)
	# --- 16. undulation for legless bodies
	var wave_amp := 0.0
	if legless:
		var lam: float = morph.body_length / 1.5
		_wave_phase += _speed_f / lam * 1.1 * h
		wave_amp = 0.09 * morph.body_length * clamp(_speed_f / (0.25 * sqrt(G * morph.body_length)), 0.0, 1.0)
	# --- output
	var feet := PackedVector3Array()
	var contact: Array = []
	var swing_u := PackedFloat32Array()
	var foot_pitch := PackedFloat32Array()
	var contact_point := PackedVector3Array()
	var foot_dir := PackedVector3Array()
	var foot_slope := PackedVector2Array()
	for i in range(_legs.size()):
		var l: Dictionary = _legs[i]
		foot_slope.append(_foot_slope(l, morph.legs[i]))
		feet.append(l.foot if l.swing else _ankle_at(l, morph.legs[i], l.phi))
		foot_pitch.append(0.0 if l.swing else l.phi)
		contact_point.append(l.ball)
		foot_dir.append(l.dir)
		contact.append(not l.swing)
		swing_u.append(l.u if l.swing else 0.0)
	pose = {
		"root": root, "feet": feet, "foot_pitch": foot_pitch, "contact_point": contact_point, "foot_dir": foot_dir, "contact": contact, "swing_u": swing_u, "foot_slope": foot_slope,
		"station_yaw": st_yaw.duplicate(), "station_z": _station_z(), "hips": _hips_world(root), "spine_at": spine_at, "spine_yaw": _yaw_at, "spine_pitch": spine_pitch,"flex": _flex.x,
		"neck": {"pitch": _neck_p.x, "yaw": _neck_y.x, "roll": -0.8 * roll},
		"tail": {"pitch": _tail_p.x, "yaw": _tail_y.x},
		"wave": {"amp": wave_amp, "phase": _wave_phase, "waves": 1.5},
		"com": root * morph.com, "gait": gait, "froude": fr, "duty": duty,
		"cadence": cadence, "stride": stride, "speed": _speed_f, "body_first": _bf_on, "bf_lag": bf_lag, "bf_pitch": _bf_slope,
		"pitch": pitch, "roll": roll, "bounce": _y.x,
	}

func _bf_zero() -> void:
	_bf_on = false
	_bf_a = 0.0
	_bf_gate = 0.0
	_bf_slope = 0.0
	_bf_lagm = 0.0
	_bf_pitch1 = Vector2.ZERO
	_bf_trans = 0.0
	bf_lag_frac = 0.0
	for k in range(_bf_lag.size()):
		_bf_lag[k] = Vector2.ZERO
		_bf_dy[k] = Vector2.ZERO

## Body-first trunk state (B1, A215): every girdle (station) follows the C root through an underdamped link in the root's moving frame
## (omega = BODY_OMEGA_C sqrt(g_eff / h_girdle), damping ratio and gains from Gait.BODY_V): no lag at a steady speed, gain x a / omega^2 under
## acceleration a, and an overshoot when it stops. Each girdle also has its own height offset: the lean law's target (nose down under hard
## acceleration, brake or launch) times its distance from the centre of mass, so the trunk pitch is the height difference of the first and last
## girdle over their distance. A one-girdle body (a biped) has a pitch spring of its own. The lag is clamped to BF_LAG_MAX body lengths (counted).
## `_bf_trans` says how far the feet aim at the capture point (held 0.25 s); `_bf_gate` is the instant version that hands the lean to the link.
func _bf_step(h: float, fwd: Vector3, a_raw: Vector3, settle: bool) -> void:
	var v_set: Dictionary = Gait.BODY_V.get(Gait.body_first, {})
	if v_set.is_empty() or _legs.is_empty() or settle:
		if _bf_on or _bf_trans > 0.0:
			_bf_zero()
		return
	_bf_on = true
	var zeta: float = float(v_set.zeta)
	var g_lag: float = float(v_set.lag)
	var g_pitch: float = float(v_set.pitch)
	var gk: float = Gait.game_k
	var g_eff: float = G * gk * gk
	_bf_a = lerpf(_bf_a, a_raw.dot(fwd), _lp(0.06, h))
	var h_min := 1e9
	for hk in _bf_h:
		h_min = minf(h_min, hk)
	var lim: float = minf(BF_LAG_MAX * maxf(morph.body_length, 0.1), BF_LAG_REACH * g_lag * h_min)      # and never more than the stance legs can follow (hero steps knee flips, first try)
	# only a hard acceleration moves the trunk: the small accelerations of a steady gait (noise, the walk-run change) are cut off
	_bf_gate = smoothstep(BF_A_LO * g_eff, BF_A_HI * g_eff, absf(_bf_a))
	# level ground only: on a slope or stairs the legs are already at their reach and the trunk offsets made the knees flip (hero steps, first try), so the model fades out
	_bf_gate *= 1.0 - smoothstep(BF_SLOPE_LO, BF_SLOPE_HI, Vector2(_slope_f, _slope_l).length())
	var a_g: float = _bf_a * _bf_gate
	# the nose-down target of the pitch (today's lean law with g_eff, times the gain)
	var th_t := 0.0
	match morph.plan:
		&"upright_biped": th_t = -0.8 * a_g / g_eff
		&"horizontal_biped": th_t = -0.5 * a_g / g_eff
		_:
			var wb: float = max(morph.body_length * 0.5, 0.1)
			if morph.stations.size() >= 2:
				wb = max(float(morph.stations[-1].z) - float(morph.stations[0].z), 0.1)
			th_t = -(LAUNCH_K if a_g > 0.0 else 0.6) * absf(a_g) * morph.com.y / (g_eff * wb)
	th_t = clampf(th_t * g_pitch, -BF_PITCH_MAX, 0.25)
	var nst := _bf_lag.size()
	var worst := 0.0
	var bound := false
	var lag_sum := 0.0
	for k in range(nst):
		var w: float = Gait.BODY_OMEGA_C * sqrt(g_eff / maxf(_bf_h[k], 1e-3))
		var s: Vector2 = _spring(_bf_lag[k], g_lag * a_g / (w * w), w, zeta, h)
		if absf(s.x) > lim:
			s = Vector2(clampf(s.x, -lim, lim), 0.0)
			bound = true
		_bf_lag[k] = s
		worst = maxf(worst, absf(s.x))
		lag_sum += s.x
		var dz: float = float(morph.stations[k].z) - morph.com.z
		var dip: float = -BF_BRACE * g_pitch * _bf_h[k] * minf(absf(a_g) / g_eff, 0.6)
		var dy_t: float = clampf(th_t * dz, -BF_DROP_MAX * g_pitch * _bf_h[k], BF_DROP_MAX * g_pitch * _bf_h[k]) if nst >= 2 else 0.0      # a girdle never moves more than this share of its height
		_bf_dy[k] = _spring(_bf_dy[k], clampf(dip + dy_t, -BF_DROP_MAX * g_pitch * _bf_h[k], BF_DROP_MAX * g_pitch * _bf_h[k]), w, zeta, h)
	_bf_lagm = lag_sum / float(maxi(nst, 1))
	if nst >= 2:
		var z0: float = float(morph.stations[0].z)
		var z1: float = float(morph.stations[nst - 1].z)
		_bf_slope = ((_bf_dy[nst - 1] as Vector2).x - (_bf_dy[0] as Vector2).x) / maxf(z1 - z0, 0.1)
	else:
		var hm: float = _bf_h[0] if nst > 0 else _ref_h
		_bf_pitch1 = _spring(_bf_pitch1, th_t, Gait.BODY_OMEGA_C * sqrt(g_eff / maxf(hm, 1e-3)), zeta, h)
		_bf_slope = _bf_pitch1.x
	bf_lag_frac = worst / maxf(morph.body_length, 0.1)
	bf_lag_max = maxf(bf_lag_max, bf_lag_frac)
	bf_steps += 1
	if bound:
		bf_clamped += 1
	_bf_trans = maxf(_bf_gate, _bf_trans * exp(-h / BF_HOLD))
	if _bf_trans < 0.01:
		_bf_trans = 0.0

## Ground slope under a planted foot (x along the foot's heading, y to its left, rise per metre), so the rig lays the sole on the
## ground and not on the pitched body (A54). Zero for a foot in the air.
func _foot_slope(l: Dictionary, m: Dictionary) -> Vector2:
	if l.swing or not ground.is_valid():
		return Vector2.ZERO
	var b: Vector3 = l.ball
	var d: Vector3 = l.dir
	var e: float = maxf(0.5 * float(m.toe), 0.01)
	var lf := Vector3(d.z, 0.0, -d.x)
	var sf := (_gy(b.x + d.x * e, b.z + d.z * e) - _gy(b.x - d.x * e, b.z - d.z * e)) / (2.0 * e)
	var sl := (_gy(b.x + lf.x * e, b.z + lf.z * e) - _gy(b.x - lf.x * e, b.z - lf.z * e)) / (2.0 * e)
	return Vector2(clampf(sf, -1.5, 1.5), clampf(sl, -1.5, 1.5))

func _station_z() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for st in morph.stations:
		out.append(st.z)
	return out

func _hips_world(root: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for h in _hip_loc:
		out.append(root * (h as Vector3))
	return out

## Girdle yaw (about body +Y) of the spine at fore-aft position z: linear
## between stations, constant beyond the first and last.
func _yaw_at(z: float) -> float:
	var n := _st_yaw.size()
	if n == 0:
		return 0.0
	if z <= morph.stations[0].z:
		return _st_yaw[0]
	for k in range(n - 1):
		var z0: float = morph.stations[k].z
		var z1: float = morph.stations[k + 1].z
		if z <= z1:
			return lerpf(_st_yaw[k], _st_yaw[k + 1], (z - z0) / max(z1 - z0, 1e-6))
	return _st_yaw[n - 1]

## Lateral offset of the bent spine at z (the spine passes through x = 0 at
## the centre of mass).
func _spine_x(z: float) -> float:
	var z0: float = morph.com.z
	var n := 12
	var acc := 0.0
	var dz := (z - z0) / n
	for k in range(n):
		acc += sin(_yaw_at(z0 + (k + 0.5) * dz)) * dz
	return acc

## Spine frame at fore-aft position z (rest space): {x, yaw}. Rigs bend their
## trunk with it; the hips in `pose.hips` already assume the same bend.
func spine_at(z: float) -> Dictionary:
	return {"x": _spine_x(z), "yaw": _yaw_at(z)}

## Ankle of a planted leg with the heel raised by `phi` (radians), turning
## about the ball of the foot, which stays where it touched down.
func _ankle_at(l: Dictionary, m: Dictionary, phi: float) -> Vector3:
	if phi <= 0.0 and l.swing:
		return l.foot
	var c := cos(phi)
	var sn := sin(phi)
	var back: float = -m.toe * c + m.ankle * sn
	var up: float = m.toe * sn + m.ankle * c
	return l.ball + l.dir * back + Vector3.UP * up

## Smallest change (da, db, dc) of the hip plane that puts every hip under its
## pendulum cap (Gauss-Seidel passes over the legs, smooth minimum).
func _cap_fix(base: Vector3, caps: PackedFloat32Array, scs: PackedFloat32Array, lift_off: float) -> Vector3:
	var da := 0.0
	var db := 0.0
	var dc := 0.0
	var sz_: float = max(morph.body_length * morph.body_length * 0.25, 1e-4)
	var sx_: float = max(morph.track_width * morph.track_width, 1e-4)
	var wsm: float = 0.01 * _ref_h
	for _pass in range(8):
		for i in range(_legs.size()):
			if is_nan(caps[i]):
				continue
			var zi: float = morph.legs[i].hip.z
			var xi: float = morph.legs[i].hip.x
			var viol: float = (base.x + da) + (base.y + db) * zi + (base.z + dc) * xi + lift_off - caps[i]
			var sp: float = viol if viol > 30.0 * wsm else wsm * log(1.0 + exp(viol / wsm))
			var kk: float = scs[i] * sp / (1.0 + zi * zi / sz_ + xi * xi / sx_)
			da -= kk
			db -= kk * zi / sz_
			dc -= kk * xi / sx_
	return Vector3(da, db, dc)

## Spine arch: constant curvature about the centre of mass (flex rad over the half length). Absolute pitch about +X
## of the spine at z in the rig's convention (nose up = negative), and the height of the arch there.
func _flex_half() -> float:
	return max(0.5 * morph.body_length, 0.1)

func spine_pitch(z: float) -> float:
	return _flex.x / _flex_half() * (z - morph.com.z)

func _flex_y(z: float) -> float:
	var dz: float = z - morph.com.z
	return -0.5 * _flex.x / _flex_half() * dz * dz

## Lateral offset (metres, +left) of the spine at arc coordinate u (0 tail tip,
## 1 head) for legless undulation. Zero for legged bodies.
func wave_offset(u: float) -> float:
	var w: Dictionary = pose.get("wave", {})
	if w.is_empty() or w.amp <= 0.0:
		return 0.0
	return w.amp * (0.4 + 0.6 * (1.0 - u)) * sin(TAU * (w.waves * u + w.phase))

static func f_eff_pre(cad: float, f_nat: float) -> float:
	return maxf(cad, f_nat)
