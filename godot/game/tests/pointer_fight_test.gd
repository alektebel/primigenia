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
const PointerFeel := preload("res://game/player/pointer_feel.gd")
const CreatureBars := preload("res://ui/creature_bars.gd")
const Veil := preload("res://ui/veil.gd")
const GameUI := preload("res://ui/game_ui.gd")
const TargetMarker := preload("res://ui/target_marker.gd")
const Modes := preload("res://ui/modes.gd")
const PointerFx := preload("res://game/island/pointer_fx.gd")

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
	t.check(row.size() == 2 and str(row[0]).contains("Find friends first") and str(row[1]) != "", "the defeat line has an English and a Spanish string")


	_dash_in_the_core(t)
	_click_picking(t)
	_heavy_hold(t)
	_arena_foes(t)
	_friends(t)
	_hit_feel(t)
	_slow_motion(t)
	_wedge_and_opening(t)
	_defeat_and_strength(t)
	_knockback_follows(t)
	_pointer_off_feel(t)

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
	var asked := StageUI.new()
	asked._dash_tick = 10
	t.check(asked.dash_refusal("busy (cooldown)", 11) and not asked.dash_refusal("busy (cooldown)", 40), "a dash refused during a bite is quiet; the same words far from a dash are not")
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


# --- pointer-5 B: hits are felt ---------------------------------------------------------------------------------------------
func _hit_feel(t) -> void:
	# the class of a hit and the hit-stop tier
	t.eq(PointerFeel.hit_class(0, 11.0, 0, false), "light", "a plain bite (11 damage, level 0) is light")
	t.eq(PointerFeel.hit_class(0, 11.0, 3, false), "heavy", "a bite of level 3 is heavy (the core's CB_PT_HEAVY_FROM)")
	t.eq(PointerFeel.hit_class(0, 22.0, 0, false), "heavy", "a 22 damage bite is heavy")
	t.eq(PointerFeel.hit_class(-1, 6.0, 0, false), "heavy", "a dash hit (move -1) is heavy")
	t.eq(PointerFeel.hit_class(0, 11.0, 0, true), "heavy", "a hit on an open foe is heavy")
	t.check(absf(PointerFeel.hit_stop("light", false) - 0.06) < 1e-9, "hit-stop: light 60 ms")
	t.check(absf(PointerFeel.hit_stop("heavy", false) - 0.11) < 1e-9, "hit-stop: heavy / dash / opening 110 ms")
	t.check(absf(PointerFeel.hit_stop("light", true) - 0.14) < 1e-9 and absf(PointerFeel.hit_stop("heavy", true) - 0.14) < 1e-9, "hit-stop: a kill 140 ms, whatever the class")
	# the island applies the tier to both action layers (a stub layer stands in for the real ones)
	var ui := FakeUI.new()
	ui.setup(true)
	var isl = island_with(ui)
	var layers := {}
	for id in [0, 1]:
		var h := FakeHost.new()
		h.layer_obj = FakeLayer.new()
		layers[id] = h.layer_obj
		isl.hosts[id] = h
	isl.pointer_hit({"victim": 1, "attacker": 0, "cls": "heavy", "kill": false, "to_player": false, "amount": 22.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	t.check(absf(layers[0].stop - 0.11) < 1e-9 and absf(layers[1].stop - 0.11) < 1e-9, "a heavy hit holds both bodies' layers 110 ms")
	t.check(absf(layers[1].flash_life - 0.08) < 1e-9 and layers[1].flash > 0.0 and layers[0].flash == 0.0, "the victim flashes for 80 ms, the attacker does not")
	t.check(isl._squash.has(1) and not isl._squash.has(0), "the victim squashes")
	t.check(absf(isl.chase.trauma - 0.45) < 1e-9, "a heavy hit adds 0.45 trauma")
	isl.pointer_hit({"victim": 1, "attacker": 0, "cls": "light", "kill": false, "to_player": false, "amount": 11.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	t.check(absf(layers[1].stop - 0.11) < 1e-9, "the layer keeps the longer of two holds")
	t.check(absf(isl.chase.trauma - 0.65) < 1e-9, "a light hit adds 0.2 more trauma")
	isl.chase.trauma = 0.0
	isl.pointer_hit({"victim": 0, "attacker": 1, "cls": "light", "kill": false, "to_player": true, "amount": 11.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	t.check(absf(isl.chase.trauma - 0.35) < 1e-9, "the player being hit adds 0.35 trauma")
	# trauma: squared shake, decays 1.5 a second, capped at 1, none with the shake off
	var cam := ChaseCamera.new(1.0, 0.0, func(_x: float, _z: float) -> float: return 0.0)
	cam.add_trauma(0.45)
	t.check(absf(cam.shake_amount() - 0.2025) < 1e-9, "shake is trauma squared (0.45 -> 0.2025)")
	cam.step_trauma(0.2)
	t.check(absf(cam.trauma - 0.15) < 1e-9, "trauma decays 1.5 a second (0.45 -> 0.15 in 0.2 s)")
	cam.step_trauma(1.0)
	t.eq(cam.trauma, 0.0, "and never goes below 0")
	cam.add_trauma(0.7)
	cam.add_trauma(0.7)
	t.eq(cam.trauma, 1.0, "trauma is capped at 1")
	t.check(cam.shake_offset(0.37).length() > 0.0 and absf(cam.shake_roll(0.37)) > 0.0, "a trauma of 1 moves and rolls the camera")
	cam.shake_on = false
	t.check(cam.shake_amount() == 0.0 and cam.shake_offset(0.37) == Vector3.ZERO and cam.shake_roll(0.37) == 0.0, "with the shake off the offset and roll are zero")
	cam.trauma = 0.0
	cam.add_trauma(0.45)
	t.eq(cam.trauma, 0.0, "and no trauma is added")
	# the squash: ease-out, starts at its full depth (never from nothing), back to 1
	var sq0 := PointerFeel.squash_scale(PointerFeel.SQUASH_S, 1.0)
	var sq1 := PointerFeel.squash_scale(PointerFeel.SQUASH_S * 0.5, 1.0)
	t.check(sq0.z < 0.9 and sq0.x > 1.0 and sq1.z > sq0.z and PointerFeel.squash_scale(0.0, 1.0) == Vector3.ONE, "the squash starts deep and eases back to 1")
	# the pop number: starts larger and eases to its size
	isl.free()
	cam = null
	# the health bar's lost chunk: pale for the hold, then drains in 0.4 s in pointer mode
	var b := CreatureBars.BarState.new()
	b.drain = 0.4
	b.set_value(0.5)
	for i in 120:
		b.tick(1.0 / 60.0)
	t.check(b.lost <= b.shown + 0.001, "the lost chunk has closed 2 s after the hit")
	var b2 := CreatureBars.BarState.new()
	b2.drain = 0.4
	b2.linear = true
	b2.set_value(0.5)
	var held := true
	for i in 20:                    # 0.33 s: inside LOST_HOLD (0.35 s), it must not have moved
		b2.tick(1.0 / 60.0)
		held = held and b2.lost >= 0.999
	t.check(held, "the lost chunk stays pale for the hold before it drains")
	var drain_t := 0.0
	while b2.lost > b2.shown + 0.001 and drain_t < 3.0:
		b2.tick(1.0 / 60.0)
		drain_t += 1.0 / 60.0
	t.check(drain_t > 0.35 and drain_t < 0.45, "it then drains in about 0.4 s (%.2f s after the hold, with the ease-out)" % drain_t)
	# the red vignette: off above 25 %, on below, and it eases (not a cut) within 250 ms
	var v := Veil.new()
	v.pointer_hp = 0.6
	v._edge_rect = ColorRect.new()
	v._edge_rect.material = ShaderMaterial.new()
	v._flat_rect = ColorRect.new()
	v._flat_rect.material = ShaderMaterial.new()
	v._fog_rect = ColorRect.new()
	v._fog_rect.material = ShaderMaterial.new()
	for i in 20:
		v._process(1.0 / 60.0)
	t.check(v.edge_now() < 0.01, "no vignette at 60 % health")
	v.pointer_hp = 0.2
	v._process(1.0 / 60.0)
	var first := v.edge_now()
	for i in 14:
		v._process(1.0 / 60.0)
	t.check(first > 0.0 and first < 0.3 and v.edge_now() > 0.5, "at 20 %% health it eases in (first frame %.2f, after 250 ms %.2f)" % [first, v.edge_now()])
	v.pointer_hp = 0.6
	for i in 20:
		v._process(1.0 / 60.0)
	t.check(v.edge_now() < 0.01, "and it eases out again above 25 %")
	v._edge_rect.free()
	v._flat_rect.free()
	v._fog_rect.free()
	v.free()

class FakeLayer extends RefCounted:
	var stop := 0.0
	var flash := 0.0
	var flash_life := 0.16
	var lunge_t := 0.0
	func hit_pause(s: float) -> void:
		stop = maxf(stop, s)
	func lunge_scale() -> Vector3:
		return Vector3.ONE

class FakeHost extends Node3D:
	var layer_obj
	func layer():
		return layer_obj
	func height() -> float:
		return 1.0

func _slow_motion(t) -> void:
	var ui := FakeUI.new()
	ui.setup(true)
	var isl = island_with(ui)
	var h := FakeHost.new()
	h.layer_obj = FakeLayer.new()
	isl.hosts[1] = h
	Engine.time_scale = 1.0
	isl.pointer_hit({"victim": 1, "attacker": 0, "cls": "heavy", "kill": true, "to_player": false, "amount": 22.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	t.check(absf(Engine.time_scale - 0.35) < 1e-9, "a kill sets time_scale 0.35")
	t.check(absf(h.layer_obj.stop - 0.14) < 1e-9, "and holds the layers 140 ms")
	# 0.2 s of real time = 0.07 s of scaled frame time: still slow; 0.3 s of real time: back
	isl._update_pointer_feel(0.2 * 0.35)
	t.check(absf(Engine.time_scale - 0.35) < 1e-9, "after 0.2 s of real time it is still slow")
	isl._update_pointer_feel(0.1 * 0.35)
	t.eq(Engine.time_scale, 1.0, "after 0.3 s of real time time_scale is back to 1")
	# a second kill during the slow motion does not stack, and leaving the scene restores it
	isl.pointer_hit({"victim": 1, "attacker": 0, "cls": "heavy", "kill": true, "to_player": false, "amount": 22.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	t.check(absf(Engine.time_scale - 0.35) < 1e-9, "slow again on the next kill")
	isl._exit_tree()
	t.eq(Engine.time_scale, 1.0, "leaving the scene puts time_scale back to 1")
	isl.pointer_hit({"victim": 1, "attacker": 0, "cls": "heavy", "kill": true, "to_player": false, "amount": 22.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	isl.pointer_restore()
	t.eq(Engine.time_scale, 1.0, "pausing (pointer_restore) puts time_scale back to 1")
	Game.settings["pointer/slowmo"] = false
	isl.pointer_hit({"victim": 1, "attacker": 0, "cls": "heavy", "kill": true, "to_player": false, "amount": 22.0, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "burst": false})
	t.eq(Engine.time_scale, 1.0, "with pointer/slowmo off a kill is not slowed")
	Game.settings.erase("pointer/slowmo")
	Engine.time_scale = 1.0
	h.free()
	isl.free()

## A238 (pointer-calm): no ground mark of an attack's range, the foe's body says what it is doing, one bar per fighter, no face-off bar, the friend line is short.
func _wedge_and_opening(t) -> void:
	var moves: Array = CporeWorld.moves()
	var foe := {"team": 1, "alive": true, "phase": 1, "move": 0, "phase_tick": 1, "phase_length": 3, "x": 2.0, "z": -1.0, "fx": 0.0, "fz": 1.0, "in_wedge": false}
	t.check(PointerFeel.winding(foe, moves), "a foe in a bite wind-up is winding")
	foe.phase = 0
	t.check(not PointerFeel.winding(foe, moves), "no wind-up, not winding")
	foe.phase = 1
	foe.move = 2
	t.check(not PointerFeel.winding(foe, moves), "a move that does no damage (guard) is not a strike")
	foe.move = 0
	foe.team = 0
	t.check(not PointerFeel.winding(foe, moves), "only foes wind up")
	# the tint: a warm flash for 0.12 s, then (open) the pale held tint, else nothing
	var fl := PointerFeel.foe_tint(PointerFeel.WIND_FLASH_S, false)
	t.check(fl.a > 0.4 and fl.r > fl.b + 0.3, "the wind-up flash is warm and strong at its start")
	t.check(PointerFeel.foe_tint(0.06, false).a < fl.a and PointerFeel.foe_tint(0.06, false).a > 0.0, "and fades over its 0.12 s")
	t.check(PointerFeel.foe_tint(0.0, false).a == 0.0, "no flash, not open: no tint")
	var op := PointerFeel.foe_tint(0.0, true)
	t.check(absf(op.a - 0.35) < 1e-6 and op.b > 0.8, "an open foe is held pale at 35 %")
	t.check(PointerFeel.foe_tint(0.1, true).r > op.r - 1e-6 and PointerFeel.foe_tint(0.1, true).b < op.b, "a wind-up flash shows over the open tint while it lasts")
	t.check(PointerFeel.WIND_FLASH_S <= 0.25, "the flash is inside the 250 ms UI motion rule")
	# against the real core: wind-ups are seen through the bridge keys the flash reads
	var sw := _world(1, 100000.0)
	t.check(_engage(sw), "calm world: the fight starts")
	var seen := false
	for i in 160:
		sw.step_once()
		for f in sw.cur.combat.fighters:
			if int(f.world_id) == 1 and PointerFeel.winding(f, moves):
				seen = true
	t.check(seen, "a real foe winds up inside 16 s (the bridge's phase and move make the flash)")
	sw.free()
	_calm_fx(t, moves)
	_calm_ui(t)
	_interact(t)

## The fx node on a fake island: no ground range mesh exists, the foe's body gets the flash and the held tint, the friend line shows 0.6 s.
func _calm_fx(t, moves: Array) -> void:
	var fx := PointerFx.new()
	fx._ready()
	fx._ground = func(_x: float, _z: float) -> float: return 0.0
	for name in ["_target_ring", "_charge_ring", "_wedges"]:
		t.check(not (name in fx), "pointer_fx has no %s any more (nothing on the ground shows a range)" % name)
	var isl := FakeIsland.new()
	var host := FakeHost.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	host.add_child(mi)
	isl.hosts[1] = host
	var ui := FakeUI.new()
	ui.setup(true)
	isl.stage_ui = ui
	var st := {"entities": [{"x": 0.0, "z": 0.0, "hp": 100.0, "hp_max": 100.0}, {"x": 3.0, "z": 0.0, "hp": 45.0, "hp_max": 45.0}],
		"combat": {"fighters": [{"world_id": 1, "team": 1, "alive": true, "phase": 0, "move": 0, "open_ticks": 0}]}}
	fx._moves = moves
	var fighter: Dictionary = st.combat.fighters[0]
	fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay == null, "an idle foe is not tinted")
	fighter.phase = 1
	fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay != null and (mi.material_overlay as StandardMaterial3D).albedo_color.a > 0.3, "a wind-up starts: the foe's body flashes")
	for i in 12:
		fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay == null, "the flash is over after 0.12 s even though the wind-up goes on")
	fighter.phase = 0
	fighter.open_ticks = 12
	fx._update_foes(1.0 / 60.0, isl, st, true)
	var held: StandardMaterial3D = mi.material_overlay
	t.check(held != null and absf(held.albedo_color.a - 0.35) < 1e-6, "an open foe is held pale (35 %)")
	for i in 60:
		fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay == held, "and it stays for as long as it is open")
	t.check(fx._foes[1].ring.alpha_target > 0.9 and absf(fx._foes[1].ring.radius_m / fx.OPEN_RING_K - fx._radius(st, 1)) < 1e-4, "a ring lies under it for as long as it is open")
	for c in [[15, 0, true], [10, 0, true], [6, 0, false], [15, 2, false]]:
		t.check(PointerFeel.warns_player({"team": 1, "alive": true, "phase": 1, "move": 0, "phase_length": c[0], "target": c[1]}, moves) == c[2], "a wind-up of %d ticks at %d shows the dodge picture: %s" % c)
	fighter.open_ticks = 0
	fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay == null, "closed again: the tint is gone")
	t.check(fx._foes[1].ring != null and fx._foes[1].ring.alpha_target == 0.0, "and the ring under it goes")
	# the hit flash (80 ms, the layer's) wins while it runs, and the tint is not fought over
	var layer := FakeLayer.new()
	host.layer_obj = layer
	fighter.open_ticks = 12
	layer.flash = 0.5
	fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay == null, "while the hit flash runs the held tint waits")
	layer.flash = 0.0
	fx._update_foes(1.0 / 60.0, isl, st, true)
	t.check(mi.material_overlay != null, "and comes back after it")
	# no mesh of the fx node shows during a fight (a ground range shape would be a visible MeshInstance3D)
	fx._update_friends(1.0 / 60.0, isl, st, true)
	var shown := 0
	for c in fx.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).visible and not c.has_method("scale_to"):      # A265.1: the ring of an open foe is a moment, not a range
			shown += 1
	t.eq(shown, 0, "no ground mesh is visible during a fight with nothing aimed or dashed")
	var meshes := 0
	for c in fx.get_children():
		if c is MeshInstance3D and not c.has_method("scale_to"):
			meshes += 1
	t.eq(meshes, 2, "the fx node owns two meshes: the dash aim line and the dash streak (nothing else, no friends here)")
	fx.free()
	host.free()
	isl.free()
	# the friend line: 0.6 s after a retarget, then gone
	var fx2 := PointerFx.new()
	fx2._ground = func(_x: float, _z: float) -> float: return 0.0
	var isl2 := FakeIsland.new()
	var ui2 := FakeUI.new()
	ui2.setup(true)
	isl2.stage_ui = ui2
	var st2 := {"entities": [{"x": 0.0, "z": 0.0, "hp": 100.0, "hp_max": 100.0}, {"x": 6.0, "z": 0.0, "hp": 50.0, "hp_max": 50.0}, {"x": 6.0, "z": 6.0, "hp": 50.0, "hp_max": 50.0}, {"x": -2.0, "z": 0.0, "hp": 90.0, "hp_max": 100.0}],
		"combat": {"fighters": [{"world_id": 3, "team": 0, "alive": true, "friend_target": 1, "resting": false}]}}
	for i in 12:
		fx2._update_friends(1.0 / 60.0, isl2, st2, true)
	var slot: Dictionary = fx2._friends[3]
	t.check((slot.line as MeshInstance3D).visible and float(slot.line_a) > 0.5, "a friend that took a target shows its line")
	for i in 24:
		fx2._update_friends(1.0 / 60.0, isl2, st2, true)           # 0.2 + 0.4 = 0.6 s since the line began
	t.check((slot.line as MeshInstance3D).visible, "still there around 0.6 s")
	for i in 30:
		fx2._update_friends(1.0 / 60.0, isl2, st2, true)           # + 0.5 s: faded (<= 250 ms) and hidden
	t.check(not (slot.line as MeshInstance3D).visible and float(slot.line_a) <= 0.01, "the line is hidden after the 0.6 s and its fade")
	st2.combat.fighters[0].friend_target = 2
	fx2._update_friends(1.0 / 60.0, isl2, st2, true)
	for i in 12:
		fx2._update_friends(1.0 / 60.0, isl2, st2, true)
	t.check((slot.line as MeshInstance3D).visible and float(slot.line_a) > 0.5, "a changed target shows the line again for 0.6 s")
	fx2.free()
	isl2.free()

## One bar per fighter and no face-off bar in the pointer fight (the real GameUI and the stage's bar rows).
func _calm_ui(t) -> void:
	var gui := GameUI.new()
	gui.pointer_calm = true
	gui._ready()           # no tree needed: the scene is only asked about its own widgets
	gui.set_abilities([{"id": "a", "name": "Bite", "move": 0}, {"id": "b", "name": "Guard", "move": 2}, {"id": "c", "name": "Charge", "move": 3}, {"id": "d", "name": "Tail", "move": 4}])
	gui.set_mode(Modes.ATTACK)
	gui.set_fight(true)
	t.check(not gui.defence.shown, "pointer fight: the Q / E / Space marks are not shown")
	t.check(not gui.petals.shown, "pointer fight: the 1-4 hotbar is not shown")
	t.eq(gui.abilities.size(), 4, "the keys 1-4 still press their moves (only the drawing is gone)")
	var sit_fight: bool = gui.fight and not gui.pointer_calm
	t.check(not sit_fight, "the fight hint line (Space guards, Q and E dodge) is not offered")
	gui.pointer_calm = false
	gui.set_abilities(gui.abilities)
	gui.set_fight(true)
	t.check(gui.defence.shown and gui.petals.shown, "pointer off: the face-off bar shows as before")
	gui.free()
	# one bar per fighter: the stage builds rows only for the fighters while a pointer fight runs
	var su := StageUI.new()
	su.pf.enabled = true
	var fake := FakeGameUI.new()
	su.ui = fake
	var ents: Array = [{"x": 0.0, "z": 0.0, "hp": 100.0, "hp_max": 100.0, "dead": false}]
	for i in range(1, 7):
		ents.append({"x": float(i), "z": 0.0, "hp": 45.0, "hp_max": 45.0, "dead": false, "hostile": true})
	var state := {"active": 0, "entities": ents, "pack": [{"id": 4}, {"id": 5}],
		"combat": {"fighters": [{"world_id": 0}, {"world_id": 1}, {"world_id": 2}, {"world_id": 3}, {"world_id": 4}, {"world_id": 5}]}}
	su._update_bars(state)
	var ids: Array = []
	for r in fake.bars.last_rows:
		ids.append(int(r.id))
	ids.sort()
	t.eq(ids, [1, 2, 3, 4, 5], "three foes and two friends in the fight: five bars, one each; the idle hostiles 6 draws none")
	t.check(fake.marker.text_off, "the locked foe's marker is chevrons only in the fight (no second name label)")
	state.active = -1
	su._update_bars(state)
	var ids2: Array = []
	for r in fake.bars.last_rows:
		ids2.append(int(r.id))
	t.check(ids2.has(6), "outside a fight the idle hostile creature keeps its bar")
	t.check(not fake.marker.text_off, "and the marker has its text again")
	fake.info_card.up = true
	su._update_bars(state)
	t.check(fake.marker.text_off, "with the info card up the marker is chevrons only: the card has the name")
	su.free()
	for n in [fake.marker, fake.veil, fake]:
		n.free()

const Interact := preload("res://game/stage/interact.gd")
const InteractMark := preload("res://ui/interact_mark.gd")

func _fossil_state(px: float, shard_at := Vector2(1000, 1000)) -> Dictionary:
	return {"entities": [{"x": px, "z": 0.0}], "parts": {"inspecting": 0, "inspect_ticks": 0, "nodes": [{"id": 3000, "kind": 3, "clue": "spined_fossil", "x": 0.0, "z": 0.0, "inspected": false}, {"id": 3001, "kind": 4, "clue": "", "x": 50.0, "z": 0.0, "inspected": false}]},
		"recipes": {"stones": [], "old_carcasses": []}, "shards": {"items": [{"id": 5000, "x": shard_at.x, "z": shard_at.y, "found": false}]}}

## E and the "!" mark (A238): reach and notice radii, the mark's life, the hover text, the click, and E on a real fossil in a real world (pointer mode on).
func _interact(t) -> void:
	var near := Interact.items(_fossil_state(2.0))
	var fossil := Interact.in_reach(near)
	t.check(not fossil.is_empty() and int(fossil.id) == 3000 and bool(fossil.in_reach), "the spined fossil 2 m away is in reach")
	t.eq(str(fossil.text), Strings.t("act_spined_fossil").substr(3), "its hover text is the action without the E: prefix")
	t.eq(Interact.order_for(fossil), {"verb": 16, "target": 3000}, "E at it sends the inspect order the old handler sent")
	var mid := Interact.items(_fossil_state(5.0))
	t.check(Interact.in_reach(mid).is_empty() and Interact.noticed(mid).size() == 1, "5 m away: noticed (the mark shows, dim) but not in reach (E would do nothing)")
	t.check(Interact.noticed(Interact.items(_fossil_state(12.0))).is_empty(), "12 m away: no mark")
	var running := _fossil_state(1.0)
	running.parts.inspecting = 3000
	running.parts.inspect_ticks = 10
	var rit: Dictionary = Interact.in_reach(Interact.items(running))
	t.check(bool(rit.running) and absf(float(rit.progress) - 0.5) < 1e-9, "a running inspect reports its progress (10 of 20 ticks)")
	t.eq(Interact.order_for(rit), {}, "a second E on a running inspect sends nothing (C would restart its 20 ticks)")
	var shard := Interact.items(_fossil_state(900.0, Vector2(901.0, 0.0)))
	t.check(Interact.in_reach(shard).kind == "shard" and Interact.in_reach(shard).text == Strings.t("act_shard").substr(3), "a meteor shard in reach: E picks it up")
	# the mark: shows in reach (full), dim when noticed, gone out of range; the hover text only on a mark in reach; a click on it
	var mk := InteractMark.new()
	mk.project = func(w: Vector3) -> Variant: return Vector2(w.x * 100.0 + 500.0, 300.0)
	var mouse := Vector2(-1000, -1000)
	mk.mouse_fn = func() -> Vector2: return mouse
	var m_in := {"key": "part3000", "world": Vector3(0, 1.4, 0), "text": "examine the spined fossil", "in_reach": true, "progress": -1.0}
	mk.set_items([m_in])
	for i in 30:
		mk._process(1.0 / 60.0)
	t.check(mk.visible_keys() == ["part3000"] and mk.alpha_of("part3000") > 0.99, "the mark fades in (0.18 s) to full alpha in reach")
	m_in.in_reach = false
	for i in 30:
		mk._process(1.0 / 60.0)
	t.check(absf(mk.alpha_of("part3000") - InteractMark.DIM) < 0.01, "out of reach but noticed: dimmed")
	t.check(mk.hit(Vector2(500, 300)) == "", "a dim mark takes no click (the click is a walk as usual)")
	t.check(mk.hover_key(Vector2(505, 300)) == "part3000", "ALPHA-4: a dim mark can still be hovered (it says come closer)")
	t.check(mk.hover_key(Vector2(900, 700)) == "", "ALPHA-4: away from the mark nothing is hovered")
	for k in ["come_closer", "dominated"]:
		t.check(Strings.has(k) and Strings.TABLE[k][0] != "" and Strings.TABLE[k][1] != "" and Strings.TABLE[k][0] != Strings.TABLE[k][1], "ALPHA-4: %s exists in EN and ES" % k)
	t.check(Strings.TABLE["dominated"][0].replace("{0}", "Espinodo") == "You beat every Espinodo: +20 DNA", "ALPHA-4: the dominated message says what happened and what it gave (EN)")
	t.check("+20 ADN" in Strings.TABLE["dominated"][1] and "{0}" in Strings.TABLE["dominated"][1], "ALPHA-4: and in ES")
	m_in.in_reach = true
	for i in 30:
		mk._process(1.0 / 60.0)
	var got: Array = []
	mk.activated.connect(func(k: String) -> void: got.append(k))
	t.check(not mk.handle_input(btn(MOUSE_BUTTON_LEFT, true, Vector2(900, 700))) and got.is_empty(), "a click away from the mark is not taken")
	t.check(mk.handle_input(btn(MOUSE_BUTTON_LEFT, true, Vector2(505, 300))) and got == ["part3000"], "a left click on the mark in reach interacts and is taken (the island never sees it: no move order)")
	t.check(mk.handle_input(btn(MOUSE_BUTTON_LEFT, false, Vector2(505, 300))), "and its release is taken too")
	t.check(not mk.handle_input(btn(MOUSE_BUTTON_LEFT, false, Vector2(505, 300))), "a stray release after that is not")
	mk.set_items([])
	for i in 40:
		mk._process(1.0 / 60.0)
	t.check(mk.visible_keys().is_empty(), "out of range the mark is gone")
	mk.free()
	# a real world: stand on the first find (pointer mode on) and press E (the stage's handler), then again mid-inspect
	var sw := _world(1, 100000.0)
	var nodes: Array = sw.cur.get("parts", {}).get("nodes", [])
	t.check(not nodes.is_empty(), "the world has surface finds")
	if not nodes.is_empty():
		var n0: Dictionary = nodes[0]
		sw.debug_now({"op": 1, "id": 0, "x": float(n0.x) + 0.5, "z": float(n0.z)})
		sw.step_once()
		var su := StageUI.new()
		su.pf.enabled = true
		su.stage = sw
		t.check(su._interact_key(""), "E at the find is taken")
		sw.step_once()
		t.eq(int(sw.cur.parts.inspecting), int(n0.id), "pointer mode on: the inspect has started")
		for i in 8:
			sw.step_once()
		var before := int(sw.cur.parts.inspect_ticks)
		t.check(su._interact_key(""), "E again mid-inspect is taken")
		sw.step_once()
		t.check(int(sw.cur.parts.inspect_ticks) == before + 1, "and does not restart the inspect (%d -> %d ticks)" % [before, int(sw.cur.parts.inspect_ticks)])
		for i in 25:
			sw.step_once()
		var done := false
		for n in sw.cur.parts.nodes:
			if int(n.id) == int(n0.id):
				done = bool(n.get("inspected", false))
		t.check(done, "left alone it finishes in 20 ticks")
		su.free()
	sw.free()

class FakeBars extends RefCounted:
	var last_rows: Array = []
	var lost_drain := 0.2
	func set_creatures(rows: Array) -> void:
		last_rows = rows

class FakeInfoCard extends RefCounted:
	var up := false
	func active() -> bool:
		return up

class FakeGameUI extends CanvasLayer:
	var info_card := FakeInfoCard.new()
	var bars := FakeBars.new()
	var marker := TargetMarker.new()
	var veil := Veil.new()

func _defeat_and_strength(t) -> void:
	var base := {"foes_start": 1, "friends_start": 0, "foe_left_frac": 0.7, "hit_k": 0.8, "dash_used": 1, "dmg_taken": 100.0, "player_hp_max": 100.0}
	var close := base.duplicate()
	close.foe_left_frac = 0.12
	var r := PointerFeel.defeat_reason(close)
	t.eq(r.kind, "close", "a foe with 12 % health left: the close reason")
	var alone := base.duplicate()
	alone.foes_start = 3
	r = PointerFeel.defeat_reason(alone)
	t.eq(r.kind, "alone", "three foes and no friends: the alone reason")
	var strong := base.duplicate()
	strong.hit_k = 3.0
	r = PointerFeel.defeat_reason(strong)
	t.eq(r.kind, "hit", "a foe that hits 3 times your bite: the hit reason")
	var nodash := base.duplicate()
	nodash.dash_used = 0
	r = PointerFeel.defeat_reason(nodash)
	t.eq(r.kind, "dash", "you never dashed and took half your health: the dash reason")
	r = PointerFeel.defeat_reason(base)
	t.eq(r.kind, "power", "none of them: the general line")
	var friends := alone.duplicate()
	friends.friends_start = 1
	t.check(PointerFeel.defeat_reason(friends).kind != "alone", "three foes against you and a friend is not the alone reason")
	var both := alone.duplicate()
	both.foe_left_frac = 0.1
	t.eq(PointerFeel.defeat_reason(both).kind, "close", "close wins over the others (the first that fits)")
	# the words, both languages
	var lang_was = Game.settings.get("language", "")
	Game.settings["language"] = "en"
	t.eq(PointerFeel.defeat_text(PointerFeel.defeat_reason(alone)), "They were three against you: befriend allies first", "English alone line")
	t.eq(PointerFeel.defeat_text(PointerFeel.defeat_reason(strong)), "It hits much harder than you: find friends first", "English hit line")
	t.eq(PointerFeel.defeat_text(PointerFeel.defeat_reason(nodash)), "You never dodged (right click)", "English dash line")
	t.eq(PointerFeel.defeat_text(PointerFeel.defeat_reason(close)), "Close: it had 12 % health left", "English close line")
	Game.settings["language"] = "es"
	for c in [close, alone, strong, nodash, base]:
		var txt := PointerFeel.defeat_text(PointerFeel.defeat_reason(c))
		t.check(txt != "" and not txt.contains("{") and txt != str(PointerFeel.defeat_reason(c).key), "Spanish line for %s: %s" % [PointerFeel.defeat_reason(c).kind, txt])
	Game.settings["language"] = lang_was
	# the strength word: the lab's formula. Espinodo (100 hp) against the starter (100 hp)
	var moves: Array = CporeWorld.moves()
	var species: Array = CporeWorld.species()
	var foe_dps := PointerFeel.profile_dps(species[2].profile, moves)
	var my_dps := PointerFeel.profile_dps(CporeWorld.default_setup(7).player, moves, PointerFeel.PLAYER_BITE_S)
	t.check(foe_dps > 5.0 and foe_dps < 25.0 and my_dps > 8.0 and my_dps < 20.0, "damage per second: Espinodo %.1f, the starter %.1f" % [foe_dps, my_dps])
	# three fixtures on the numbers: (foe hp, foe dps, others, side hp, side dps)
	t.eq(PointerFeel.strength_word(PointerFeel.strength_ratio(30.0, 8.0, 0, 100.0, 12.0)), "even", "a weak foe (r = 0.2) reads even")
	t.eq(PointerFeel.strength_word(PointerFeel.strength_ratio(100.0, 12.0, 0, 100.0, 12.0)), "tough", "an equal foe (r = 1.0) reads tough")
	t.eq(PointerFeel.strength_word(PointerFeel.strength_ratio(100.0, 12.0, 2, 100.0, 12.0)), "deadly", "the same foe with two more beside it (r = 1.8) reads deadly")
	t.eq(PointerFeel.strength_word(PointerFeel.strength_ratio(100.0, 12.0, 0, 200.0, 12.0)), "even", "with a friend's health beside you (r = 0.5) it reads even")
	t.eq(PointerFeel.strength_word(0.8), "even", "r = 0.8 is the top of even")
	t.eq(PointerFeel.strength_word(1.6), "tough", "r = 1.6 is the top of tough")
	t.eq(PointerFeel.strength_word(3.0), "deadly", "r = 3 (the skull) is deadly")
	t.check(absf(PointerFeel.strength_ratio(100.0, 10.0, 1, 50.0, 10.0) - 2.8) < 1e-9, "the crowd counts 1 + 0.4 per other foe (100 x 10 x 1.4 / 500 = 2.8)")
	for k in ["even", "tough", "deadly"]:
		var row: Array = Strings.TABLE.get("pointer_strength_" + k, [])
		t.check(row.size() == 2 and str(row[0]) != "" and str(row[1]) != "", "strength word '%s' exists in both languages" % k)
	for k in ["pointer_gave_up", "pointer_defeat_close", "pointer_defeat_alone", "pointer_defeat_hit", "pointer_defeat_dash"]:
		var row2: Array = Strings.TABLE.get(k, [])
		t.check(row2.size() == 2 and str(row2[0]) != "" and str(row2[1]) != "", "string %s exists in both languages" % k)
	t.check(not Strings.TABLE.has("pointer_open"), "no word says a foe is open (A265.1): its stagger, a ring and a sound do")

# the core moves the bodies on a hit; the visual samples of the bridge states never jump (no snap)
func _knockback_follows(t) -> void:
	var sw := _world(1, 100000.0)
	t.check(_engage(sw), "knockback world: the fight starts")
	for i in 20:
		sw.step_once()
	var worst_step := 0.0
	var worst_tick := 0.0
	var hits := 0
	var last := Vector2.INF
	var dx := float(sw.cur.entities[1].x) - float(sw.cur.entities[0].x)
	var dz := float(sw.cur.entities[1].z) - float(sw.cur.entities[0].z)
	var dm := maxf(absf(dx), absf(dz))
	sw.queue_order({"verb": 25, "hx": int(dx / dm * 32767.0), "hz": int(dz / dm * 32767.0), "dir": 6})      # a level 6 dash through the foe: a dash knockback (the biggest)
	for i in 30:
		sw.step_once()
		for ev in sw.cur.combat.events:
			if int(ev.get("type", 0)) == 1 and int(ev.get("move", 0)) == -1:
				hits += 1
		for id in [1]:                                                      # the foe: the player's own dash is a straight chord by design (pointer-3b)
			var a: Vector3 = sw.sample(id, 0.0).pos
			var prev_p := a
			for k in range(1, 11):
				var b: Vector3 = sw.sample(id, float(k) / 10.0).pos
				worst_step = maxf(worst_step, Vector2(b.x - prev_p.x, b.z - prev_p.z).length())
				prev_p = b
			worst_tick = maxf(worst_tick, Vector2(float(sw.cur.entities[id].x) - float(sw.prev.entities[id].x), float(sw.cur.entities[id].z) - float(sw.prev.entities[id].z)).length())
	t.check(hits >= 1, "the dash hit the foe (move -1 event seen)")
	t.check(worst_tick < sw.JUMP, "no tick moves the foe more than the %.1f m teleport threshold (worst %.2f m)" % [sw.JUMP, worst_tick])
	t.check(worst_step < 0.45 * maxf(worst_tick, 0.5) + 0.05, "the visual steps between frames stay smooth (largest 1/10 tick step %.2f m, largest tick %.2f m)" % [worst_step, worst_tick])
	sw.free()

# pointer off: the felt pieces are inert (nothing adds trauma, nothing slows time, the veil and the bars are today's)
func _pointer_off_feel(t) -> void:
	var ui := FakeUI.new()
	ui.setup(false)
	var isl = island_with(ui)
	t.check(isl.chase.trauma == 0.0 and Engine.time_scale == 1.0 and isl._squash.is_empty(), "pointer off: no trauma, no slow motion, no squash")
	var v := Veil.new()
	t.check(v.pointer_hp < 0.0 and v.edge_now() == 0.0, "pointer off: the veil is today's (pointer_hp = -1, no edge)")
	v.free()
	var bars := CreatureBars.new()
	t.check(is_equal_approx(bars.lost_drain, CreatureBars.TICK), "pointer off: the bars drain as today")
	bars.free()
	var cam := ChaseCamera.new(1.0, 0.0, func(_x: float, _z: float) -> float: return 0.0)
	t.check(cam.trauma == 0.0 and cam.shake_offset(1.0) == Vector3.ZERO and cam.shake_roll(1.0) == 0.0, "pointer off: the camera never shakes by trauma")
	isl.free()


# --- pointer-6b: friends in the arena and their feedback ------------------------------------------------------------------------
## The arena the game builds (`--arena=pointer:F:N` / `:raid`) on flat ground, as a real C world: `arg` is the command line argument.
func _arena_world(arg: String, seed_: int = 7, god: bool = false, foe_hp: float = 0.0) -> StageWorld:
	var a := StageSetup.parse_arena(arg)
	var setup: Dictionary = CporeWorld.default_setup(seed_)
	setup.terrain = 1
	setup.flat_height = 0.0
	setup.obstacles = []
	setup.nest = Vector2.ZERO
	setup.wild = []
	StageSetup.apply_pointer(setup, FakeData.new(), true, null, int(a.foes), int(a.friends), bool(a.raid))
	if god:
		setup.player.hp = 100000.0
	if foe_hp > 0.0:
		for w in setup.wild:
			w.profile.hp = foe_hp
	var sw := StageWorld.new()
	if sw.reset(setup) != 0:
		push_error("arena world rejected: %s" % arg)
	sw.ground_fn = func(_x: float, _z: float) -> float: return 0.0
	return sw

class FakeIsland extends Node3D:
	var hosts := {}
	var stage_ui

func _friends(t) -> void:
	# the command line
	t.eq(StageSetup.parse_arena("--arena=pointer"), {"foes": 1, "friends": 0, "raid": false}, "--arena=pointer: one foe, no friends")
	t.eq(StageSetup.parse_arena("--arena=pointer:3"), {"foes": 3, "friends": 0, "raid": false}, "--arena=pointer:3 keeps meaning no friends")
	t.eq(StageSetup.parse_arena("--arena=pointer:2:2"), {"foes": 2, "friends": 2, "raid": false}, "--arena=pointer:2:2: two foes, two friends")
	t.eq(StageSetup.parse_arena("--arena=pointer:9:9"), {"foes": 3, "friends": 2, "raid": false}, "foes cap at 3, friends at 2")
	t.eq(StageSetup.parse_arena("--arena=pointer:raid"), {"foes": 3, "friends": 2, "raid": true}, "--arena=pointer:raid: the trio with two friends")
	t.eq(StageSetup.parse_arena("--arena=pointer:raid:0"), {"foes": 3, "friends": 0, "raid": true}, "--arena=pointer:raid:0: the trio with no friends")
	# the world: 2 foes and 2 friends already in the pack, pointer mode on
	var sw := _arena_world("--arena=pointer:2:2")
	sw.step_once()
	t.check(int(sw.cur.get("pack", []).size()) == 2, "--arena=pointer:2:2: two friends in the pack at the start (%d)" % sw.cur.get("pack", []).size())
	var friends_ok := true
	for c in sw.cur.get("pack", []):
		friends_ok = friends_ok and bool(sw.cur.entities[int(c.id)].get("family", false))
	t.check(friends_ok, "the friends are the starter's own kind (the nest family)")
	var foes := 0
	for i in range(1, sw.cur.entities.size()):
		foes += 0 if bool(sw.cur.entities[i].get("family", false)) else 1
	t.eq(foes, 2, "two foes")
	t.check(_engage(sw) and bool(_fighter_flag(sw)), "the fight starts and pointer mode is on in the core (the player fighter reports `pointer`)")
	sw.free()
	var s0 := _arena_world("--arena=pointer:2")
	s0.step_once()
	t.eq(int(s0.cur.get("pack", []).size()), 0, "--arena=pointer:2 has no friends")
	s0.free()
	var sr := _arena_world("--arena=pointer:raid")
	sr.step_once()
	t.eq(int(sr.cur.get("pack", []).size()), 2, "--arena=pointer:raid: two friends")
	var kinds: Array = []
	for i in range(1, sr.cur.entities.size()):
		var e: Dictionary = sr.cur.entities[i]
		if not bool(e.get("family", false)):
			kinds.append(int(round(float(e.hp_max))))
	var raid: Array = CporeWorld.species()[2].raid_profiles
	t.eq(kinds, [int(round(float(raid[0].hp))), int(round(float(raid[0].hp))), int(round(float(raid[1].hp)))], "the raid is two scouts and a raider (the C raid profiles' hp)")
	sr.free()

	# friend lines follow friend_target, the rest mark follows `resting` (the bridge against the real core, then the view)
	var sf := _arena_world("--arena=pointer:2:2", 7, true, 20000.0)
	t.check(_engage(sf), "friends world: the fight starts")
	var picked := 0
	var swung := 0
	for want in [1, 2]:
		sf.queue_order({"verb": PointerFight.V_LOCK, "target": want})
		sf.step_once()
		sf.queue_order({"verb": PointerFight.V_ATTACK, "target": want, "move": 0, "dir": PointerFight.REPEAT_BIT})
		sf.step_once()
		for i in 70:
			sf.queue_order({"verb": 0})
			sf.step_once()
		var fighting := 0
		var on_it := 0
		for f in sf.cur.combat.fighters:
			if int(f.get("team", 1)) == 0 and int(f.world_id) > 0 and int(f.get("friend_target", -1)) > 0:
				fighting += 1
				on_it += 1 if int(f.friend_target) == want else 0
		picked += fighting
		swung += on_it
		t.check(fighting >= 1 and on_it == fighting, "the click on foe %d: %d of %d fighting friends report it as friend_target" % [want, on_it, fighting])
	t.check(picked >= 2, "friends fight in the arena run (%d reports)" % picked)
	sf.free()

	# the view: the line target and the mark come from the bridge keys
	var v := PointerFx.friend_view({"friend_target": 3, "resting": false, "alive": true}, 0.8, 0.0)
	t.check(int(v.target) == 3 and v.mark == "", "a fighting friend: a line to friend_target, no mark")
	v = PointerFx.friend_view({"friend_target": -1, "resting": true, "alive": true}, 0.6, 0.0)
	t.check(int(v.target) == -1 and v.mark == "z z", "a resting friend: no line, the rest mark")
	v = PointerFx.friend_view({"friend_target": 3, "resting": false, "alive": true}, 0.2, 0.5)
	t.check(v.mark == "!" and bool(v.low), "under 25 % health (just now): the \"!\"")
	v = PointerFx.friend_view({"friend_target": -1, "resting": true, "alive": true}, 0.2, 0.5)
	t.check(v.mark == "!", "the \"!\" comes before the rest mark")
	v = PointerFx.friend_view({"friend_target": 3, "resting": true, "alive": true}, 0.2, 0.0)
	t.eq(int(v.target), -1, "a resting friend never draws a line even if the key were stale")

	# the fx node: the line's far end swings to a new foe in about 0.15 s, fades, and the mark shows
	var fx := PointerFx.new()
	fx._ground = func(_x: float, _z: float) -> float: return 0.0
	var isl := FakeIsland.new()
	var ui := FakeUI.new()
	ui.setup(true)
	isl.stage_ui = ui
	var st := {"entities": [{"x": 0.0, "z": 0.0, "hp": 100.0, "hp_max": 100.0}, {"x": 6.0, "z": 0.0, "hp": 50.0, "hp_max": 50.0}, {"x": 6.0, "z": 6.0, "hp": 50.0, "hp_max": 50.0}, {"x": -2.0, "z": 0.0, "hp": 90.0, "hp_max": 100.0}],
		"combat": {"fighters": [{"world_id": 3, "team": 0, "alive": true, "friend_target": 1, "resting": false}]}}
	for i in 12:
		fx._update_friends(1.0 / 60.0, isl, st, true)
	var slot: Dictionary = fx._friends[3]
	t.check((slot.end as Vector2).distance_to(Vector2(6, 0)) < 0.01 and float(slot.line_a) > 0.5, "a friend's line sits on its foe and fades in")
	t.check(slot.line.visible, "and it is drawn")
	st.combat.fighters[0].friend_target = 2
	fx._update_friends(1.0 / 60.0, isl, st, true)
	var one: float = (slot.end as Vector2).distance_to(Vector2(6, 6))
	t.check(one < 6.0 and one > 0.5, "a new target: the line has started to swing after one frame (%.2f m to go of 6)" % one)
	for i in 8:
		fx._update_friends(1.0 / 60.0, isl, st, true)
	t.check((slot.end as Vector2).distance_to(Vector2(6, 6)) < 0.4, "and is on the new foe in 150 ms (%.2f m left)" % (slot.end as Vector2).distance_to(Vector2(6, 6)))
	st.combat.fighters[0].friend_target = -1
	st.combat.fighters[0].resting = true
	st.entities[3].hp = 20.0
	for i in 30:
		fx._update_friends(1.0 / 60.0, isl, st, true)
	t.check((slot.mark as Label3D).visible and (slot.mark as Label3D).text == "!", "under 25 %: the \"!\" shows over the friend")
	for i in 90:
		fx._update_friends(1.0 / 60.0, isl, st, true)
	t.check((slot.mark as Label3D).text == "z z" and (slot.mark as Label3D).visible, "after the hold the rest mark stays while it rests")
	t.check(float(slot.line_a) <= 0.01 and not (slot.line as MeshInstance3D).visible, "no line while it rests")
	st.combat.fighters[0].resting = false
	st.entities[3].hp = 80.0
	for i in 30:
		fx._update_friends(1.0 / 60.0, isl, st, true)
	t.check(not (slot.mark as Label3D).visible, "recovered: the mark is gone")
	fx.free()
	isl.free()

func _fighter_flag(sw: StageWorld) -> bool:
	return bool(_fighter(sw).get("pointer", false))
