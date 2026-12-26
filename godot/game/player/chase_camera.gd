extends RefCounted
# Spore-style chase camera, port of web/stage/camera.js (G72 numbers). Pure maths: feed it the
# player pose each frame; it returns where the camera goes. ground: Callable(x, z) -> float.

var height: float
var yaw: float
var pitch := 0.2618             # camera elevation above the look-at point (>= FLOOR_PITCH)
var look_pitch := 0.2618        # where the camera is aimed: equal to pitch when looking at the creature, below FLOOR_PITCH when looking up
var min_distance: float
var max_distance: float
var distance: float
var orbit_pitch := 0.0
var manual := 0.0
# One zoom parameter (docs/godot/CAMERA-ZOOM.md section 2): 0 = close-up ... 1 = strategic island map.
const Z_CHASE := 0.0             # the default gameplay view: the close band (owner 2026-11-22, loop-03 "Close"; A54). It was 0.15 (4 body heights).
const Z_KEYS := [0.0, 0.15, 0.40, 0.70, 1.0]
const KEY_DIST_H := [1.8, 4.0, 12.0]       # body heights, for z 0, 0.15, 0.40
const MIN_DISTANCE := 1.6                  # m: the closest view never gets nearer than this, whatever the body (a 0.65 m hatchling)
const KEY_PITCH_DEG := [8.0, 15.0, 35.0, 55.0, 70.0]
const TACTICAL_DISTANCE := 150.0           # m at z 0.7
const ICON_Z := 0.7              # strategic icons start to fade in above this
const ZOOM_STEP := 0.04          # z per wheel notch
const ZOOM_TAU := 0.2            # s: z closes 1/e of its error in this time...
const ZOOM_RATE := 1.4           # z/s: ...but never faster than this (a full zoom takes about 0.7 s)
const ORBIT_HOLD := 1.0          # s of moving before the camera comes back behind after an orbit
const PITCH_RETURN := 0.6        # rad/s cap of the orbit pitch easing back
const MAX_PITCH := 1.4
# Looking at the sky (docs/godot/CAMERA-ZOOM.md s5): the orbit pitch may go far below zero. The camera then sinks towards
# the ground and stops rising above its own floor, while its aim tilts past the horizon up to LOOK_MIN (-60 deg).
const ORBIT_PITCH_MIN := -1.6
const ORBIT_PITCH_MAX := 0.5
const LOOK_MIN := -1.0472
const FLOOR_PITCH := 0.04      # lowest camera elevation above the look-at point while it still looks at the creature
var z := Z_CHASE                 # eased
var z_target := Z_CHASE
var strategic_distance := 3000.0 # m at z = 1 (the island; the island sets it from its size)
var map_center := Vector2.ZERO   # where the strategic view looks (XZ)
var free_orbit := false          # setting camera/free_orbit: the camera never returns behind by itself (same as follow_mode FOLLOW_STAYS)
# Player-set camera (docs/briefs/camera-free.md). Every default below is today's behaviour: a camera with these values is bit-identical to before.
const FOLLOW_RETURNS := 0        # after an orbit the camera comes back behind the creature (today)
const FOLLOW_STAYS := 1          # it stays where the player put it
const FOLLOW_RUNNING := 2        # it comes back behind only while the creature runs, or in a fight
const RUN_SHARE := 0.5           # share of the top speed that counts as running for FOLLOW_RUNNING (starting value; test: test_camera "follow")
var follow_mode := FOLLOW_RETURNS   # the class keeps the old behaviour; the game's default is `stays` (camera_settings.gd DEFAULTS, owner 2026-11-25)
var dist_mul := 1.0              # x the zoom curve's distance (not at the strategic map)
var height_deg := 0.0            # degrees added to the camera elevation (not at the strategic map)
var tilt_deg := 0.0              # look-ahead tilt: the view is aimed this many degrees above the creature (the horizon sits higher), clamped to keep the creature in frame
var side := 0.0                  # -1 creature to the left of the frame, 0 centre, +1 to the right (clamped like the tilt)
var fov_base := 48.0             # degrees, vertical field of view of the chase view
var turn_smooth := 1.0           # x the time the follow takes to turn behind the creature
var keep_angle := false          # the wheel zooms along the distance only: the pitch does not follow the zoom curve
var invert_y := false
var sensitivity := 1.0
const FRAME_MARGIN := 0.85       # the creature's head, feet and flanks stay within this share of the half frame
const SIDE_SHARE := 0.5          # side = +-1 turns the view by the angle that puts the creature this share of the way to the frame edge
var _stay := false               # this frame: the camera does not return by itself
var mouse_walk := false          # the creature walks to a left click / follows the mouse: no auto-turn of the camera for that
var orbit_active := false        # the mouse is dragging the camera right now
var _orbited := false            # the player has orbited: the way back may pass the 110 deg "towards the camera" limit
var _reset := false
var _flick := 0.0
var _last_wheel := -10.0
var target = null            # Vector3, eased look-at point
var boom = null              # float, eased boom length
var fight_blend := 0.0

# pointer-5 (A238.1): the lab's trauma model. Hits add trauma (0..1, capped); the shake is trauma squared, so a small hit is a tick and a big one lands; trauma falls TRAUMA_DECAY a second.
# Only pointer mode adds any, so without it these stay 0 and the camera is untouched. `shake_on` false (the setting camera/shake) turns it off: the offset and roll are zero.
const TRAUMA_DECAY := 1.5       # per second (lab impact.trauma_decay)
const SHAKE_M := 0.35           # m of camera offset at trauma 1 (lab impact.shake_m, a starting value)
const SHAKE_DEG := 2.5          # degrees of roll at trauma 1 (lab impact.shake_deg)
var trauma := 0.0
var shake_on := true

func add_trauma(amount: float) -> void:
	if shake_on:
		trauma = minf(trauma + amount, 1.0)

func step_trauma(dt: float) -> void:
	trauma = maxf(trauma - TRAUMA_DECAY * dt, 0.0)

## trauma squared, 0 with the shake off.
func shake_amount() -> float:
	return trauma * trauma if shake_on else 0.0

## Camera-local offset (x right, y up) in metres: two summed sines per axis, deterministic (no random numbers).
func shake_offset(clock: float) -> Vector3:
	var k := shake_amount() * SHAKE_M
	return Vector3((sin(clock * 47.0 + 1.3) * 0.6 + sin(clock * 29.0) * 0.4) * k, (sin(clock * 53.0 + 0.4) * 0.6 + sin(clock * 37.0 + 2.1) * 0.4) * k, 0.0)

func shake_roll(clock: float) -> float:
	return deg_to_rad(SHAKE_DEG) * shake_amount() * (sin(clock * 41.0 + 0.9) * 0.6 + sin(clock * 23.0 + 1.7) * 0.4)
# Lock-on (faceoff-4, A164): in a fight the view goes behind the player on the line to the foe, LOCK_SIDE to one side, and frames both.
# Eased (LOCK_SPRING, 92 % in 0.25 s), back to the free camera when the fight ends. The mouse still orbits (`lock_off`).
const LOCK_SIDE := 0.4363           # rad (25 deg) off the player-foe line
const LOCK_LINE_TAU := 0.12         # s: the foe-line smoothing (a foe that snaps its position does not shake the view)
const LOCK_PITCH := 0.2269          # rad (13 deg): the least elevation in a lock, so the foe is not hidden behind the player
const LOCK_FIT := 0.8               # both fighters stay inside this share of the half frame width (the brief: the middle 80 %)
var lock_on := true                 # setting camera/lock
var lock_blend := 0.0               # 0 free camera .. 1 locked (eased)
var lock_off := 0.0                 # the player's orbit around the locked view (rad)
var lock_line := 0.0                # smoothed yaw of the camera-behind-player direction (atan2(player - foe))
var _lock_side := 1.0
var _lock_vel := 0.0                # 1/s: speed of lock_blend
const LOCK_SPRING := 17.0           # 1/s: critically damped, 92 % in 250 ms like the old curve, but it starts from rest: the biggest camera step of a fight's start is halved (fight_frame_test)
# review-feel F1: the framing of a fight. With `fight_ref` set (the island: the boom of its own automatic view) a locked fight comes in until the foe's body is FIGHT_SHARE of the
# screen height, never nearer than both fighters fit. A zoom the player chose counts: twice as far as the automatic view stays twice as far in the fight.
const FIGHT_SHARE := 0.22           # STARTING VALUE: of the screen height (it was 7.5 %); fight_frame_test checks the size on seeds 1, 7, 42
const FIGHT_PITCH := 0.42           # rad (24 deg), STARTING VALUE: over the grass and the backs of your own (a lock alone: LOCK_PITCH)
const FIGHT_FOV := 60.0             # degrees, STARTING VALUE: the valley's automatic 85 makes a body 4 m away small and the player in front of it huge
const FIGHT_AIM := 1.0              # the look-at point, in heights of the mean of both bodies (outside this framing: 1.5 of the player's, over their heads)
var panel_l := 0.0                 # share of the frame's width that the left and right panels cover (island.gd): a fight is centred on what is left between them
var panel_r := 0.0
var fight_ref := 0.0                # m; 0 = today's framing
var fight_auto_fov := 0.0           # the automatic field of view: only that one narrows in a fight, a field of view the player set stays
var family: Array = []              # Vector3(x, height, z) of the player's own near the fight: the view takes the side, then the elevation, from which they do not hide the foe
const FAMILY_R := 0.7               # m: half the width of one of them across the line of sight (STARTING VALUE, fight_frame_test 'covered')
var _lock_active := false
# A266.3: in a fight the view never swings: its yaw goes at most FIGHT_TURN, the aim within the frame FIGHT_AIM_TURN, together under 40 degrees a second. What that leaves out of
# the frame is brought back by a longer boom (lock_fit_boom), and what hides the player by a higher view (_covered). The player's own orbit is not held back.
const FIGHT_TURN := 0.5585          # rad/s (32 deg/s): STARTING VALUE, fight_camera_test.gd (it reached 120 deg/s, hostile review 2)
const FIGHT_AIM_TURN := 0.1222      # rad/s (7 deg/s): STARTING VALUE, the same test
const FIGHT_LIFTS := [0.12, 0.25, 0.4, 0.58, 0.8, 0.95]     # rad: a fight against the mound's wall needs more than LIFT_STEPS
const FIGHT_LIFT_TAU := 0.08        # s: STARTING VALUE: the player is hidden 0.3 s at the most
var _fit := 0.0                     # m: the boom that holds both fighters in the frame, eased
const FIGHT_AHEAD := 0.35           # s: the turn to come is looked at too, so the view is up before the wall is in it
var _aim_off := 0.0                 # rad: how far the aim is turned from the line of the boom
var _aim_held := false
# Occlusion (CameraOccluders: tree trunks, bushes, rocks as cheap proxies; null = terrain only)
var occluders = null
var legacy := false            # test switch: the terrain-only, instantly shortened boom of before T4 (the before numbers of the camera test)
var lift := 0.0                # rad: extra camera elevation while something low blocks the view (eased)
var _cap = null                # float, eased cap on the boom length from what blocks the view
var _cap_hold := 0.0
var _lift_hold := 0.0
const CAM_R := 0.35            # m: radius of the sphere swept from the creature to the camera
const CAST_MAX := 60.0         # m: beyond this boom the camera is high above everything but the terrain
const CAP_IN_TAU := 0.11       # s: the boom shortens this fast when something moves into the line
const CAP_IN_MAX := 14.0       # m/s: ...and never faster than this (0.23 m per frame at 60 fps), whatever the boom
const CAP_OUT_TAU := 0.45      # s: and lengthens this slowly...
const CAP_HOLD := 0.35         # s: ...after the way has been clear for this long
const LIFT_STEPS := [0.12, 0.25, 0.4, 0.58, 0.8]   # rad of extra elevation tried, smallest first
const LIFT_TRIGGER := 0.7      # the view rises when the clear boom is below this share of the wanted one
const LIFT_GOOD := 0.85        # ...to the smallest elevation that frees this share of it
const LIFT_HOLD := 0.5         # s the view stays raised after the obstacle is gone
const LIFT_DOWN_TAU := 0.6     # s: and then comes back down
var view_yaw: float
var ground: Callable
# Calm follow (PLAN-feel S6)
var LEAD := 0.12             # s: the look-at point leads the creature by this much of its velocity
var POS_TAU := 0.12          # s: first-order follow of the look-at point
var VEL_TAU := 0.15          # s: low-pass of the creature's velocity
var YAW_TAU := 0.5           # s: the yaw closes 1/e of its error in this time...
var YAW_MAX := 1.74          # rad/s: ...but never faster than this (100 deg/s)
var YAW_ACC := 6.0           # rad/s2: angular acceleration limit
var AWAY_MAX := 1.9199       # rad (110 deg): follow only when running away from or across the camera
var PIVOT_RATE := 2.5        # rad/s: no swing while the creature pivots
var ENGAGE_TIME := 0.25      # s: the heading must have been steady (within 20 deg) over this time
var ENGAGE_TOL := 0.3491     # rad (20 deg)
var kick := true               # speed cues (settings camera/kick, on by default since A54): wider fov, longer boom and a little follow lag at a gallop
var top_speed := 8.84
var fov_add := 0.0
# Flight (F1): the island sets `air_y` (world height of the flyer) and `air_on`; the camera pulls back x1.6, rises with the
# flyer and widens the fov by 8 degrees in a dive; it eases back to the chase curve in 0.5 s after landing. Roll is not followed.
var air_y := 0.0          # world height of the flyer's feet-level origin
var air_on := false
var air_dive := false
var air_bank := 0.0       # tan of the flyer's bank (+ = left); the camera rolls ROLL_FOLLOW of it, eased
const ROLL_FOLLOW := 0.3  # share of the bank angle the view rolls: the horizon tilt reads without turning the view over
const AIR_YAW_TAU := 0.7  # s: in the air the view yaw closes 1/e of its error to the flight path in this time (a smooth lag)
var roll := 0.0           # the view's roll about its forward axis (rad, + = left side down), output of update()
var _air_k := 0.0
var _air_dive_k := 0.0
var yaw_rate := 0.0            # the auto-follow's angular velocity (rad/s)
var _vel_s := Vector2.ZERO
var _clock := 0.0
var _ring: Array = []          # [time, player yaw] over the last 0.3 s
var _last_player_yaw = null
var _player_rate := 0.0
var _kick_k := 0.0
var _burst_k := 0.0           # A54: a run burst (hard acceleration): a quick extra fov kick and follow lag that fade as the speed settles
var _prev_speed := 0.0
const BURST_FOV := 3.0
const BURST_LAG := 0.06
const KICK_FOV := 4.0          # degrees of extra field of view at a gallop (A54, subtle; was 5, off by default)
const KICK_BOOM := 0.05        # share of extra boom length at a gallop
const KICK_LAG := 0.07         # s: the look-at point follows this much slower at a gallop (the creature pulls ahead of the frame a little)

func _init(creature_height: float, start_yaw: float, ground_fn: Callable) -> void:
	height = maxf(0.5, creature_height)
	yaw = start_yaw
	view_yaw = start_yaw
	ground = ground_fn
	min_distance = curve_distance(0.0)
	max_distance = curve_distance(1.0)
	distance = curve_distance(z)

# Height of the look-at point in body heights: 1.5 from the chase band up; lowered towards the close band (A54) so the legs and feet stay in
# frame (at z 0 the view is 1.8 h away and only +-0.8 h tall, so looking at 1.5 h cropped everything under the shoulders).
const LOOK_H := 1.5
const LOOK_H_CLOSE := 0.7
func look_height() -> float:
	return lerpf(LOOK_H_CLOSE, LOOK_H, clampf(z / Z_KEYS[1], 0.0, 1.0))

# ---- the zoom curve (pure functions of z) ---------------------------------------------------------
func _key_distances() -> Array:
	var d: Array = [maxf(MIN_DISTANCE, height * KEY_DIST_H[0]), height * KEY_DIST_H[1], height * KEY_DIST_H[2], maxf(TACTICAL_DISTANCE, height * KEY_DIST_H[2] * 1.5), 0.0]
	d[4] = maxf(strategic_distance, d[3] * 2.0)
	return d

# Interpolates in log space (each wheel notch is the same relative change) between the key distances.
func curve_distance(zz: float) -> float:
	zz = clampf(zz, 0.0, 1.0)
	var d := _key_distances()
	for i in 4:
		if zz <= Z_KEYS[i + 1]:
			var t: float = (zz - Z_KEYS[i]) / (Z_KEYS[i + 1] - Z_KEYS[i])
			return exp(lerpf(log(d[i]), log(d[i + 1]), t))
	return d[4]

func curve_pitch(zz: float) -> float:
	zz = clampf(zz, 0.0, 1.0)
	for i in 4:
		if zz <= Z_KEYS[i + 1]:
			var t: float = (zz - Z_KEYS[i]) / (Z_KEYS[i + 1] - Z_KEYS[i])
			return deg_to_rad(lerpf(KEY_PITCH_DEG[i], KEY_PITCH_DEG[i + 1], t))
	return deg_to_rad(KEY_PITCH_DEG[4])

# 0 up to the tactical band, 1 at the strategic map: the look-at point drifts to the island centre.
func map_blend() -> float:
	return smoothstep(0.75, 1.0, z)

# Strategic icon opacity: 0 at z <= 0.7, 1 near the map.
func icon_alpha() -> float:
	return icon_alpha_at(z)

static func icon_alpha_at(zz: float) -> float:
	return smoothstep(ICON_Z, 0.88, zz)

# ---- input ---------------------------------------------------------------------------------------
func orbit(dx: float, dy: float) -> void:
	if _lock_active and lock_blend > 0.5:
		lock_off -= dx * 0.006 * sensitivity          # a locked view orbits around the foe line; the free yaw stays for when the fight ends
		view_yaw -= dx * 0.006 * sensitivity
	else:
		yaw -= dx * 0.006 * sensitivity
		view_yaw -= dx * 0.006 * sensitivity
	orbit_pitch = clampf(orbit_pitch + dy * 0.004 * sensitivity * (-1.0 if invert_y else 1.0), ORBIT_PITCH_MIN, ORBIT_PITCH_MAX)
	manual = ORBIT_HOLD
	_orbited = true
	_reset = false

# Wheel notches: -1 in, +1 out. A fast flick (several notches within a quarter second) goes farther.
func zoom(steps: float) -> void:
	_flick = _flick * exp(-(_clock - _last_wheel) / 0.25) + absf(steps)
	_last_wheel = _clock
	var gain := 1.0 + minf(_flick - 1.0, 5.0) * 0.5
	z_target = clampf(z_target + steps * ZOOM_STEP * maxf(gain, 1.0), 0.0, 1.0)

func set_zoom(zz: float, immediate: bool = false) -> void:
	z_target = clampf(zz, 0.0, 1.0)
	if immediate:
		z = z_target
		distance = curve_distance(z)

# The pose of the view as the player left it, relative to the creature's heading, so it can be recalled later.
func view_state() -> Dictionary:
	var ref := (float(_last_player_yaw) if _last_player_yaw != null else yaw) + PI
	return {"z": z_target, "orbit_pitch": orbit_pitch, "yaw_rel": wrapf(yaw - ref, -PI, PI)}

# A cut (no easing): the same z, pitch and angle to the creature as when the view was saved.
func apply_view(v: Dictionary) -> void:
	var ref := (float(_last_player_yaw) if _last_player_yaw != null else yaw) + PI
	yaw = ref + float(v.get("yaw_rel", 0.0))
	view_yaw = yaw
	orbit_pitch = float(v.get("orbit_pitch", 0.0))
	set_zoom(float(v.get("z", z_target)), true)
	manual = ORBIT_HOLD
	_orbited = true
	_reset = false
	yaw_rate = 0.0
	cut()

# Home / middle click: back behind the creature at the default distance.
func reset_behind() -> void:
	_reset = true
	_orbited = false
	manual = 0.0
	z_target = Z_CHASE

# player: {x, z, yaw, speed}; enemy: {x, z} or null. Returns {position, target, yaw, pitch, distance, actual_distance}.
func update(player: Dictionary, enemy, fighting: bool, dt: float, aspect: float = 1.6) -> Dictionary:
	_clock += dt
	var yaw_was := view_yaw             # with the player's own orbit of this frame in it (orbit())
	var moving: bool = float(player.speed) > 0.4
	_stay = free_orbit or follow_mode == FOLLOW_STAYS or (follow_mode == FOLLOW_RUNNING and not (float(player.speed) > RUN_SHARE * top_speed or fighting or fight_blend > 0.3))
	if moving and not orbit_active and not _stay:
		manual = maxf(0.0, manual - dt)       # the orbit holds while you stand still; it counts down while you move
	elif orbit_active:
		manual = ORBIT_HOLD
	var mb := map_blend()
	var lock_now: bool = lock_on and fighting and enemy != null and not air_on and mb < 0.5
	if lock_now:
		var line := atan2(float(player.x) - float(enemy.x), float(player.z) - float(enemy.z))
		if not _lock_active:
			lock_line = line
			_lock_side = 1.0 if wrapf(yaw - line, -PI, PI) >= 0.0 else -1.0       # the side the free view is already on: no swing through the line
			if fight_ref > 0.0 and _family_in_view(enemy, line + _lock_side * LOCK_SIDE, FIGHT_PITCH) > _family_in_view(enemy, line - _lock_side * LOCK_SIDE, FIGHT_PITCH):
				_lock_side = -_lock_side
			lock_off = 0.0
		else:
			lock_line = lock_line + wrapf(line - lock_line, -PI, PI) * (1.0 - exp(-dt / LOCK_LINE_TAU) if dt > 0.0 else 1.0)
	if _lock_active and not lock_now and fight_ref > 0.0:
		yaw = view_yaw                    # the fight is over: the view stays where it is, and the free camera goes on from there
	_lock_active = lock_now
	_ease_lock(1.0 if lock_now else 0.0, dt)
	if not lock_now and lock_blend < 0.002:
		lock_blend = 0.0
		lock_off = 0.0
	_follow(player, dt)
	# zoom: first-order with a rate cap
	var zerr := z_target - z
	if dt > 0.0:
		z += clampf(zerr * (1.0 - exp(-dt / ZOOM_TAU)), -ZOOM_RATE * dt, ZOOM_RATE * dt)
	else:
		z = z_target
	z = z_target if absf(z_target - z) < 1e-4 else clampf(z, 0.0, 1.0)
	distance = curve_distance(z) * _dist_k()
	if dist_mul < 1.0 or fov_base < 48.0:
		# a closer or narrower view never crops the creature: keep at least the distance that frames its height (or today's, widened for a narrower lens, if that is nearer)
		var lh := maxf(height * look_height(), 0.8)         # the look-at point is never lower than 0.8 m above the ground
		var need := maxf(lh, height - lh) / (tan(deg_to_rad(fov_base) * 0.5) * FRAME_MARGIN)
		var ref := curve_distance(z) * maxf(1.0, tan(deg_to_rad(24.0)) / tan(deg_to_rad(fov_base) * 0.5))
		distance = maxf(distance, minf(ref, need))
	# the orbit pitch goes back with the yaw (not while standing still, not in free orbit)
	if (_reset or (moving and manual == 0.0 and not _stay)) and not orbit_active:
		if dt > 0.0:
			orbit_pitch += clampf(-orbit_pitch * (1.0 - exp(-dt / 0.5)), -PITCH_RETURN * dt, PITCH_RETURN * dt)
		else:
			orbit_pitch = 0.0
	var base_pitch := curve_pitch(z)
	if keep_angle:
		base_pitch = lerpf(curve_pitch(Z_CHASE), base_pitch, smoothstep(0.7, 1.0, z))      # the wheel moves the distance only, until the map
	var raise := deg_to_rad(height_deg) * (1.0 - mb)
	if raise < 0.0:
		base_pitch = maxf(base_pitch + raise, FLOOR_PITCH)      # the height setting never tips the view up past the creature (looking at the sky is the orbit's)
	else:
		base_pitch += raise
	look_pitch = clampf(base_pitch + orbit_pitch, LOOK_MIN, MAX_PITCH)
	pitch = maxf(look_pitch, FLOOR_PITCH)
	if lock_blend > 0.0:
		var lp := lerpf(pitch, maxf(pitch, _lock_pitch()), lock_blend)
		if look_pitch >= pitch - 1e-4:
			look_pitch = lp         # the aim stays on the creature (not when the player looks at the sky)
		pitch = lp
	var h := height
	# the discrete first-order follow (player moved first, then eased) lags by dt (1-k)/k = about tau - dt/2: lead by exactly that
	var kf := 1.0 - exp(-dt / POS_TAU) if dt > 0.0 else 1.0
	var lead := LEAD if dt <= 0.0 else dt * (1.0 - kf) / kf
	var roll_goal := ROLL_FOLLOW * atan(air_bank) if air_on else 0.0
	roll = roll_goal if dt <= 0.0 else lerpf(roll, roll_goal, 1.0 - exp(-dt / 0.35))
	_air_k = lerpf(_air_k, 1.0 if air_on else 0.0, 1.0 - exp(-dt / (0.3 if air_on else 0.17)) if dt > 0.0 else 1.0)
	_air_dive_k = lerpf(_air_dive_k, 1.0 if (air_on and air_dive) else 0.0, 1.0 - exp(-dt / 0.25) if dt > 0.0 else 1.0)
	var ground_y: float = ground.call(player.x, player.z)
	var tgt := Vector3(player.x + _vel_s.x * lead, lerpf(ground_y + h * look_height(), maxf(air_y, ground_y) + h * 0.8, _air_k), player.z + _vel_s.y * lead)
	if mb > 0.0:
		tgt.x = lerpf(tgt.x, map_center.x, mb)
		tgt.z = lerpf(tgt.z, map_center.y, mb)
		tgt.y = lerpf(tgt.y, ground.call(tgt.x, tgt.z), mb)
	fight_blend = lerpf(fight_blend, 1.0 if fighting else 0.0, 1.0 - exp(-dt / 0.25) if dt > 0.0 else 1.0)
	if lock_blend > 0.0:
		var goal := lock_line + _lock_side * LOCK_SIDE + lock_off
		view_yaw = yaw + wrapf(goal - yaw, -PI, PI) * lock_blend
		if dt > 0.0 and fight_ref > 0.0:
			view_yaw = yaw_was + clampf(wrapf(view_yaw - yaw_was, -PI, PI), -FIGHT_TURN * dt, FIGHT_TURN * dt)
	else:
		view_yaw = yaw + (0.0 if _stay else fight_blend * 0.85)       # a fight turns the view only in a returning mode
	var desired := distance * (1.25 if aspect < 0.7 else 1.0)
	var kick_goal := clampf((float(player.speed) - 0.8 * top_speed) / (0.2 * top_speed), 0.0, 1.0) if kick else 0.0
	_kick_k = lerpf(_kick_k, kick_goal, 1.0 - exp(-dt / 0.3) if dt > 0.0 else 1.0)
	var accel_p: float = (float(player.speed) - _prev_speed) / dt if dt > 0.0 else 0.0
	_prev_speed = float(player.speed)
	_burst_k = lerpf(_burst_k, clampf((accel_p - 1.5) / 3.0, 0.0, 1.0) if kick else 0.0, 1.0 - exp(-dt / 0.15) if dt > 0.0 else 1.0)
	fov_add = KICK_FOV * _kick_k + BURST_FOV * _burst_k - 8.0 * smoothstep(0.7, 1.0, z)       # a flatter, map-like view at the far end
	if fight_ref > 0.0 and is_equal_approx(fov_base, fight_auto_fov):
		fov_add -= maxf(fov_base - FIGHT_FOV, 0.0) * lock_blend
	desired *= 1.0 + KICK_BOOM * _kick_k
	if not _stay:
		desired *= 1.0 + 0.6 * _air_k             # flight pulls the view back and widens it in a dive, only in a returning mode (the look-at still follows the flyer)
		fov_add += 8.0 * _air_dive_k
	if fighting and enemy != null and (not _stay or lock_now):
		tgt.x = (player.x + enemy.x) / 2.0
		tgt.z = (player.z + enemy.z) / 2.0
		tgt.y = (ground.call(player.x, player.z) + ground.call(enemy.x, enemy.z)) / 2.0 + h * 1.5
		var sep := Vector2(player.x - enemy.x, player.z - enemy.z).length()
		var half_fov := atan(tan(deg_to_rad(24.0)) * minf(1.0, aspect))
		desired = maxf(desired + sep * 0.6, (sep / 2.0 + h * 1.5) / sin(half_fov * 0.85))
		if lock_now:
			desired = maxf(desired, lock_fit_boom(tgt, player, enemy, view_yaw, maxf(pitch, LOCK_PITCH), aspect))
			if fight_ref > 0.0:
				tgt.y += (h + float(enemy.get("h", h))) * 0.5 * FIGHT_AIM - h * 1.5
				desired = minf(desired, fight_boom(tgt, player, enemy, aspect))
	var ease_t := 1.0 - exp(-dt / (POS_TAU + KICK_LAG * _kick_k + BURST_LAG * _burst_k)) if dt > 0.0 else 1.0      # the lead above uses the base tau, so the extra tau is a real lag
	if target == null:
		target = tgt
	target = (target as Vector3).lerp(tgt, ease_t)
	# Never smooth the safety correction: a newly intersecting ridge pulls in now.
	var tv: Vector3 = target
	tv.y = maxf(tv.y, ground.call(tv.x, tv.z) + 0.8)
	target = tv
	var boom_tau := 0.3 if (fighting or fight_blend > 0.01) else 0.1
	if lock_now and boom != null and desired > float(boom):
		boom_tau = 0.1                  # two fighters who part must both stay in the frame
	boom = desired if boom == null else lerpf(boom, desired, 1.0 - exp(-dt / boom_tau) if dt > 0.0 else 1.0)
	# Occlusion (creature-loop T4): terrain, trunks, bushes and rocks between the creature and the camera shorten the boom; a blocked
	# view first rises over the obstacle. Both are eased (no snap): shortening fast, lengthening slowly after a hold.
	var gy_p: float = ground.call(player.x, player.z)
	var body := [Vector3(player.x, gy_p + h * 0.5, player.z), Vector3(player.x, gy_p + h, player.z)]
	var want_lift := 0.0
	if not legacy and float(boom) <= CAST_MAX and mb < 0.5:
		var cap0 := _free_length(tv, body, view_yaw, pitch, float(boom))
		if cap0 < float(boom) * LIFT_TRIGGER:
			for extra in LIFT_STEPS:
				if pitch + extra > MAX_PITCH:
					break
				want_lift = extra
				if _free_length(tv, body, view_yaw, pitch + extra, float(boom)) >= float(boom) * LIFT_GOOD:
					break
			if _free_length(tv, body, view_yaw, pitch + want_lift, float(boom)) < maxf(cap0 * 1.5, float(boom) * LIFT_GOOD * 0.6):
				want_lift = 0.0                  # raising the view does not clear it (a cliff, a wall of trunks): keep the short boom
	if lock_now and fight_ref > 0.0:
		want_lift = maxf(want_lift, _family_lift(enemy))
	var lift_tau := 0.22 if want_lift > lift else LIFT_DOWN_TAU
	if lock_now and dt > 0.0 and fight_ref > 0.0:
		var ahead := view_yaw + wrapf(view_yaw - yaw_was, -PI, PI) / dt * FIGHT_AHEAD
		var len := minf(float(boom), float(_cap)) if _cap != null else float(boom)
		if _covered(tv, body, view_yaw, pitch + want_lift, len) or _covered(tv, body, ahead, pitch + want_lift, len):
			lift_tau = FIGHT_LIFT_TAU
			for extra: float in FIGHT_LIFTS:
				if extra <= want_lift or pitch + extra > MAX_PITCH:
					continue
				want_lift = extra
				if not _covered(tv, body, view_yaw, pitch + extra, len) and not _covered(tv, body, ahead, pitch + extra, len):
					break
	if _lift_hold > 0.0 and want_lift < lift:
		_lift_hold -= dt
		want_lift = lift
	elif want_lift >= lift:
		_lift_hold = LIFT_HOLD
	lift = lerpf(lift, want_lift, 1.0 - exp(-dt / lift_tau) if dt > 0.0 else 1.0)
	var free_pitch := pitch + lift
	var dir := Vector3(sin(view_yaw) * cos(free_pitch), sin(free_pitch), cos(view_yaw) * cos(free_pitch))
	var raw := float(boom) * 1.5 + 2.0
	if legacy:
		raw = _ground_length(tv, dir, float(boom)) if float(boom) <= 400.0 else float(boom)
	elif float(boom) <= CAST_MAX and mb < 0.5:
		raw = minf(raw, _free_length(tv, body, view_yaw, free_pitch, float(boom)))
	elif float(boom) <= 400.0:
		raw = minf(raw, _ground_length(tv, dir, float(boom)))
	if _cap == null or dt <= 0.0 or legacy:
		_cap = raw
	elif raw < float(_cap):
		_cap = maxf(lerpf(float(_cap), raw, 1.0 - exp(-dt / CAP_IN_TAU)), float(_cap) - CAP_IN_MAX * dt)       # eased, and never faster than CAP_IN_MAX (no snap)
		_cap_hold = CAP_HOLD
	elif _cap_hold > 0.0:
		_cap_hold -= dt
	else:
		_cap = minf(raw, lerpf(float(_cap), raw, 1.0 - exp(-dt / CAP_OUT_TAU)))
	var length := minf(float(boom), float(_cap))
	# Beside the mound the boom was cut short under a view that had risen over it, and a dash of 5 m left the frame with it: back as far as both fighters need, where nothing is in the way.
	var need := 0.0
	if lock_now and fight_ref > 0.0:
		need = lock_fit_boom(tv, player, enemy, view_yaw, free_pitch, aspect)
		if need > length and _covered(tv, body, view_yaw, free_pitch, need):
			need = 0.0
	_fit = need if dt <= 0.0 else lerpf(_fit, need, 1.0 - exp(-dt / (FIGHT_LIFT_TAU if need > _fit else 0.3)))
	if fight_ref > 0.0:
		length = maxf(length, _fit)
	var pos := tv + dir * length
	# Looking up: the camera sinks towards the ground (never under it) and its aim goes up past the horizon.
	var up_amount := clampf((FLOOR_PITCH - look_pitch) / (FLOOR_PITCH - LOOK_MIN), 0.0, 1.0)
	if up_amount > 0.0 and mb < 0.5:
		pos.y = lerpf(pos.y, minf(pos.y, ground.call(pos.x, pos.z) + 1.0 + h * 0.5), up_amount)
	pos.y = maxf(pos.y, ground.call(pos.x, pos.z) + 0.65)
	if occluders != null:
		pos.y = maxf(pos.y, occluders.floor_at(pos.x, pos.z))
	var aim := tv
	if look_pitch < pitch:
		var f := -look_pitch
		aim = pos + Vector3(-sin(view_yaw) * cos(f), sin(f), -cos(view_yaw) * cos(f)) * 20.0
	# Look-ahead tilt and side offset: they only turn the aim (never the position), and are scaled down until the creature is inside the frame.
	if (tilt_deg != 0.0 or side != 0.0) and mb < 1.0:
		var fov_deg := fov_base + fov_add
		var half_v := deg_to_rad(fov_deg) * 0.5
		var half_h := atan(tan(half_v) * maxf(aspect, 0.2))
		var feet_y: float = lerpf(gy_p, maxf(air_y, gy_p), _air_k)
		var pts: Array = [Vector3(player.x, feet_y, player.z), Vector3(player.x, feet_y + h, player.z)]
		var fwd0 := (aim - pos).normalized()
		var right0 := fwd0.cross(Vector3.UP)
		right0 = Vector3(1, 0, 0) if right0.length() < 1e-4 else right0.normalized()
		pts.append(Vector3(player.x, feet_y + h * 0.5, player.z) + right0 * h * 0.6)
		pts.append(Vector3(player.x, feet_y + h * 0.5, player.z) - right0 * h * 0.6)
		var kmb := 1.0 - mb
		var sc := 1.0
		var best := aim
		for i in 7:
			best = _offset_aim(pos, aim, tilt_deg * sc * kmb, side * sc * kmb, half_h)
			if _in_frame(pos, best, pts, half_v, half_h):
				break
			sc = maxf(0.0, sc - 0.2) if i < 5 else 0.0
			if i == 6:
				best = aim
		aim = best
	if lock_blend > 0.0 and fight_ref > 0.0 and look_pitch >= pitch - 1e-4:
		var fh := deg_to_rad(fov_base + fov_add) * 0.5
		aim = _fight_aim(pos, aim, player, h, fh, atan(tan(fh) * maxf(aspect, 0.2)))
	if (lock_blend > 0.0 or _aim_held) and fight_ref > 0.0 and dt > 0.0 and look_pitch >= pitch - 1e-4 and mb <= 0.0:
		var v := aim - pos
		var off := wrapf(atan2(v.x, v.z) - view_yaw - PI, -PI, PI)
		var held := _aim_off + clampf(wrapf(off - _aim_off, -PI, PI), -FIGHT_AIM_TURN * dt, FIGHT_AIM_TURN * dt)
		_aim_held = absf(held - off) > 1e-4
		aim = pos + v.rotated(Vector3.UP, held - off)
		_aim_off = held
	else:
		_aim_off = wrapf(atan2(aim.x - pos.x, aim.z - pos.z) - view_yaw - PI, -PI, PI)
		_aim_held = false
	return {"fov_add": fov_add, "position": pos, "target": tv, "aim": aim, "look_pitch": look_pitch, "yaw": view_yaw, "pitch": pitch, "distance": boom, "actual_distance": length, "z": z, "roll": roll}

# The shortest boom (from the look-at point `tgt`, along view_yaw / pitch) that keeps both fighters inside LOCK_FIT of the half frame.
func lock_fit_boom(tgt: Vector3, player: Dictionary, enemy: Dictionary, vyaw: float, vpitch: float, aspect: float) -> float:
	var d := Vector3(sin(vyaw) * cos(vpitch), sin(vpitch), cos(vyaw) * cos(vpitch))       # from the look-at point to the camera
	var f := -d
	var right := f.cross(Vector3.UP)
	right = Vector3(1, 0, 0) if right.length() < 1e-4 else right.normalized()
	var up := right.cross(f).normalized()
	var half_v := deg_to_rad(fov_base + fov_add) * 0.5
	var tv := tan(half_v)
	var th := tv * maxf(aspect, 0.2)
	var best := 0.0
	for who: Dictionary in [player, enemy]:
		var gy: float = ground.call(who.x, who.z)
		var tall := float(who.get("h", height))
		for hh in [0.0, 0.5, 1.0]:
			var r := Vector3(who.x, gy + tall * hh, who.z) - tgt
			var x := absf(r.dot(right)) + 0.4 * tall              # the body is wider than its centre
			var y := absf(r.dot(up))
			best = maxf(best, r.dot(d) + maxf(x / (LOCK_FIT * th), y / (LOCK_FIT * tv)))
	return best

## The boom of the close fight framing (FIGHT_SHARE), times how much farther or nearer than the automatic view the player has set the zoom.
func fight_boom(tgt: Vector3, player: Dictionary, enemy: Dictionary, aspect: float) -> float:
	var vpitch := maxf(pitch, FIGHT_PITCH)
	var d := Vector3(sin(view_yaw) * cos(vpitch), sin(vpitch), cos(view_yaw) * cos(vpitch))
	var tall := float(enemy.get("h", height))
	var foe := Vector3(enemy.x, ground.call(enemy.x, enemy.z) + tall * 0.5, enemy.z) - tgt
	var near := foe.dot(d) + tall / (2.0 * tan(deg_to_rad(fov_base + fov_add) * 0.5) * FIGHT_SHARE)      # its height across the view, as if seen from the side
	return maxf(near * distance / fight_ref, lock_fit_boom(tgt, player, enemy, view_yaw, vpitch, aspect))

func _lock_pitch() -> float:
	return FIGHT_PITCH if fight_ref > 0.0 else LOCK_PITCH

## A critically damped spring on lock_blend: it leaves from rest and arrives without passing.
func _ease_lock(goal: float, dt: float) -> void:
	if dt <= 0.0:
		lock_blend = goal
		_lock_vel = 0.0
		return
	var e := lock_blend - goal
	var c := _lock_vel + LOCK_SPRING * e
	var k := exp(-LOCK_SPRING * dt)
	lock_blend = clampf(goal + (e + c * dt) * k, 0.0, 1.0)
	_lock_vel = (_lock_vel - LOCK_SPRING * c * dt) * k

## How many of `family` stand between the foe and a camera at that yaw and pitch.
func _family_in_view(enemy: Dictionary, vyaw: float, vpitch: float) -> int:
	var n := 0
	var to_cam := Vector2(sin(vyaw), cos(vyaw))
	for f: Vector3 in family:
		var v := Vector2(f.x - enemy.x, f.z - enemy.z)
		var along := v.dot(to_cam)
		if along > 0.2 and along < 12.0 and absf(v.dot(Vector2(to_cam.y, -to_cam.x))) < FAMILY_R and float(enemy.get("h", height)) * 0.5 + along * tan(vpitch) < f.y:
			n += 1
	return n

## The smallest extra elevation from which the family does not hide the foe; the one that hides it least when none is free.
func _family_lift(enemy: Dictionary) -> float:
	var best := 0.0
	var least := _family_in_view(enemy, view_yaw, pitch)
	for extra: float in LIFT_STEPS:
		if least == 0:
			break
		var n := _family_in_view(enemy, view_yaw, pitch + extra)
		if n < least:
			least = n
			best = extra
	return best

func _dist_k() -> float:
	return lerpf(1.0, dist_mul, 1.0 - map_blend())

# The aim turned up by `tilt` degrees and towards one side (`sd` in -1..1: + puts the creature right of the centre).
func _offset_aim(pos: Vector3, aim: Vector3, tilt: float, sd: float, half_h: float) -> Vector3:
	var v := aim - pos
	var len := maxf(v.length(), 1.0)
	var f := v.normalized()
	var p := asin(clampf(f.y, -1.0, 1.0)) + deg_to_rad(tilt)
	var y := atan2(f.x, f.z) + sd * atan(tan(half_h) * SIDE_SHARE)
	p = clampf(p, -1.45, 1.45)
	return pos + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * len

## A fight's aim: turned so the middle of the fight is the middle of the free part of the frame (not under the pack panel), and then as little as it takes to hold the
## player's own body inside that part. Both are zero when nothing is wrong and grow from there, so nothing jumps.
func _fight_aim(pos: Vector3, aim: Vector3, player: Dictionary, h: float, half_v: float, half_h: float) -> Vector3:
	var len := (aim - pos).length()
	var th := tan(half_h)
	var tv := tan(half_v)
	var f := (aim - pos).normalized().rotated(Vector3.UP, -atan(th * (panel_r - panel_l) * lock_blend))
	var right := f.cross(Vector3.UP).normalized()
	var up := right.cross(f)
	var gy: float = ground.call(player.x, player.z)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var near := Vector3(pos.x - player.x, 0.0, pos.z - player.z).normalized()
	for k: Array in [[-0.7, 0.5, 0.0], [0.7, 0.5, 0.0], [0.0, 0.0, 0.7], [0.0, 1.0, 0.0]]:       # the body reaches 0.7 of its height to each side of its middle (0.6 m at 0.87 m), and towards the camera
		var d := Vector3(player.x, gy + h * float(k[1]), player.z) + right * h * float(k[0]) + near * h * float(k[2]) - pos
		if d.dot(f) <= 0.05:
			return aim
		var q := Vector2(d.dot(right) / th, d.dot(up) / tv) / d.dot(f)
		lo = lo.min(q)
		hi = hi.max(q)
	var x := minf(lo.x + FRAME_MARGIN - 2.0 * panel_l, 0.0) + maxf(hi.x - FRAME_MARGIN + 2.0 * panel_r, 0.0)
	var y := minf(lo.y + FRAME_MARGIN, 0.0) + maxf(hi.y - FRAME_MARGIN, 0.0)
	f = f.rotated(Vector3.UP, -atan(x * th)).rotated(right, atan(y * tv))
	return pos + f * len

# True when every point is inside the frame (a margin of FRAME_MARGIN of the half angle) seen from `pos` looking at `aim`.
func _in_frame(pos: Vector3, aim: Vector3, pts: Array, half_v: float, half_h: float) -> bool:
	var f := (aim - pos).normalized()
	var r := f.cross(Vector3.UP)
	r = Vector3(1, 0, 0) if r.length() < 1e-4 else r.normalized()
	var u := r.cross(f).normalized()
	for q: Vector3 in pts:
		var d := q - pos
		var dz := d.dot(f)
		if dz <= 0.05:
			return false
		if absf(d.dot(r) / dz) > tan(half_h) * FRAME_MARGIN or absf(d.dot(u) / dz) > tan(half_v) * FRAME_MARGIN:
			return false
	return true

# The boom length the view can have along (yaw, pitch) from the look-at point `tv`: terrain and props, seen from the look-at point
# and from the creature's body and head (so a low rock or bush between camera and body counts, not only one on the aim line).
func _free_length(tv: Vector3, body: Array, yaw_: float, pitch_: float, want: float) -> float:
	var dir := Vector3(sin(yaw_) * cos(pitch_), sin(pitch_), cos(yaw_) * cos(pitch_))
	var best := _ground_length(tv, dir, want, body)
	if occluders != null:
		var cand := tv + dir * want
		var t: float = occluders.cast(tv, cand, CAM_R)
		best = minf(best, t * want)
		for src: Vector3 in body:
			t = occluders.cast(src, cand, CAM_R)
			best = minf(best, t * want)
	return best

## Is the player hidden from a camera there? Seen from the camera: _free_length starts at the body, and a body that touches the mound is inside its swept proxy, which then was no wall.
func _covered(tv: Vector3, body: Array, yaw_: float, pitch_: float, len: float) -> bool:
	var cam := tv + Vector3(sin(yaw_) * cos(pitch_), sin(pitch_), cos(yaw_) * cos(pitch_)) * len
	cam.y = maxf(cam.y, ground.call(cam.x, cam.z) + 0.65)
	if occluders != null:
		cam.y = maxf(cam.y, occluders.floor_at(cam.x, cam.z))
	return hidden(cam, body[0]) or hidden(cam, body[1])

func hidden(cam: Vector3, p: Vector3) -> bool:
	if occluders != null and occluders.between(cam, p):
		return true
	for i in range(1, 16):
		var q := cam.lerp(p, i / 16.0)
		if q.y < ground.call(q.x, q.z):
			return true
	return false

# Terrain: the old rule (the boom ray stays 0.65 m over the ground) plus the lines from the creature's body and head to the camera.
func _ground_length(tv: Vector3, dir: Vector3, want: float, body: Array = []) -> float:
	var length := want
	var d := 0.2
	while d <= want + 0.2:
		var s := minf(d, want)
		var sx := tv.x + dir.x * s
		var sz := tv.z + dir.z * s
		if tv.y + dir.y * s < ground.call(sx, sz) + 0.65:
			length = maxf(0.0, s - 0.25)
			break
		d += maxf(0.2, d * 0.02)
	if not body.is_empty() and length > 0.5:
		var cand := tv + dir * want
		var steps := clampi(ceili(want / 0.5), 4, 24)
		for src: Vector3 in body:
			for i in range(1, steps + 1):
				var f := float(i) / steps
				var q := src.lerp(cand, f)
				if q.y < ground.call(q.x, q.z) + 0.35:
					length = minf(length, maxf(0.0, f * want - 0.3))
					break
	return length

## An explicit cut (teleport, entering or leaving the editor): the eased state restarts at the next update.
func cut() -> void:
	target = null
	boom = null
	_cap = null
	_aim_held = false
	lift = 0.0
	_cap_hold = 0.0
	_lift_hold = 0.0

# Auto-follow of the creature's heading with a rate cap and an acceleration cap. It does not swing when the creature
# runs towards the camera (more than 110 degrees away), pivots, has not held its heading for a quarter of a second
# (a tap of a key), or while the player orbits by hand.
func _follow(player: Dictionary, dt: float) -> void:
	var pyaw: float = player.yaw
	_player_rate = 0.0 if _last_player_yaw == null or dt <= 0.0 else wrapf(pyaw - float(_last_player_yaw), -PI, PI) / dt
	_last_player_yaw = pyaw
	_ring.append([_clock, pyaw])
	while _ring.size() > 2 and _ring[1][0] <= _clock - ENGAGE_TIME:
		_ring.pop_front()
	var then: float = _ring[0][1]
	var steady: bool = absf(wrapf(pyaw - then, -PI, PI)) < ENGAGE_TOL and _clock - _ring[0][0] >= ENGAGE_TIME * 0.8
	var v := Vector2(player.get("vx", 0.0), player.get("vz", 0.0))
	_vel_s = v if dt <= 0.0 else _vel_s.lerp(v, 1.0 - exp(-dt / VEL_TAU))
	var e := wrapf(pyaw + PI - yaw, -PI, PI)
	var w_goal := 0.0
	var air := air_on and not _reset
	var away_max := PI if _orbited else AWAY_MAX       # after an orbit the way back behind the creature is allowed to pass 110 deg
	if _reset:
		w_goal = clampf(e / YAW_TAU, -YAW_MAX, YAW_MAX)
	elif air and manual == 0.0 and not _stay and absf(e) < away_max:
		# flying: the view follows the flight path continuously (a steady turn never counts as "steady" on the ground), smooth lag
		w_goal = clampf(e / (AIR_YAW_TAU * turn_smooth), -YAW_MAX, YAW_MAX)
	elif player.speed > 0.4 and manual == 0.0 and not _stay and not mouse_walk and absf(_player_rate) < PIVOT_RATE and absf(e) < away_max and steady:
		w_goal = clampf(e / (YAW_TAU * turn_smooth), -YAW_MAX, YAW_MAX)
	if manual > 0.0 and not _reset:
		yaw_rate = 0.0
	else:
		yaw_rate = move_toward(yaw_rate, w_goal, YAW_ACC * dt)
	yaw += yaw_rate * dt
	if (_orbited or _reset) and absf(e) < 0.03 and manual == 0.0:
		_orbited = false
		if _reset and absf(yaw_rate) < 0.1 and absf(orbit_pitch) < 0.01:
			_reset = false
