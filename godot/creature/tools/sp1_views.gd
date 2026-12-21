extends SceneTree
## SP-1 look sheet: side, three-quarter, top and front view of each species body, in the game's lighting, one JPG per view.
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/sp1_views.gd -- <outdir> [genome_dir] [ids] [width]
## genome_dir "" = res://game/data. Same framing rule for old and new (fit to the body's own box), so the two sets compare by eye.
const SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0}
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var dir: String = a[1] if a.size() > 1 and a[1] != "" else "res://game/data"
	var ids: PackedStringArray = (a[2] if a.size() > 2 else "rondo,zanco,espinodo,garfio").split(",")
	var w := int(a[3]) if a.size() > 3 else 800
	var mode: String = a[4] if a.size() > 4 else "body"
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(w, w * 9 / 16))
	for id in ids:
		var c := Creature.new()
		stage.world_root.add_child(c)
		c.load_genome(JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [dir, id])))
		c.scale = Vector3.ONE * float(SCALE[id])
		for i in 5:
			await process_frame
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			for k in 8:
				lo = lo.min(box.get_endpoint(k))
				hi = hi.max(box.get_endpoint(k))
		if mode == "head":
			var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
			var hr: float = c.rad[Creature.NS - 1 - Creature.NC] * float(SCALE[id]) if c.rad.size() > Creature.NS - 1 - Creature.NC else .15
			var hd := maxf(hr * 8.0, .4)
			for v in [["head-side", PI * .5, .08], ["head-front", 0.0, .08], ["head-top", .35, 1.35], ["head-q34", .7, .25]]:
				stage.orbit(head + Vector3(0, hr * .1, 0), v[1], v[2], hd, 34.0)
				(await stage.capture(self, 3)).save_jpg("%s/%s-%s.jpg" % [out, id, v[0]], .92)
			c.queue_free()
			continue
		var mid := (lo + hi) * .5
		var r := maxf(maxf(hi.y - lo.y, hi.z - lo.z), hi.x - lo.x) * .5
		var d := r / tan(deg_to_rad(15.0)) * 1.15
		for v in [["side", PI * .5, .12], ["q34", .62, .3], ["top", .4, 1.15], ["front", 0.0, .12]]:
			stage.orbit(mid, v[1], v[2], d, 30.0)
			(await stage.capture(self, 3)).save_jpg("%s/%s-%s.jpg" % [out, id, v[0]], .9)
		c.queue_free()
	quit()
