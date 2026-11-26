extends Node3D
## Throwing arm to try out (docs/briefs/throw-test.md, A147). Dev-only prototype ahead of artillery A1 (docs/plans/artillery.md):
## F10 > creature > "throw test" on; hold V near the player to pick a stone up (0.9 s), keep holding to charge (the ring fills, the
## mouse picks the direction on the ground), release to throw (0.5 s: wind-up, whip, the stone leaves the hand), then 0.8 s of recovery.
## Presentation only: no core call, no event, no snapshot, no damage, nothing saved. The stone is a Node3D that flies on the ported
## launch.c integer maths (throw_math.gd), collides with the terrain and the tree trunks, rests, and up to 64 stay.
## Delete this folder, the F10 entry in devtools/tuning/option_defs.gd and the legend line when A1 lands.

const Math := preload("res://game/throw/throw_math.gd")
const Pointer := preload("res://game/player/pointer.gd")

const ACTION := &"dev_throw"          # physical V, project.godot; shown in the key legend (G is gift)
const PICKUP_S := 0.9                 # owner brief
const THROW_S := 0.5                  # aim / wind-up / whip / follow-through; the stone leaves at RELEASE_AT
const RECOVER_S := 0.8
const RELEASE_AT := 0.30
const CHARGE_S := 1.2                 # starting value: seconds of holding for a full charge
const RANGE_MIN_M := 20.0             # owner brief: 20-45 m
const RANGE_MAX_M := 45.0
const ELEV_DEG := 40                  # the launch.c vectors are at 40 degrees
const ROCK_G := 1000                  # starting value: a 1 kg stone (plan vectors L1-L5 use 0.5-2 kg)
const MUSCLE_SHARE := 0.15            # starting value: throw muscle as a share of body mass (plan clamp 0.04-0.20)
const ARM_CAP := true                 # the launch speed is the one that gives the asked range, but never above launch.c's release speed for this body
                                      # (false: charge alone sets the range, whatever the arm). starter D's 0.2 m arm gives about 3 m with the cap.
const BRACE_PM := 200                 # starting value
const MAX_STONES := 64
const SUBSTEP := 1.0 / Math.SUBSTEP_HZ
const ARC_EVERY := 4                  # arc dot spacing in sub-steps (50 ms)
const CELL := 16.0                    # trunk grid cell, metres

enum Ph { IDLE, PICKUP, HOLD, THROW, RECOVER }

## True while a throw node is on in the running island. A static so the F10 getter captures nothing (a lambda that captured the island errors once the island is freed).
static var active := false
var island
var enabled := false
var phase: int = Ph.IDLE
var t := 0.0
var charge := 0.0
var holding := false
var message := ""
var message_left := 0.0
var aim_override = null               # Vector3 ground point (tests); null = the mouse
var stones: Array = []                # {node, body, k, r, state, prev, rock_g}
var thrown_total := 0
var last_throw: Dictionary = {}       # {v, range_m, release, heading, can_lift, tip} of the last throw
var _arm_node: Node3D = null
var _hand_local := Vector3.ZERO
var _tip_reach := 0.0                 # shoulder to the farthest vertex of the arm, metres (launch.c's limb length)
var _arm_body = null
var _held: MeshInstance3D = null
var _ring: MeshInstance3D
var _layer: CanvasLayer
var _hud: Control
var _grid: Dictionary = {}
var _grid_built := false
var _acc := 0.0
var _released := false
var _cancel_on_up := false
var _stone_mat: StandardMaterial3D
var _arm_theta := 0.0
var _arm_psi := 0.0
var _twist := 0.0                     # body turn about the vertical (rad), written on the creature's body_root
var _twist_w := 0.0                   # coil weight: 0 rest, +toward the aim, -away (wind-up)
var _arm_driven := false
var arc: Dictionary = {}              # the predicted arc while charging: {pts, end, hit, steps, v}
var _arc_key = null
var _vneed_cache := {}                # (range mm, release height mm) -> launch speed that gives the range
var _arc_ms := 0
var _dots: MultiMeshInstance3D

func setup(isl) -> void:
	island = isl
	name = "ThrowTest"
	_stone_mat = StandardMaterial3D.new()
	_stone_mat.albedo_color = Color(0.46, 0.44, 0.41)
	_stone_mat.roughness = 0.95
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 6
	_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.0, 0.85, 0.35, 0.8)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = rm
	_ring.scale = Vector3(1, 0.05, 1)
	_ring.visible = false
	add_child(_ring)
	_dots = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dm := SphereMesh.new()
	dm.radius = 0.12
	dm.height = 0.24
	dm.radial_segments = 8
	dm.rings = 4
	mm.mesh = dm
	_dots.multimesh = mm
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.9, 0.45)
	dmat.no_depth_test = true
	_dots.material_override = dmat
	_dots.top_level = true
	_dots.visible = false
	add_child(_dots)
	_layer = CanvasLayer.new()
	_layer.layer = 70
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	_layer.add_child(_hud)
	add_child(_layer)

func set_enabled(on: bool) -> void:
	if on == enabled:
		return
	enabled = on
	active = on
	if not on:
		_reset_pose()
		phase = Ph.IDLE
		holding = false
		clear_stones()
		_ring.visible = false
		_hud.queue_redraw()
	else:
		_resolve_arm()
		say("throw test on: hold V to pick up a stone, mouse aims, release throws" if _arm_node != null else "throw test: this body has no arms")

func _exit_tree() -> void:
	active = false

func say(s: String) -> void:
	message = s
	message_left = 3.5
	_hud.queue_redraw()

# ---------------------------------------------------------------- body

func _player_host():
	return island.hosts.get(0) if island != null else null

func _resolve_arm() -> void:
	var host = _player_host()
	_arm_node = null
	_arm_body = null
	if host == null or host.body == null or not ("parts" in host.body):
		return
	var best = null
	for e in host.body.parts:
		var h: Dictionary = e.hooks
		if h.has("arm") and h.arm is Node3D:
			if best == null or float(e.side) > float(best.side):
				best = e
	if best == null:
		return
	_arm_body = host.body
	_arm_node = best.hooks.arm
	_hand_local = _find_hand(_arm_node)
	_tip_reach = _find_tip(_arm_node)

## The hand: the centre of the arm's mesh that is farthest from the shoulder (arm node origin), in arm space.
func _find_hand(arm: Node3D) -> Vector3:
	var best := Vector3.ZERO
	var far := -1.0
	var inv := arm.global_transform.affine_inverse()
	for n in arm.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var c: Vector3 = inv * (mi.global_transform * mi.get_aabb().get_center())
		if c.length() > far:
			far = c.length()
			best = c
	return best

func _find_tip(arm: Node3D) -> float:
	var far := 0.0
	var inv := arm.global_transform.affine_inverse()
	for n in arm.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var tr: Transform3D = inv * mi.global_transform
		for v in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			far = maxf(far, (tr * v).length())
	return far

func has_arm() -> bool:
	if _arm_node == null or not is_instance_valid(_arm_node) or _arm_body != _player_host().body:
		_resolve_arm()
	return _arm_node != null

func hand_world() -> Vector3:
	return _arm_node.global_transform * _hand_local

## Body numbers for the launch maths (stance, limb length and mass from the live body; muscle share and brace are starting values).
func body_inputs(release_h_m: float) -> Dictionary:
	var host = _player_host()
	var morph = host.driver.controller.morph if host.driver.controller != null else null
	var mass_kg: float = float(morph.mass) if morph != null else 20.0
	var track: float = float(morph.track_width) if morph != null else 0.3
	var limb: float = _tip_reach if _tip_reach > 0.0 else 0.6
	return {"body_g": int(mass_kg * 1000.0), "stance_mm": int(track * 500.0), "height_mm": int(release_h_m * 1000.0),
		"limb_mm": int(limb * 1000.0), "muscle_g": int(mass_kg * 1000.0 * MUSCLE_SHARE), "rock_g": ROCK_G, "arms": 1, "brace_pm": BRACE_PM}

# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not (event is InputEventKey) or event.echo or not event.is_action(ACTION):
		return
	get_viewport().set_input_as_handled()
	if event.pressed:
		press()
	else:
		release()

func press() -> void:
	holding = true
	if phase != Ph.IDLE or not enabled:
		return
	if Game.movement_blocked():
		return
	if not has_arm():
		say("throw test: this body has no arms")
		return
	var inp := body_inputs(maxf(0.3, (hand_world().y - _player_host().position.y)))
	var o := Math.calc(inp)
	if int(o.can_lift) == 0:
		say("this arm cannot lift a %.1f kg stone (lift %.2f)" % [ROCK_G / 1000.0, float(o.lift_pm) / 1000.0])
		return
	phase = Ph.PICKUP
	t = 0.0
	charge = 0.0
	_released = false
	_make_held()

func release() -> void:
	holding = false
	if phase == Ph.HOLD:
		_begin_throw()
	elif phase == Ph.PICKUP:
		_cancel_on_up = true         # let go early: drop the stone when the pickup ends

# ---------------------------------------------------------------- phases

func _process(dt: float) -> void:
	if message_left > 0.0:
		message_left -= dt
		if message_left <= 0.0:
			message = ""
			_hud.queue_redraw()
	if not enabled:
		return
	_advance(dt)
	_fly_stones(dt)
	_arm_driven = phase != Ph.IDLE
	if _arm_driven and _arm_node != null and is_instance_valid(_arm_node):
		_arm_node.rotation = Vector3(_arm_theta, _arm_psi, 0.0)
		_apply_twist()
	_update_ring()
	if phase == Ph.HOLD or phase == Ph.PICKUP or phase == Ph.THROW:
		_hud.queue_redraw()

func _advance(dt: float) -> void:
	t += dt
	match phase:
		Ph.PICKUP:
			var u := clampf(t / PICKUP_S, 0.0, 1.0)
			_arm_theta = _pickup_theta(u)
			if u >= 0.5 and _held != null:
				_held.visible = true
			if t >= PICKUP_S:
				if _cancel_on_up or not holding:
					_cancel_on_up = false
					_drop_held()
					phase = Ph.RECOVER
					t = 0.0
					_recover_from = _arm_theta
				else:
					phase = Ph.HOLD
					t = 0.0
		Ph.HOLD:
			charge = clampf(t / CHARGE_S, 0.0, 1.0)
			_arm_theta = -1.15 - 0.45 * charge
			_twist_w = lerpf(_twist_w, 0.6, minf(1.0, dt * 8.0))        # the body turns toward the aim while it is held
			_arm_psi = _shoulder_psi()
		Ph.THROW:
			_arm_theta = _throw_theta(t)
			_twist_w = _throw_twist(t)
			_arm_psi = _shoulder_psi()
			if not _released and t >= RELEASE_AT:
				_released = true
				_launch()
			if t >= THROW_S:
				phase = Ph.RECOVER
				t = 0.0
				_recover_from = _arm_theta
		Ph.RECOVER:
			var u := clampf(t / RECOVER_S, 0.0, 1.0)
			var k := 1.0 - pow(1.0 - u, 3.0)       # ease-out
			_arm_theta = lerpf(_recover_from, 0.0, k)
			_arm_psi = lerpf(_arm_psi, 0.0, k)
			_twist_w = lerpf(_twist_w, 0.0, k)
			if t >= RECOVER_S:
				phase = Ph.IDLE
				t = 0.0
				_reset_pose()

var _recover_from := 0.0
var _throw_from := -1.6

static func _pickup_theta(u: float) -> float:
	# reach down to the ground (0..0.35), close the hand (0.35..0.55), bring it up cocked (0.55..1)
	if u < 0.35:
		return lerpf(0.0, 1.5, _ease(u / 0.35))
	if u < 0.55:
		return 1.5
	return lerpf(1.5, -1.15, _ease((u - 0.55) / 0.45))

func _throw_theta(tt: float) -> float:
	# wind up (0..0.18) to far back, whip (0.18..0.30) through the release, follow through (0.30..0.5) down and forward
	if tt < 0.18:
		return lerpf(_throw_from, -2.4, _ease(tt / 0.18))
	if tt < RELEASE_AT:
		return lerpf(-2.4, -0.35, pow((tt - 0.18) / (RELEASE_AT - 0.18), 1.6))
	return lerpf(-0.35, 1.2, _ease((tt - RELEASE_AT) / (THROW_S - RELEASE_AT)))

## Body coil: turns away from the aim while the arm winds up (0.18 s), whips round past the aim with the arm, holds through the follow-through.
func _throw_twist(tt: float) -> float:
	if tt < 0.18:
		return lerpf(0.6, -0.55, _ease(tt / 0.18))
	if tt < RELEASE_AT:
		return lerpf(-0.55, 1.0, pow((tt - 0.18) / (RELEASE_AT - 0.18), 1.4))
	return 1.0

func _rel_yaw() -> float:
	var h := heading_xz()
	return wrapf(atan2(h.x, h.y) - _player_host().rotation.y, -PI, PI)

## The body turn: a share of the angle to the aim, at least 0.6 rad so the coil reads when the aim is straight ahead.
func _apply_twist() -> void:
	var rel := clampf(_rel_yaw(), -1.2, 1.2)
	var dir := 1.0 if rel >= 0.0 else -1.0
	_twist = dir * maxf(absf(rel) * 0.7, 0.6) * _twist_w
	var host = _player_host()
	if host != null and host.body != null and "body_root" in host.body and host.body.body_root != null:
		host.body.body_root.rotation.y = _twist

## The shoulder takes what the body turn leaves of the angle to the aim.
func _shoulder_psi() -> float:
	return clampf(_rel_yaw() - _twist, -1.4, 1.4) * 0.9

static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

func _reset_pose() -> void:
	_arm_theta = 0.0
	_arm_psi = 0.0
	_twist_w = 0.0
	var host = _player_host()
	if host != null and host.body != null and "body_root" in host.body and host.body.body_root != null:
		host.body.body_root.rotation.y = 0.0
	if _arm_node != null and is_instance_valid(_arm_node) and _arm_driven:
		_arm_node.rotation = Vector3.ZERO
	_arm_driven = false

# ---------------------------------------------------------------- aim

func aim_point():
	if aim_override != null:
		return aim_override
	var cam: Camera3D = island.camera
	if cam == null:
		return null
	return Pointer.ground_hit(cam, get_viewport().get_mouse_position(), Callable(Game, "ground"))

func heading_xz() -> Vector2:
	var ap = aim_point()
	var host = _player_host()
	var from := Vector2(host.position.x, host.position.z)
	var d := Vector2(host.basis.z.x, host.basis.z.z)
	if ap != null:
		var q := Vector2((ap as Vector3).x, (ap as Vector3).z) - from
		if q.length() > 0.2:
			d = q
	return d.normalized()

func range_for_charge(c: float) -> float:
	return lerpf(RANGE_MIN_M, RANGE_MAX_M, clampf(c, 0.0, 1.0))

func _update_ring() -> void:
	var show := phase == Ph.HOLD and _arm_node != null
	_ring.visible = show
	_dots.visible = show
	if not show:
		_arc_key = null
		arc = {}
		return
	var h := heading_xz()
	var rng_m := range_for_charge(charge)
	var o := release_hand()
	var key := [snappedf(rng_m, 0.05), snappedf(h.x, 0.002), snappedf(h.y, 0.002), snappedf(o.x, 0.02), snappedf(o.y, 0.02), snappedf(o.z, 0.02)]
	if key != _arc_key and Time.get_ticks_msec() - _arc_ms >= 60:
		_arc_key = key
		_arc_ms = Time.get_ticks_msec()
		arc = predict_arc(o, h, rng_m)
		_set_dots(arc.pts)
	if arc.is_empty():
		return
	_ring.global_position = (arc.end as Vector3) + Vector3(0, 0.1 - _stone_radius_m(), 0)
	var s := 0.6 + 1.2 * charge
	_ring.scale = Vector3(s, 0.05, s)

func _set_dots(pts: PackedVector3Array) -> void:
	var mm: MultiMesh = _dots.multimesh
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))

func _draw_hud() -> void:
	if message != "":
		var f := ThemeDB.fallback_font
		_hud.draw_string(f, Vector2(0, _hud.size.y * 0.8), message, HORIZONTAL_ALIGNMENT_CENTER, _hud.size.x, 18, Color(1, 1, 1, 0.95))
	if phase == Ph.HOLD or phase == Ph.PICKUP:
		var m: Vector2 = get_viewport().get_mouse_position()
		var c := charge if phase == Ph.HOLD else 0.0
		_hud.draw_arc(m, 30.0, 0.0, TAU, 48, Color(0, 0, 0, 0.45), 7.0, true)
		if c > 0.0:
			_hud.draw_arc(m, 30.0, -PI * 0.5, -PI * 0.5 + TAU * c, 48, Color(1.0, 0.85, 0.35, 0.95), 5.0, true)
		if phase == Ph.HOLD:
			_hud.draw_string(ThemeDB.fallback_font, m + Vector2(-26, 52), "%d m" % int(range_for_charge(charge)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.95))

# ---------------------------------------------------------------- the stone

func _stone_radius_m() -> float:
	return float(Math.radius_mm(ROCK_G)) / 1000.0

func _make_held() -> void:
	_drop_held()
	_held = MeshInstance3D.new()
	var sm := SphereMesh.new()
	var r := _stone_radius_m()
	sm.radius = r
	sm.height = 2.0 * r
	sm.radial_segments = 12
	sm.rings = 6
	_held.mesh = sm
	_held.material_override = _stone_mat
	_held.visible = false
	_arm_node.add_child(_held)
	_held.position = _hand_local

func _drop_held() -> void:
	if _held != null and is_instance_valid(_held):
		_held.queue_free()
	_held = null

func _begin_throw() -> void:
	phase = Ph.THROW
	t = 0.0
	_released = false
	_throw_from = _arm_theta

## The hand where the stone will leave it: the arm and body at the RELEASE_AT pose of the throw for the current aim. Both the throw and
## the predicted arc use it, so they start from the same point. The live pose is put back afterwards.
func release_hand() -> Vector3:
	var node := _arm_node
	var host = _player_host()
	var broot = host.body.body_root if (host.body != null and "body_root" in host.body) else null
	var rot0: Vector3 = node.rotation
	var br0 := 0.0
	if broot != null:
		br0 = broot.rotation.y
	var tw0 := _twist
	var w0 := _twist_w
	_twist_w = _throw_twist(RELEASE_AT)
	_apply_twist()
	node.rotation = Vector3(_throw_theta(RELEASE_AT), _shoulder_psi(), 0.0)
	var p := hand_world()
	node.rotation = rot0
	if broot != null:
		broot.rotation.y = br0
	_twist = tw0
	_twist_w = w0
	return p

## Launch numbers for a throw from `o` along `h` at charge range `rng_m`: {v, v_need, v_cap, rel_h, hx, hz, tip_state, lift_pm}.
func launch_params(o: Vector3, h: Vector2, rng_m: float) -> Dictionary:
	var rel_h := maxf(0.3, o.y - Game.ground(o.x, o.z))
	var calc := Math.calc(body_inputs(rel_h))
	var vk := Vector2i(int(rng_m * 1000.0), int(rel_h * 1000.0))
	if not _vneed_cache.has(vk):
		if _vneed_cache.size() > 512:
			_vneed_cache.clear()
		_vneed_cache[vk] = Math.speed_for_range(vk.x, ELEV_DEG, vk.y, ROCK_G)
	var v_need: int = _vneed_cache[vk]
	var v := v_need                  # the charge picks the range (20-45 m); the body's own limit is only reported, see ARM_CAP
	if ARM_CAP and int(calc.can_lift) == 1 and int(calc.v) > 0:
		v = mini(v_need, int(calc.v))
	return {"v": v, "v_need": v_need, "v_cap": int(calc.v), "rel_h": rel_h, "tip_state": int(calc.tip_state), "lift_pm": int(calc.lift_pm),
		"hx": clampi(roundi(h.x * 32768.0), -32768, 32768), "hz": clampi(roundi(h.y * 32768.0), -32768, 32768)}

func _launch() -> void:
	var o := release_hand()
	var h := heading_xz()
	var rng_m := range_for_charge(charge)
	var lp := launch_params(o, h, rng_m)
	var v: int = lp.v
	spawn_stone(o, v, lp.hx, lp.hz)
	last_throw = {"rel_h": lp.rel_h, "v": v, "v_need": lp.v_need, "v_cap": lp.v_cap, "range_m": rng_m, "release": o, "heading": h, "tip_state": lp.tip_state, "lift_pm": lp.lift_pm, "capped": v < lp.v_need}
	if v < int(lp.v_need):
		say("arm limit: %.1f m/s (wanted %.1f)" % [v / 1000.0, int(lp.v_need) / 1000.0])
	_drop_held()

## The predicted flight of the throw the player would make now (A152): the same integer sub-steps and the same terrain and trunk hits as the
## real stone (_substep), run on a copy. Returns {pts (every ARC_EVERY-th sub-step, then the end), end, hit, steps}.
func predict_arc(o: Vector3, h: Vector2, rng_m: float) -> Dictionary:
	var lp := launch_params(o, h, rng_m)
	var st := {"node": null, "body": Math.start(roundi(o.x * 1000.0), roundi(o.y * 1000.0), roundi(o.z * 1000.0), lp.v, ELEV_DEG, lp.hx, lp.hz),
		"k": Math.drag_k(ROCK_G), "r": _stone_radius_m(), "state": "flight", "n": 0, "prev": o, "rock_g": ROCK_G, "hit": ""}
	var pts := PackedVector3Array([o])
	while st.state == "flight" and int(st.n) < Math.MAX_STEPS:
		_substep(st, false)
		if st.state == "flight":
			if st.hit != "":
				st.state = "rest"        # a trunk stops the arc where it touches
			elif int(st.n) % ARC_EVERY == 0:
				pts.append(_pos_of(st.body))
	var e := _pos_of(st.body)
	pts.append(e)
	return {"pts": pts, "end": e, "hit": st.hit if st.hit != "" else "none", "steps": int(st.n), "v": lp.v}

## Starts a stone flying from world point `at` (metres) with launch speed `v` mm/s, `elev` degrees (40 by default), heading Q15 (hx, hz).
func spawn_stone(at: Vector3, v: int, hx: int, hz: int, elev := ELEV_DEG) -> Dictionary:
	var node := MeshInstance3D.new()
	var sm := SphereMesh.new()
	var r := _stone_radius_m()
	sm.radius = r
	sm.height = 2.0 * r
	sm.radial_segments = 12
	sm.rings = 6
	node.mesh = sm
	node.material_override = _stone_mat
	island.add_child(node)
	node.global_position = at
	var body := Math.start(roundi(at.x * 1000.0), roundi(at.y * 1000.0), roundi(at.z * 1000.0), v, elev, hx, hz)
	var st := {"node": node, "body": body, "k": Math.drag_k(ROCK_G), "r": r, "state": "flight", "n": 0, "prev": at, "rock_g": ROCK_G, "hit": ""}
	stones.append(st)
	thrown_total += 1
	_cap_stones()
	return st

func _cap_stones() -> void:
	while stones.size() > MAX_STONES:
		var old: Dictionary = stones.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()

func clear_stones() -> void:
	for st in stones:
		if is_instance_valid(st.node):
			st.node.queue_free()
	stones.clear()

func rested_count() -> int:
	var n := 0
	for st in stones:
		if st.state == "rest":
			n += 1
	return n

func _pos_of(b: Dictionary) -> Vector3:
	return Vector3((float(b.x) + float(b.fx) / 64.0) * 0.001, (float(b.y) + float(b.fy) / 64.0) * 0.001, (float(b.z) + float(b.fz) / 64.0) * 0.001)

func _fly_stones(dt: float) -> void:
	_acc += dt
	var n := mini(int(_acc / SUBSTEP), 160)
	_acc -= float(int(_acc / SUBSTEP)) * SUBSTEP
	if n <= 0:
		return
	for st in stones:
		if st.state != "flight":
			continue
		for i in n:
			if st.state != "flight":
				break
			_substep(st)
		if is_instance_valid(st.node) and st.state == "flight":
			st.node.global_position = _pos_of(st.body)

func _substep(st: Dictionary, fx := true) -> void:
	var b: Dictionary = st.body
	var prev := _pos_of(b)
	st.n += 1
	Math.step(b, int(st.k))
	var p := _pos_of(b)
	var r: float = st.r
	# trunks: a vertical cylinder from the ground to its height
	var tr := _trunk_hit(p, r)
	if not tr.is_empty():
		var out := Vector2(p.x - tr.x, p.z - tr.z)
		if out.length() < 0.001:
			out = Vector2(prev.x - tr.x, prev.z - tr.z)
		out = out.normalized() * (float(tr.r) + r + 0.002)
		p.x = tr.x + out.x
		p.z = tr.z + out.y
		b.x = roundi(p.x * 1000.0)
		b.z = roundi(p.z * 1000.0)
		b.fx = 0
		b.fz = 0
		b.vx = 0                      # it drops: the trunk stops the stone, gravity and drag go on
		b.vz = 0
		if int(b.vy) > 0:
			b.vy = 0
		st.hit = "trunk"
		if fx:
			_puff(p, 0.4)
	var g := Game.ground(p.x, p.z)
	if p.y - r <= g and int(b.vy) <= 0:
		var gp := Game.ground(prev.x, prev.z)
		var d0 := prev.y - r - gp
		var d1 := p.y - r - g
		var f := clampf(d0 / (d0 - d1), 0.0, 1.0) if d0 > d1 else 1.0
		var q := prev.lerp(p, f)
		q.y = Game.ground(q.x, q.z) + r
		st.state = "rest"
		st.hit = st.hit if st.hit != "" else "ground"
		if fx and is_instance_valid(st.node):
			st.node.global_position = q
		st.body.x = roundi(q.x * 1000.0)
		st.body.y = roundi(q.y * 1000.0)
		st.body.z = roundi(q.z * 1000.0)
		if fx:
			_puff(q, clampf(float(Math.speed_mms(b)) / 25000.0, 0.2, 1.0))
			impacts.append(q)

var impacts: Array = []

func _build_grid() -> void:
	_grid.clear()
	_grid_built = true
	var d = Game.data
	if d == null:
		return
	var tk = d.get("trunks")
	if tk == null:
		return
	var stride := 5
	for i in int(tk.size() / stride):
		var e := {"x": float(tk[i * stride]), "z": float(tk[i * stride + 1]), "r": float(tk[i * stride + 2]), "h": float(tk[i * stride + 3])}
		var key := Vector2i(floori(e.x / CELL), floori(e.z / CELL))
		if not _grid.has(key):
			_grid[key] = []
		_grid[key].append(e)

func _trunk_hit(p: Vector3, r: float) -> Dictionary:
	if not _grid_built:
		_build_grid()
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var lst = _grid.get(Vector2i(c.x + dx, c.y + dz))
			if lst == null:
				continue
			for e in lst:
				var dd := Vector2(p.x - e.x, p.z - e.z).length()
				if dd < float(e.r) + r:
					var top := Game.ground(e.x, e.z) + float(e.h)
					if p.y - r < top and p.y + r > Game.ground(e.x, e.z):
						return e
	return {}

func _puff(pos: Vector3, strength: float) -> void:
	var pp := CPUParticles3D.new()
	pp.amount = 12
	pp.lifetime = 0.6
	pp.one_shot = true
	pp.explosiveness = 0.95
	pp.direction = Vector3.UP
	pp.spread = 60.0
	pp.initial_velocity_min = 0.5 + 0.8 * strength
	pp.initial_velocity_max = 1.2 + 1.6 * strength
	pp.gravity = Vector3(0, -2.5, 0)
	pp.scale_amount_min = 0.6
	pp.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	pp.mesh = q
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 1.0])
	gr.colors = PackedColorArray([Color(0.62, 0.55, 0.42, 0.6), Color(0.62, 0.55, 0.42, 0.0)])
	pp.color_ramp = gr
	island.add_child(pp)
	pp.global_position = pos + Vector3(0, 0.04, 0)
	pp.emitting = true
	get_tree().create_timer(1.2).timeout.connect(pp.queue_free)
