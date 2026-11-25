extends SceneTree
# Cost of StageUI.pick_for_verb with 32 creatures around the player (ray march per candidate). Headless:
# nice -n 10 godot --headless --path godot --script res://game/tests/pick_cost.gd
const TerrainCache := preload("res://game/island/terrain_cache.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game = root.get_node("Game")
	game.persist_settings = false
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 900:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	for i in 30:
		await process_frame
	var sui = current_scene.stage_ui
	var st = game.stage
	var p: Dictionary = st.cur.entities[0]
	for i in 32:
		var a := TAU * i / 32.0
		st.debug_now({"op": 2, "a": 2 + i % 3, "x": p.x + cos(a) * (20.0 + i * 3.0), "z": p.z + sin(a) * (20.0 + i * 3.0)})
	for i in 40:
		await process_frame
	var n := 0
	for id in range(1, st.cur.entities.size()):
		var e: Dictionary = st.cur.entities[id]
		if Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length() <= 160.0:
			n += 1
	sui.verb = &"attack"
	var t0 := Time.get_ticks_usec()
	var runs := 200
	for i in runs:
		sui.pick_for_verb(Vector2(300 + i, 300))
	var per := float(Time.get_ticks_usec() - t0) / runs / 1000.0
	print("pick_for_verb: ", snappedf(per, 0.001), " ms per call with ", n, " creatures in range")
	quit()
