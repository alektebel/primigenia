extends SceneTree
## A251 / RULE-1 size sheet: the OLD starter (64 cm), the NEW starter (51 cm) and one valley species at its game scale, in ONE scene and ONE camera, so the sizes compare by eye.
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/a251_cast.gd -- <outdir> <old_starter.json> [width=640] [frames=0]
## Writes <outdir>/<species>-side.jpg and <species>-q34.jpg; with frames > 0 also <outdir>/<species>-turn/NNN.jpg, one turn of the camera round the group.
const SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0}
const NEW_STARTER := "res://game/data/starters/e_first.json"
const GAP := 2.3

func _initialize() -> void:
	_run.call_deferred()

func _load(c: Creature, path: String, sc: float) -> void:
	c.load_genome(JSON.parse_string(FileAccess.get_file_as_string(path)))
	c.scale = Vector3.ONE * sc

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var old_path := a[1]
	var w := int(a[2]) if a.size() > 2 else 640
	var frames := int(a[3]) if a.size() > 3 else 0
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(w, w * 9 / 16))
	var only := a[4] if a.size() > 4 else ""
	for id in SCALE.keys():
		if only != "" and id != only:
			continue
		var group: Array = []
		var z := GAP
		for spec in [[old_path, 1.0], [NEW_STARTER, 1.0], ["res://game/data/%s.json" % id, float(SCALE[id])]]:
			var c := Creature.new()
			stage.world_root.add_child(c)
			_load(c, spec[0], spec[1])
			c.position = Vector3(0, 0, z)
			z -= GAP
			group.append(c)
		for k in 6:
			await process_frame
		var target := Vector3(0, 1.3 if id == "zanco" else 0.55, 0)   # Zanco is tall: the camera stands farther back
		var dist := 12.0 if id == "zanco" else 7.6
		stage.orbit(target, PI * .5, .06, dist, 30.0)
		(await stage.capture(self, 3)).save_jpg("%s/%s-side.jpg" % [out, id], .9)
		stage.orbit(target, 0.62, .2, dist, 30.0)
		(await stage.capture(self, 3)).save_jpg("%s/%s-q34.jpg" % [out, id], .9)
		if frames > 0:
			var d := "%s/%s-turn" % [out, id]
			DirAccess.make_dir_recursive_absolute(d)
			for f in frames:
				stage.orbit(target, PI * .5 + TAU * float(f) / float(frames), .16, dist, 30.0)
				(await stage.capture(self, 1)).save_jpg("%s/%03d.jpg" % [d, f], .88)
		for c in group:
			c.queue_free()
		await process_frame
	quit()
