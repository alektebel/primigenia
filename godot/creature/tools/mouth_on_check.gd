extends SceneTree
## Mouth switch ON check. godot --path godot --script res://creature/tools/mouth_on_check.gd -- <outdir> [ids]
## Per creature: head close-up with the old mouth, then with Exemplars.NEW_MOUTH = true (jaw closed, jaw open), and a printed
## line: welded or collar, look name, jaw hook found, head-end parts. ids: the species json names or "starter:e_first".
const Ex := preload("res://creature/exemplars.gd")
const SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0, "acechalunas": .8, "babosa": .85, "merodeador": 1.0, "hatchling": 1.0, "e_first": 1.0, "a_grazer": 1.0, "b_runner": 1.0, "c_sprawler": 1.0, "d_knuckle": 1.0}
func _initialize() -> void:
	_run()

func _genome(id: String):
	var path := "res://game/data/starters/%s.json" % id if id.begins_with("e_") or id.contains("_") else "res://game/data/%s.json" % id
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _shot(stage, c: Creature, id: String, name: String, side: bool) -> void:
	var s: float = float(SCALE[id])
	var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
	var len: float = c.rest[0].distance_to(c.rest[Creature.NS - 1]) * s
	var hr := .15
	if c.rad.size() > Creature.NS - 1 - Creature.NC:
		hr = c.rad[Creature.NS - 1 - Creature.NC] * s
	var d := maxf(hr * 10.5, .9 * s) * (float(OS.get_environment("SHOT_ZOOM")) if OS.get_environment("SHOT_ZOOM") != "" else 1.0)
	var zm := float(OS.get_environment("SHOT_ZOOM")) if OS.get_environment("SHOT_ZOOM") != "" else 1.0
	if id == "garfio": d = 2.2 * zm
	if id == "acechalunas": d = 2.6 * zm
	if id == "zanco": d = 1.9 * zm
	stage.orbit(head + Vector3(0, .1 * s, 0), 1.5708 if side else .75, .15, d, 34.0)
	(await stage.capture(self, 4)).save_jpg("%s_%s.jpg" % [name, "side" if side else "q"], .9)

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var ids: Array = Array(a.slice(1))
	if ids.is_empty():
		ids = ["e_first", "a_grazer", "b_runner", "c_sprawler", "d_knuckle", "hatchling", "rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "merodeador"]
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(960, 540))
	for id in ids:
		for mode in ["old", "new"]:
			Ex.NEW_MOUTH = mode == "new"
			var c := Creature.new()
			stage.world_root.add_child(c)
			c.load_genome(_genome(id))
			c.scale = Vector3.ONE * float(SCALE[id])
			for i in 4:
				await process_frame
			var jaw: Node3D = null
			var types := []
			for p in c.parts:
				types.append(p.type)
				if p.hooks.has("jaw"):
					jaw = p.hooks.jaw
			if mode == "new":
				print("%s: parts=%s weld_part=%d look=%s jaw=%s" % [id, types, c._weld_part, c.bio.get("mouth", "?") if "bio" in c else "?", jaw != null])
			if mode == "old":
				await _shot(stage, c, id, "%s/%s-old" % [out, id], false)
			else:
				if jaw != null:
					jaw.rotation.x = .06
				await _shot(stage, c, id, "%s/%s-new-closed" % [out, id], false)
				if jaw != null:
					jaw.rotation.x = .6
					for i in 2:
						await process_frame
					await _shot(stage, c, id, "%s/%s-new-open" % [out, id], false)
					await _shot(stage, c, id, "%s/%s-new-open" % [out, id], true)
			c.queue_free()
			await process_frame
	Ex.NEW_MOUTH = false
	quit()
