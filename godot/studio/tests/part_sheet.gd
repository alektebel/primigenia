extends SceneTree
## ALPHA-4 item 4: contact sheet of every part in the table, each alone on the Hatchling body, same light, same camera direction (distance fitted to the part).
## Also writes <out>/part_sheet.tsv: id, category, source, file, triangles, aabb.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x1240 --path godot --script res://studio/tests/part_sheet.gd -- <out_dir>
const Studio := preload("../ui/studio.gd")
const COLS := 8
const TW := 200
const TH := 150
var ui
var m
var out := "/tmp"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	ui = Studio.new()
	root.add_child(ui)
	await _frames(8)
	m = ui.model
	ui.set_palette_open(false)
	var tiles: Array = []
	var rows: Array = ["id\tcategory\tsource\tfile\ttriangles\textent_m"]
	for p in m.parts_db.parts:
		var id: String = p["id"]
		m.new_from_seed("Hatchling")
		m.doc["parts"].clear()
		var i: int = m.add_part(id)
		m.select(-1)
		await _frames(6)
		var meshes: Array = ui.view._part_meshes(i)
		var box := AABB()
		var first := true
		var tris := 0
		for mi in meshes:
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
			tris += _tris((mi as MeshInstance3D).mesh)
		if first:
			box = AABB(Vector3.ZERO, Vector3.ONE * .2)
		var span := maxf(box.size.length(), .45)
		ui._idle = 0.0
		ui._yaw = .785
		ui._pitch = .25
		var c0 := box.get_center()
		var shift := Vector3(cos(ui._yaw - 0.0), 0, -sin(ui._yaw)) * span * 1.6 * .17   # the editor camera looks a bit left of its target
		var c := c0 + shift
		ui._target = c
		ui._target_goal = c
		ui._spine_mid = c
		ui._dist = span * 1.6
		ui._dist_goal = ui._dist
		await _frames(3)
		var img: Image = ui.viewport.get_texture().get_image()
		tiles.append([id, p["category"], img, tris])
		rows.append("%s\t%s\t%s\t%s\t%d\t%.2f" % [id, p["category"], p.get("source", ""), p.get("file", ""), tris, span])
	FileAccess.open(out.path_join("part_sheet.tsv"), FileAccess.WRITE).store_string("\n".join(rows) + "\n")
	# compose
	ui.queue_free()
	await _frames(2)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sheet := Control.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(.1, .12, .14)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.add_child(bg)
	root.add_child(sheet)
	for k in tiles.size():
		var t: Array = tiles[k]
		var x := (k % COLS) * TW
		var y := (k / COLS) * (TH + 18)
		var im: Image = t[2]
		var crop: Image = im.duplicate()
		crop.resize(TW - 4, TH, Image.INTERPOLATE_BILINEAR)
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(crop)
		tr.position = Vector2(x + 2, y + 18)
		sheet.add_child(tr)
		var lb := Label.new()
		lb.text = "%s  %dt" % [t[0], t[3]]
		lb.position = Vector2(x + 4, y)
		lb.add_theme_font_size_override("font_size", 13)
		sheet.add_child(lb)
	await _frames(4)
	var simg := root.get_texture().get_image()
	simg.save_jpg(out.path_join("part-sheet.jpg"), 0.9)
	print("saved sheet, parts: ", tiles.size())
	quit()

func _tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var n := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			n += idx.size() / 3
		else:
			n += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n

func _frames(n: int) -> void:
	for i in n:
		await process_frame
