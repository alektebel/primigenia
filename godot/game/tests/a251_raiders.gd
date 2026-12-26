extends SceneTree
# A251 / RULE-1 option A: the raider guard and leader (80 % size) beside the starter, from a fixed side camera (software GL only).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 30 --path godot \
#     --script res://game/tests/a251_raiders.gd -- out=/abs/dir [tag=name] [--genome=res://game/data/merodeador.json]
# Prints, per still, where the player's feet and head fall on screen and every other body cut by the frame edge.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
var game
var island
var stage
var _out := "/tmp/a251"
var _tag := "starter"

func _initialize() -> void:
	_go.call_deferred()

# Frames between stills are not drawn (software GL takes seconds a frame on a busy machine); the camera and the sim run the same.
func settle(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame

func _draw() -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	await _draw()
	root.get_viewport().get_texture().get_image().save_jpg("%s/%s-%s.jpg" % [_out, name, _tag], 0.88)
	var cam: Camera3D = island.camera
	var vp := root.get_viewport().get_visible_rect().size
	var h = island.hosts[0]
	var feet := cam.unproject_position(h.global_position)
	var head := cam.unproject_position(h.global_position + Vector3.UP * h.height())
	var cut: Array = []
	for k in island.hosts:
		var o = island.hosts[k]
		var q: Vector3 = o.global_position
		if k == 0 or not o.visible or cam.is_position_behind(q) or cam.global_position.distance_to(q) > 25.0:
			continue
		var f := cam.unproject_position(q)
		var t := cam.unproject_position(q + Vector3.UP * o.height())
		if f.y > vp.y and t.y < vp.y and f.x > 0.0 and f.x < vp.x:
			cut.append(k)
	print("SHOT %s-%s height=%.2f boom=%.2f z=%.3f feet=%.2f head=%.2f (share of frame height) cut_by_bottom=%s" % [name, _tag, h.height(), float(island.chase.boom), island.chase.z, feet.y / vp.y, head.y / vp.y, cut])

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.trim_prefix("out=")
		elif a.begins_with("tag="):
			_tag = a.trim_prefix("tag=")
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(960, 540)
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
	for i in 20000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	await settle(40)
	island = current_scene
	stage = game.stage
	stage.paused = true
	stage.debug_now({"op": 6, "a": 1})
	await settle(20)
	var ents: Array = stage.world.state().entities
	var p: Dictionary = ents[0]
	var me := Vector2(float(p.x), float(p.z))
	var fwd := Vector2(float(p.get("fx", 0.0)), float(p.get("fz", 1.0)))
	var picks: Array = []
	for i in range(1, ents.size()):
		print("ent ", i, " species ", ents[i].species, " radius ", ents[i].radius_cm)
	for want in [48, 67, 42]:
		for i in range(1, ents.size()):
			if int(ents[i].species) == 2 and int(ents[i].radius_cm) == want:
				picks.append(i)
				break
	# a flat spot 12 m from the nest, the three raiders in a row beside the player
	var base := me + Vector2(0.0, -12.0)
	stage.debug_now({"op": 1, "id": 0, "x": base.x, "z": base.y})
	for n in picks.size():
		var rc: int = stage.debug_now({"op": 1, "id": picks[n], "x": base.x + [1.6, 3.6, -1.6][n], "z": base.y})
		print("teleport raider ", picks[n], " radius ", ents[picks[n]].radius_cm, " rc ", rc)
	island.chase_enabled = false
	stage.paused = false
	await settle(20)
	stage.paused = true
	await settle(20)
	island.chase_enabled = false
	var st: Dictionary = stage.world.state()
	for n in [0] + picks:
		var h = island.hosts[n]
		var q: Vector3 = h.global_position
		print("body ", n, " radius_cm ", st.entities[n].radius_cm, " height ", h.height(), " y ", q.y, " ground ", game.ground(q.x, q.z))
	island.stage_ui.ui.visible = false
	var mid := Vector3(base.x + 1.0, game.ground(base.x + 1.0, base.y), base.y)
	var k := 0
	for side in [Vector3(0.0, 1.1, 5.2), Vector3(2.8, 1.6, 4.4), Vector3(0.0, 0.5, 4.6)]:
		island.camera.fov = 45.0
		island.camera.position = mid + side
		island.camera.look_at(mid + Vector3.UP * 0.55)
		await _draw()
		root.get_viewport().get_texture().get_image().save_jpg("%s/raiders%d.jpg" % [_out, k], 0.9)
		k += 1
	quit()
