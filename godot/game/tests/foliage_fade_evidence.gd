extends SceneTree
# Foliage-fade and slope-soil evidence (docs/briefs/foliage-fade.md): note cameras 70bc78 and e1a940 on the real game island (Star massif)
# plus an auto-found tree and steep slope on the seed ring island (layout 0).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
#     --script res://game/tests/foliage_fade_evidence.gd -- <out dir> <label> [fade_off] [debug]
# Writes <out>/<label>_<shot>_<day|night>.jpg and, with `debug`, the soil weights (rock_debug 10) of the slope shots.
# `fade_off` closes the foliage cone (the "before" of commit A).

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")
const HOURS := {"day": 14.0, "night": 23.0}

func _initialize() -> void:
	_run.call_deferred()

func hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		else:
			hide_ui(c)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	var label: String = args[1]
	var fade_off := args.has("fade_off")
	var debug := args.has("debug")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1920, 1080) if args.has("hd") else Vector2i(1280, 720)
	var game = root.get_node("Game")
	Clouds.frozen_time = 40.0
	game.settings.grass = 120000
	game.settings.quality = "medium"
	game.settings.wild = false
	var only := ""
	var dbgs: Array = [0]
	for a in args:
		if a.begins_with("only="):
			only = a.substr(5)
	var info := {}
	for layout in (["star"] if args.has("star_only") else ["star", "ring"]):
		var params := TerrainCache.game_params(1) if layout == "star" else {"seed": 1}
		var entry := TerrainCache.load_entry(params)
		if entry.is_empty():
			entry = TerrainCache.build(params, CporeTerrain.new())
		game.set_island(entry)
		var island: Node3D = load("res://game/island/island.tscn").instantiate()
		island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
		root.add_child(island)
		for i in 40:
			await process_frame
		hide_ui(root)
		var shots := star_shots(game) if layout == "star" else ring_shots(game, island)
		for nm in shots:
			if args.has("crown_only") and nm != "crown":
				continue
			if only != "" and nm != only:
				continue
			var s: Dictionary = shots[nm]
			var combos := []
			for tod_c in (["day"] if args.has("day_only") else HOURS.keys()):
				for dbg_c in dbgs:
					combos.append([tod_c, dbg_c])
			for combo in combos:
				var tod: String = combo[0]
				Clouds.apply({"tod": 0.5, "cover": 0.55, "fog": 0.0})
				var dn: Node = island.day_night
				dn.force_light = 1.0 if tod == "day" else 0.0
				dn.force_hour = HOURS[tod]
				dn.k = 1.0
				dn.update_now()
				island.chase_enabled = false
				var cam: Camera3D = island.camera
				cam.fov = 48.0
				cam.near = 0.05
				cam.far = 12000.0
				cam.global_position = s.cam
				if s.has("rot"):
					cam.global_rotation = Vector3(deg_to_rad(s.rot[0]), deg_to_rad(s.rot[1]), 0.0)   # the note's angle_deg
				else:
					cam.look_at(s.focus, Vector3.UP)
				island.terrain_chunks.update_lods(cam.global_position, true)
				for i in 14:
					island.set_process(false)   # the chase camera and player update stay frozen; the focus below is the only thing the shader reads
					RenderingServer.global_shader_parameter_set("foliage_focus", Color(s.focus.x, s.focus.y, s.focus.z, 0.0 if fade_off else 1.0))
					await process_frame
				await RenderingServer.frame_post_draw
				var key := "%s_%s_%s_%s" % [label, layout, nm, tod]
				save(out_dir.path_join(key + ".jpg"))
				if debug and s.get("slope", false) and tod == "day":
					for mode in [10, 11, 12, 6, 2]:
						island.terrain_chunks.set_rock_debug(mode)
						for i in 3:
							await process_frame
						await RenderingServer.frame_post_draw
						save(out_dir.path_join("%s_%s_%s_w%d.jpg" % [label, layout, nm, mode]))
					island.terrain_chunks.set_rock_debug(0)
				if args.has("bench") and tod == "day":
					for on in [0.0, 1.0, 0.0, 1.0]:   # wall ms per frame (software GL: relative only), cone closed vs open
						RenderingServer.global_shader_parameter_set("foliage_focus", Color(s.focus.x, s.focus.y, s.focus.z, on))
						await process_frame
						var t0 := Time.get_ticks_usec()
						for i in 40:
							await RenderingServer.frame_post_draw
						print("bench ", key, " fade ", on, " ms/frame ", snappedf((Time.get_ticks_usec() - t0) / 40000.0, 0.01))
				print("wrote ", key, " lum ", lum(cam.unproject_position(s.focus)), " focus at px ", cam.unproject_position(s.focus), " dist ", snappedf(cam.global_position.distance_to(s.focus), 0.1), " normal.y ", snappedf(game.data.smooth_normal(s.focus.x, s.focus.z).y, 0.01))
		info[layout] = shots.keys()
		island.queue_free()
		await process_frame
		await process_frame
	quit(0)

# Mean luma (Rec.709, 0..1) of a 320x240 window centred on the focus pixel: the slope itself, not the sky.
func lum(px: Vector2) -> float:
	var img := root.get_texture().get_image()
	var x0 := clampi(int(px.x) - 160, 0, img.get_width() - 320)
	var y0 := clampi(int(px.y) - 120, 0, img.get_height() - 240)
	var sum := 0.0
	for y in range(y0, y0 + 240, 2):
		for x in range(x0, x0 + 320, 2):
			var c := img.get_pixel(x, y)
			sum += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	return snappedf(sum / (120.0 * 160.0), 0.0001)

func save(path: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.85)

func star_shots(game) -> Dictionary:
	var out := {
		"70bc78": {"cam": Vector3(-175.98, 59.15, -154.86), "focus": Vector3(-187.51, 46.94, -164.52), "rot": [-35.7, 50.1]},
		"e1a940": {"cam": Vector3(-169.03, 48.51, 295.39), "focus": Vector3(-186.14, 46.36, 302.32), "rot": [-2.0, 112.1], "slope": true},
	}
	# Four more steep faces on the Star massif at normal.y about 0.64 / 0.70 / 0.75 / 0.79 (50 to 38 degrees), seen from 14 m up-slope.
	var d = game.data
	var want := [0.64, 0.70, 0.75, 0.79]
	var got := {}
	for iz in range(-700, 700, 10):
		for ix in range(-700, 700, 10):
			var n: Vector3 = d.normal(float(ix), float(iz))
			var h: float = d.visual_ground(float(ix), float(iz))
			if h < 12.0 or h > 120.0:
				continue
			for i in want.size():
				if not got.has(i) and absf(n.y - want[i]) < 0.012 and (ix * 7 + iz * 13) % 3 == 0:
					got[i] = Vector2(ix, iz)
	for i in got:
		var b: Vector2 = got[i]
		var n2: Vector3 = d.normal(b.x, b.y)
		var up := Vector2(n2.x, n2.z).normalized()
		var cx := b.x + up.x * 14.0
		var cz := b.y + up.y * 14.0
		out["steep%d" % i] = {"cam": Vector3(cx, d.visual_ground(cx, cz) + 4.0, cz), "focus": Vector3(b.x, d.visual_ground(b.x, b.y) + 0.7, b.y), "slope": true}
	return out

# A tree with the focus 3 m from its trunk and the camera 7 m up the other way; a slope with normal.y about 0.7 seen from 14 m.
func ring_shots(game, island) -> Dictionary:
	var out := {}
	var d = game.data
	for r in island.props.records:
		if String(island.props.recipe.get(r.id, {}).get("form", "")) == "tree" and r.height > 5.0:
			var p: Vector3 = r.p
			var f := Vector3(p.x + 2.5, d.visual_ground(p.x + 2.5, p.z) + 0.7, p.z)
			out["tree"] = {"cam": Vector3(p.x - 9.0, f.y + 7.0, p.z), "focus": f}
			var fc := Vector3(p.x + 0.6, d.visual_ground(p.x + 0.6, p.z + 0.6) + 0.7, p.z + 0.6)   # under the crown, seen from above it
			out["crown"] = {"cam": Vector3(p.x + 1.5, p.y + r.height * 0.95, p.z + 5.0), "focus": fc}
			break
	var best := Vector2.ZERO
	var found := false
	for iz in range(-300, 300, 12):
		for ix in range(-300, 300, 12):
			var n: Vector3 = d.normal(float(ix), float(iz))
			var h: float = d.visual_ground(float(ix), float(iz))
			if n.y > 0.64 and n.y < 0.72 and h > 15.0 and not found:
				best = Vector2(ix, iz)
				found = true
	if found:
		var n2: Vector3 = d.normal(best.x, best.y)
		var up := Vector2(n2.x, n2.z).normalized()
		var fp := Vector3(best.x, d.visual_ground(best.x, best.y) + 0.7, best.y)
		var cx := best.x + up.x * 14.0
		var cz := best.y + up.y * 14.0
		out["slope"] = {"cam": Vector3(cx, d.visual_ground(cx, cz) + 4.0, cz), "focus": fp, "slope": true}
	return out
