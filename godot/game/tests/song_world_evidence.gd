extends SceneTree
# Evidence for the open-world song duel (docs/briefs/song-world.md): JPG stills of a duel in progress and of each animation, and the frames of a short clip.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 15 \
#       --path godot --script res://game/tests/song_world_evidence.gd -- <out dir> [duel,poses,video] [species id]
# duel: B near a calm creature, it stops and faces you, it sings, you echo (a bot presses the lanes with a human-sized error), trust fills. Prints the distance it kept.
# poses: every animation of the duel on the player and on the creature, five frames each.
# video: a flag, the duel also writes one JPG per rendered frame under <out>/frames (joined with ffmpeg).

const TerrainCache := preload("res://game/island/terrain_cache.gd")

var out_dir := ""
var game
var island: Node3D
var sui
var ui
var stage
var duel
var _frame := 0
var _capture_video := false
var _video_dir := ""
var _scenes: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func settle(frames: int) -> void:
	for i in frames:
		await process_frame
		_video_frame()

func ticks(n: int) -> void:
	var t0: int = stage.cur.tick
	var guard := 0
	while stage.cur.tick - t0 < n and guard < 20000:
		await process_frame
		_video_frame()
		guard += 1

func _video_frame() -> void:
	if not _capture_video:
		return
	_frame += 1
	if _frame > 700:
		return                                           # a clip of about 45 s
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	img.save_jpg(_video_dir.path_join("f%05d.jpg" % _frame), 0.8)

func grab() -> Image:
	await settle(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func shot(name: String) -> Image:
	var img := await grab()
	img.save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("wrote ", name)
	return img

func key_event(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e

func find_meadow() -> Vector3:
	var d = game.data
	var nest: Vector2 = island._nest
	var best := Vector3.INF
	var best_score := 1e9
	for r in range(25, 160, 10):
		for a in 36:
			var x: float = nest.x + cos(a * 10.0 * PI / 180.0) * float(r)
			var z: float = nest.y + sin(a * 10.0 * PI / 180.0) * float(r)
			var ok := true
			var worst_n := 1.0
			for dx in range(-24, 25, 6):
				for dz in range(-24, 25, 6):
					var k: int = d.cell_index(x + dx, z + dz)
					if d.river_class(k) > 0 or d.is_pond(k) or d.is_sea(k):
						ok = false
					worst_n = minf(worst_n, d.normal(x + dx, z + dz).y)
			if ok and worst_n > 0.985 and d.ground(x, z) > 4.0:
				var score := float(r) + (1.0 - worst_n) * 400.0
				if score < best_score:
					best_score = score
					best = Vector3(x, 0, z)
	return best

func relocate_player() -> void:
	var m := find_meadow()
	if m == Vector3.INF:
		return
	stage.debug_now({"op": 1, "id": 0, "x": m.x, "z": m.z})
	await ticks(4)
	island.chase.reset_behind()
	await settle(30)

func creature_ahead(sp: int, dist: float, side: float = 0.0) -> int:
	var id := -1
	for i in range(1, stage.cur.entities.size()):
		if int(stage.cur.entities[i].species) == sp and not bool(stage.cur.entities[i].dead):
			id = i
			break
	if id < 0:
		return -1
	var fwd: Vector3 = -island.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rgt := Vector3(-fwd.z, 0, fwd.x)
	var p: Vector3 = island.player_pos + fwd * dist + rgt * side
	stage.debug_now({"op": 1, "id": id, "x": p.x, "z": p.z})
	return id

func _gap(id: int) -> float:
	var p: Dictionary = stage.cur.entities[0]
	var e: Dictionary = stage.cur.entities[id]
	return Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length()

## The bot: presses each answer note when its time comes, with a human-sized error (a hash of the note, -60..+90 ms), a Miss now and then.
var _pressed := {}
func bot_step(error_seed: int) -> void:
	var s: Dictionary = stage.cur.get("song", {})
	if s.is_empty() or str(s.get("phase", "idle")) not in ["countin", "answer"]:
		return
	var now: float = float(s.now_ms) + float(stage.alpha()) * 100.0
	var lanes: Array = s.lanes
	var at: Array = s.at_ms
	for k in lanes.size():
		var key := "%d:%d" % [int(s.phrase), k]
		if _pressed.has(key):
			continue
		var h := int(hash("%d:%s" % [error_seed, key]) & 0xffff)
		var err := (h % 150) - 60                       # -60..+89 ms
		var lane := int(lanes[k])
		if h % 11 == 0:
			lane = (lane + 1) % 3                     # a wrong note
		if now >= float(at[k]) + float(err):
			_pressed[key] = true
			duel.press_lane(lane)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "/tmp/song-world"
	var scenes: PackedStringArray = (args[1] if args.size() > 1 and args[1] != "" else "duel").split(",")
	_scenes = scenes
	var sp: int = int(args[2]) if args.size() > 2 else 1
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 20000
	game.settings.weather = "midday"
	game.settings["language"] = "en"
	game.settings["first_loop"] = false
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 6000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	await settle(30)
	island = current_scene
	sui = island.stage_ui
	ui = sui.ui
	stage = game.stage
	duel = sui.duel
	ui.onboarding.enabled = false
	await relocate_player()
	for s in scenes:
		if s == "video":
			continue                                     # a flag: the duel also writes its frames
		if has_method("scene_" + s):
			await call("scene_" + s, sp)
		else:
			printerr("unknown scene ", s)
	quit()

# --- the duel -----------------------------------------------------------------------------------------------------

func scene_duel(sp: int) -> void:
	if "video" in _scenes:
		_video_dir = out_dir.path_join("frames")
		DirAccess.make_dir_recursive_absolute(_video_dir)
		_capture_video = true
	var id := creature_ahead(sp, 15.0, 2.0)
	print("duel: species ", sp, " entity ", id)
	if id < 0:
		return
	await ticks(6)
	print("before B: gap %.1f" % _gap(id))
	sui.arm_verb(&"befriend")                        # B: the nearest calm singer is engaged, no click needed
	await settle(6)
	await shot("duel_01_engage")
	var gap_max := 0.0
	var gap_after := 0.0
	var shots := {"sing": false, "answer": false, "combo": false, "bond": false}
	var t_end := Time.get_ticks_msec() + 420000
	var guard := 0
	while Time.get_ticks_msec() < t_end and guard < 6000:
		await process_frame
		_video_frame()
		guard += 1
		bot_step(7)
		var s: Dictionary = stage.cur.get("song", {})
		var phase := str(s.get("phase", "idle"))
		if duel.want and int(s.get("singer", 0)) == id:
			gap_after = _gap(id)
			gap_max = maxf(gap_max, gap_after)
		if phase == "sing" and not shots.sing and float(s.now_ms) > float(s.start_ms) + 0.6 * float(s.beat_ms):
			shots.sing = true
			await shot("duel_02_creature_sings")
		if phase == "answer" and not shots.answer and int(s.get("perfects", 0)) + int(s.get("goods", 0)) >= 1 and duel.highway.combo >= 1:
			shots.answer = true
			await shot("duel_03_you_echo")
		if duel.highway.combo >= 3 and not shots.combo:
			shots.combo = true
			await shot("duel_04_combo")
		if bool(stage.cur.entities[id].get("bonded", false)) and not shots.bond:
			shots.bond = true
			await settle(8)
			await shot("duel_05_bonded")
			break
	print("duel: the creature stayed within %.1f m of you for the whole duel (last %.1f m); trust %d; perfects %d goods %d; best combo %d" % [gap_max, gap_after,
		int(stage.cur.entities[id].get("trust", 0)), int(stage.cur.get("song", {}).get("perfects", 0)), int(stage.cur.get("song", {}).get("goods", 0)), duel.highway.best_combo])
	duel.leave()
	_capture_video = false

# --- the animations -----------------------------------------------------------------------------------------------

func crop_of(id: int, size: Vector2i) -> Image:
	var h = island.hosts[id]
	var c: Vector2 = island.camera.unproject_position(h.global_position + Vector3(0, h.height() * 0.5, 0))
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var r := Rect2i(Vector2i(c) - size / 2, size)
	r.position.x = clampi(r.position.x, 0, img.get_width() - size.x)
	r.position.y = clampi(r.position.y, 0, img.get_height() - size.y)
	return img.get_region(r)

## The five frames of one action on one body: trigger (or a stance), then a crop at 0, 0.15, 0.3, 0.5, 0.8 s.
func action_strip(id: int, action: String, stance: String) -> Array:
	var out := []
	island.duel_modes.clear()
	if stance != "":
		island.duel_modes[id] = stance
		await settle(18)
	if action != "":
		island.hosts[id].layer().trigger(action, {"amp": 1.0})
	var t0 := Time.get_ticks_msec()
	for at_ms in [0, 150, 300, 500, 800]:
		while Time.get_ticks_msec() - t0 < at_ms:
			await process_frame
		await RenderingServer.frame_post_draw
		out.append(crop_of(id, Vector2i(380, 300)))
	island.duel_modes.clear()
	await settle(10)
	return out

func scene_poses(sp: int) -> void:
	var id := creature_ahead(sp, 6.0, 1.5)
	if id < 0:
		return
	stage.debug_now({"op": 6, "a": 2})               # freeze the wild: the shots are about the bodies, not where they walk
	await ticks(6)
	island.chase.reset_behind()
	await settle(20)
	var rows := [
		["sing", "throat_pulse", "sing"], ["listen", "", "listen"], ["dance", "dance_step", ""], ["show_off", "show_off", ""],
		["mirror", "mirror", "listen"], ["bond_hop", "bond_hop", ""]]
	for who in [[id, "creature"], [0, "player"]]:
		for r in rows:
			var strip: Array = await action_strip(int(who[0]), str(r[1]), str(r[2]))
			var sheet := Image.create(380 * strip.size(), 300, false, Image.FORMAT_RGB8)
			for k in strip.size():
				sheet.blit_rect(strip[k], Rect2i(Vector2i.ZERO, Vector2i(380, 300)), Vector2i(380 * k, 0))
			var name := "pose_%s_%s" % [who[1], r[0]]
			sheet.save_jpg(out_dir.path_join(name + ".jpg"), 0.85)
			print("wrote ", name)
