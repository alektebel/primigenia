extends SceneTree
## sheet.gd <out.jpg> <gap_max> <cols> <body>...   body = starter name | zoo id | seed:N ; one shoulder-camera cell per body
const Creatures := preload("res://creature/tools/realism_creatures.gd")
const CELL := Vector2i(300, 300)
func _initialize() -> void:
	_run.call_deferred()
func _genome(b: String) -> Dictionary:
	if b.begins_with("seed:"):
		return CreatureFit.random_genome(int(b.substr(5)))
	if b in ["a_grazer", "b_runner", "c_sprawler", "d_knuckle"]:
		return JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/%s.json" % b))
	if b == "merodeador":
		return JSON.parse_string(FileAccess.get_file_as_string("res://game/data/merodeador.json"))
	return Creatures.genome(b)
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	CreatureParts.root_rule = a[1] == "on"
	var cols := int(a[2])
	var bodies := a.slice(3)
	var stage := CreaturePreview.new(self, CELL)
	var cells := []
	for b in bodies:
		var c := Creature.new()
		stage.world_root.add_child(c)
		var r := c.load_genome(JSON.stringify(_genome(b)))
		if not r["ok"]:
			push_error(r["error"]); quit(1); return
		var l = null
		for m in c.legs:
			if m.side > 0 and (l == null or (m.hip_marker.get_node_or_null("haunch") != null and l.hip_marker.get_node_or_null("haunch") == null)):
				l = m
		for m in c.legs:
			m.solve_local(m.hip_local() + m.rest_foot - Vector3(0, m.width * .6, 0), 0.0, 0.0, Basis())
		var tl: float = l.total_length()
		var g := Vector3(0, c.ground_offset, 0)
		stage.orbit(l.hip + g, 0.85, 0.12, tl * .75 + .25, 42)
		cells.append(await stage.capture(self, 3))
		print(b, " haunch=", l.hip_marker.get_node_or_null("haunch") != null, " gap=", str(CreatureParts.root_colour_gap(c.genome["skin"], clampf(cos(float(l.part["ang"])) + CreatureParts.SHADE_SHIFT, -1.0, 1.0))))
		c.queue_free()
		await process_frame
	var rows := (cells.size() + cols - 1) / cols
	var sheet := Image.create(CELL.x * cols, CELL.y * rows, false, Image.FORMAT_RGB8)
	for i in cells.size():
		var im: Image = cells[i]
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % cols) * CELL.x, (i / cols) * CELL.y))
	sheet.save_jpg(a[0], .75)
	print("saved ", a[0])
	quit()
