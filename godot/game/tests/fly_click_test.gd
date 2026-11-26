extends SceneTree
# Click to fly on the real island (A147, docs/briefs/fly-click.md): the take-off by a jump and one wingbeat, a click in the take-off that is
# remembered, a click in flight that sends the flyer to a mark and lands it there, the click that must not also walk, manual cancel, a mark
# in the sea, infinite flight, and the replay. Headless it asserts and writes the overhead tracks as JPG when given a folder.
#   godot --headless --fixed-fps 30 --path godot --script res://game/tests/fly_click_test.gd -- <out dir>
# Needs the flight_cliff scenario (the winged test creature on a cliff plateau).

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Scenario := preload("res://devtools/scenario.gd")
const Pointer := preload("res://game/player/pointer.gd")

var out_dir := ""
var island: Node3D
var game
var checks := 0
var failures := 0
var t_now := 0.0
var track: Array = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)
	else:
		print("ok   ", what)

func settle(frames: int) -> void:
	for i in frames:
		await process_frame

# Plays game time (30 fps, fixed) until `until` returns true or `secs` pass; records the track.
func play(secs: float, keys: Dictionary, until := Callable()) -> float:
	var f = island.flight
	f.keys_override = keys
	var t := 0.0
	while t < secs:
		await process_frame
		t += 1.0 / 30.0
		t_now += 1.0 / 30.0
		if f.model != null and f.model.active():
			track.append(Vector3(f.model.pos.x, f.model.pos.y, f.model.pos.z))
		if f.nav != null and int(t_now * 30.0) % 150 == 0 and OS.get_environment("FLY_CLICK_TRACE") != "":
			print("   t=%.1f %s %s clb=%s away=%s d=%.0f agl=%.1f vy=%.1f v=%.1f bank=%.2f stamina=%.2f" % [t_now, f.nav.phase, f.model.mode, f.nav.climbing, f.nav._away, Vector2(f.model.pos.x, f.model.pos.z).distance_to(f.nav.goal), f.altitude(), f.model.vel.y, f.model.vel.length(), f.model.bank_t, f.model.stamina])
		if until.is_valid() and until.call():
			break
	return t

func _fwd() -> Vector3:
	var bs: Dictionary = island.stage.sample(0)
	return Vector3(sin(bs.yaw), 0.0, cos(bs.yaw))

func _ground_at(x: float, z: float) -> Vector3:
	return Vector3(x, game.visual_ground(x, z), z)

# the overhead picture: shaded height map, the track in yellow (red while it is in the launch), the marks as white rings
func _overhead(name: String, marks: Array, pts: Array) -> void:
	if out_dir == "" or pts.is_empty():
		return
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	for m in marks:
		lo = Vector2(minf(lo.x, m.x), minf(lo.y, m.y))
		hi = Vector2(maxf(hi.x, m.x), maxf(hi.y, m.y))
	lo -= Vector2(40, 40)
	hi += Vector2(40, 40)
	var span := maxf(hi.x - lo.x, hi.y - lo.y)
	var px := 640
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	for yy in px:
		for xx in px:
			var wx := lo.x + span * float(xx) / float(px)
			var wz := lo.y + span * float(yy) / float(px)
			var h: float = game.visual_ground(wx, wz)
			var k: int = game.data.cell_index(wx, wz)
			var c := Color(0.2, 0.35, 0.55) if game.data.is_sea(k) else Color.from_hsv(0.28 - clampf(h / 600.0, 0.0, 0.25), 0.35, clampf(0.35 + h / 400.0, 0.3, 0.95))
			img.set_pixel(xx, yy, c)
	for p in pts:
		var ix := int((p.x - lo.x) / span * px)
		var iy := int((p.z - lo.y) / span * px)
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if ix + dx >= 0 and ix + dx < px and iy + dy >= 0 and iy + dy < px:
					img.set_pixel(ix + dx, iy + dy, Color(1.0, 0.9, 0.1))
	for m in marks:
		var cx := int((m.x - lo.x) / span * px)
		var cy := int((m.y - lo.y) / span * px)
		for a in 72:
			var ang := TAU * float(a) / 72.0
			for rr in [6.0, 7.0]:
				var ix := cx + int(cos(ang) * rr)
				var iy := cy + int(sin(ang) * rr)
				if ix >= 0 and ix < px and iy >= 0 and iy < px:
					img.set_pixel(ix, iy, Color.WHITE)
	img.save_jpg(out_dir.path_join(name), 0.9)
	print("wrote ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else ""
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	var parsed := Scenario.read("creature/flight_cliff")
	if not parsed.ok:
		printerr("scenario: ", parsed.get("error", ""))
		quit(1)
		return
	game.pending_scenario = parsed
	island = load("res://game/island/island.tscn").instantiate()
	root.add_child(island)
	await settle(20)
	var f = island.flight
	check(f != null and f.has_wings(), "the player is the winged test creature")
	if f == null or not f.has_wings():
		quit(1)
		return
	f.keys_override = {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}
	await settle(10)
	var origin: Vector3 = island.stage.sample(0).pos
	var fwd := _fwd()
	var cam_center := Vector2(640, 360)

	# 1. on the ground a click still walks (the flight does not take it)
	check(not f.accepts_order(), "on the ground a click is not a flight order")
	island._click_ground(false, cam_center)
	check(island.player_input.destination != null, "a ground click on the ground walks as before")
	island.player_input.clear_destination()
	await settle(5)

	# 2. the take-off: Space (the island's input path) on the ground, timeline in ticks of the real model
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	island._unhandled_input(ev)
	check(f._space_edge, "Space on the ground by a winged body is taken by the flight (no plain jump)")
	var press_t := t_now
	var lift := -1.0
	var saw_launch := false
	for i in 15:
		await process_frame
		t_now += 1.0 / 30.0
		if f.model.mode == "launch":
			saw_launch = true
		if saw_launch and f.model.mode != "launch" and lift < 0.0:
			lift = t_now - press_t
		if i == 2:
			# 3. a click during the take-off is remembered, and does not walk
			check(f.accepts_order(), "a click during the take-off is a flight order")
			var goal_a := _ground_at(origin.x + fwd.x * 160.0, origin.z + fwd.z * 160.0)
			island.player_input.clear_destination()
			island._click_ground(false, cam_center)
			check(island.player_input.destination == null, "the click in the take-off does not also order a walk")
			f.order_to(goal_a)
			check(f.pending_goal != null or f.nav != null, "the click in the take-off is remembered")
	check(saw_launch and lift > 0.0 and lift <= 0.25 + 1.0 / 30.0, "lift-off %.2f s after the press (limit 0.25 s, one 30 fps frame of slack)" % lift)
	check(f.active(), "the body is flying after the take-off")
	await play(1.0, {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0})
	check(f.nav != null, "the remembered order is being flown")
	var goal_a2: Vector2 = f.nav.goal if f.nav != null else Vector2.ZERO
	var track_a_start := track.size()
	var teleports0: int = island.stage.log_debug.size()
	# 4. fly it out
	await play(240.0, {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}, func(): return not f.active())
	check(not f.active(), "the flight ended on the ground (landed)")
	var miss: float = f.last_order.get("miss", 1e9)
	print("order 1: goal ", goal_a2, " landed ", Vector2(f.model.pos.x, f.model.pos.z), " miss ", miss)
	check(miss <= 3.0, "the ordered flight lands within 3 m of the mark (%.1f m)" % miss)
	check(f.landings >= 1 and float(f.last_landing.get("damage", 1.0)) == 0.0, "a clean landing")
	check(not island.player_input.suspended, "C has the creature back")
	check(island.stage.log_debug.size() > teleports0 + 20, "teleports are logged during the ordered flight (%d ops)" % (island.stage.log_debug.size() - teleports0))
	var track_a := track.slice(0)
	await settle(10)

	# 4b. click on the ground, then Space: the walk marker is the mark, Space takes off and flies there (A147)
	var track_c_start := track.size()
	# a click on the ground about 110 m away. Headless the camera only sees a few metres of ground, so the click lands where the pointer
	# would put it: the same two calls the island's click makes (walk order + marker) at a level spot found by the test
	var here: Vector3 = island.stage.sample(0).pos
	var click_at := Vector3.INF
	for r in [110.0, 90.0, 130.0, 70.0, 150.0, 50.0]:
		if click_at != Vector3.INF:
			break
		for k in 72:
			var a := TAU * float(k) / 72.0
			var q: Vector2 = Vector2(here.x, here.z) + Vector2(cos(a), sin(a)) * float(r)
			if absf(q.x) < float(island.player_input.limit) - 25.0 and absf(q.y) < float(island.player_input.limit) - 25.0 and f.blocked_reason(Vector3(q.x, 0, q.y)) == "":
				click_at = Vector3(q.x, game.visual_ground(q.x, q.y), q.y)
				break
	check(click_at != Vector3.INF, "a level spot 50 to 150 m from the take-off was found for the click")
	if click_at == Vector3.INF:
		click_at = Vector3(here.x + 60.0, game.visual_ground(here.x + 60.0, here.z), here.z)
	island.player_input.set_destination(Vector2(click_at.x, click_at.z))
	island.ground_marks.move_marker(click_at)
	var dest_c = island.player_input.destination
	check(dest_c != null, "a click on the ground (on the ground) marks a place")
	var goal_c := Vector2.ZERO
	if dest_c != null:
		goal_c = dest_c
		check(island.ground_marks.move_visible(), "the mark is visible")
		var ev2 := InputEventKey.new()
		ev2.physical_keycode = KEY_SPACE
		ev2.pressed = true
		island._unhandled_input(ev2)
		check(f.pending_goal != null, "Space with a mark takes off to it (the order is remembered)")
		await play(2.0, {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0})
		check(f.active() and f.nav != null, "the creature jumped, flapped and is flying the order")
		check(island.ground_marks.move_visible(), "the mark stays visible in flight")
		check(island.player_input.destination == null, "the walk order is gone")
		await play(240.0, {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}, func(): return not f.active())
		var miss_c: float = f.last_order.get("miss", 1e9)
		print("order click+Space: mark ", goal_c, " landed ", Vector2(f.model.pos.x, f.model.pos.z), " miss ", miss_c)
		var ordered: Vector2 = f.last_order.get("goal", Vector2.INF)
		check(ordered.distance_to(goal_c) <= 25.0 and ordered != goal_a2, "the order flown is the click's mark (goal %s, mark %s)" % [ordered, goal_c])
		check(miss_c <= 3.0, "click then Space lands within 3 m of the mark (%.1f m, mark %.0f m from the take-off)" % [miss_c, goal_c.distance_to(Vector2(here.x, here.z))])
		await settle(10)
	var track_c := track.slice(track_c_start)
	# 4c. click, Space, then a key before the lift-off: the mark goes and nothing flies to it
	island._click_ground(false, cam_center)
	var ev3 := InputEventKey.new()
	ev3.physical_keycode = KEY_SPACE
	ev3.pressed = true
	island._unhandled_input(ev3)
	var canc0: int = f.orders_cancelled
	await play(0.15, {"flap": false, "dive": false, "pitch": 0.0, "turn": 1.0})
	check(f.nav == null and f.pending_goal == null, "a key during the take-off drops the remembered mark")
	await play(30.0, {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}, func(): return not f.active())
	await settle(10)
	track.clear()
	# 5. a second flight: order in the air, then a manual key cancels
	var here2: Vector3 = island.stage.sample(0).pos
	f.fly_to(Vector2(here2.x + fwd.x * 300.0, here2.z + fwd.z * 300.0))
	await play(3.0, {"flap": true, "dive": false, "pitch": 0.0, "turn": 0.0})
	check(f.nav != null and f.active(), "an order from the ground takes off and flies")
	var goal_b := _ground_at(origin.x - fwd.x * 100.0, origin.z - fwd.z * 100.0)
	island._click_ground(false, cam_center)
	f.order_to(goal_b)
	check(island.player_input.destination == null, "a click in flight orders no walk")
	var cancelled0: int = f.orders_cancelled
	await play(0.3, {"flap": true, "dive": false, "pitch": 0.0, "turn": 1.0})
	check(f.nav == null and f.orders_cancelled == cancelled0 + 1, "D cancels the order")
	await settle(20)
	check(not island.ground_marks.move_visible(), "the mark is cleared by the cancel")
	# 6. Space keeps flying with no order
	await play(1.0, {"flap": true, "dive": false, "pitch": 0.0, "turn": 0.0})
	check(f.active(), "Space flaps and keeps the flight going after a cancel (mode %s, agl %.1f, vy %.1f, v %.1f, stamina %.2f)" % [f.model.mode, f.altitude(), f.model.vel.y, f.model.vel.length(), f.model.stamina])
	# 7. a mark in the water: says so and flies to the nearest spot that works
	var sea_pt := Vector2.INF
	for r in range(150, 900, 30):
		for k in 24:
			var a := TAU * float(k) / 24.0
			var x: float = origin.x + cos(a) * r
			var z: float = origin.z + sin(a) * r
			if absf(x) < float(island.player_input.limit) - 20.0 and absf(z) < float(island.player_input.limit) - 20.0 and game.data.is_sea(game.data.cell_index(x, z)):
				sea_pt = Vector2(x, z)
				break
		if sea_pt != Vector2.INF:
			break
	if sea_pt != Vector2.INF:
		var plan: Dictionary = f.order_to(Vector3(sea_pt.x, 0.0, sea_pt.y))
		check(plan.moved and f.blocked_reason(Vector3(plan.goal.x, 0.0, plan.goal.y)) == "", "a mark in the sea is moved to the nearest spot that works (%.0f m away)" % plan.goal.distance_to(sea_pt))
		check(f.message.contains("land") or f.message.contains("aterriz"), "and the HUD says so: '%s'" % f.message)
	else:
		print("note: no sea cell found near the start; the sea mark was not tested here")
	# 8. infinite flight
	f.cancel_order(false)
	var FM = f.get_script()
	FM.infinite_flight = true
	f.cruise_style = "continuous"
	var low := 1.0
	await play(25.0, {"flap": true, "dive": false, "pitch": 0.0, "turn": 0.0}, func():
		low = minf(low, f.model.stamina)
		return not f.active())
	check(low == 1.0, "infinite flight: the stamina never drops while flapping (lowest %.2f)" % low)
	FM.infinite_flight = false
	f.cruise_style = "flapglide"
	f.keys_override = {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}
	await play(60.0, {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}, func(): return not f.active())
	_overhead("track_order.jpg", [Vector2(goal_a2.x, goal_a2.y)], track_a)
	if goal_c != Vector2.ZERO:
		_overhead("track_click_space.jpg", [goal_c], track_c)
	print("fly-click: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
