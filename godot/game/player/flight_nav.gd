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
const CLEAR_FAR := 8.0          # m of clearance over ground and trees while far from the mark (starting value)
const CLEAR_NEAR := 1.0         # m of clearance at the mark itself (it has to land there)
const NEAR_ZONE := 60.0         # m around the mark over which the clearance shrinks from CLEAR_FAR to CLEAR_NEAR
const CLIMB_SLOPE := 0.08       # rise per metre the pilot counts on when it checks the ground ahead (about 6 degrees)
const LOOK_S := 20.0             # s of flight the ground is checked ahead
const LOOK_MIN := 40.0
const LOOK_MAX := 300.0
const STEP := 6.0               # m between the checks
const CLIMB_MARGIN := 2.0       # climb when below the needed height + this...
const CLIMB_DONE := 6.0         # ...until this far above it
const GLIDE_SPARE := 12.0       # m of spare height over the glide to the mark that lets it stop flapping
const TURN_GAIN := 1.1          # 1/s: heading error to yaw rate
const TAN_LOW := 0.2            # the bank limit while below the safe height
const TAN_LIMIT := 0.7          # the pilot never banks past tan(52 degrees) (the model's limit is 1.73)
const ROLL_GAIN := 4.0
const SLOPE_K := 0.55           # the pilot descends at this share of the best glide ratio (banks, flares and the margin eat the rest)
const RELEASE_M := 20.0        # m from the mark at which the level run-in is released into the glide, flare and skid (starting value, tuned by the reach test)
const RUN_ALT := 9.0            # m: the height of the level run-in (just above the model's own flare height, 1.5 body lengths x 1.45)
const D_DESC := 175.0           # m from the mark of the orbit that sheds height (its far side stays beyond FINAL_MIN)
const ORBIT_MIN := 60.0         # m: closer than this to the mark it flies out before it sheds height
const FINAL_MIN := 100.0        # m: the shortest run-in
const FINAL_MAX := 190.0
const GO_AROUND_M := 140.0       # m from the mark a go-around flies out to before it turns back in
const RELEASE_LONG := 1.5        # m: ...and not more than this beyond it
const REL_MAX := 45.0           # m: the glide may pass the mark by this much at the release (a negative pitch shortens it by more, see BRAKE_M)
const UNRELEASE_M := 5.0        # m short of the mark at the longest glide: take the release back
const BRAKE_M := 150.0          # m of glide per unit of pitch (negative pitch), measured on the test body
const RELEASE_TOL := 0.5         # m: let go when the predicted rest point is this close to the mark or beyond it
const HOLD_BAND := 0.8          # m: the level run-in flaps below RUN_ALT - this and glides above RUN_ALT + this
const RUN_LEN := 30.0           # m of run-in at least before the release
const CIRCLE_R_MIN := 25.0
const CLEAR_ORBIT := 6.0         # m over the highest ground in the orbit disc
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
var _p := 0.0                   # the pitch the released glide flies (0 .. -1)
var _away := false
var _slow := false
var _orbit_c := Vector2.ZERO
var _orbit_r := 30.0
var _hold_up := false
var _away_min := 0.0
var _predict_clock := 0.0
var _last_rest := Vector2.INF
var dbg := ""
var _planned := false
var y_run := -INF               # absolute height (m, feet level) the descent in the orbit comes down to: over the orbit disc and the run-in corridor
var _orbit_need := -INF         # absolute height the orbit must keep (highest ground and tree top in the orbit disc + clearance)
var _orbit_ok := true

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


## A landing zone has to be level: the ground within 12 m of the mark stays within 3.5 m of the mark's own height, within 20 m within
## 6 m, within 30 m within 8 m (a cliff edge, a ridge crest, a pit or a ledge there cannot take a glide and a skid; the mark moves to
## the nearest level spot). Starting values, checked by fly_terrain_test.
const ROUGH_RINGS := [[6.0, 3.5], [12.0, 3.5], [20.0, 6.0], [30.0, 8.0]]
static func rough(ground: Callable, x: float, z: float) -> bool:
	var h0: float = ground.call(x, z)
	for ring in ROUGH_RINGS:
		var rr: float = ring[0]
		for k in 8:
			var a := TAU * float(k) / 8.0
			if absf(float(ground.call(x + cos(a) * rr, z + sin(a) * rr)) - h0) > float(ring[1]):
				return true
	return false


## Turn radius (m) at the bank limit of the pilot.
static func turn_radius(speed: float) -> float:
	return speed * speed / (G * TAN_LIMIT)

func set_goal(g: Vector2) -> void:
	goal = g
	done = false
	_planned = false
	phase = "cruise"
	_away = false
	_released = false


static func _surface(ground: Callable, top: Callable, x: float, z: float) -> float:
	var gy: float = ground.call(x, z)
	var ty: float = top.call(x, z) if top.is_valid() else -INF
	return maxf(gy, ty)

## signed angle (rad) from the heading h to the direction d, + = d is to the left of h (+X is left of +Z).
static func signed_left(h: Vector2, d: Vector2) -> float:
	var left := Vector2(h.y, -h.x)
	return atan2(d.dot(left), d.dot(h))



## The orbit that sheds height has to be over ground the flyer can come down to the run-in height over. Looks for the orbit centre (rings of
## 3 distances x 16 directions round the mark) where the highest ground and tree top in the orbit disc and along the way to the mark is lowest:
## y_run = that height plus the clearance, never below the run-in height over the mark itself.
func _plan(m, ground: Callable, top: Callable, p2: Vector2, spd: float) -> void:
	_planned = true
	_orbit_r = maxf(CIRCLE_R_MIN, turn_radius(maxf(spd, 6.0)) * 1.3)
	var goal_y := _surface(ground, top, goal.x, goal.y)
	var floor_y := goal_y + RUN_ALT
	var best_score := INF
	for dc: float in [120.0, 150.0, 180.0]:
		for k in 16:
			var a := TAU * float(k) / 16.0
			var c: Vector2 = goal + Vector2(cos(a), sin(a)) * dc
			var mx := -INF
			for rr: float in [0.0, 0.5 * _orbit_r, _orbit_r, _orbit_r + 12.0]:
				var nn := 1 if rr == 0.0 else 16
				for j in nn:
					var b := TAU * float(j) / float(nn)
					var q: Vector2 = c + Vector2(cos(b), sin(b)) * rr
					mx = maxf(mx, _surface(ground, top, q.x, q.y))
			var need_orbit := mx + CLEAR_ORBIT
			# the way in: from where the flyer leaves the orbit (the two tangent points) and from the centre, 3 lines each, 12 m apart
			var corr := -INF
			var ud := (c - goal).normalized()
			var beta := asin(clampf(_orbit_r / dc, 0.0, 0.9))
			var leg := sqrt(maxf(dc * dc - _orbit_r * _orbit_r, 1.0))
			for start_pt in [c, goal + ud.rotated(beta) * leg, goal + ud.rotated(-beta) * leg]:
				var dirv: Vector2 = (goal - (start_pt as Vector2)).normalized()
				var side_v := Vector2(dirv.y, -dirv.x)
				for off in [-12.0, 0.0, 12.0]:
					var s := 0.0
					var ln: float = goal.distance_to(start_pt)
					while s <= ln:
						var q2: Vector2 = goal.lerp(start_pt, s / ln) + side_v * off * (s / ln)
						if s > 40.0:
							corr = maxf(corr, _surface(ground, top, q2.x, q2.y))
						s += STEP
			var y := maxf(floor_y, maxf(need_orbit, corr + 5.0))
			var score := y + 0.02 * p2.distance_to(c)
			if score < best_score:
				best_score = score
				_orbit_c = c
				y_run = y
				_orbit_need = need_orbit
	_orbit_ok = true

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
	if phase == "circle":
		need = _orbit_need                                   # the orbit keeps clear of the highest ground in its whole disc
	if dist > 40.0:
		min_clear = minf(min_clear, alt_abs - _surface(ground, top, p2.x, p2.y))     # the last metres are the landing itself
	# ---- phases. The landing is a long, level, low run-in at the mark (the model's own flare and skid do the rest), released by a what-if
	# run of the model. Height is lost far from the mark, in an orbit, and a pass that comes too close to run in is flown out and repeated.
	var err := signed_left(h, to / maxf(dist, 0.01))
	var surf_here := _surface(ground, top, p2.x, p2.y)
	if not _planned:
		_plan(m, ground, top, p2, spd)
	# the run-in height: level, over the highest ground and tree top of the way to the mark (the first 120 m), never below the run-in height at the mark
	var env := surf_here
	var to_dir := to / maxf(dist, 0.01)
	var se := STEP
	while se <= minf(dist, 120.0):
		env = maxf(env, _surface(ground, top, p2.x + to_dir.x * se, p2.y + to_dir.y * se))
		se += STEP
	var hold_t := maxf(goal_y + RUN_ALT, env + 4.0)
	var slack := maxf(dist - 60.0, 0.0) / (1.2 * r_hi)         # height the glide can still lose on the way in: further out it need not be at the run height yet
	var low := alt_abs - hold_t < 4.0 + slack + (4.0 if phase == "final" else 0.0)
	var final_max := FINAL_MAX + maxf(0.0, y_run - goal_y - RUN_ALT) * r_hi
	dbg = "low=%s alt-hold=%.1f err=%.2f fmax=%.0f yrun-goal=%.0f" % [low, alt_abs - hold_t, err, final_max, y_run - goal_y]
	var e_slope: float = alt_abs - (maxf(goal_y, surf_here) + RUN_ALT)
	if phase == "cruise":
		var glide_in := maxf(dist - FINAL_MIN, 0.0) / (0.7 * r_hi) + CIRCLE_EXIT_M          # height the glide to the run-in can lose
		var high_in := alt_abs - minf(hold_t, y_run) > glide_in + 1.5 and alt_abs - y_run > 0.0     # too high to glide in straight: shed it in the planned orbit
		if not low and dist < final_max + D_DESC - FINAL_MAX + 10.0 and not _away and high_in:
			phase = "circle"
			var tc0 := _orbit_c - p2
			var ang0 := signed_left(h, tc0 / maxf(tc0.length(), 0.01))
			side = 1.0 if ang0 >= 0.0 else -1.0                 # the orbit centre is on the left of the way in: counter-clockwise
			circling_noted = true
		elif low and dist < FINAL_MIN and not _away and absf(err) > 0.3:
			_away = true                                     # no room to line up for the run-in
			_away_min = GO_AROUND_M
		elif low and dist >= FINAL_MIN and dist < final_max and absf(err) < 0.5 and not _away:
			phase = "final"
	elif phase == "circle":
		if (alt_abs - y_run < CIRCLE_EXIT_M or low or alt_abs - hold_t < maxf(dist - FINAL_MIN, 0.0) / (0.7 * r_hi) + CIRCLE_EXIT_M) and absf(err) < 0.35 and dist > FINAL_MIN * 0.9:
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
	elif phase == "final" and over > REL_MAX and dist < FINAL_MIN and not _released and m.mode != "flare":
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
	var tan_cap := TAN_LIMIT
	if phase != "final" and alt_abs - need < 4.0:
		tan_cap = lerpf(TAN_LOW, TAN_LIMIT, clampf((alt_abs - need + 10.0) / 14.0, 0.0, 1.0))     # below the safe height: no hard turns, the bank costs lift it does not have
	var tan_des := clampf(TURN_GAIN * steer * maxf(spd, 4.0) / G, -tan_cap, tan_cap)
	var roll := clampf((tan_des - m.bank_t) * ROLL_GAIN, -1.0, 1.0)     # + = roll left
	if absf(roll) < 0.011 and (absf(tan_des) > 0.03 or absf(m.bank_t) > 0.1):
		roll = 0.011 if tan_des >= m.bank_t else -0.011      # the model rolls out below 0.01: hold the bank with a whisper
	out.turn = -roll                                         # the keys' turn is + = right
	# ---- the release: let go when the glide, flare and skid from here would end on the mark (a what-if run of the model itself).
	# over = how far past the mark the body would come to rest (+) or how far short of it (-): short, hold the height; long, brake.
	if phase == "final" and dist < final_max and dist > 4.0 and (absf(err) < 0.1 or _released):
		_predict_clock -= dt
		if _predict_clock <= 0.0:
			_predict_clock = 0.1
			var r: Dictionary = m.predict_rest(ground, 20.0, 1.0 / 30.0, _p if _released else 0.0)
			_last_rest = Vector2(float(r.x), float(r.z))
			over = (_last_rest - p2).dot(to / maxf(dist, 0.01)) - dist if r.ok else 1000.0
			if not _released:
				if over >= -RELEASE_TOL and over <= REL_MAX:
					_released = true                          # the glide from here reaches the mark, or passes it by less than the brake can take off
					_p = 0.0
			elif r.ok and m.mode != "flare":
				if over < -UNRELEASE_M and _p > -0.05 and alt_abs - surf_here > 7.0:
					_released = false                         # even the longest glide falls short (a rise before the mark): flap on, level, and release later
					_p = 0.0
				_p = clampf(_p - over / BRAKE_M, -1.0, 0.0)      # the closed loop: a negative pitch (faster, steeper) shortens the glide, 0 is the longest
	elif phase != "final":
		_released = false
		_p = 0.0
	# ---- height: climb when below what the ground ahead needs; glide when it can; else hold
	var above := alt_abs - need
	var near_k := clampf((dist - RELEASE_M) / NEAR_ZONE, 0.0, 1.0)      # near the mark the margins shrink: it has to come down there
	if _released or (phase == "final" and dist < RELEASE_M + 10.0):
		climbing = false
	elif above < CLIMB_MARGIN * near_k:
		climbing = true
	elif above > CLIMB_DONE * near_k:
		climbing = false
	var alt_s := alt_abs - hold_t + RUN_ALT
	var alt_pred := alt_s + 1.5 * float(m.vel.y)                # where the height is heading in 1.5 s: bang-bang on that, so the flap bursts do not overshoot
	if alt_pred < RUN_ALT - HOLD_BAND:
		_hold_up = true
	elif alt_pred > RUN_ALT + HOLD_BAND:
		_hold_up = false
	if _released:
		out.pitch = _p                                        # let go: glide, flare, skid; the pitch trims the glide so the what-if run keeps ending on the mark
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
			out.pitch = -0.15 if _slow else clampf((spd - 1.3 * vs) * 0.12, 0.0, 0.7)     # spare speed becomes height: a nose-up pitch (level lift only speeds it up)
			out.style = "continuous"
	elif phase == "circle":
		out.pitch = clampf((spd - m.cruise_speed()) * 0.15, -0.5, 0.5)     # a gentle orbit: a bank near the stall speed zooms and stalls, so keep it at cruise speed
	elif low:
		out.flap = _hold_up                                   # level run-in: bang-bang on the height (flap climbs, glide sinks slowly)
		out.style = "continuous"
	elif alt_abs - goal_y > dist / r_hi * 1.15 + GLIDE_SPARE:
		out.flap = false                                      # far above the glide to the mark: glide
	else:
		out.flap = true
		out.style = "flapglide"
	return out
