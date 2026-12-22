extends SceneTree
# A251 / RULE-1: the game's own camera on the player at the nest, walking in the valley, in a fight and in the nest editor (software GL only).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 30 --path godot \
#     --script res://game/tests/a251_frames.gd -- out=/abs/dir [tag=name] [--genome=res://game/data/merodeador.json]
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
	await _shot("nest")

	# valley walk: open ground 30 m from the nest towards the valley, then walk on
	var p: Dictionary = stage.world.state().entities[0]
	var from := Vector2(float(p.x), float(p.z))
	var ahead := Vector2(-sin(island.chase.view_yaw), -cos(island.chase.view_yaw))
	for d in [14.0, 10.0, 18.0]:
		if stage.debug_now({"op": 1, "id": 0, "x": from.x + ahead.x * d, "z": from.y + ahead.y * d}) == 0:
			break
	stage.paused = false
	await settle(10)
	var q: Dictionary = stage.world.state().entities[0]
	island.player_input.set_destination(Vector2(float(q.x), float(q.z)) + ahead * 8.0)
	await settle(75)
	await _shot("walk")

	# fight with the raider
	island.player_input.clear_destination()
	stage.paused = true
	p = stage.world.state().entities[0]
	var me := Vector2(float(p.x), float(p.z))
	if me.distance_to(from) > 25.0:
		stage.debug_now({"op": 1, "id": 0, "x": from.x + ahead.x * 6.0, "z": from.y + ahead.y * 6.0})
		p = stage.world.state().entities[0]
		me = Vector2(float(p.x), float(p.z))
	var esp := -1
	var bd := 1e9
	var ents: Array = stage.world.state().entities
	for i in range(1, ents.size()):
		var e: Dictionary = ents[i]
		var dd := Vector2(float(e.x), float(e.z)).distance_to(me)
		if int(e.species) == 2 and not bool(e.dead) and dd > 25.0 and dd < bd:
			bd = dd
			esp = i
	# the raider is brought to 6 m in front of the player (debug teleport), so the fight stands on the same ground for both bodies
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 3.14]:
		var at: Vector2 = me + ahead.rotated(turn) * 6.0
		var rc: int = stage.debug_now({"op": 1, "id": esp, "x": at.x, "z": at.y})
		print("teleport rc ", rc)
		if rc == 0:
			break
	stage.paused = false
	await settle(5)
	stage.queue_order({"verb": 5, "target": esp, "move": 0})
	await settle(60)
	stage.paused = true
	var k := 0
	while int(stage.world.state().active) < 0 and k < 100:
		stage.step_ticks(5)
		k += 1
	print("fight active ", int(stage.world.state().active), " raider ", esp)
	stage.paused = false
	await settle(45)
	await _shot("fight")

	# the nest editor (the gate is skipped: the still only needs the screen)
	stage.paused = true
	var editor = preload("res://studio/ui/studio.gd").new()
	editor.nest_world = stage.world
	editor.nest_genome = island._genome
	island.editor_open = true
	var layer := CanvasLayer.new()
	layer.layer = 30
	island.add_child(layer)
	layer.add_child(editor)
	await settle(90)
	await _draw()
	root.get_viewport().get_texture().get_image().save_jpg("%s/editor-%s.jpg" % [_out, _tag], 0.88)
	print("SHOT editor-", _tag)
	quit()
