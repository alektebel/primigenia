extends SceneTree
## Silhouette lineup (SP-1): every creature drawn unshaded black on white, orthographic, ground line, a 1 m bar, names under them,
## each at its game scale. Two rows: the OLD genomes (a directory of <id>.json, e.g. `git show main:...` copies) above the current ones
## (res://game/data). Side view and front view, one JPG each.
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/silhouette_lineup.gd -- <outdir> <old_dir> [width] [ids]
## rows (optional 5th arg): both (default) | old | new. Run `old` inside a worktree of main (so the OLD look tables apply) and `new` here, then take the
## darker of the two JPGs per pixel (tools/media/sp1_lineup.py): everything is black on white, so the min is the union.
## ids: comma list of `id` or `id*factor` (factor multiplies the species scale: the raid draws Espinodo at 0.7, 1.0 and 1.4); default is the SP-1 cast.
const SPECIES_SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0, "acechalunas": .8, "babosa": .85, "brujula": .6, "corona": .55}
const NAMES := {"rondo": "Rondo", "zanco": "Zanco", "espinodo": "Espinodo", "garfio": "Garfio", "acechalunas": "Acechalunas", "babosa": "Babosa", "brujula": "Brújula", "corona": "Corona"}
const DEFAULT_IDS := "rondo,zanco,espinodo*0.7,espinodo*1.0,espinodo*1.4,garfio"
const SLOT := 2.8      ## metres between animals
const ROW_GAP := 4.0   ## metres between the two ground lines

func _initialize() -> void:
	_run.call_deferred()

func _entries(spec: String) -> Array:
	var out := []
	for tok in spec.split(","):
		var p := tok.split("*")
		out.append({"id": p[0], "k": float(p[1]) if p.size() > 1 else 1.0})
	return out

func _genome(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var old_dir := a[1]
	var w := int(a[2]) if a.size() > 2 else 1920
	var entries := _entries(a[3] if a.size() > 3 and a[3] != "" else DEFAULT_IDS)
	var rows_mode: String = a[4] if a.size() > 4 else "both"
	DirAccess.make_dir_recursive_absolute(out)
	for view in ["side", "front"]:
		await _shoot(out, old_dir, w, entries, view, rows_mode)
	quit()

func _black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color.BLACK
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _shoot(out: String, old_dir: String, w: int, entries: Array, view: String, rows_mode := "both") -> void:
	var n := entries.size()
	var width_m := n * SLOT + 1.6
	var height_m := ROW_GAP * 2 + 1.4
	var h := int(round(w * height_m / width_m))
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var world := Node3D.new()
	vp.add_child(world)
	var black := _black()
	var x0 := -width_m * .5 + 1.2 + SLOT * .5
	var base_old := ROW_GAP
	var labels := []
	for row in 2:
		if (row == 0 and rows_mode == "new") or (row == 1 and rows_mode == "old"):
			continue
		var y0 := base_old if row == 0 else 0.0
		for i in n:
			var e: Dictionary = entries[i]
			var path := "%s/%s.json" % [old_dir, e.id] if row == 0 else "res://game/data/%s.json" % e.id
			var c := Creature.new()
			world.add_child(c)
			c.load_genome(_genome(path))
			c.scale = Vector3.ONE * float(SPECIES_SCALE[e.id]) * float(e.k)
			c.position = Vector3(x0 + i * SLOT, y0, 0)
			c.rotation.y = PI * .5 if view == "side" else 0.0
			c.set_meta("row", row)
			for mi in c.find_children("*", "GeometryInstance3D", true, false):
				(mi as GeometryInstance3D).material_override = black
				(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			labels.append({"x": x0 + i * SLOT, "y": y0, "row": row, "text": "%s%s" % [NAMES[e.id], (" ×%.1f" % e.k) if absf(e.k - 1.0) > .01 else ""]})
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width_m - .4, .03, .05)
		line.mesh = bm
		line.material_override = black
		line.position = Vector3(0, y0 - .015, -1)
		world.add_child(line)
	# 1 m bar, bottom left
	var bar := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.0, .06, .05)
	bar.mesh = bmesh
	bar.material_override = black
	bar.position = Vector3(-width_m * .5 + 1.0, -.45, -1)
	world.add_child(bar)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = height_m
	cam.near = .1
	cam.far = 100
	world.add_child(cam)
	var cy := (ROW_GAP + 2.9 - .7) * .5 - .15
	cam.look_at_from_position(Vector3(0, cy, 30), Vector3(0, cy, 0))
	cam.current = true
	# labels in screen space
	var layer := CanvasLayer.new()
	vp.add_child(layer)
	var scale_px := float(h) / height_m
	var font_px := int(clampf(scale_px * .22, 14, 40))
	var add_label := func(text: String, wx: float, wy: float, align_center: bool) -> void:
		var l := Label.new()
		l.text = text
		l.add_theme_color_override("font_color", Color.BLACK)
		l.add_theme_font_size_override("font_size", font_px)
		var p: Vector2 = cam.unproject_position(Vector3(wx, wy, 0))
		layer.add_child(l)
		l.position = Vector2(p.x - (l.get_minimum_size().x * .5 if align_center else 0.0), p.y)
	for lb in labels:
		add_label.call(lb.text, lb.x, lb.y - .08, true)
	add_label.call("1 m", -width_m * .5 + 1.0, -.45 + .0, true)
	add_label.call("main (antes)", -width_m * .5 + .2, ROW_GAP + 3.0, false)
	add_label.call("SP-1 (ahora)", -width_m * .5 + .2, 2.95, false)
	add_label.call(("vista lateral" if view == "side" else "vista frontal"), width_m * .5 - 2.6, ROW_GAP + 3.0, false)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.save_jpg("%s/lineup-%s.jpg" % [out, view], .92)
	vp.queue_free()
