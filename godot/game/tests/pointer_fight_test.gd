extends RefCounted
# A232 pointer fight (pointer-3 / T3): simulated mouse events give the right orders, with pointer mode off today's behaviour is unchanged, the dash is
# interpolated, the arena setup is one Espinodo, and the defeat line exists in both languages. No scene: the island's button handler runs on a bare node.

const PointerFight := preload("res://game/player/pointer_fight.gd")
const Island := preload("res://game/island/island.gd")
const ChaseCamera := preload("res://game/player/chase_camera.gd")
const PlayerInput := preload("res://game/player/player_input.gd")
const Gesture := preload("res://game/player/pointer_gesture.gd")
const StageWorld := preload("res://game/stage/stage_world.gd")
const StageSetup := preload("res://game/stage/stage_setup.gd")
const Strings := preload("res://ui/strings.gd")
const StageUI := preload("res://game/stage/stage_ui.gd")
const Pointer := preload("res://game/player/pointer.gd")

# The slice of stage_ui.gd the island's button handler touches.
class FakeUI extends RefCounted:
	var pf := PointerFight.new()
	var locked_id := -1
	var sent: Array = []
	var fight := false
	var target := 0
	var foe_at := {}            # screen x -> foe id (the pick)
	func verb_is_armed() -> bool:
		return false
	func cancel_verb() -> void:
		pass
	func lock_next() -> bool:
		return false
	func in_fight() -> bool:
		return fight
	func setup(on: bool) -> void:
		pf.enabled = on
		pf.in_fight = in_fight
		pf.pick_foe = func(m: Vector2) -> int: return int(foe_at.get(int(m.x), -1))
		pf.ground_at = func(m: Vector2) -> Variant: return Vector2(m.x * 0.1, m.y * 0.1)     # a pure map: pixel -> metres
		pf.player_xz = func() -> Vector2: return Vector2.ZERO
		pf.kept_target = func() -> int: return target
		pf.send = func(orders: Array, label: String) -> void: sent.append({"orders": orders, "label": label})

func btn(index: int, pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = pos
	return e

func motion(pos: Vector2, rel: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.relative = rel
	return e

func island_with(ui: FakeUI) -> Node3D:
	var isl = Island.new()
	isl.stage_ui = ui
	isl.chase = ChaseCamera.new(1.0, 0.0, func(_x: float, _z: float) -> float: return 0.0)
	isl.player_input = PlayerInput.new()
	return isl

func hold(isl, secs: float) -> void:
	var left := secs
	while left > 1e-9:
		var d := minf(left, 1.0 / 60.0)
		isl.stage_ui.pf.tick(d)
		isl.gesture.tick(d)
		left -= d

func run(t) -> void:
	# --- the level table
	t.eq(PointerFight.level_of(0.0), 0, "tap: level 0")
	t.eq(PointerFight.level_of(0.14), 0, "just under 0.15 s: still a tap")
	t.eq(PointerFight.level_of(0.15), 1, "0.15 s: level 1")
	t.eq(PointerFight.level_of(0.3), 2, "0.3 s: level 2")
	t.eq(PointerFight.level_of(0.45), 4, "0.45 s: level 4")
	t.eq(PointerFight.level_of(0.6), 6, "0.6 s: level 6")
	t.eq(PointerFight.level_of(3.0), 6, "capped at 6")
	var prev_lvl := 0
	var mono := true
	for i in 100:
		var l := PointerFight.level_of(i * 0.01)
		mono = mono and l >= prev_lvl and l - prev_lvl <= 1
		prev_lvl = l
	t.check(mono, "the level never falls and rises by one at a time")
	t.check(absf(PointerFight.dash_length(0) - 5.0) < 1e-6 and absf(PointerFight.dash_length(6) - 8.0) < 1e-6, "dash line 5 m at level 0, 8 m at level 6")

	# --- pointer ON, in a fight
	var ui := FakeUI.new()
	ui.setup(true)
	ui.fight = true
	ui.target = 5
	ui.foe_at = {400: 7, 410: 5}
	var isl = island_with(ui)
	# click on a hostile (a different foe): LOCK then ATTACK with the repeat bit, level 0
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	t.check(not isl.gesture.down, "a left press on a foe does not start the island's own gesture")
	hold(isl, 0.05)
	isl._on_button(btn(MOUSE_BUTTON_LEFT, false, Vector2(400, 300)))
	t.eq(ui.sent.size(), 1, "one click, one order list")
	var o: Array = ui.sent[0].orders if ui.sent.size() > 0 else []
	t.eq(o.size(), 2, "click on a hostile: LOCK + ATTACK")
	if o.size() == 2:
		t.eq([o[0].verb, o[0].target], [24, 7], "LOCK (verb 24) on the foe")
		t.eq([o[1].verb, o[1].target, o[1].move, o[1].dir], [5, 7, 0, 8], "ATTACK bite, repeat bit (8), heavy level 0")
	# the foe already kept: no LOCK
	ui.sent.clear()
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(410, 300)))
	isl._on_button(btn(MOUSE_BUTTON_LEFT, false, Vector2(410, 300)))
	t.eq(ui.sent.size(), 2, "the foe already on: the press sends the charging order, the release the bite")
	t.eq(ui.sent[1].orders.size() if ui.sent.size() > 1 else -1, 1, "the foe already on: the release is ATTACK alone (no LOCK)")
	t.eq(ui.sent[0].orders[0].dir if ui.sent.size() > 0 else -1, 8 | 16, "the press over the kept target is bite with repeat + charging (dir 24)")
	# hold 0.6 s: heavy level 6
	ui.sent.clear()
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	hold(isl, 0.6)
	isl._on_button(btn(MOUSE_BUTTON_LEFT, false, Vector2(400, 300)))
	o = ui.sent[0].orders if ui.sent.size() > 0 else []
	t.eq(o[o.size() - 1].dir if o.size() > 0 else -1, 8 | 6, "hold 0.6 s on a foe: heavy level 6 with the repeat bit")
	# a hold of 0.3 s is level 2
	ui.sent.clear()
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	hold(isl, 0.3)
	isl._on_button(btn(MOUSE_BUTTON_LEFT, false, Vector2(400, 300)))
	o = ui.sent[0].orders if ui.sent.size() > 0 else []
	t.eq(o[o.size() - 1].dir if o.size() > 0 else -1, 8 | 2, "hold 0.3 s: level 2")
	# click on a non-hostile (the pick finds nothing): no attack, the island's own click (select / card) runs
	ui.sent.clear()
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(200, 300)))
	t.check(isl.gesture.down and ui.sent.is_empty() and not ui.pf.left_pending(), "a press on a non-hostile is the island's own gesture: selection, no attack")
	t.eq(isl.gesture.release(), "click", "and it ends as the island's click (select / card; on the ground it is GO, also in a fight)")

	# right tap in a fight: DASH toward the ground point, level 0; nothing turns the camera
	ui.sent.clear()
	var yaw0: float = isl.chase.yaw
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, true, Vector2(100, 0)))
	t.eq(isl._orbit_btn, 0, "right press in a fight: no camera orbit")
	hold(isl, 0.05)
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, false, Vector2(100, 0)))
	o = ui.sent[0].orders if ui.sent.size() > 0 else []
	t.eq(o.size(), 1, "right tap: one order")
	if o.size() == 1:
		t.eq([o[0].verb, o[0].hx, o[0].hz, o[0].dir], [25, 32767, 0, 0], "right tap: DASH, heading +x toward the ground point, level 0")
	# right hold 0.6 s: level 6, heading diagonal
	ui.sent.clear()
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, true, Vector2(100, 100)))
	hold(isl, 0.6)
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, false, Vector2(100, 100)))
	o = ui.sent[0].orders if ui.sent.size() > 0 else []
	if o.size() == 1:
		t.eq([o[0].verb, o[0].hx, o[0].hz, o[0].dir], [25, 32767, 32767, 6], "right hold 0.6 s: level 6")
	else:
		t.check(false, "right hold sent one order")
	# right drag in a fight does not orbit
	ui.sent.clear()
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, true, Vector2(100, 100)))
	isl._on_motion(motion(Vector2(160, 100), Vector2(60, 0)))
	isl._on_motion(motion(Vector2(200, 130), Vector2(40, 30)))
	t.check(absf(isl.chase.yaw - yaw0) < 1e-9 and not isl.chase.orbit_active, "right drag in a fight does not turn the camera")
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, false, Vector2(200, 130)))
	# middle drag orbits, in a fight too
	isl._on_button(btn(MOUSE_BUTTON_MIDDLE, true, Vector2(100, 100)))
	isl._on_motion(motion(Vector2(160, 100), Vector2(60, 0)))
	t.check(absf(isl.chase.yaw - yaw0) > 1e-4 and isl.chase.orbit_active, "middle drag orbits the camera in a fight")
	isl._on_button(btn(MOUSE_BUTTON_MIDDLE, false, Vector2(160, 100)))

	# right button OUTSIDE a fight (pointer on): still the camera
	ui.fight = false
	ui.sent.clear()
	yaw0 = isl.chase.yaw
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, true, Vector2(100, 100)))
	isl._on_motion(motion(Vector2(160, 100), Vector2(60, 0)))
	t.check(isl._orbit_btn == 1 and absf(isl.chase.yaw - yaw0) > 1e-4, "outside a fight a right drag is still a camera turn")
	isl._on_button(btn(MOUSE_BUTTON_RIGHT, false, Vector2(160, 100)))
	t.check(ui.sent.is_empty(), "outside a fight the right button sends no dash")
	# a click on a hostile outside a fight: ATTACK alone (no LOCK to send)
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	isl._on_button(btn(MOUSE_BUTTON_LEFT, false, Vector2(400, 300)))
	o = ui.sent[0].orders if ui.sent.size() > 0 else []
	t.eq(o.size(), 1, "outside a fight a click on a hostile is one ATTACK (the approach starts the fight)")
	isl.free()

	# --- pointer OFF: today's behaviour for the same events
	var off := FakeUI.new()
	off.setup(false)
	off.fight = true
	off.foe_at = {400: 7}
	var isl2 = island_with(off)
	isl2._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	t.check(isl2.gesture.down and not off.pf.left_pending(), "pointer off: a left press on a foe is the island's own gesture")
	isl2.gesture.release()
	var y2: float = isl2.chase.yaw
	isl2._on_button(btn(MOUSE_BUTTON_RIGHT, true, Vector2(100, 100)))
	isl2._on_motion(motion(Vector2(160, 100), Vector2(60, 0)))
	t.check(isl2._orbit_btn == 1 and absf(isl2.chase.yaw - y2) > 1e-4, "pointer off: right drag in a fight orbits as today")
	isl2._on_button(btn(MOUSE_BUTTON_RIGHT, false, Vector2(160, 100)))
	t.check(off.sent.is_empty(), "pointer off: no pointer order at all")
	isl2.free()
	var none = PointerFight.new()
	t.check(not none.left_press(Vector2(1, 1)) and not none.right_press(Vector2(1, 1)), "a disabled PointerFight consumes nothing")

	# --- the dash is interpolated (no teleport): 2.5 m and 2.67 m per tick are straight lines through the tick, not a jump
	var sw := StageWorld.new()
	var setup: Dictionary = CporeWorld.default_setup(7)
	setup.terrain = 1
	setup.flat_height = 0.0
	setup.wild = []
	setup.obstacles = []
	t.eq(sw.reset(setup), 0, "interp world resets")
	sw.ground_fn = func(_x: float, _z: float) -> float: return 0.0
	sw.step_once()
	for step in [2.5, 2.67]:
		for k in 3:
			var ent: Dictionary = (sw.cur.entities[0] as Dictionary).duplicate()
			ent.x = float(k) * step
			ent.z = 0.0
			ent.fx = 1.0
			ent.fz = 0.0
			var st: Dictionary = (sw.cur as Dictionary).duplicate()
			var es: Array = (st.entities as Array).duplicate()
			es[0] = ent
			st.entities = es
			if k == 0:
				sw.pprev = st
			elif k == 1:
				sw.prev = st
			else:
				sw.cur = st
		var xs: Array = []
		for i in 11:
			xs.append(sw.sample(0, i / 10.0).pos.x)
		var smooth := true
		for i in 10:
			var dx: float = xs[i + 1] - xs[i]
			smooth = smooth and dx > 0.0 and dx < step * 0.5
		t.check(smooth and absf(xs[0] - step) < 1e-4 and absf(xs[10] - 2.0 * step) < 1e-4, "a %.2f m dash tick is interpolated in 10 even-ish steps, not a jump" % step)
	sw.free()

	# --- the arena setup: one Espinodo, pointer flag on; the plain flag only sets pointer
	var plain := {"nest": Vector2.ZERO, "wild": [1, 2], "nests": [1], "family": [1], "multi": 1}
	StageSetup.apply_pointer(plain, null, false)
	t.check(int(plain.pointer) == 1 and plain.wild.size() == 2 and plain.has("nests"), "--pointer only sets setup.pointer = 1")

	# --- the defeat line, both languages
	var row: Array = Strings.TABLE.get("pointer_defeat", [])
	t.check(row.size() == 2 and str(row[0]).contains("You need to get stronger: befriend allies or grow before this fight.") and str(row[1]) != "", "the defeat line has an English and a Spanish string")


	_dash_in_the_core(t)
	_click_picking(t)
	_heavy_hold(t)
	_arena_foes(t)

# --- helpers for the real C world (flat ground, pointer flag on, a foe with a lot of HP east of the player)
func _world(foes: int = 1, hp: float = 100000.0) -> StageWorld:
	var sw := StageWorld.new()
	var setup: Dictionary = CporeWorld.default_setup(7)
	setup.terrain = 1
	setup.flat_height = 0.0
	setup.pointer = 1
	setup.obstacles = []
	setup.wild = []
	var species: Array = CporeWorld.species()
	for k in foes:
		var prof: Dictionary = species[2].profile.duplicate(true)
		prof.hp = hp
		setup.wild.append({"x": 5.0 + 1.6 * k, "z": 1.4 * k, "home_x": 5.0, "home_z": 0.0, "species": 2, "bot": -1, "profile": prof})
	sw.reset(setup)
	sw.ground_fn = func(_x: float, _z: float) -> float: return 0.0
	return sw

func _fighter(sw: StageWorld) -> Dictionary:
	for f in sw.cur.combat.fighters:
		if int(f.world_id) == 0:
			return f
	return {}

func _engage(sw: StageWorld) -> bool:
	sw.step_once()
	var first := true
	for i in 120:
		if int(sw.cur.active) >= 0:
			return true
		sw.queue_order({"verb": 5, "target": 1, "move": 0, "dir": 0} if first else {"verb": 0})
		first = false
		sw.step_once()
	return int(sw.cur.active) >= 0

func _dash_in_the_core(t) -> void:
	var sw := _world()
	t.check(_engage(sw), "dash world: the fight starts")
	for i in 3:
		sw.step_once()
	var f := _fighter(sw)
	t.eq(int(f.get("charges", -1)), 2, "a fight starts with 2 dash charges")
	# right tap -> verb 25 through pointer_fight.gd's own encoding: heading +z (the player is not locked in a corner), level 0
	var pf := PointerFight.new()
	pf.enabled = true
	pf.in_fight = func() -> bool: return int(sw.cur.active) >= 0
	pf.ground_at = func(m: Vector2) -> Variant: return Vector2(m.x * 0.01, m.y * 0.01)
	pf.player_xz = func() -> Vector2: return Vector2(float(sw.cur.entities[0].x), float(sw.cur.entities[0].z))
	var got: Array = []
	pf.send = func(orders: Array, _l: String) -> void: got.append_array(orders)
	var p0 := Vector2(float(sw.cur.entities[0].x), float(sw.cur.entities[0].z))
	pf.right_press(Vector2((p0.x - 20.0) * 100.0, p0.y * 100.0))
	pf.tick(0.05)
	pf.right_release(Vector2((p0.x - 20.0) * 100.0, p0.y * 100.0))      # a cursor 20 m west of the player: the dash goes away from the foe
	t.eq(got.size(), 1, "right tap: one dash order")
	sw.queue_order(got[0])
	sw.step_once()
	t.eq(int(_fighter(sw).charges), 1, "the dash spends a charge at once")
	var seen_dashing := 0
	var from_to_ok := true
	for i in 3:
		var fd := _fighter(sw)
		if bool(fd.get("dashing", false)):
			seen_dashing += 1
			from_to_ok = from_to_ok and float(fd.dash_to_x) < float(fd.dash_from_x) and absf(float(fd.dash_to_z) - float(fd.dash_from_z)) < 1e-3
		if i < 2:
			sw.step_once()
	t.check(seen_dashing >= 1 and from_to_ok, "the bridge reports dashing with dash_from / dash_to along -x")
	for i in 3:
		sw.step_once()
	var p1 := Vector2(float(sw.cur.entities[0].x), float(sw.cur.entities[0].z))
	var moved := p0.distance_to(p1)
	t.check(absf(moved - 5.0) < 0.6, "a level 0 dash moves the player about 5 m (moved %.2f)" % moved)
	# the second dash, then a third with no charge: refused, and the refusal is quiet
	var ui := StageUI.new()
	ui.pf.enabled = true
	sw.queue_order({"verb": 25, "hx": 32767, "hz": 0, "dir": 0})
	sw.step_once()
	ui._dash_tick = int(sw.cur.tick)
	t.eq(int(_fighter(sw).charges), 0, "a second dash empties the pips")
	for i in 4:
		sw.step_once()
	sw.queue_order({"verb": 25, "hx": 0, "hz": 32767, "dir": 0})
	ui._dash_tick = int(sw.cur.tick) + 1
	sw.step_once()
	var rej := 0
	var quiet := true
	for ev in sw.cur.get("route_events", []):
		if ev.type == "blocked":
			rej += 1
			quiet = quiet and ui.dash_refusal(str(ev.reason), int(sw.cur.tick))
	t.check(rej == 1 and quiet, "a third dash with no charge is refused (%d refusals) and none would show a Blocked toast" % rej)
	t.check(StageUI.new().dash_refusal("on_cooldown", 10) == false, "an on_cooldown refusal far from a dash is not hidden")
	# the pips refill from the real charges / refill: one charge back 16 ticks after the first spend
	var refill_seen := false
	var t_first := -1
	for i in 40:
		sw.step_once()
		var fr := _fighter(sw)
		if int(fr.refill) > 0 and int(fr.refill) <= 16:
			refill_seen = true
		if int(fr.charges) >= 1 and t_first < 0:
			t_first = i
	t.check(refill_seen and int(_fighter(sw).charges) == 2, "the pips refill from refill (<= 16 ticks) back to 2 charges")
	sw.free()

	# a dash through the foe damages it once
	var s2 := _world(1, 1000.0)
	t.check(_engage(s2), "second world: the fight starts")
	for i in 3:
		s2.step_once()
	var fx := float(s2.cur.entities[1].x)
	var py := float(s2.cur.entities[0].x)
	var hp0 := float(s2.cur.entities[1].hp)
	var dz := float(s2.cur.entities[1].z) - float(s2.cur.entities[0].z)
	var dx := fx - py
	s2.queue_order({"verb": 25, "hx": int(dx / maxf(absf(dx), absf(dz)) * 32767.0), "hz": int(dz / maxf(absf(dx), absf(dz)) * 32767.0), "dir": 6})
	var hits := 0
	for i in 8:
		s2.step_once()
		for ev in s2.cur.combat.events:
			if int(ev.get("type", 0)) == 1 and int(ev.get("a", -1)) == 0:
				hits += 1
	var hp1 := float(s2.cur.entities[1].hp)
	t.check(absf((hp0 - hp1) - 18.0) < 2.0, "a level 6 dash through the foe hurts it once, 18 damage (hp %.1f -> %.1f; player %.1f, foe %.1f)" % [hp0, hp1, py, fx])
	s2.free()
	ui.free()

# a ground click 1 m beside a foe is a move; a click on its body is an attack (the ray pick with the margin)
func _click_picking(t) -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 8, 12)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0), Vector3.UP)
	var ents: Array = [{"id": 0, "x": 20.0, "z": 20.0, "dead": false}, {"id": 1, "x": 0.0, "z": 0.0, "dead": false, "radius_cm": 60}]
	var ground := func(_x: float, _z: float) -> float: return 0.0
	var aim := func(w: Vector3) -> Dictionary:
		# a camera ray from `cam` through the world point `w` (no viewport needed: the ray is built by hand)
		var d: Vector3 = (w - cam.position).normalized()
		return Pointer.pick_entity(cam.position, d, ents, ground, StageUI.POINTER_PICK_MARGIN)
	var body: Dictionary = aim.call(Vector3(0.1, 0.4, 0.0))
	t.eq(int(body.get("id", -1)), 1, "a ray through the foe's body picks it")
	var beside: Dictionary = aim.call(Vector3(1.0, 0.0, 0.0))
	t.check(beside.is_empty(), "a ground point 1 m beside the foe picks nothing: the click is a move")
	var near: Dictionary = aim.call(Vector3(0.7, 0.2, 0.0))
	t.eq(int(near.get("id", -1)), 1, "just inside the body plus margin still picks the foe")
	cam.free()

# the heavy hold sends nothing before the release; the bite goes out once, at the release
func _heavy_hold(t) -> void:
	var ui := FakeUI.new()
	ui.setup(true)
	ui.fight = true
	ui.target = 5
	ui.foe_at = {400: 5}
	var isl = island_with(ui)
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	t.eq(ui.sent.size(), 1, "the press over the kept target sends the charging order at once")
	t.eq(int(ui.sent[0].orders[0].dir) if ui.sent.size() > 0 else -1, 8 | 16, "dir = repeat | charging (24)")
	hold(isl, 0.6)
	t.eq(ui.sent.size(), 1, "holding sends nothing more")
	isl._on_button(btn(MOUSE_BUTTON_LEFT, false, Vector2(400, 300)))
	t.eq(ui.sent.size(), 2, "the release sends the bite once")
	if ui.sent.size() == 2:
		t.eq(int(ui.sent[1].orders[0].dir), 8 | 6, "with the repeat bit and heavy level 6 (the charging bit is gone)")
		t.eq(ui.sent[1].orders.size(), 1, "and no LOCK")
	# a press on a foe that is not the kept one: nothing until the release (LOCK + bite as before)
	ui.sent.clear()
	ui.foe_at = {400: 5, 420: 9}
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(420, 300)))
	t.check(ui.sent.is_empty(), "a press on another foe sends nothing before the release")
	ui.pf.cancel()
	t.check(ui.sent.is_empty(), "and cancelling it sends nothing (no charge to release)")
	# a cancel while a charge is held releases it as a plain repeating bite
	isl._on_button(btn(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	ui.sent.clear()
	ui.pf.cancel()
	t.eq(int(ui.sent[0].orders[0].dir) if ui.sent.size() > 0 else -1, 8, "cancel during a charge releases it: bite with the repeat bit, no charging")
	isl.free()
	_heavy_hold_core(t)

# the real core: while charging no bite lands, the release lands one heavy bite, the flag clears
func _heavy_hold_core(t) -> void:
	var sw := _world(1, 100000.0)
	t.check(_engage(sw), "charge world: the fight starts")
	for i in 20:
		sw.step_once()
	sw.queue_order({"verb": 5, "target": 1, "move": 0, "dir": PointerFight.REPEAT_BIT | PointerFight.CHARGING_BIT})
	var bites := 0
	var charging_seen := false
	for i in 40:
		sw.step_once()
		charging_seen = charging_seen or bool(_fighter(sw).get("charging", false))
		for ev in sw.cur.combat.events:
			if int(ev.get("type", 0)) == 1 and int(ev.get("a", -1)) == 0:
				bites += 1
	t.check(charging_seen and bool(_fighter(sw).get("charging", false)), "the bridge reports charging while the hold lasts")
	t.eq(bites, 0, "no bite lands while the button is held (4 s)")
	sw.queue_order({"verb": 5, "target": 1, "move": 0, "dir": PointerFight.REPEAT_BIT | 6})
	var first_tick := -1
	var landed := 0
	for i in 7:
		sw.step_once()
		for ev in sw.cur.combat.events:
			if int(ev.get("type", 0)) == 1 and int(ev.get("a", -1)) == 0:
				landed += 1
				if first_tick < 0:
					first_tick = i
	t.check(not bool(_fighter(sw).get("charging", true)), "the release clears the charging flag")
	t.eq(landed, 1, "one heavy bite on release (first at tick %d)" % first_tick)
	sw.free()

func _arena_foes(t) -> void:
	for n in [1, 2, 3]:
		var setup := {"nest": Vector2.ZERO, "wild": [{"profile": CporeWorld.species()[3].profile}], "nests": [1], "family": [1], "multi": 1}
		var data := FakeData.new()
		var at = StageSetup.apply_pointer(setup, data, true, null, n)
		t.check(at != null and setup.wild.size() == n, "--arena=pointer:%d places %d foes" % [n, n])
		var sp: Array = []
		for w in setup.wild:
			sp.append(int(w.species))
		t.eq(sp, [2, 3, 2].slice(0, n), "foes in order: Espinodo, Garfio, Espinodo (%d)" % n)
	var s9 := {"nest": Vector2.ZERO, "wild": [{"profile": CporeWorld.species()[3].profile}]}
	StageSetup.apply_pointer(s9, FakeData.new(), true, null, 9)
	t.eq(s9.wild.size(), 3, "more than 3 foes is capped at 3")

class FakeData extends RefCounted:
	var trunks: Array = []
	func ground(_x: float, _z: float) -> float:
		return 5.0
	func is_pond_at(_x: float, _z: float) -> bool:
		return false
	func normal(_x: float, _z: float) -> Vector3:
		return Vector3.UP
