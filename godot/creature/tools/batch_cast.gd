extends SceneTree
## Cast sheet stills (batch-2): every creature at its in-game scale seen from the side by the SAME camera (one scale), and a three-quarter head close-up.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/batch_cast.gd -- <outdir> <name=res-path=scale[=side camera distance, default 11]>...
## Writes <outdir>/<name>-side.jpg, <name>-q34.jpg (whole body, three-quarter, fitted to its own box) and <name>-head.jpg. Look only; software GL in the agent runs.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(640, 480))
	for i in range(1, a.size()):
		var f := a[i].split("=")
		var c := Creature.new()
		stage.world_root.add_child(c)
		c.load_genome(JSON.parse_string(FileAccess.get_file_as_string(f[1])))
		var sc := float(f[2])
		c.scale = Vector3.ONE * sc
		for k in 5:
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
		var mid := (lo + hi) * .5
		var dist := float(f[3]) if f.size() > 3 else 11.0
		stage.orbit(Vector3(mid.x, 1.45 * dist / 11.0, mid.z), PI * .5, .08, dist, 30.0)
		(await stage.capture(self, 3)).save_jpg("%s/%s-side.jpg" % [out, f[0]], .9)
		var r := maxf(maxf(hi.y - lo.y, hi.z - lo.z), hi.x - lo.x) * .5
		stage.orbit(mid, .62, .3, r / tan(deg_to_rad(15.0)) * 1.15, 30.0)
		(await stage.capture(self, 3)).save_jpg("%s/%s-q34.jpg" % [out, f[0]], .9)
		var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
		var hr: float = c.rad[Creature.NS - 1 - Creature.NC] * sc if c.rad.size() > Creature.NS - 1 - Creature.NC else .15
		var hd := maxf(hr * 8.0, .4)
		stage.orbit(head + Vector3(0, hr * .1, 0), .7, .25, hd, 34.0)
		(await stage.capture(self, 3)).save_jpg("%s/%s-head.jpg" % [out, f[0]], .92)
		c.queue_free()
	quit()
