extends RefCounted
## Fly-to-a-point autopilot (A147, docs/briefs/fly-click.md). Pure: no nodes. It reads a FlightTest model and the terrain and answers
## with the same four commands the player's keys give (flap, dive, pitch, turn), so the flight model stays the only physics:
##
##   var nav := FlightNav.new(goal_xz)
##   var keys := nav.command(model, dt, ground_fn, top_fn)     # {flap, dive, pitch, turn, style}
##   nav.done  # true once the model is back on the ground
##
## Phases: "cruise" (bank-limited turn to the goal, safe height over terrain and trees, climbs when it must, glides when it can),
## "circle" (too high to land at the mark: orbit it, gliding, until the glide slope is reached), "final" (straight in, the model's own
## flare lands it). Every number below is a starting value; test_flight_nav.gd checks them (reach within 5 m, no terrain hit).

const FlightTestRef := preload("res://game/player/flight_test.gd")
const G := 9.81
const CLEAR_FAR := 4.0          # m of clearance over ground and trees while far from the mark (starting value)
const CLEAR_NEAR := 1.0         # m of clearance at the mark itself (it has to land there)
const NEAR_ZONE := 60.0         # m around the mark over which the clearance shrinks from CLEAR_FAR to CLEAR_NEAR
const CLIMB_SLOPE := 0.08       # rise per metre the pilot counts on when it checks the ground ahead (about 6 degrees)
const LOOK_S := 10.0             # s of flight the ground is checked ahead
const LOOK_MIN := 40.0
const LOOK_MAX := 300.0
const STEP := 6.0               # m between the checks
const CLIMB_MARGIN := 1.5       # climb when below the needed height + this...
const CLIMB_DONE := 4.0         # ...until this far above it
const GLIDE_SPARE := 12.0       # m of spare height over the glide to the mark that lets it stop flapping
const TURN_GAIN := 1.1          # 1/s: heading error to yaw rate
const TAN_LIMIT := 0.7          # the pilot never banks past tan(52 degrees) (the model's limit is 1.73)
const ROLL_GAIN := 4.0
const SLOPE_K := 0.55           # the pilot descends at this share of the best glide ratio (banks, flares and the margin eat the rest)
const RELEASE_M := 20.0        # m from the mark at which the level run-in is released into the glide, flare and skid (starting value, tuned by the reach test)
const RUN_ALT := 5.5            # m: the height of the level run-in (just above the model's own flare height, 1.5 body lengths x 1.45)
const D_DESC := 175.0           # m from the mark of the orbit that sheds height (its far side stays beyond FINAL_MIN)
const FINAL_MIN := 100.0        # m: the shortest run-in
const FINAL_MAX := 190.0
const GO_AROUND_M := 140.0       # m from the mark a go-around flies out to before it turns back in
const RELEASE_LONG := 1.5        # m: ...and not more than this beyond it
const RELEASE_TOL := 0.5         # m: let go when the predicted rest point is this close to the mark or beyond it
const HOLD_BAND := 0.8          # m: the level run-in flaps below RUN_ALT - this and glides above RUN_ALT + this
const RUN_LEN := 30.0           # m of run-in at least before the release
const CIRCLE_R_MIN := 25.0
const ARRIVED_M := 3.0
const FINAL_RANGE := 110.0      # m from the mark at which it starts to manage the approach
const HIGH_M := 3.0            # m above the glide slope: too high to come straight in, orbit first
const LOW_M := 4.0              # m below it: flap to hold the height
const EXIT_M := 0.5             # m above the slope at which the orbit ends once the heading points at the mark
const DIVE_OVER := 10.0         # m of predicted overshoot from which a dive brings it down
const DIVE_M := 3.0             # m above the slope from which a short dive brings it down
const DIVE_FLOOR := 12.0        # m: no diving below this height over the mark (the speed has to bleed before the flare)
const CIRCLE_EXIT_M := 5.0       # m above the glide slope at which the orbit ends: the 90 degree turn in costs about this much height
const FLARE_ALT := RUN_ALT          # m: where the model starts its flare (1.5 body lengths x 1.45): the glide aims to arrive here

var goal := Vector2.ZERO
var phase := "cruise"
var side := 1.0                 # circling: +1 = counter-clockwise (the mark on the left)
var done := false
var circling_noted := false
var climbing := false
var min_clear := INF            # lowest height over the surface seen so far (the test reads it)
var over := 1000.0              # predicted rest point minus the mark along the line (m; the autopilot reads it, the test too)
var _released := false
var _away := false
var _slow := false
var _orbit_c := Vector2.ZERO
var _orbit_r := 30.0
var _hold_up := false
var _away_min := 0.0
var _predict_clock := 0.0
var _last_rest := Vector2.INF

func _init(g := Vector2.ZERO) -> void:
	goal = g


## The mark a click orders. blocked: Callable(Vector3 hit) -> String ("" = fine, else the reason). Returns {goal (Vector2), moved, reason}:
## a blocked mark moves to the nearest spot (rings of 3 m, 12 directions) that works.
static func plan_goal(hit: Vector3, blocked: Callable, limit := 190.0) -> Dictionary:
	var why: String = blocked.call(hit)
	if why == "":
		return {"goal": Vector2(hit.x, hit.z), "moved": false, "reason": "", "ok": true}
	var best := Vector2(hit.x, hit.z)
	for ring in range(1, 41):
		var r := 3.0 * float(ring)
		for k in 12:
			var a := TAU * float(k) / 12.0 + 0.3 * float(ring)
			var q := Vector2(hit.x, hit.z) + Vector2(cos(a), sin(a)) * r
			if absf(q.x) > limit or absf(q.y) > limit:
				continue
			if str(blocked.call(Vector3(q.x, hit.y, q.y))) == "":
				return {"goal": q, "moved": true, "reason": why, "ok": true}
	return {"goal": best, "moved": false, "reason": why, "ok": false}


## Turn radius (m) at the bank limit of the pilot.
static func turn_radius(speed: float) -> float:
	return speed * speed / (G * TAN_LIMIT)

func set_goal(g: Vector2) -> void:
	goal = g
	done = false


static func _surface(ground: Callable, top: Callable, x: float, z: float) -> float:
	var gy: float = ground.call(x, z)
	var ty: float = top.call(x, z) if top.is_valid() else -INF
	return maxf(gy, ty)

## signed angle (rad) from the heading h to the direction d, + = d is to the left of h (+X is left of +Z).
static func signed_left(h: Vector2, d: Vector2) -> float:
	var left := Vector2(h.y, -h.x)
	return atan2(d.dot(left), d.dot(h))


func command(m, dt: float, ground: Callable, top: Callable) -> Dictionary:
	var out := {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0, "style": ""}
	if m.mode == "ground" or m.mode == "skid" or m.mode == "launch":
		done = m.mode == "ground"
		return out
	var p2 := Vector2(m.pos.x, m.pos.z)
	var to := goal - p2
	var dist := to.length()
	var spd := Vector2(m.vel.x, m.vel.z).length()
	var h: Vector2 = m.yaw_dir
	var r_hi: float = m.glide_ratio()                                    # best glide (pitch 0)
	var r_lo: float = FlightTestRef.CL_MAX * m.lift_mul / (m.cd0() + float(m.spec.k) * FlightTestRef.CL_MAX * FlightTestRef.CL_MAX)   # steepest (pitch +1)
	var ratio := 0.5 * (r_hi + r_lo)                                     # the slope the final approach holds, with pitch as the brake
	var com_h := float(m.spec.com_h)
	var alt_abs: float = m.pos.y - com_h                 # feet-level height of the body, absolute
	var goal_y := _surface(ground, top, goal.x, goal.y)
	var rc := maxf(CIRCLE_R_MIN, turn_radius(maxf(spd, 1.0)) * 1.25)
	# ---- the ground ahead: what height is needed now so that the climb to every point clears it
	var look := clampf(spd * LOOK_S, LOOK_MIN, LOOK_MAX)
	var need := -INF
	var dirs: Array = [h]
	if dist > 1.0:
		dirs.append(to / dist)
	for d in dirs:
		var s := 0.0
		while s <= look:
			var q: Vector2 = p2 + (d as Vector2) * s
			var dg := (goal - q).length()
			var clear := clampf(CLEAR_NEAR + maxf(dg - RELEASE_M - RUN_LEN, 0.0) / (2.0 * ratio), CLEAR_NEAR, CLEAR_FAR)     # shrinks along the glide to the mark
			need = maxf(need, _surface(ground, top, q.x, q.y) + clear - CLIMB_SLOPE * s)
			s += STEP
	if dist > 40.0:
		min_clear = minf(min_clear, alt_abs - _surface(ground, top, p2.x, p2.y))     # the last metres are the landing itself
	# ---- phases. The landing is a long, level, low run-in at the mark (the model's own flare and skid do the rest), released by a what-if
	# run of the model. Height is lost far from the mark, in an orbit, and a pass that comes too close to run in is flown out and repeated.
	var err := signed_left(h, to / maxf(dist, 0.01))
	var surf_here := _surface(ground, top, p2.x, p2.y)
	var low := alt_abs - surf_here < RUN_ALT + (8.0 if phase == "final" else 4.0)     # (the run-in keeps its phase through the hold's small climbs)
	var e_slope: float = alt_abs - (maxf(goal_y, surf_here) + RUN_ALT)
	if phase == "cruise":
		var ring_clear := true
		for rr in [20.0, 40.0, 60.0]:
			for k in 16:
				var a := TAU * float(k) / 16.0
				if _surface(ground, top, p2.x + cos(a) * rr, p2.y + sin(a) * rr) > alt_abs - CLEAR_FAR - 2.0:
					ring_clear = false
		var open_air: bool = ring_clear and need - surf_here <= CLEAR_FAR + 2.0 and not climbing and alt_abs - need > CLIMB_DONE and absf(surf_here - goal_y) < 3.0      # nothing to climb over ahead: room to orbit
		if not low and dist < FINAL_MIN + 30.0 and not _away:
			_away = true                                     # too close to shed height: out to the orbit distance first
			_away_min = D_DESC
		elif not low and dist >= FINAL_MIN + 30.0 and dist < D_DESC + 10.0 and not _away and open_air:
			phase = "circle"
			side = -1.0 if err >= 0.0 else 1.0                # the orbit centre is on the side away from the mark
			_orbit_r = maxf(25.0, turn_radius(maxf(spd, 6.0)) * 1.3)
			_orbit_c = p2 + Vector2(h.y, -h.x) * side * _orbit_r
			circling_noted = true
		elif low and dist < FINAL_MIN and not _away and absf(err) > 0.3:
			_away = true                                     # no room to line up for the run-in
			_away_min = GO_AROUND_M
		elif low and dist >= FINAL_MIN and dist < FINAL_MAX and absf(err) < 0.5 and not _away and absf(surf_here - goal_y) < 3.0 and need - surf_here <= CLEAR_FAR + 2.0:
			phase = "final"
	elif phase == "circle":
		if low:
			phase = "cruise"                                 # sunk to the run-in height: level out and come in from here
	elif phase == "final":
		if not low and m.mode != "flare" and not _released:
			phase = "cruise"
		elif dist > FINAL_MIN and m.mode != "flare" and absf(err) > 1.0:
			phase = "cruise"                                 # lost the line (turned away): fly back to it
	# too close to turn in on the mark (inside the turn circle, pointing away or across): fly straight out to 3 turn radii, then come back
	var rt := turn_radius(maxf(spd, 6.0))
	if _away:
		if dist > maxf(3.2 * rt, _away_min):
			_away = false
			_away_min = 0.0
	elif phase == "cruise" and dist < 2.0 * rt and absf(err) > 1.2:
		_away = true
	elif phase == "final" and over > RELEASE_LONG + 3.0 and dist < FINAL_MIN and not _released and m.mode != "flare":
		_away = true                                    # the glide from here would carry it past the mark: go around for a longer run-in
		_away_min = GO_AROUND_M
		phase = "cruise"
	var steer := 0.0
	var aim := goal
	if _away:
		steer = signed_left(h, -to / maxf(dist, 0.01)) if _away_min > 0.0 else 0.0     # a go-around heads straight away from the mark
	elif phase == "final" and (dist < 8.0 or m.mode == "flare"):
		steer = 0.0                                      # the last metres: wings level, the flare does the rest
	elif phase == "circle":
		# a closed orbit round a fixed centre: the centre stays on the inside, and the pull to the centre keeps the loop from drifting
		var tc := _orbit_c - p2
		var dc := tc.length()
		var des := side * (PI * 0.5) * clampf(1.0 - (dc - _orbit_r) / _orbit_r, 0.0, 1.4)
		steer = wrapf(signed_left(h, tc / maxf(dc, 0.01)) - des, -PI, PI)
	else:
		steer = signed_left(h, (aim - p2).normalized() if (aim - p2).length() > 0.5 else h)
	# ---- bank: yaw rate = g tan(bank) / v
	var tan_des := clampf(TURN_GAIN * steer * maxf(spd, 4.0) / G, -TAN_LIMIT, TAN_LIMIT)
	var roll := clampf((tan_des - m.bank_t) * ROLL_GAIN, -1.0, 1.0)     # + = roll left
	if absf(roll) < 0.011 and (absf(tan_des) > 0.03 or absf(m.bank_t) > 0.1):
		roll = 0.011 if tan_des >= m.bank_t else -0.011      # the model rolls out below 0.01: hold the bank with a whisper
	out.turn = -roll                                         # the keys' turn is + = right
	# ---- the release: let go when the glide, flare and skid from here would end on the mark (a what-if run of the model itself).
	# over = how far past the mark the body would come to rest (+) or how far short of it (-): short, hold the height; long, brake.
	if phase == "final" and not _released and dist < FINAL_MAX and dist > 6.0 and absf(err) < 0.1:
		_predict_clock -= dt
		if _predict_clock <= 0.0:
			_predict_clock = 0.1
			var r: Dictionary = m.predict_rest(ground)
			_last_rest = Vector2(float(r.x), float(r.z))
			over = (_last_rest - p2).dot(to / maxf(dist, 0.01)) - dist if r.ok else 1000.0
			if over >= -RELEASE_TOL and over <= RELEASE_LONG:
				_released = true
	elif phase != "final":
		_released = false
	# ---- height: climb when below what the ground ahead needs; glide when it can; else hold
	var above := alt_abs - need
	var near_k := clampf((dist - RELEASE_M) / NEAR_ZONE, 0.0, 1.0)      # near the mark the margins shrink: it has to come down there
	if _released or (phase == "final" and dist < RELEASE_M + 10.0):
		climbing = false
	elif above < CLIMB_MARGIN * near_k:
		climbing = true
	elif above > CLIMB_DONE * near_k:
		climbing = false
	var alt_s := alt_abs - surf_here
	var alt_pred := alt_s + 1.5 * float(m.vel.y)                # where the height is heading in 1.5 s: bang-bang on that, so the flap bursts do not overshoot
	if alt_pred < RUN_ALT - HOLD_BAND:
		_hold_up = true
	elif alt_pred > RUN_ALT + HOLD_BAND:
		_hold_up = false
	if _released:
		pass                                                  # let go: glide, flare, skid (the what-if run saw exactly this)
	elif climbing:
		# a steady climb: the flap-glide cruise raises its energy reference with the pitch (2.5 m/s at full pitch, at cruise speed: no
		# stall); only when that is far too slow does it flap flat out for a while (it bleeds speed, so it dips the nose near the stall)
		var vs: float = m.stall_speed()
		if above > -4.0:
			out.flap = true
			out.pitch = 0.4
			out.style = "flapglide"
		else:
			if spd < 1.12 * vs:
				_slow = true
			elif spd > 1.22 * vs:
				_slow = false
			out.flap = not _slow
			out.pitch = -0.15 if _slow else 0.0
			out.style = "continuous"
	elif phase == "circle":
		out.pitch = clampf((m.cruise_speed() - spd) * 0.2, -0.7, 0.1)     # a gentle orbit: a bank near the stall speed zooms and stalls, so keep it at cruise speed
	elif low:
		out.flap = _hold_up                                   # level run-in: bang-bang on the height (flap climbs, glide sinks slowly)
		out.style = "continuous"
	elif alt_abs - goal_y > dist / r_hi * 1.15 + GLIDE_SPARE:
		out.flap = false                                      # far above the glide to the mark: glide
	else:
		out.flap = true
		out.style = "flapglide"
	return out
