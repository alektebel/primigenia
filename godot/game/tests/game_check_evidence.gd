extends SceneTree
# QA-1: stills and clips of the REAL game (menu -> new game -> island), as a player starts it. Software GL, silent:
#   XDG_DATA_HOME=<isolated> LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy \
#     --resolution 1280x720 --path godot --script res://game/tests/game_check_evidence.gd -- <out dir> [steps]
# steps (comma list, default all): menu,start,species,walk. Frames go to <out>/<name>.png (convert to JPG afterwards); clips: <out>/clip_<species>/%04d.jpg
var out := ""
var game
var island

func _initialize() -> void:
	_run.call_deferred()

# Sim frames are not drawn (software GL is very slow): only the two frames before a still are.
func settle(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("wrote ", name)

func until_ms(cond: Callable, ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < ms:
		await process_frame
	return cond.call()

func scene_is(name: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and str(current_scene.get_script().resource_path).ends_with(name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var steps: PackedStringArray = (args[1] if args.size() > 1 else "menu,start,species,walk").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(640, 360) if "walk" in steps or "motion" in steps else Vector2i(960, 540)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.quality = "high"          # the owner's setting (their settings.cfg); "auto" would pick low under software GL
	game.settings.language = "es"
	var Scenario := load("res://devtools/scenario.gd")
	if FileAccess.file_exists("user://saves/slot1.json"):     # a copy of an old save placed in the isolated user dir
		DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
		for f in ["slot1.json", "slot1.cpstate"]:
			DirAccess.copy_absolute("user://saves/" + f, Scenario.save_dir + "/" + f)
	change_scene_to_file("res://game/main.tscn")
	if not await until_ms(func(): return scene_is("main_menu.gd") or scene_is("start_screen.gd"), 20000):
		print("FAIL: no menu, scene=", current_scene)
		quit(2)
		return
	print("menu scene: ", current_scene.get_script().resource_path, " genome label: ", current_scene.get("genome_label").text if current_scene.get("genome_label") != null else "-")
	for i in 3:
		await process_frame
	var ev := InputEventKey.new()         # skips the opening, as the screen asks ("Pulsa una tecla para saltar")
	ev.keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await settle(120)
	await shot("01_menu")
	var menu = current_scene
	if menu.get("continue_button") != null:
		print("continue button present: ", menu.continue_button != null)
		if menu.continue_button != null:
			menu.continue_button.pressed.emit()
			await settle(10)
			print("continue notice: ", menu.notice_label.text if menu.get("notice_label") != null else "-")
			await shot("01b_menu_continue_old_save")
	menu.play_button.pressed.emit()
	if not await until_ms(func(): return scene_is("island.gd") and game.stage != null, 240000):
		print("FAIL: island did not boot")
		quit(3)
		return
	island = current_scene
	print("island up; player genome name: ", island._genome.get("name", "?") if island.get("_genome") != null else "?")
	var setup: Dictionary = game.stage.world.get_setup()
	print("nest ", setup.nest, " wild count ", setup.wild.size())
	for i in setup.wild.size():
		var h = island.hosts.get(i + 1)
		print("  wild ", i + 1, " species ", setup.wild[i].species, " home ", Vector2(setup.wild[i].home_x, setup.wild[i].home_z), " body ", h.body.genome.get("name", "?") if h != null and h.body != null and h.body.get("genome") != null else "?", " scale ", h.get_meta("base_scale", 0) if h != null else 0)
	if "start" in steps:
		for k in 1:
			await settle(60 if k else 5)
			await shot("02_start_%d" % k)
	for i in range(1, game.stage.cur.entities.size()):
		var e: Dictionary = game.stage.cur.entities[i]
		if i <= 3 or e.get("family", false):
			print("  entity ", i, " species ", e.species, " family ", e.get("family", false))
	await _wait_ready()
	if "walk" in steps or "motion" in steps:     # clips: the owner's game has sun shadows off; a short far plane keeps software GL usable
		island.camera.far = 90.0
	if "start" in steps:
		await _closeup_player()
	if "probe" in steps:
		await _probe()
	if "pond" in steps:
		await _pond()
	if "species" in steps:
		await _species_stills()
	if "walk" in steps:
		await _walk_clips()
	if "motion" in steps:
		await _motion_stills()
	if "editor" in steps:
		await _editor()
	quit(0)

func _wait_ready() -> void:
	# the hatch sequence holds the sim; wait until the player can move (hatch_hold gone) or 60 s
	var t0 := Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = false
	while island.hosts[0].has_meta(&"hatch_hold") and Time.get_ticks_msec() - t0 < 90000:
		await process_frame
	RenderingServer.render_loop_enabled = true
	await settle(90)

func _closeup_player() -> void:
	game.stage.debug_now({"op": 6, "a": 3})       # god + AI off while the stills are taken
	await settle(10)
	await shot("03_player_chase")
	island.chase.set_zoom(0.0, true)
	await settle(25)
	await shot("04_player_closest")
	var cb := func() -> void:
		_look_at_host(island.hosts[0], 0.8, 2.4, 0.5)
	RenderingServer.frame_pre_draw.connect(cb)
	await shot("05_player_close")
	RenderingServer.frame_pre_draw.disconnect(cb)
	island.chase.set_zoom(island.chase.Z_CHASE, true)
	await settle(10)

# The wild bodies as the sim spawned them: a still of each one's host with a camera placed by hand at 4 m beside it.
func _look_at_host(h: Node3D, side: float, dist_k: float, up_k: float) -> void:
	var ab: AABB = h.body.rest_aabb()
	var sc: float = h.body.global_transform.basis.get_scale().x
	var r: float = maxf(ab.size.length() * sc * 0.5, 0.4)
	var p: Vector3 = h.global_position
	var mid := p + Vector3(0, ab.get_center().y * sc, 0)
	var dir := Vector3(sin(h.rotation.y + side), 0, cos(h.rotation.y + side))
	var c: Camera3D = island.camera
	var from := mid + dir * r * dist_k + Vector3(0, r * up_k, 0)
	# written straight to the RenderingServer: a Camera3D moved from frame_pre_draw would only be flushed after the draw
	var xf := Transform3D(Basis.looking_at(mid - from), from)
	RenderingServer.camera_set_transform(c.get_camera_rid(), xf)

# Move one wild animal (and the player, out of shot) to the open meadow by the nest, so trees and mounds do not hide it.
func _to_meadow(id: int) -> void:
	var nest: Vector2 = game.stage.world.get_setup().nest
	var at := nest + Vector2(-16, 14)
	game.stage.debug_now({"op": 1, "id": id, "x": at.x, "z": at.y})
	game.stage.debug_now({"op": 1, "id": 0, "x": at.x + 11.0, "z": at.y - 6.0})
	game.stage.step_ticks(3)

var _hold := Callable()

func _species_stills() -> void:
	var setup: Dictionary = game.stage.world.get_setup()
	var seen := {}
	game.stage.debug_now({"op": 6, "a": 3})       # god, AI off
	for i in setup.wild.size():
		var sp := int(setup.wild[i].species)
		if seen.has(sp):
			continue
		seen[sp] = true
		var h = island.hosts[i + 1]
		var name: String = ["rondo", "zanco", "espinodo", "garfio"][sp]
		var home := Vector2(h.global_position.x, h.global_position.z)
		# as a player meets it: at its own home, default chase camera
		game.stage.debug_now({"op": 1, "id": 0, "x": home.x - 9.0, "z": home.y})
		game.stage.step_ticks(3)
		await settle(20)
		await shot("12_%s_player_view" % name)
		_to_meadow(i + 1)
		await settle(20)
		if island.grass != null:
			island.grass.visible = false
		for v in [["10_%s_close", 0.7, 2.2, 0.7], ["11_%s_side", -1.5, 2.6, 0.45]]:
			var cb := func() -> void:
				_look_at_host(h, v[1], v[2], v[3])
			RenderingServer.frame_pre_draw.connect(cb)
			await shot(str(v[0]) % name)
			RenderingServer.frame_pre_draw.disconnect(cb)
		if island.grass != null:
			island.grass.visible = true
		game.stage.debug_now({"op": 1, "id": i + 1, "x": home.x, "z": home.y})

func _walk_clips() -> void:
	if island.grass != null:
		island.grass.visible = false
	var setup: Dictionary = game.stage.world.get_setup()
	var seen := {}
	game.stage.debug_now({"op": 6, "a": 1})       # god only: the wild walk their own way
	for i in setup.wild.size():
		var sp := int(setup.wild[i].species)
		if seen.has(sp):
			continue
		seen[sp] = true
		var h = island.hosts[i + 1]
		var name: String = ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"][clampi(sp, 0, 7)]
		var home := Vector2(h.global_position.x, h.global_position.z)
		game.stage.debug_now({"op": 1, "id": 0, "x": home.x - 9.0, "z": home.y})
		game.stage.step_ticks(3)
		await settle(10)
		var dir := out.path_join("clip_" + name)
		if DirAccess.dir_exists_absolute(dir) and DirAccess.get_files_at(dir).size() >= 16:
			continue
		DirAccess.make_dir_recursive_absolute(dir)
		var cb := func() -> void:
			_look_at_host(h, 1.3, 3.2, 1.0)
		RenderingServer.frame_pre_draw.connect(cb)
		for f in 16:
			game.stage.step_ticks(3)      # the sim is stepped by hand: it did not advance by itself in this harness
			await settle(2)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.85)
			# the player follows the animal so the sim keeps it in the active area
			if f % 12 == 11:
				var q := Vector2(h.global_position.x, h.global_position.z)
				game.stage.debug_now({"op": 1, "id": 0, "x": q.x - 10.0, "z": q.y})
		RenderingServer.frame_pre_draw.disconnect(cb)
		print("clip ", name, " done, moved ", snappedf(Vector2(h.global_position.x, h.global_position.z).distance_to(home), 0.1), " m")

func _find_editor(n: Node) -> Node:
	if n.get_script() != null and str(n.get_script().resource_path).ends_with("studio/ui/studio.gd"):
		return n
	for c in n.get_children():
		var f := _find_editor(c)
		if f != null:
			return f
	return null

func _motion(ed, pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	ed._mouse = pos
	ed._stage_motion(m)

# The nest editor as the game opens it (E at the nest), on the player's own starter.
func _editor() -> void:
	game.stage.debug_now({"op": 6, "a": 3})
	var nest: Vector2 = game.stage.world.get_setup().nest
	game.stage.debug_now({"op": 1, "id": 0, "x": nest.x + 1.0, "z": nest.y})
	game.stage.step_ticks(3)
	await settle(30)
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await settle(40)
	var ed := _find_editor(island)
	if ed == null:
		print("E did not open the editor; opening it through stage_ui")
		island.stage_ui.open_nest_editor()
		await settle(40)
		ed = _find_editor(island)
	if ed == null:
		print("FAIL: no editor (can_edit ", game.stage.world.state().get("parts", {}).get("can_edit", false), ")")
		return
	ed._idle = -1000.0
	await settle(20)
	await shot("20_editor_open")
	ed._yaw = PI / 2
	ed._pitch = 0.09
	ed.frame_creature()
	ed._idle = -1000.0
	await settle(20)
	var pts = ed.view.column.points
	print("editor vertebrae points ", pts.size(), " nodes ", ed.model.doc.nodes.size())
	var mid: Vector3 = pts[pts.size() / 2]
	_motion(ed, ed.camera.unproject_position(mid))
	await settle(20)
	await shot("21_editor_spine")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = ed.camera.unproject_position(mid)
	ed._stage_press(press)
	print("drag kind ", ed._drag.get("kind", "none"))
	for i in 8:
		_motion(ed, ed.camera.unproject_position(mid + Vector3(0, 0.05, 0.02) * (i + 1)))
		await settle(3)
	await shot("22_editor_spine_bent")
	ed._stage_release(press)
	await settle(10)
	var qp := Vector2.ZERO
	var cps = ed.view.column.points
	for k in range(cps.size() - 1, 1, -1):          # a vertebra that no part covers
		qp = ed.camera.unproject_position(cps[k])
		if ed._pick(qp).kind == "node":
			break
	var before: float = ed.model.doc.nodes.reduce(func(a, n): return a + float(n.r), 0.0)
	_motion(ed, qp)
	for i in 6:
		ed._stage_wheel(1.0, qp)
		await settle(3)
	print("scroll thickness: radius sum ", before, " -> ", ed.model.doc.nodes.reduce(func(a, n): return a + float(n.r), 0.0))
	await shot("23_editor_thick")
	ed._yaw = 0.785
	ed.frame_creature()
	await settle(10)
	for i in ed.model.doc.parts.size():
		var a: Dictionary = ed.view.part_anchor(i)
		if a.is_empty() or ed.camera.is_position_behind(a["pos"]):
			continue
		_motion(ed, ed.camera.unproject_position(a["pos"]))
		await settle(12)
		print("hover part ", ed.model.doc.parts[i].type)
		await shot("24_editor_hover_%d_%s" % [i, ed.model.doc.parts[i].type])
		if i >= 3:
			break

# A running turn (the player crowds a wild animal so it flees) and a death (debug KILL), for the self-collision fixes.
func _motion_stills() -> void:
	if island.grass != null:
		island.grass.visible = false
	var setup: Dictionary = game.stage.world.get_setup()
	# Garfio is the hunter: the player stands 12 m off and jumps sideways, so it runs and has to turn
	var g := -1
	var r := -1
	for i in setup.wild.size():
		if int(setup.wild[i].species) == 3 and g < 0:
			g = i
		if int(setup.wild[i].species) == 0 and r < 0:
			r = i
	var h = island.hosts[g + 1]
	game.stage.debug_now({"op": 6, "a": 1})
	game.stage.debug_now({"op": 1, "id": 0, "x": h.global_position.x + 5.0, "z": h.global_position.z})
	game.stage.step_ticks(3)
	await settle(3)
	var dir := out.path_join("run_garfio")
	DirAccess.make_dir_recursive_absolute(dir)
	var cb := func() -> void:
		_look_at_host(h, 1.3, 4.0, 1.4)
	RenderingServer.frame_pre_draw.connect(cb)
	var last := h.rotation.y as float
	var last_p: Vector3 = h.global_position
	for f in 20:
		game.stage.step_ticks(5)
		await settle(4)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.85)
		print("run garfio f ", f, " speed ", snappedf((h.global_position - last_p).length() / (6.0 / 30.0), 0.1), " turn ", snappedf(angle_difference(last, h.rotation.y), 0.01))
		last = h.rotation.y
		last_p = h.global_position
		if f % 6 == 2:
			var q := Vector2(h.global_position.x, h.global_position.z)
			var side := Vector2(cos(h.rotation.y), -sin(h.rotation.y)) * (9.0 if f % 12 == 2 else -9.0)
			game.stage.debug_now({"op": 1, "id": 0, "x": q.x + side.x, "z": q.y + side.y})
	RenderingServer.frame_pre_draw.disconnect(cb)
	# death: one Rondo alone in the meadow, the hunter sent home
	game.stage.debug_now({"op": 6, "a": 3})
	game.stage.debug_now({"op": 1, "id": g + 1, "x": setup.wild[g].home_x, "z": setup.wild[g].home_z})
	var rh = island.hosts[r + 1]
	_to_meadow(r + 1)
	await settle(20)
	var dd := out.path_join("death_rondo")
	DirAccess.make_dir_recursive_absolute(dd)
	var cb2 := func() -> void:
		_look_at_host(rh, 1.3, 3.2, 1.0)
	RenderingServer.frame_pre_draw.connect(cb2)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dd.path_join("0000.jpg"), 0.85)
	game.stage.debug_now({"op": 3, "id": r + 1})
	for f in 14:
		game.stage.step_ticks(5)
		await settle(4)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dd.path_join("%04d.jpg" % (f + 1)), 0.85)
	RenderingServer.frame_pre_draw.disconnect(cb2)

# The nest pond (0, 40), level 44.8 m (docs/briefs/water-look-result.md).
func _pond() -> void:
	game.stage.debug_now({"op": 6, "a": 3})
	game.stage.debug_now({"op": 1, "id": 0, "x": 0.0, "z": 22.0})
	game.stage.step_ticks(3)
	await settle(30)
	var cb := func() -> void:
		var from := Vector3(7.0, 52.0, 28.0)
		RenderingServer.camera_set_transform(island.camera.get_camera_rid(), Transform3D(Basis.looking_at(Vector3(0.0, 44.0, 41.0) - from), from))
	RenderingServer.frame_pre_draw.connect(cb)
	await shot("30_pond")
	RenderingServer.frame_pre_draw.disconnect(cb)

# Which wild animals move by themselves, and do they when the player stands close (headless is enough).
func _probe() -> void:
	var setup: Dictionary = game.stage.world.get_setup()
	for i in setup.wild.size():
		if int(setup.wild[i].species) != 0:
			continue
		game.stage.debug_now({"op": 6, "a": 3})
		_to_meadow(i + 1)
		var h = island.hosts[i + 1]
		await settle(10)
		var before: float = h.body.global_position.y
		var r = game.stage.debug_now({"op": 3, "id": i + 1})
		game.stage.step_ticks(5)
		for k in 90:
			await process_frame
		var e: Dictionary = game.stage.cur.entities[i + 1]
		print("probe kill rc ", r, " dead ", e.get("dead"), " meat ", e.get("meat"), " body y ", before, " -> ", h.body.global_position.y, " roll ", h.body.rotation, " layer ", h.layer())
		break
