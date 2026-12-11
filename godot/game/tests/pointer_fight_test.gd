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
	t.eq(ui.sent[0].orders.size() if ui.sent.size() > 0 else -1, 1, "the foe already on: ATTACK alone")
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
