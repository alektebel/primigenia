extends SceneTree
# Diagnosis for the owner's notes b8dde2/6ab42a/70bc78/e1a940: what the verb hover picks. -- <notes dir>
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Scenario := preload("res://devtools/scenario.gd")
const NOTES := {"b8dde2": "20261125-004849-b8dde2", "6ab42a": "20261125-005502-6ab42a", "70bc78": "20261125-005444-70bc78", "e1a940": "20261125-010517-e1a940"}
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920, 990)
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
	var island = current_scene
	var sui = island.stage_ui
	for nm in NOTES:
		var base: String = dir.path_join(NOTES[nm])
		var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("note.json")))
		var parsed := Scenario.read(base.path_join("scenario"))
		if not parsed.ok:
			print(nm, " READ FAIL ", parsed.error)
			continue
		var err: String = island.load_scenario(parsed)
		print("== ", nm, " load: '", err, "'")
		for i in 20:
			await process_frame
		var cam: Camera3D = island.camera
		island.chase_enabled = false
		var c: Dictionary = note.meta.camera
		cam.global_position = Vector3(c.pos[0], c.pos[1], c.pos[2])
		cam.global_rotation = Vector3(deg_to_rad(c.angle_deg[0]), deg_to_rad(c.angle_deg[1]), 0.0)
		for i in 10:
			await process_frame
		var st = game.stage
		var ents: Array = st.cur.entities
		var p: Dictionary = ents[0]
		for id in range(1, ents.size()):
			var e: Dictionary = ents[id]
			var d := Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length()
			var host = island.hosts.get(id)
			var an: Dictionary = sui._anchor(id)
			var sp := Vector2.INF
			if not an.is_empty():
				sp = cam.unproject_position(an.pos + Vector3(0, an.height, 0))
			var cinfo: Dictionary = sui.info_for(id)
			print(" id ", id, " name '", cinfo.name, "' species ", e.species, " dead ", e.get("dead", false), " dist_player ", snappedf(d, 0.1), " pos ", snappedf(float(e.x), 0.1), ",", snappedf(float(e.z), 0.1),
				" host ", host != null, " vis ", (host.is_visible_in_tree() if host else "-"), " hostpos ", (host.global_position if host else "-"), " head_px ", sp, " cousin_gen ", e.get("cousin_generation", 0), " cam_dist ", snappedf(cam.global_position.distance_to(Vector3(float(e.x), cam.global_position.y, float(e.z))), 0.1))
		print(" player ", p.x, ",", p.z, " cam ", cam.global_position, " locked ", sui.locked_id, " marker lock ", sui.ui.marker.locked_id, " selected ", sui.ui.selected.get("id", -1))
		var hits := {}
		for gx in range(0, 1920, 40):
			for gy in range(0, 990, 40):
				var r: int = sui.pick_for_verb(Vector2(gx, gy), &"attack")
				if r > 0:
					hits[r] = hits.get(r, 0) + 1
		print(" grid picks ", hits)
		sui.verb = &"attack"
		sui._verb_hover()
		print(" hover_id ", sui.hover_id, " marker hover ", sui.ui.marker.hover_id, " label '", sui.ui.marker.hover_label, "'")
	quit()
