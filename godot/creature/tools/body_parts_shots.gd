extends SceneTree
## Evidence for docs/briefs/body-parts.md: one contact sheet per F10 `joints` level of a body at rest, at the two stride extremes
## and with the knee folded (foot lifted), side view, plus a front close-up of the shoulders.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --path godot --script res://creature/tools/body_parts_shots.gd -- <level> <out_dir> <genome.json>...
const CELL := Vector2i(560, 380)

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	CreatureJoints.set_level_name(a[0])
	DirAccess.make_dir_recursive_absolute(a[1])
	var stage := CreaturePreview.new(self, CELL)
	var rows := []
	for gi in range(2, a.size()):
		var c := Creature.new()
		stage.world_root.add_child(c)
		var r := c.load_genome(FileAccess.get_file_as_string(a[gi]))
		if not r["ok"]:
			push_error(r["error"])
			continue
		var zs := [1e9, -1e9]
		for n in c.genome["nodes"]:
			zs = [minf(zs[0], float(n["z"])), maxf(zs[1], float(n["z"]))]
		var dist: float = (zs[1] - zs[0]) * 1.7 + 0.7
		var row := []
		for pose in 4:
			for l in c.legs:
				var sole: Vector3 = l.hip_local() + l.rest_foot - Vector3(0, l.width * .6, 0)
				var tl: float = l.total_length()
				match pose:
					1: sole += Vector3(0, 0, tl * .38)
					2: sole += Vector3(0, 0, -tl * .38)
					3: sole += Vector3(0, tl * .42, tl * .05)
				l.solve_local(sole, 0.0, 0.0, Basis())
			stage.orbit(CreaturePreview.mid_target(c), 1.45, 0.08, dist, 42)
			row.append(await stage.capture(self, 3))
		stage.orbit(CreaturePreview.mid_target(c) + Vector3(0, 0, -(zs[1] - zs[0]) * .12), 0.35, 0.12, dist * .6, 42)
		for l in c.legs:
			l.solve_local(l.hip_local() + l.rest_foot - Vector3(0, l.width * .6, 0), 0.0, 0.0, Basis())
		row.append(await stage.capture(self, 3))
		rows.append(row)
		c.queue_free()
	var sheet := Image.create(CELL.x * 5, CELL.y * rows.size(), false, Image.FORMAT_RGB8)
	for y in rows.size():
		for x in 5:
			var im: Image = rows[y][x]
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(x * CELL.x, y * CELL.y))
	var path := "%s/sheet_%s.jpg" % [a[1], a[0].replace("%", "pct")]
	sheet.save_jpg(path, .8)
	print("saved ", path)
	quit()
