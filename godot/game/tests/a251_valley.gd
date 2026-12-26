extends SceneTree
# A251 / RULE-1 evidence, in the real game on the seed-1 valley (real C world, real island, software GL only).
#   clip:   an Espinodo walks (player far away), then the player steps into its ground and it chases. Fixed side camera that follows it. Run with --write-movie.
#   stills: the game's own camera on the starter at the nest, then in a fight with an Espinodo.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 30 --path godot \
#     [--write-movie out.avi] --script res://game/tests/a251_valley.gd -- mode=clip|stills out=/abs/dir [frames=720]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const V_HEADING := 3

var game
var island
var stage
var sui
var _heading := Vector2.ZERO
var _out := "/tmp/a251"
var _mode := "clip"
var _frames := 480
var _start_tick := 885
var _chase := false   # chase=1: the player is put 14 m from the raider, towards the nest, so it goes after it

func _initialize() -> void:
	_go.call_deferred()

func st() -> Dictionary:
	return stage.world.state()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func _provider() -> Dictionary:
	if _heading != Vector2.ZERO:
		return {"verb": V_HEADING, "hx": int(_heading.x * 32767.0), "hz": int(_heading.y * 32767.0), "run": 0}
	return {"verb": 1}

func _find_espinodo() -> int:
	var best := -1
	var bd := 1e9
	var p0: Dictionary = st().entities[0]
	for i in range(1, st().entities.size()):
		var e: Dictionary = st().entities[i]
		var dd := Vector2(float(e.x) - float(p0.x), float(e.z) - float(p0.z)).length()
		if int(e.species) == 2 and not bool(e.dead) and dd < bd:
			bd = dd
			best = i
	return best

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [_out, name], 0.9)
	print("SHOT ", name)

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			_mode = a.trim_prefix("mode=")
		elif a.begins_with("out="):
			_out = a.trim_prefix("out=")
		elif a.begins_with("frames="):
			_frames = int(a.trim_prefix("frames="))
		elif a.begins_with("chase="):
			_chase = a.trim_prefix("chase=") == "1"
		elif a.begins_with("start="):
			_start_tick = int(a.trim_prefix("start="))
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(640, 360)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 0
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = 1
	var params := TerrainCache.game_params(1, "greybox")
	var entry := TerrainCache.load_entry(params)
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 900:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	await settle(30)
	island = current_scene
	stage = game.stage
	sui = island.stage_ui
	stage.paused = true
	stage.debug_now({"op": 6, "a": 1})   # god mode only: the wild AI stays on
	await _raid()
	quit()

func _cam(esp: int, side: Vector3, focus_extra: Vector3) -> void:
	var p: Dictionary = st().entities[0]
	var e: Dictionary = st().entities[esp]
	var a := Vector3(float(p.x), game.ground(float(p.x), float(p.z)), float(p.z))
	var b := Vector3(float(e.x), game.ground(float(e.x), float(e.z)), float(e.z))
	var mid := (a + b) * 0.5 + Vector3.UP * 0.5 + focus_extra
	island.camera.fov = 42.0
	island.camera.position = mid + side * 12.0 + Vector3.UP * 2.2
	island.camera.look_at(mid)

func _raid() -> void:
	await settle(30)
	await _shot("nest")
	stage.step_ticks(int(_start_tick))
	print("TICK after step ", int(st().tick), " entities ", st().entities.map(func(e): return [int(e.species), snappedf(float(e.x), 0.1), snappedf(float(e.z), 0.1), bool(e.dead)]))
	var p: Dictionary = st().entities[0]
	var esp := -1
	var bd := 1e9
	for i in range(1, st().entities.size()):
		var e: Dictionary = st().entities[i]
		var dd := Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length()
		if int(e.species) == 2 and not bool(e.dead) and dd > 25.0 and dd < bd:   # nearer species-2 bodies are the siblings
			bd = dd
			esp = i
	print("raider #", esp, " at ", bd, " m")
	if _chase:
		var r: Dictionary = st().entities[esp]
		var back := (Vector2(float(p.x), float(p.z)) - Vector2(float(r.x), float(r.z))).normalized()
		for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 3.14]:
			var at: Vector2 = Vector2(float(r.x), float(r.z)) + back.rotated(turn) * 14.0
			var rc: int = stage.debug_now({"op": 1, "id": 0, "x": at.x, "z": at.y})
			print("teleport rc ", rc)
			if rc == 0:
				break
		stage.step_ticks(1)
	island.chase_enabled = false
	var a := Vector2(float(st().entities[0].x), float(st().entities[0].z))
	var b := Vector2(float(st().entities[esp].x), float(st().entities[esp].z))
	var line3 := Vector3((a - b).x, 0, (a - b).y).normalized()
	var side := line3.cross(Vector3.UP).normalized()
	stage.paused = false
	var hist: Array = []
	var f := 0
	var speeds: Array = []
	while f < _frames:
		var s: Dictionary = st()
		var ee: Dictionary = s.entities[esp]
		var cur := Vector2(float(ee.x), float(ee.z))
		hist.append([int(s.tick), cur])
		var v := 0.0
		if hist.size() > 20:
			var h0: Array = hist[hist.size() - 21]
			var dt := float(int(s.tick) - int(h0[0])) * 0.1
			if dt > 0.0:
				v = cur.distance_to(h0[1]) / dt
		speeds.append(v)
		if f % 20 == 0:
			var pe: Dictionary = s.entities[0]
			print("f%d tick %d active %d gap %.1f speed %.2f hp %.0f" % [f, int(s.tick), int(s.active), Vector2(float(pe.x), float(pe.z)).distance_to(cur), v, float(ee.hp)])
		if int(s.active) >= 0:
			break
		var pos3 := Vector3(cur.x, game.ground(cur.x, cur.y), cur.y)
		island.camera.fov = 40.0
		var aim := pos3
		var back_m := 7.5
		if _chase:   # both bodies in frame: aim between them, farther the wider the gap
			var me: Dictionary = s.entities[0]
			var mp := Vector3(float(me.x), game.ground(float(me.x), float(me.z)), float(me.z))
			aim = pos3.lerp(mp, 0.5)
			side = (mp - pos3).normalized().cross(Vector3.UP).normalized() if f == 0 else side
			back_m = clampf(pos3.distance_to(mp) * 0.9, 6.0, 16.0)
		island.camera.position = aim + side * back_m + Vector3.UP * 2.2
		island.camera.look_at(aim + Vector3.UP * 0.5)
		f += 1
		await process_frame
	var sp: Array = speeds.filter(func(x): return x > 0.05)
	print("RAID frames ", f, " fight active ", int(st().active), " moving samples ", sp.size(), " mean m/s ", _mean(sp), " max ", (sp.max() if sp.size() > 0 else 0))
	island.chase_enabled = true
	stage.paused = true
	var k := 0
	while int(st().active) < 0 and k < 100:
		stage.step_ticks(5)
		k += 1
	print("FIGHT tick ", int(st().tick), " active ", int(st().active))
	stage.paused = false
	await settle(30)
	await _shot("fight")
	await settle(60)
	await _shot("fight2")

func _mean(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for x in a:
		s += float(x)
	return s / float(a.size())
