extends SceneTree
## Evidence for docs/briefs/body-parts-2.md: close crops of one front and one hind leg (side view) of a genome at rest, at the two stride
## extremes, deep fold (knee near 150 degrees), a half fold, and the whole body from a game-like camera. One JPG per genome and level.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --path godot --script res://creature/tools/leg_closeups.gd -- <level> <out.jpg> <genome.json>
## level = an F10 `joints` name: today | 75% | 55% | 40%.
const CELL := Vector2i(300, 300)
const POSES := ["rest", "stride fwd", "stride back", "half fold", "deep fold", "shoulder", "crouch", "game cam"]

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	CreatureJoints.set_level_name(a[0])
	var stage := CreaturePreview.new(self, CELL)
	var c := Creature.new()
	stage.world_root.add_child(c)
	var gs := ""
	if a[2].begins_with("seed:"):
		gs = JSON.stringify(CreatureFit.random_genome(int(a[2].substr(5))))
	elif a[2].begins_with("id:"):
		gs = JSON.stringify(load("res://creature/tools/realism_creatures.gd").genome(a[2].substr(3)))
	else:
		gs = FileAccess.get_file_as_string(a[2])
	var r := c.load_genome(gs)
	if not r["ok"]:
		push_error(r["error"])
		quit(1)
		return
	var zs := [1e9, -1e9]
	for n in c.genome["nodes"]:
		zs = [minf(zs[0], float(n["z"])), maxf(zs[1], float(n["z"]))]
	var blen: float = zs[1] - zs[0]
	var front = null
	var hind = null
	for l in c.legs:
		if l.side <= 0:
			continue
		if front == null or l.hip_local().z > front.hip_local().z:
			front = l
		if hind == null or l.hip_local().z < hind.hip_local().z:
			hind = l
	var rows := []
	for l in [front, hind]:
		var row := []
		for pose in POSES.size():
			var tl: float = l.total_length()
			var base: Vector3 = l.hip_local() + l.rest_foot - Vector3(0, l.width * .6, 0)
			var sole := base
			match pose:
				1: sole += Vector3(0, 0, tl * .38)
				2: sole += Vector3(0, 0, -tl * .38)
				3: sole = l.hip_local() + Vector3(0, -tl * .46, tl * .08)
				4: sole = l.hip_local() + Vector3(0, -tl * .2, tl * .1)
				5: sole = base
				6: sole = l.hip_local() + Vector3(0, -tl * .3, tl * .05)
			for m in c.legs:
				m.solve_local(m.hip_local() + m.rest_foot - Vector3(0, m.width * .6, 0), 0.0, 0.0, Basis())
			l.solve_local(sole, 0.0, 0.0, Basis())
			var g := Vector3(0, c.ground_offset, 0)
			if pose == 7:
				stage.orbit(CreaturePreview.mid_target(c), 0.9, 0.2, blen * 1.7 + 1.4, 42)
			elif pose == 5 or pose == 6:
				stage.orbit(l.hip + g, 0.85, 0.12, tl * .75 + .25, 42)
			else:
				var mid: Vector3 = (l.hip + l.ankle) * .5 + g
				stage.orbit(mid, 1.5708, 0.04, tl * 1.25 + .35, 42)
			row.append(await stage.capture(self, 3))
		rows.append(row)
	var sheet := Image.create(CELL.x * POSES.size(), CELL.y * 2, false, Image.FORMAT_RGB8)
	for y in rows.size():
		for x in POSES.size():
			var im: Image = rows[y][x]
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(x * CELL.x, y * CELL.y))
	sheet.save_jpg(a[1], .8)
	print("saved ", a[1])
	quit()
