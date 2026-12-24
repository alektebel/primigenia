extends RefCounted
# chase_camera.gd on a synthetic ground.

const ChaseCamera := preload("res://game/player/chase_camera.gd")
const Gesture := preload("res://game/player/pointer_gesture.gd")
const StrategicIcons := preload("res://game/island/strategic_icons.gd")
const CameraSettings := preload("res://game/player/camera_settings.gd")

func run(t) -> void:
	_editor_return(t)
	var flat = func(x: float, z: float) -> float: return 10.0
	var h = 2.0
	var cam = ChaseCamera.new(h, PI, flat)
	var player = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}
	var r: Dictionary = {}
	for i in 100:
		r = cam.update(player, null, false, 0.05)
	# A54: the default view is the close band (z 0 = 1.8h, 8 deg), the owner's pick; it was the chase band z 0.15 = 4h, 15 deg.
	t.check(absf(cam.distance - 1.8 * h) < 1e-9, "default distance is 1.8h (z 0, the close view)")
	t.check(absf(cam.pitch - deg_to_rad(8.0)) < 1e-9, "default pitch is 8 deg")
	t.check(absf(r.target.y - (10.0 + 0.7 * h)) < 0.01, "look-at is ground + 0.7h in the close view (A54: the legs stay in frame), 1.5h from the chase band up")
	var c1 = ChaseCamera.new(h, PI, flat)
	c1.set_zoom(0.15, true)
	var r1: Dictionary = {}
	for i in 100:
		r1 = c1.update(player, null, false, 0.05)
	t.check(absf(r1.target.y - (10.0 + 1.5 * h)) < 0.01, "look-at is ground + 1.5h in the chase band")
	t.check(absf(r.actual_distance - 1.8 * h) < 0.3, "boom settles at 1.8h")
	# Horizon in the upper third for a 1280x720 viewport (fov 48 vertical).
	var fwd = (r.target - r.position).normalized()
	var up = Vector3.UP
	var right = fwd.cross(up).normalized()
	var cam_up = right.cross(fwd).normalized()
	var far = r.position + Vector3(fwd.x, 0, fwd.z).normalized() * 5000.0
	var rel = far - r.position
	var z = rel.dot(fwd)
	var y = rel.dot(cam_up)
	var ndc_y = (y / z) / tan(deg_to_rad(24.0))
	var screen_y = (1.0 - ndc_y) * 0.5   # 0 top, 1 bottom
	t.check(screen_y < 0.4, "the horizon sits in the upper two fifths at the close default view (%.2f of the height from the top)" % screen_y)
	t.check(screen_y > 0.1, "and is not at the very top (%.2f)" % screen_y)

	# Auto-follow (PLAN-feel S6): a rate cap, an acceleration cap, an engage delay, no swing towards the camera.
	var c2 = ChaseCamera.new(h, 0.0, flat)
	var mover = {"x": 0.0, "z": 0.0, "yaw": PI / 2.0, "speed": 5.0, "vx": 5.0, "vz": 0.0}
	var prev_w := 0.0
	var max_rate := 0.0
	var max_acc := 0.0
	var prev_yaw: float = c2.yaw
	for i in 120:
		mover.x += 5.0 * 0.05
		c2.update(mover, null, false, 0.05)
		var w: float = (c2.yaw - prev_yaw) / 0.05
		max_rate = maxf(max_rate, absf(w))
		max_acc = maxf(max_acc, absf(w - prev_w) / 0.05)
		prev_w = w
		prev_yaw = c2.yaw
	var goal := wrapf(mover.yaw + PI - c2.yaw, -PI, PI)
	t.check(absf(goal) < 0.05, "the yaw settles behind the creature after 6 s (error %.3f rad)" % goal)
	t.check(max_rate <= 1.75, "auto-follow yaw rate stays under 100 deg/s (max %.1f deg/s)" % rad_to_deg(max_rate))
	t.check(max_acc <= 6.0 + 1e-3, "auto-follow angular acceleration <= 6 rad/s2 (max %.2f)" % max_acc)
	# Running towards the camera does not swing it.
	var c2b = ChaseCamera.new(h, 0.0, flat)
	var toward = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 5.0, "vx": 0.0, "vz": 0.0}
	for i in 80:
		c2b.update(toward, null, false, 0.05)
	t.eq(c2b.yaw, 0.0, "a creature running towards the camera does not swing it")
	# A tap (heading turns fast and comes back) does not swing it either: the heading must hold for a quarter second.
	var c2c = ChaseCamera.new(h, PI, flat)
	var tap = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 5.0, "vx": 0.0, "vz": 5.0}
	for i in 20:
		c2c.update(tap, null, false, 0.05)
	var y_before: float = c2c.yaw
	for i in 6:
		tap.yaw += 0.15
		c2c.update(tap, null, false, 0.05)
	t.check(absf(wrapf(c2c.yaw - y_before, -PI, PI)) < deg_to_rad(5.0), "a 0.3 s tap of a turn key moves the camera less than 5 degrees (%.1f)" % rad_to_deg(absf(wrapf(c2c.yaw - y_before, -PI, PI))))
	# No swing while the creature pivots.
	var c2d = ChaseCamera.new(h, PI, flat)
	var piv = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 5.0, "vx": 0.0, "vz": 5.0}
	for i in 20:
		c2d.update(piv, null, false, 0.05)
	var yd: float = c2d.yaw
	for i in 20:
		piv.yaw += 0.2
		c2d.update(piv, null, false, 0.05)
	t.check(absf(wrapf(c2d.yaw - yd, -PI, PI)) < deg_to_rad(5.0), "a pivoting creature (4 rad/s) does not swing the camera")
	# A scripted reversal: the camera yaw rate never exceeds the cap.
	var c2e = ChaseCamera.new(h, PI, flat)
	var rev = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 5.0, "vx": 0.0, "vz": 5.0}
	var worst := 0.0
	var py: float = c2e.yaw
	for i in 200:
		rev.yaw = 0.0 if i < 40 else PI * minf(1.0, (i - 40) / 8.0)      # facing flips in 0.4 s
		if i >= 60:
			rev.yaw = PI
		c2e.update(rev, null, false, 1.0 / 60.0)
		worst = maxf(worst, absf(wrapf(c2e.yaw - py, -PI, PI)) * 60.0)
		py = c2e.yaw
	t.check(worst <= 1.75, "reversal: camera yaw rate <= 100 deg/s (max %.1f deg/s)" % rad_to_deg(worst))
	# The look-at point leads the creature: no steady lag at sprint speed.
	var c2f = ChaseCamera.new(h, PI, flat)
	c2f.kick = false             # the speed cues (A54) add a deliberate follow lag at a gallop; this checks the plain follow
	var run = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 8.84, "vx": 0.0, "vz": 8.84}
	var lag := 0.0
	for i in 240:
		run.z += 8.84 / 60.0
		var rr: Dictionary = c2f.update(run, null, false, 1.0 / 60.0)
		lag = Vector2(rr.target.x - run.x, rr.target.z - run.z).length()
	t.check(lag < 0.05, "steady target lag at 8.84 m/s is %.3f m (< 0.05)" % lag)
	# A54: at a gallop the speed cues are on by default: a little follow lag (KICK_LAG x speed), a wider fov and a longer boom
	var c2k = ChaseCamera.new(h, PI, flat)
	var runk = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 8.84, "vx": 0.0, "vz": 8.84}
	var rk: Dictionary = {}
	for i in 240:
		runk.z += 8.84 / 60.0
		rk = c2k.update(runk, null, false, 1.0 / 60.0)
	var lag_k := Vector2(rk.target.x - runk.x, rk.target.z - runk.z).length()
	t.check(c2k.kick and absf(lag_k - ChaseCamera.KICK_LAG * 8.84) < 0.1, "gallop: a deliberate follow lag of about KICK_LAG x speed (%.2f m)" % lag_k)
	t.check(absf(float(rk.fov_add) - ChaseCamera.KICK_FOV) < 0.2, "gallop: the field of view widens by KICK_FOV (%.2f deg)" % float(rk.fov_add))
	# Orbit gives a manual grace during which auto-follow is off.
	var c3 = ChaseCamera.new(h, 0.0, flat)
	c3.orbit(10.0, 0.0)
	var y0: float = c3.yaw
	c3.update(mover, null, false, 0.05)
	t.eq(c3.yaw, y0, "no auto-follow during the 0.15 s orbit grace")
	# Zoom: the ends of the curve (z 1 = the strategic map, z 0 = close-up).
	var c4 = ChaseCamera.new(h, 0.0, flat)
	c4.strategic_distance = 3000.0
	c4.zoom(1000.0)
	for i in 120:
		c4.update(player, null, false, 0.05)
	t.eq(c4.z, 1.0, "zoom clamps at z 1")
	t.check(absf(c4.distance - 3000.0) < 1e-6, "at z 1 the camera is the strategic distance (%.1f)" % c4.distance)
	t.check(absf(c4.pitch - deg_to_rad(70.0)) < 1e-6, "at z 1 the pitch is 70 deg")
	c4.zoom(-1000.0)
	for i in 120:
		c4.update(player, null, false, 0.05)
	t.eq(c4.z, 0.0, "zoom clamps at z 0")
	t.check(absf(c4.distance - 1.8 * h) < 1e-9, "at z 0 the camera is 1.8h away")
	t.check(absf(c4.pitch - deg_to_rad(8.0)) < 1e-9, "at z 0 the pitch is 8 deg")
	# A ridge between target and camera shortens the boom; the camera stays above ground.
	var ridge = func(x: float, zz: float) -> float: return 10.0 + (30.0 if (zz > 4.0 and zz < 9.0) else 0.0)
	var c5 = ChaseCamera.new(h, 0.0, ridge)
	c5.set_zoom(0.15, true)      # the ridge sits at the chase band's boom (4h); the close default is shorter than that
	var r5 = {}
	for i in 80:
		r5 = c5.update(player, null, false, 0.05)
	# T4: the view either shortens or rises over the obstacle (it never ends up inside the ridge wall)
	t.check(r5.actual_distance < c5.distance - 1.0 or (c5.lift > 0.1 and r5.position.z < 4.0), "a ridge behind the player shortens the boom or lifts the view over it (%.2f of %.2f, lift %.2f, camera z %.2f)" % [r5.actual_distance, c5.distance, c5.lift, r5.position.z])
	t.check(r5.position.y >= ridge.call(r5.position.x, r5.position.z) + 0.65 - 1e-6, "camera stays 0.65 m above the ground")
	# Fight framing keeps both fighters in the frustum.
	var c6 = ChaseCamera.new(h, 0.0, flat)
	var fighter = {"x": 14.0, "z": 3.0}
	var r6 = {}
	for i in 120:
		r6 = c6.update(player, fighter, true, 0.05, 1280.0 / 720.0)
	var inside = true
	var f6: Vector3 = (r6.target - r6.position).normalized()
	var right6: Vector3 = f6.cross(Vector3.UP).normalized()
	var up6: Vector3 = right6.cross(f6).normalized()
	for p in [Vector3(0, 10 + h, 0), Vector3(14, 10 + h, 3)]:
		var rel6: Vector3 = p - r6.position
		var zz: float = rel6.dot(f6)
		var xx: float = absf(rel6.dot(right6)) / zz / (tan(deg_to_rad(24.0)) * 16.0 / 9.0)
		var yy: float = absf(rel6.dot(up6)) / zz / tan(deg_to_rad(24.0))
		if zz <= 0.0 or xx > 1.0 or yy > 1.0:
			inside = false
	t.check(inside, "fight framing keeps both fighters inside the frustum")

	_zoom_curve(t)
	_orbit(t)
	_gesture(t)
	_mouse_walk(t)
	_sky(t)
	_free(t)
	_lock(t)
	_icons(t)

# ---- CAMERA-ZOOM s4 -------------------------------------------------------------------------------
func _zoom_curve(t) -> void:
	var h := 2.0
	var flat = func(x: float, z: float) -> float: return 10.0
	# the curve is monotonic in distance and pitch, and passes through the spec's key points
	var cam = ChaseCamera.new(h, 0.0, flat)
	cam.strategic_distance = 3000.0
	var pd := -1.0
	var pp := -1.0
	var mono := true
	for i in 101:
		var zz := i / 100.0
		var d: float = cam.curve_distance(zz)
		var p: float = cam.curve_pitch(zz)
		if d <= pd or p <= pp:
			mono = false
		pd = d
		pp = p
	t.check(mono, "zoom curve: distance and pitch strictly increase with z over 101 samples")
	t.check(absf(cam.curve_distance(0.4) - 12.0 * h) < 1e-9 and absf(cam.curve_pitch(0.4) - deg_to_rad(35.0)) < 1e-9, "zoom curve: z 0.4 is 12h at 35 deg")
	# the starter hatchling is 0.65 m tall: the closest view stays at 1.6 m, and the curve is still increasing
	var small = ChaseCamera.new(0.65, 0.0, flat)
	t.check(absf(small.curve_distance(0.0) - 1.6) < 1e-9 and small.curve_distance(0.15) > 1.6 and small.curve_distance(0.4) > small.curve_distance(0.15), "zoom curve: a 0.65 m hatchling keeps the 1.6 m closest view (%.2f)" % small.curve_distance(0.0))
	t.check(absf(cam.curve_distance(0.0) - 1.8 * h) < 1e-9, "zoom curve: a 2 m creature keeps 1.8 body heights at z 0")
	t.check(absf(cam.curve_distance(0.7) - 150.0) < 1e-9 and absf(cam.curve_pitch(0.7) - deg_to_rad(55.0)) < 1e-9, "zoom curve: z 0.7 is 150 m at 55 deg")
	# a giant creature still gets an increasing curve
	var big = ChaseCamera.new(40.0, 0.0, flat)
	t.check(big.curve_distance(0.7) > big.curve_distance(0.4) and big.curve_distance(1.0) > big.curve_distance(0.7), "zoom curve: stays increasing for a 40 m creature")
	# the zoom is eased: a notch does not jump, a flick goes farther than the same notches spread out
	var c = ChaseCamera.new(h, 0.0, flat)
	c.update({"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}, null, false, 1.0 / 60.0)
	c.zoom(1.0)
	var z0: float = c.z
	c.update({"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}, null, false, 1.0 / 60.0)
	t.check(c.z - z0 < 0.02, "one notch moves z by less than 0.02 in a frame (%.4f)" % (c.z - z0))
	var slow = ChaseCamera.new(h, 0.0, flat)
	var fast = ChaseCamera.new(h, 0.0, flat)
	for i in 6:
		fast.zoom(1.0)
		fast.update({"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}, null, false, 0.02)
		slow.update({"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}, null, false, 0.5)
		slow.zoom(1.0)
	t.check(fast.z_target > slow.z_target + 0.05, "a fast flick goes farther (z target %.2f vs %.2f)" % [fast.z_target, slow.z_target])
	# the zoom rate cap
	var cz = ChaseCamera.new(h, 0.0, flat)
	cz.zoom(1000.0)
	var worst := 0.0
	var last: float = cz.z
	for i in 120:
		cz.update({"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}, null, false, 1.0 / 60.0)
		worst = maxf(worst, (cz.z - last) * 60.0)
		last = cz.z
	t.check(worst <= ChaseCamera.ZOOM_RATE + 1e-6, "zoom rate stays under %.1f z/s (max %.2f)" % [ChaseCamera.ZOOM_RATE, worst])
	# the camera never goes under the terrain: 200 random points x random z, a rolling synthetic terrain
	var hills = func(x: float, zz: float) -> float: return 40.0 + 25.0 * sin(x * 0.02) * cos(zz * 0.017) + 12.0 * sin(x * 0.11 + zz * 0.07)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var under := 0
	for k in 200:
		var cc = ChaseCamera.new(h, rng.randf() * TAU, hills)
		cc.strategic_distance = 3000.0
		cc.set_zoom(rng.randf(), true)
		var pl := {"x": rng.randf_range(-1700.0, 1700.0), "z": rng.randf_range(-1700.0, 1700.0), "yaw": 0.0, "speed": 0.0}
		cc.orbit(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
		var rr: Dictionary = {}
		for i in 3:
			rr = cc.update(pl, null, false, 0.05)
		if rr.position.y < hills.call(rr.position.x, rr.position.z) + 0.65 - 1e-6:
			under += 1
	t.eq(under, 0, "the camera is never below the terrain (200 random points and zooms)")
	# frame time at z = 1: the camera's own CPU cost (ground probes included) stays well inside a 60 fps frame
	var cb = ChaseCamera.new(h, 0.0, hills)
	cb.strategic_distance = 3000.0
	cb.set_zoom(1.0, true)
	var t0 := Time.get_ticks_usec()
	for i in 300:
		cb.update({"x": 20.0, "z": 30.0, "yaw": 0.0, "speed": 3.0, "vx": 0.0, "vz": 3.0}, null, false, 1.0 / 60.0)
	var per := (Time.get_ticks_usec() - t0) / 300.0 / 1000.0
	t.check(per < 1.0, "camera update at z 1 costs %.3f ms (< 1 ms)" % per)
	# the strategic view looks at the island centre, not at the creature
	var cs = ChaseCamera.new(h, 0.0, flat)
	cs.map_center = Vector2(10.0, -20.0)
	cs.set_zoom(1.0, true)
	var rs: Dictionary = {}
	for i in 100:
		rs = cs.update({"x": 150.0, "z": 150.0, "yaw": 0.0, "speed": 0.0}, null, false, 0.05)
	t.check(Vector2(rs.target.x - 10.0, rs.target.z + 20.0).length() < 1.0, "at z 1 the camera looks at the island centre (%s)" % rs.target)

func _orbit(t) -> void:
	var h := 2.0
	var flat = func(x: float, z: float) -> float: return 10.0
	var still := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}
	var run := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 5.0, "vx": 0.0, "vz": 5.0}
	var c = ChaseCamera.new(h, PI, flat)
	for i in 20:
		c.update(still, null, false, 0.05)
	c.orbit_active = true
	c.orbit(-100.0, 60.0)          # yaw +0.6, pitch up
	c.orbit_active = false
	var yaw_o: float = c.yaw
	var pit_o: float = c.orbit_pitch
	t.check(absf(yaw_o - PI) > 0.5 and pit_o > 0.2, "orbit moves yaw and pitch (%.2f, %.2f)" % [yaw_o - PI, pit_o])
	for i in 400:      # 20 s standing still
		c.update(still, null, false, 0.05)
	t.check(c.yaw == yaw_o and c.orbit_pitch == pit_o, "the orbit holds while the creature stands still")
	# moving: first the hold (1 s), then it eases back behind, with the old rate and acceleration caps
	var y_prev: float = c.yaw
	var w_prev := 0.0
	var max_w := 0.0
	var max_a := 0.0
	var held_ok := true
	for i in 400:
		run.z += 5.0 * 0.05
		c.update(run, null, false, 0.05)
		var w: float = (c.yaw - y_prev) / 0.05
		max_w = maxf(max_w, absf(w))
		max_a = maxf(max_a, absf(w - w_prev) / 0.05)
		w_prev = w
		y_prev = c.yaw
		if i < 18 and c.yaw != yaw_o:
			held_ok = false
	t.check(held_ok, "after an orbit the camera waits about a second before returning")
	t.check(absf(wrapf(c.yaw - (run.yaw + PI), -PI, PI)) < 0.05, "it comes back behind the creature (error %.3f rad)" % wrapf(c.yaw - (run.yaw + PI), -PI, PI))
	t.check(absf(c.orbit_pitch) < 0.01, "and the pitch offset returns to 0 (%.3f)" % c.orbit_pitch)
	t.check(max_w <= 1.75 and max_a <= 6.0 + 1e-3, "the way back keeps the F1 caps (%.0f deg/s, %.2f rad/s2)" % [rad_to_deg(max_w), max_a])
	# free orbit never returns
	var cf = ChaseCamera.new(h, PI, flat)
	cf.free_orbit = true
	cf.orbit(-100.0, 60.0)
	var yf: float = cf.yaw
	for i in 200:
		run.z += 0.25
		cf.update(run, null, false, 0.05)
	t.check(cf.yaw == yf and cf.orbit_pitch > 0.2, "free orbit: the camera stays where you put it while moving")
	# orbited all the way round to the front, the creature running away from where the camera was: still returns
	var cr = ChaseCamera.new(h, 0.0, flat)
	cr.orbit(-PI / 0.006 * 0.9, 0.0)         # nearly in front of the creature (it heads +Z, yaw 0)
	for i in 600:
		run.z += 0.25
		cr.update(run, null, false, 1.0 / 60.0 * 3.0)
	t.check(absf(wrapf(cr.yaw - (run.yaw + PI), -PI, PI)) < 0.1, "from the front the camera also finds its way behind (error %.2f rad)" % wrapf(cr.yaw - (run.yaw + PI), -PI, PI))
	# Home / middle click: back behind at the default distance, even standing still
	var ch = ChaseCamera.new(h, PI, flat)
	ch.set_zoom(0.9, true)
	ch.orbit(300.0, -40.0)
	ch.reset_behind()
	for i in 200:
		ch.update(still, null, false, 0.05)
	t.check(absf(wrapf(ch.yaw - (still.yaw + PI), -PI, PI)) < 0.05 and absf(ch.z - ChaseCamera.Z_CHASE) < 0.01 and absf(ch.orbit_pitch) < 0.01, "reset: behind the creature, default zoom, level pitch")

# Looking up at the sky (CAMERA-ZOOM s5): orbit pitch far below zero, camera never under the terrain.
func _sky(t) -> void:
	var hill = func(x: float, z: float) -> float: return 10.0 + 0.5 * x + 3.0 * sin(z * 0.2)
	var still := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}
	var c = ChaseCamera.new(2.0, PI, hill)
	for i in 20:
		c.update(still, null, false, 0.05)
	var level: Dictionary = c.update(still, null, false, 0.05)
	t.check(level.aim.is_equal_approx(level.target), "sky: level view aims at the creature")
	c.orbit_active = true
	c.orbit(0.0, -1000.0)          # drag up a long way
	c.orbit_active = false
	t.check(c.orbit_pitch <= -1.2, "sky: the orbit pitch goes well below the horizon (%.2f)" % c.orbit_pitch)
	var worst_clear := 1e9
	var max_up := -1e9
	for i in 40:
		var r: Dictionary = c.update(still, null, false, 0.05)
		var gy: float = hill.call(r.position.x, r.position.z)
		worst_clear = minf(worst_clear, r.position.y - gy)
		max_up = maxf(max_up, (r.aim.y - r.position.y) / maxf((r.aim - r.position).length(), 0.001))
	t.check(worst_clear >= 0.64, "sky: the camera never goes under the terrain (%.2f m clear)" % worst_clear)
	t.check(max_up > 0.8 and c.look_pitch >= ChaseCamera.LOOK_MIN - 1e-6, "sky: the aim is %.0f deg above the horizon, within the -60 deg limit" % rad_to_deg(asin(clampf(max_up, -1.0, 1.0))))
	c.reset_behind()
	for i in 80:
		c.update(still, null, false, 0.05)
	t.check(absf(c.orbit_pitch) < 0.02 and c.look_pitch > 0.1, "sky: reset brings the view back behind the creature")
	var tilt = ChaseCamera.new(2.0, PI, func(x: float, z: float) -> float: return 0.0)
	tilt.orbit(0.0, -100000.0)
	t.check(tilt.orbit_pitch >= ChaseCamera.ORBIT_PITCH_MIN - 1e-6, "sky: the orbit pitch is clamped")

func _gesture(t) -> void:
	var g := Gesture.new()
	g.press(Vector2(100, 100))
	t.check(not g.motion(Vector2(103, 102)), "a 3 px wobble is not a drag")
	t.eq(g.release(), "click", "a press that stays put is a click (it moves the creature)")
	g.press(Vector2(100, 100))
	t.check(g.motion(Vector2(110, 100)), "10 px away is a drag")
	t.eq(g.release(), "click", "but a hand that slipped 10 px in a quick click still clicked (review-feel F1)")
	g.press(Vector2(100, 100))
	g.motion(Vector2(140, 100))
	g.motion(Vector2(101, 100))
	t.eq(g.release(), "drag", "a drag released back on the press point is still a drag (no click)")
	g.press(Vector2(0, 0))
	g.tick(0.1)
	t.check(not g.holding, "0.1 s is not a hold")
	g.tick(0.15)
	t.check(g.holding, "0.25 s without moving is a hold (keeps steering)")
	t.eq(g.release(), "hold", "a hold is not also a click")
	t.eq(g.release(), "", "release without a press does nothing")
	g.press(Vector2(0, 0))
	g.tick(0.1)
	g.motion(Vector2(30, 0))
	g.tick(1.0)
	t.check(g.holding and not g.dragging, "a press that moved early and is still down follows the mouse (review-feel F1)")
	t.eq(g.release(), "hold", "and ends as a hold")
	g.press(Vector2(0, 0))
	g.tick(0.2)
	t.check(g.holding, "0.2 s without moving is a hold")
	t.check(not g.motion(Vector2(200, 50)), "moving the mouse during a hold steers it, it is not an orbit")
	t.check(g.holding and not g.dragging, "a hold survives mouse motion")
	t.eq(g.release(), "hold", "release ends the hold")

func _icons(t) -> void:
	var cam = ChaseCamera.new(2.0, 0.0, func(x: float, z: float) -> float: return 0.0)
	t.eq(cam.icon_alpha(), 0.0, "icons: invisible at the default zoom")
	var below := true
	for i in 71:
		if cam.icon_alpha_at(i / 100.0) != 0.0:
			below = false
	t.check(below, "icons: alpha is 0 for every z <= 0.7")
	t.check(cam.icon_alpha_at(0.71) > 0.0 and cam.icon_alpha_at(0.8) > cam.icon_alpha_at(0.71) and cam.icon_alpha_at(1.0) == 1.0, "icons: fade in above z 0.7 and are solid at the map")
	var layer = StrategicIcons.new()
	layer.update_alpha(cam.icon_alpha_at(0.7))
	t.check(not layer.visible, "the icon layer is hidden at z 0.7")
	layer.update_alpha(cam.icon_alpha_at(0.75))
	t.check(layer.visible, "the icon layer shows above z 0.7")
	layer.free()

# Brief creature-fixes 1: walking to a left click (or following the mouse) never turns the camera by itself.
func _mouse_walk(t) -> void:
	var flat = func(x: float, z: float) -> float: return 0.0
	var c = ChaseCamera.new(2.0, 0.0, flat)
	c.mouse_walk = true
	var yaw0: float = c.yaw
	var mover := {"x": 0.0, "z": 0.0, "yaw": PI / 2.0, "speed": 5.0, "vx": 5.0, "vz": 0.0}
	for i in 240:
		mover.x += 5.0 / 60.0
		c.update(mover, null, false, 1.0 / 60.0)
	t.check(c.yaw == yaw0, "mouse walk: the camera yaw stays put (%.3f -> %.3f)" % [yaw0, c.yaw])
	var k = ChaseCamera.new(2.0, 0.0, flat)
	var mover2 := {"x": 0.0, "z": 0.0, "yaw": PI / 2.0, "speed": 5.0, "vx": 5.0, "vz": 0.0}
	for i in 240:
		mover2.x += 5.0 / 60.0
		k.update(mover2, null, false, 1.0 / 60.0)
	t.check(k.yaw != 0.0, "keys still let the camera follow (yaw %.3f)" % k.yaw)


# ---- the player-set camera (docs/briefs/camera-free.md) -------------------------------------------------------------------------------
# md5 of the scripted run below, recorded from chase_camera.gd BEFORE the brief (git 62fdd85d; four runs, the third at z 0.15): the defaults are bit-identical to today.
const BASELINE_MD5 := "ef025ad8286dd19e54ede0813f95d40a"

func _scripted(settings: Dictionary) -> String:
	var hill = func(x: float, z: float) -> float: return 10.0 + 0.3 * x + 2.0 * sin(z * 0.2)
	var out := ""
	for cfg in 4:
		var c = ChaseCamera.new(2.0, PI, hill)
		if not settings.is_empty():
			CameraSettings.apply(c, settings)
			c.follow_mode = ChaseCamera.FOLLOW_RETURNS       # the baseline is the old behaviour, which is the `returns behind` mode
		var p := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0, "vx": 0.0, "vz": 0.0}
		if cfg == 1:
			c.set_zoom(0.3, true)
		if cfg == 2:
			c.set_zoom(0.15, true)          # (the stays mode no longer turns in a fight, so this run does not use free_orbit any more)
		for i in 600:
			if i == 60:
				c.orbit(-80.0, 30.0)
			if i == 100 and cfg == 3:
				c.zoom(-3.0)
			if i > 200:
				p.speed = 7.0
				p.vx = 5.0
				p.vz = 5.0
				p.x += 5.0 / 60.0
				p.z += 5.0 / 60.0
				p.yaw = 0.8
			var r: Dictionary = c.update(p, null, i > 500 and i < 540, 1.0 / 60.0)
			if i % 50 == 0:
				out += "%d %s %s %s\n" % [cfg, var_to_str(r.position), var_to_str(r.aim), var_to_str(r.fov_add)]
	return out

# pose of a camera settled for 3 s on `ground`, creature standing at the origin (yaw 0), height h
func _pose(h: float, ground: Callable, setup: Callable, seconds := 3.0) -> Dictionary:
	var c = ChaseCamera.new(h, PI, ground)
	setup.call(c)
	var still := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0, "vx": 0.0, "vz": 0.0}
	var r: Dictionary = {}
	for i in int(seconds * 60.0):
		r = c.update(still, null, false, 1.0 / 60.0, 1.6)
	r["cam"] = c
	return r

func _free(t) -> void:
	var flat = func(x: float, z: float) -> float: return 10.0
	# defaults are bit-identical to before the brief, with and without applying the default settings
	t.eq(_scripted({}).md5_text(), BASELINE_MD5, "free camera: the untouched camera is bit-identical to the one before the brief")
	t.eq(_scripted(CameraSettings.defaults()).md5_text(), BASELINE_MD5, "free camera: the default settings, with the returns-behind mode, are bit-identical to the old camera")
	t.eq(CameraSettings.defaults()["camera/follow"], "stays", "free camera: the game's default follow mode is stays (owner 2026-11-25)")
	var base := _pose(2.0, flat, func(_c): pass)
	# each setting changes only what it says
	var d1 := _pose(2.0, flat, func(c): c.dist_mul = 1.6)
	t.check(d1.actual_distance > base.actual_distance * 1.5 and absf(d1.pitch - base.pitch) < 1e-6 and absf(d1.yaw - base.yaw) < 1e-6 and absf(d1.fov_add - base.fov_add) < 1e-6, "free camera: distance changes the distance only")
	var hh := _pose(2.0, flat, func(c): c.height_deg = 12.0)
	t.check(absf(hh.pitch - base.pitch - deg_to_rad(12.0)) < 1e-6 and absf(hh.actual_distance - base.actual_distance) < 0.05, "free camera: height angle adds to the pitch only (%.3f rad)" % (hh.pitch - base.pitch))
	var tl := _pose(2.0, flat, func(c): c.tilt_deg = 6.0; c.set_zoom(0.4, true))
	var base15 := _pose(2.0, flat, func(c): c.set_zoom(0.4, true))
	t.check(tl.position.distance_to(base15.position) < 0.01 and absf(tl.pitch - base15.pitch) < 1e-9 and (tl.aim.y - tl.position.y) / (tl.aim - tl.position).length() > (base15.aim.y - base15.position.y) / (base15.aim - base15.position).length() + 0.05, "free camera: look-ahead tilt turns the aim up and leaves the position")
	var fv := _pose(2.0, flat, func(c): c.fov_base = 70.0)
	t.check(fv.position.distance_to(base.position) < 0.01 and absf(fv.pitch - base.pitch) < 1e-9, "free camera: field of view leaves the pose (fov_base is read by the island)")
	var sd := _pose(2.0, flat, func(c): c.side = 1.0)
	var sdc: Object = sd.cam
	var f: Vector3 = (sd.aim - sd.position).normalized()
	var right: Vector3 = f.cross(Vector3.UP).normalized()
	var rel: Vector3 = Vector3(0, 10.0 + 1.0, 0) - sd.position
	t.check(sd.position.distance_to(base.position) < 0.01 and rel.dot(right) / rel.dot(f) > 0.05, "free camera: side +1 puts the creature to the right of the frame (%.2f)" % (rel.dot(right) / rel.dot(f)))
	var sm := _pose(2.0, flat, func(c): c.turn_smooth = 2.0)
	t.check(sm.position.distance_to(base.position) < 0.01, "free camera: turn smoothing leaves a standing pose alone")
	# turn smoothing: a slower return behind
	var tr := func(smooth: float) -> float:
		var c = ChaseCamera.new(2.0, 0.0, flat)
		c.turn_smooth = smooth
		var run := {"x": 0.0, "z": 0.0, "yaw": PI / 2.0, "speed": 5.0, "vx": 5.0, "vz": 0.0}
		for i in 60:
			run.x += 5.0 / 60.0
			c.update(run, null, false, 1.0 / 60.0)
		return absf(wrapf(run.yaw + PI - c.yaw, -PI, PI))
	t.check(tr.call(2.5) > tr.call(1.0), "free camera: turn smoothing makes the follow slower (error after 1 s %.2f vs %.2f rad)" % [tr.call(2.5), tr.call(1.0)])
	# keep my angle: the wheel moves the distance, not the pitch
	var kz := func(keep: bool) -> Array:
		var c = ChaseCamera.new(2.0, PI, flat)
		c.keep_angle = keep
		var still := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}
		c.update(still, null, false, 1.0 / 60.0)
		var p0: float = c.pitch
		c.set_zoom(0.4, true)
		for i in 120:
			c.update(still, null, false, 1.0 / 60.0)
		return [p0, c.pitch, c.distance]
	var kon: Array = kz.call(true)
	var koff: Array = kz.call(false)
	t.check(absf(kon[1] - kon[0]) < 1e-9 and kon[2] > 10.0 and absf(koff[1] - koff[0]) > 0.3, "free camera: with keep my angle the wheel zooms and the pitch stays (%.3f -> %.3f; off: %.3f -> %.3f)" % [kon[0], kon[1], koff[0], koff[1]])
	# invert Y and sensitivity
	var ci = ChaseCamera.new(2.0, PI, flat)
	var cn = ChaseCamera.new(2.0, PI, flat)
	ci.invert_y = true
	ci.orbit(0.0, 20.0)
	cn.orbit(0.0, 20.0)
	t.check(absf(ci.orbit_pitch + cn.orbit_pitch) < 1e-9 and cn.orbit_pitch > 0.0, "free camera: invert Y flips the vertical orbit")
	var cs = ChaseCamera.new(2.0, PI, flat)
	cs.sensitivity = 2.0
	cs.orbit(10.0, 10.0)
	var c1 = ChaseCamera.new(2.0, PI, flat)
	c1.orbit(10.0, 10.0)
	t.check(absf((cs.yaw - PI) - 2.0 * (c1.yaw - PI)) < 1e-9 and absf(cs.orbit_pitch - 2.0 * c1.orbit_pitch) < 1e-9, "free camera: sensitivity scales the orbit")
	# stays (the default): a fight and a flight do not turn or pull the view; returns behind keeps them
	var fz := func(mode: int, fight: bool, air: bool) -> Dictionary:
		var c = ChaseCamera.new(2.0, PI, flat)
		c.follow_mode = mode
		c.lock_on = false          # faceoff-4: the lock-on pulls the view in a fight (test _lock); this block checks the follow modes without it
		c.air_on = air
		c.air_y = 10.0
		var pl := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0, "vx": 0.0, "vz": 0.0}
		c.orbit(-100.0, 20.0)
		var y0: float = c.yaw
		var r: Dictionary = {}
		for i in 360:
			r = c.update(pl, {"x": 6.0, "z": 0.0} if fight else null, fight, 1.0 / 60.0)
		r["dy"] = c.yaw - y0
		return r
	var calm: Dictionary = fz.call(ChaseCamera.FOLLOW_STAYS, false, false)
	var fought: Dictionary = fz.call(ChaseCamera.FOLLOW_STAYS, true, false)
	var flown: Dictionary = fz.call(ChaseCamera.FOLLOW_STAYS, false, true)
	t.check(absf(fought.yaw - calm.yaw) < 1e-9 and absf(fought.distance - calm.distance) < 1e-6 and fought.target.distance_to(calm.target) < 1e-6, "free camera: stays: a fight neither turns nor pulls the view")
	t.check(absf(flown.yaw - calm.yaw) < 1e-9 and absf(flown.distance - calm.distance) < 1e-6 and absf(flown.fov_add - calm.fov_add) < 1e-9, "free camera: stays: flight does not turn, pull back or widen the view")
	var fought_r: Dictionary = fz.call(ChaseCamera.FOLLOW_RETURNS, true, false)
	var flown_r: Dictionary = fz.call(ChaseCamera.FOLLOW_RETURNS, false, true)
	t.check(absf(fought_r.yaw - calm.yaw) > 0.3 and flown_r.distance > calm.distance * 1.3, "free camera: returns behind keeps the fight turn (%.2f rad) and the flight pull (%.1f vs %.1f m)" % [fought_r.yaw - calm.yaw, flown_r.distance, calm.distance])
	# follow modes: stays / returns behind / only when running or fighting
	var follow := func(mode: int, speed: float, fight: bool) -> float:
		var c = ChaseCamera.new(2.0, 0.0, flat)
		c.follow_mode = mode
		c.top_speed = 8.0
		c.orbit(-300.0, 0.0)
		var y0: float = c.yaw
		var run := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": speed, "vx": 0.0, "vz": speed}
		for i in 360:
			run.z += speed / 60.0
			c.update(run, {"x": 3.0, "z": 3.0} if fight else null, fight, 1.0 / 60.0)
		return absf(c.yaw - y0)
	t.check(follow.call(ChaseCamera.FOLLOW_STAYS, 7.0, false) == 0.0, "free camera: stays: the yaw never moves while running")
	t.check(follow.call(ChaseCamera.FOLLOW_RETURNS, 7.0, false) > 0.5, "free camera: returns behind: today's way back")
	t.check(follow.call(ChaseCamera.FOLLOW_RUNNING, 2.0, false) == 0.0, "free camera: returns only when running: a walk leaves it where it is")
	t.check(follow.call(ChaseCamera.FOLLOW_RUNNING, 7.0, false) > 0.5, "free camera: returns only when running: a run brings it back")
	# settings round trip through a config file, and the saved view
	var s: Dictionary = CameraSettings.defaults()
	s["camera/follow"] = "stays"
	s["camera/distance"] = 1.7
	s["camera/height"] = -3.0
	s["camera/tilt"] = 9.0
	s["camera/fov"] = 66.0
	s["camera/side"] = -0.4
	s["camera/keep_angle"] = true
	s["camera/invert_y"] = true
	var cfg := ConfigFile.new()
	for k in s:
		cfg.set_value("game", k, s[k])
	var cfg2 := ConfigFile.new()
	var perr := cfg2.parse(cfg.encode_to_text())
	var s2: Dictionary = CameraSettings.defaults()
	for k in s2.keys():
		if cfg2.has_section_key("game", k):
			s2[k] = cfg2.get_value("game", k)
	var same := perr == OK
	for k in s:
		same = same and s[k] == s2[k]
	t.check(same, "free camera: every setting survives save and load")
	var ca = ChaseCamera.new(2.0, PI, flat)
	CameraSettings.apply(ca, s2)
	t.check(ca.follow_mode == 1 and absf(ca.dist_mul - 1.7) < 1e-9 and absf(ca.fov_base - 66.0) < 1e-9 and ca.keep_angle and ca.invert_y and absf(ca.side + 0.4) < 1e-9, "free camera: the loaded settings reach the camera")
	var still0 := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0, "vx": 0.0, "vz": 0.0}
	var cv = ChaseCamera.new(2.0, PI, flat)
	var sv: Dictionary = CameraSettings.defaults()
	cv.orbit(-120.0, 25.0)
	cv.set_zoom(0.3, true)
	sv["camera/tilt"] = 5.0
	CameraSettings.apply(cv, sv)
	var before: Dictionary = {}
	for i in 240:
		before = cv.update(still0, null, false, 1.0 / 60.0)
	CameraSettings.save_view(cv, sv, 2)
	cv.orbit(300.0, -40.0)
	cv.set_zoom(0.0, true)
	sv["camera/tilt"] = 0.0
	sv["camera/fov"] = 80.0
	CameraSettings.apply(cv, sv)
	for i in 30:
		cv.update(still0, null, false, 1.0 / 60.0)
	t.check(CameraSettings.recall_view(cv, sv, 2), "free camera: slot 2 holds a view")
	var after: Dictionary = {}
	for i in 2:
		after = cv.update(still0, null, false, 1.0 / 60.0)
	t.check(after.position.distance_to(before.position) < 0.02 and after.aim.distance_to(before.aim) < 0.02 and absf(sv["camera/fov"] - 48.0) < 1e-9 and absf(sv["camera/tilt"] - 5.0) < 1e-9, "free camera: a saved view returns the same pose at once (%.4f m off)" % after.position.distance_to(before.position))
	t.check(not CameraSettings.recall_view(cv, sv, 3), "free camera: an empty slot does nothing")
	# presets
	var cp = ChaseCamera.new(2.0, PI, flat)
	var sp: Dictionary = CameraSettings.defaults()
	CameraSettings.use_preset(cp, sp, "landscape")
	var rp: Dictionary = {}
	for i in 240:
		rp = cp.update(still0, null, false, 1.0 / 60.0, 16.0 / 9.0)
	var fwd: Vector3 = (rp.aim - rp.position).normalized()
	var up: Vector3 = fwd.cross(Vector3.UP).cross(fwd).normalized()
	var hz: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized() * 5000.0
	var half_v: float = deg_to_rad(cp.fov_base + rp.fov_add) * 0.5
	var hor_y := 0.5 - ((hz).dot(up) / hz.dot(fwd)) / tan(half_v) * 0.5       # screen y of the horizon, 0 = top
	var cre: Vector3 = Vector3(0, 10.0 + 1.0, 0) - rp.position
	var cre_y := 0.5 - ((cre).dot(up) / cre.dot(fwd)) / tan(half_v) * 0.5
	t.check(hor_y > 0.15 and hor_y < 0.45 and cre_y > 0.6 and cre_y < 0.85, "free camera: landscape: horizon at %.2f from the top, the creature at %.2f (lower third)" % [hor_y, cre_y])
	CameraSettings.use_preset(cp, sp, "close")
	for i in 240:
		rp = cp.update(still0, null, false, 1.0 / 60.0, 16.0 / 9.0)
	t.check(absf(cp.distance - 1.8 * 2.0) < 1e-6 and absf(cp.pitch - deg_to_rad(8.0)) < 1e-9 and sp["camera/fov"] == 48.0, "free camera: close is today's view")
	CameraSettings.reset(cp, sp)
	t.check(sp["camera/follow"] == "stays" and sp["camera/distance"] == 1.0, "free camera: reset puts every setting back")
	# never below the ground, three slopes, every slider at an extreme
	var slopes := [func(x: float, z: float) -> float: return 10.0 + 0.5 * x, func(x: float, z: float) -> float: return 10.0 - 0.7 * z + 3.0 * sin(x * 0.3), func(x: float, z: float) -> float: return 10.0 + 8.0 * sin(x * 0.15) * cos(z * 0.15)]
	var under := 0
	var worst := 1e9
	var runs := 0
	for g in slopes:
		for ext in _extremes():
			var c = ChaseCamera.new(2.0, PI, g)
			_set_all(c, ext)
			c.orbit(-90.0, 40.0)
			var pl := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 5.0, "vx": 0.0, "vz": 5.0}
			for i in 240:
				pl.z += 5.0 / 60.0
				var r: Dictionary = c.update(pl, null, false, 1.0 / 60.0)
				var clear: float = r.position.y - g.call(r.position.x, r.position.z)
				worst = minf(worst, clear)
				if clear < 0.2:
					under += 1
			runs += 1
	t.check(under == 0, "free camera: never below the ground + 0.2 m (3 slopes x %d settings, lowest clearance %.2f m)" % [runs / 3, worst])
	# the creature stays inside the frame: 5 bodies x the extremes of every slider
	var bad := 0
	var worst_ndc := 0.0
	var n := 0
	for h in [0.65, 1.0, 2.0, 4.0, 8.0]:
		for ext in _extremes():
			var c = ChaseCamera.new(h, PI, flat)
			_set_all(c, ext)
			var r: Dictionary = {}
			var pl2 := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0, "vx": 0.0, "vz": 0.0}
			for i in 300:
				r = c.update(pl2, null, false, 1.0 / 60.0, 16.0 / 9.0)
			var m := _ndc_max(r, h, c.fov_base + r.fov_add, 16.0 / 9.0)
			worst_ndc = maxf(worst_ndc, m)
			n += 1
			# the 0.65 m hatchling is cropped a little by today's default view itself (1.04: the look-at point stays 0.8 m over the ground), so it gets 1.15
			if m > (1.15 if h < 1.0 else 1.0):
				bad += 1
	t.check(bad == 0, "free camera: the creature stays inside the frame (5 bodies x %d slider extremes; worst %.2f of the half frame)" % [n / 5, worst_ndc])

func _extremes() -> Array:
	var out: Array = []
	for dist in [0.5, 1.0, 2.5]:
		for hgt in [-10.0, 0.0, 30.0]:
			for tilt in [0.0, 25.0]:
				for fov in [40.0, 48.0, 90.0]:
					for sd in [-1.0, 0.0, 1.0]:
						for keep in [false, true]:
							out.append({"dist": dist, "hgt": hgt, "tilt": tilt, "fov": fov, "side": sd, "keep": keep})
	return out

func _set_all(c, e: Dictionary) -> void:
	c.dist_mul = e.dist
	c.height_deg = e.hgt
	c.tilt_deg = e.tilt
	c.fov_base = e.fov
	c.side = e.side
	c.keep_angle = e.keep

# the largest |ndc| of the creature's feet, head and flanks in a frame of the given vertical fov and aspect (<= 1 = inside)
func _ndc_max(r: Dictionary, h: float, fov: float, aspect: float) -> float:
	var f: Vector3 = (r.aim - r.position).normalized()
	var rt: Vector3 = f.cross(Vector3.UP).normalized()
	var u: Vector3 = rt.cross(f).normalized()
	var tv := tan(deg_to_rad(fov) * 0.5)
	var worst := 0.0
	for q in [Vector3(0, 10.0, 0), Vector3(0, 10.0 + h, 0), Vector3(0.6 * h, 10.0 + h * 0.5, 0), Vector3(-0.6 * h, 10.0 + h * 0.5, 0)]:
		var d: Vector3 = q - r.position
		var dz := d.dot(f)
		if dz <= 0.01:
			return 99.0
		worst = maxf(worst, maxf(absf(d.dot(rt) / dz) / (tv * aspect), absf(d.dot(u) / dz) / tv))
	return worst

# ---- faceoff-4: the lock-on camera (A164) ------------------------------------------------------------------
# A scripted fight (the player circles a foe that closes, backs off and is knocked away): behind the player on the foe line, 25 deg to the
# side, both fighters on screen in at least 98 % of the frames with their centres in the middle 80 % of the width; the view goes back to the free
# camera after the fight, the mouse orbits around the lock, and the lock changes nothing with the setting off.
func _lock_frame(r: Dictionary, fov: float, aspect: float, pts: Array) -> bool:
	var f: Vector3 = (r.aim - r.position).normalized()
	var rt: Vector3 = f.cross(Vector3.UP).normalized()
	var u: Vector3 = rt.cross(f).normalized()
	var tv := tan(deg_to_rad(fov) * 0.5)
	for q: Vector3 in pts:
		var d: Vector3 = q - r.position
		var dz := d.dot(f)
		if dz <= 0.05 or absf(d.dot(rt) / dz) / (tv * aspect) > 0.8 or absf(d.dot(u) / dz) / tv > 1.0:
			return false
	return true

func _lock(t) -> void:
	var flat = func(_x: float, _z: float) -> float: return 0.0
	for hh in [0.5, 1.0, 3.0]:
		var cam = ChaseCamera.new(hh, 1.0, flat)
		var aspect := 16.0 / 9.0
		var ok := 0
		var n := 0
		var tick_pl := Vector2.ZERO
		var ang := 0.3
		var gap := 7.0
		var foe := Vector2(0.0, gap)
		var player := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 3.0, "vx": 0.0, "vz": 0.0}
		var r := {}
		var sees_side := 0.0
		for i in 60 * 40:
			var time := float(i) / 60.0
			gap = 7.0 + 5.0 * sin(time * 0.6)
			if i == 60 * 22:
				gap = 18.0                      # knocked away in a tick
			ang += 0.5 * (1.0 / 60.0) * (1.0 if time < 20.0 else -1.0)
			foe = Vector2(sin(ang), cos(ang)) * gap
			player.yaw = ang + PI
			r = cam.update(player, {"x": foe.x, "z": foe.y}, true, 1.0 / 60.0, aspect)
			if time > 1.0:
				n += 1
				var pts := [Vector3(0, hh * 0.5, 0), Vector3(foe.x, hh * 0.5, foe.y)]
				if _lock_frame(r, cam.fov_base + float(r.fov_add), aspect, pts):
					ok += 1
			if i == 60 * 5:
				var line := atan2(0.0 - foe.x, 0.0 - foe.y)
				sees_side = absf(wrapf(cam.view_yaw - line, -PI, PI))
		t.check(float(ok) / n >= 0.98, "lock camera (body %.1f m): both fighters in the middle 80 %% of the frame in %.1f %% of %d frames (>= 98 %%)" % [hh, 100.0 * ok / n, n])
		t.check(absf(sees_side - ChaseCamera.LOCK_SIDE) < 0.06, "lock camera (body %.1f m): behind the player on the foe line, %.0f deg to the side (%.1f)" % [hh, rad_to_deg(ChaseCamera.LOCK_SIDE), rad_to_deg(sees_side)])
	# ease-out: 95 % of the way in 250 ms, never a cut
	var c2 = ChaseCamera.new(1.0, 0.0, flat)
	var pl := {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}
	for i in 60:
		c2.update(pl, null, false, 1.0 / 60.0, 1.78)
	var y0: float = c2.view_yaw
	var goal := atan2(0.0, -8.0) + ChaseCamera.LOCK_SIDE * (1.0 if wrapf(y0 - atan2(0.0, -8.0), -PI, PI) >= 0.0 else -1.0)
	var first_step := 0.0
	var prev: float = y0
	var at250 := 0.0
	for i in 30:
		c2.update(pl, {"x": 0.0, "z": 8.0}, true, 1.0 / 60.0, 1.78)
		if i == 0:
			first_step = absf(wrapf(c2.view_yaw - prev, -PI, PI))
		if i == 14:
			at250 = absf(wrapf(c2.view_yaw - y0, -PI, PI)) / maxf(absf(wrapf(goal - y0, -PI, PI)), 1e-6)
	t.check(first_step < 0.5 * absf(wrapf(goal - y0, -PI, PI)) and at250 >= 0.9 and at250 <= 1.0, "lock camera eases out: first frame under half the turn, %.0f %% of it after 250 ms" % (100.0 * at250))
	# the fight ends: the free view comes back
	for i in 90:
		c2.update(pl, null, false, 1.0 / 60.0, 1.78)
	t.check(absf(wrapf(c2.view_yaw - y0, -PI, PI)) < 0.02 and c2.lock_blend == 0.0, "the free camera comes back after the fight")
	# the mouse orbits around the lock; off, the old view stays
	var c3 = ChaseCamera.new(1.0, 0.0, flat)
	for i in 60:
		c3.update(pl, {"x": 0.0, "z": 8.0}, true, 1.0 / 60.0, 1.78)
	var before: float = c3.view_yaw
	c3.orbit(60.0, 0.0)
	for i in 30:
		c3.update(pl, {"x": 0.0, "z": 8.0}, true, 1.0 / 60.0, 1.78)
	t.check(absf(wrapf(c3.view_yaw - before, -PI, PI)) > 0.2, "the mouse still orbits the locked view")
	# review-feel F1: the close fight framing keeps the player's own zoom, and only narrows the automatic field of view
	var booms := []
	for own: float in [2.5, 5.0]:
		var c5 = ChaseCamera.new(1.0, 0.0, flat)
		c5.fight_ref = c5.curve_distance(c5.z) * 2.5
		c5.fight_auto_fov = c5.fov_base
		c5.dist_mul = own
		var out := {}
		for i in 240:
			out = c5.update(pl, {"x": 0.0, "z": 2.0, "h": 1.5}, true, 1.0 / 60.0, 1.78)
		booms.append(out.position.distance_to(out.aim))
	t.check(booms[1] > booms[0] * 1.4, "fight framing: a player who zoomed out twice as far stays farther in the fight (%.1f m, %.1f m)" % booms)
	var c4 = ChaseCamera.new(1.0, 0.0, flat)
	c4.lock_on = false
	for i in 60:
		c4.update(pl, {"x": 0.0, "z": 8.0}, true, 1.0 / 60.0, 1.78)
	t.check(c4.lock_blend == 0.0, "camera/lock off: no lock blend")

func _editor_return(t) -> void:
	var flat = func(x: float, z: float) -> float: return 10.0
	var h := 2.0
	var player = {"x": 0.0, "z": 0.0, "yaw": 0.0, "speed": 0.0}
	# play-1128 note 3bcd24: the camera comes back exactly as it was after the nest editor (the wheel under the overlay zoomed it to the map, 6800 m).
	var island = preload("res://game/island/island.gd").new()
	island.chase = ChaseCamera.new(h, PI, flat)
	island.chase.set_zoom(0.15, true)
	island.chase.yaw = 1.0
	var cam_before: Dictionary = island.camera_state()
	for i in 40:
		island.chase.zoom(1.0)                  # the wheel under the editor overlay
	for i in 200:
		island.chase.update(player, null, false, 0.05)
	t.check(island.chase.z > 0.9, "the unguarded wheel pushed the camera to the map")
	island.restore_camera(cam_before)
	t.check(absf(island.chase.z - 0.15) < 1e-6 and absf(island.chase.z_target - 0.15) < 1e-6, "restore_camera puts the zoom back at once, with no glide from the map")
	t.check(absf(island.chase.yaw - 1.0) < 1e-6, "restore_camera puts the yaw back")
	# RULE-1: the widened opening shot of a small body holds while it stands, eases (no jump) to the default zoom at the first step, and never overrides the wheel.
	island.chase.set_zoom(0.205, true)
	island._open_z = 0.205
	island._release_opening(0.0)
	t.check(is_equal_approx(island.chase.z_target, 0.205), "the opening shot holds while the player stands")
	island._release_opening(1.7)
	t.check(is_equal_approx(island.chase.z_target, 0.15) and is_equal_approx(island.chase.z, 0.205) and island._open_z < 0.0, "the first step lets it go, with the zoom's own easing")
	island.chase.set_zoom(0.205, true)
	island._open_z = 0.205
	island.chase.set_zoom(0.4)
	island._release_opening(1.7)
	t.check(is_equal_approx(island.chase.z_target, 0.4) and island._open_z < 0.0, "a zoom the player chose stays")
	island.chase.set_zoom(0.15, true)
	island.editor_open = true
	var z0: float = island.chase.z_target
	var ev := InputEventMouseButton.new()
	island._unhandled_input(ev)
	t.check(is_equal_approx(island.chase.z_target, z0), "the island ignores input while the nest editor is open")
	island.free()
