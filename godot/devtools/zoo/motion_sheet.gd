extends SceneTree
## Contact sheets of movement eval cases (docs/briefs/motion-eval.md step 4 and 5). Software GL only:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 640x360 --fixed-fps 30 --path godot \
##     --script res://devtools/zoo/motion_sheet.gd -- out=<dir> specs="<body>@<course>@<centre frame or -1>@<frames>@<file.jpg>;..." [cols=3] [rows=2] [label=<text>]
## One JPG per spec: cols x rows frames of the case (recorded-frame indices, the same ones the eval measured) around `centre`, or spread over
## the whole window when centre is -1, seen from the side. The simulation is driven exactly as in motion_eval_core.run_case, so the frames are
## the frames the numbers came from.

const GRID_STEP := 4

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var o := {"out": "/tmp/motion-sheets", "specs": "", "cols": "3", "rows": "2", "label": ""}
	for a in OS.get_cmdline_user_args():
		var kv := str(a).split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(str(o.out))
	var Core = load("res://devtools/zoo/motion_eval_core.gd")
	for spec in str(o.specs).split(";", false):
		var p := spec.split("@")
		await _sheet(Core, str(o.out), p[0], p[1], int(p[2]), int(p[3]), p[4], int(o.cols), int(o.rows), str(o.label))
	quit(0)

static func pick_frames(centre: int, frames: int, count: int) -> Array:
	var out := []
	if centre < 0:
		for k in count:
			out.append(clampi(int(round(lerpf(8.0, float(frames - 8), float(k) / float(maxi(1, count - 1))))), 0, frames - 1))
	else:
		var first := centre - GRID_STEP * (count / 2)
		for k in count:
			out.append(clampi(first + GRID_STEP * k, 0, frames - 1))
	return out

func _sheet(Core, out_dir: String, body_id: String, course: String, centre: int, frames: int, file: String, cols: int, rows: int, label: String) -> void:
	var cfg: Dictionary = Core.COURSES[course]
	var legacy: bool = cfg.legacy
	var sc: Dictionary = Core.Core.SCEN[course] if legacy else cfg
	var zid: String = Core.Bodies.register(body_id)
	var start: int = Core.Core._find_start(root, zid, sc) if legacy else int(cfg.skip)
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [zid]
	z.run_speed = float(sc.run)
	z.sprint = bool(sc.get("sprint", false))
	if legacy:
		z.course_name = str(sc.course)
	else:
		Core.MC.current = str(cfg.course)
		Core.MC.drop_h = Core._drop_height(Core.Genomes.genome(zid))
		z.course_mod = Core.MC
		z.repeat = false
		z.course_name = str(cfg.course)
	root.add_child(z)
	z.build()
	z.set_process(false)
	z.hud.get_parent().visible = true
	z.hud.add_theme_font_size_override("font_size", 22)
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	var host = r.host
	var want := pick_frames(centre, frames, cols * rows)
	var cells := {}
	var dt: float = 1.0 / float(Core.FPS)
	z.step_ticks(maxi(0, start - Core.WARMUP_TICKS))
	var fi := 0
	var last: int = want.max()
	var n_ticks: int = int(sc.ticks)
	for t in Core.WARMUP_TICKS + n_ticks:
		z.step_ticks(1)
		var st: Dictionary = z.stats(0)
		if float(st.z) > Core.MC.END_Z and not legacy and t >= Core.WARMUP_TICKS:
			break
		for k in Core.SUB:
			var a := float(k + 1) / float(Core.SUB)
			var s: Dictionary = r.sw.sample(0, a)
			var pl: Dictionary = r.sw.cur.get("player", {})
			s["falling"] = bool(pl.get("falling", false))
			s["jumping"] = bool(pl.get("jumping", false)) or (bool(r.sw.prev.get("player", {}).get("jumping", false)) and a < 1.0)
			host.update(dt, s, {})
			if t < Core.WARMUP_TICKS:
				continue
			if fi in want and not cells.has(fi):
				_camera(z, r, s)
				z.hud.text = "%s  %s  frame %d / %d   %s" % [body_id, course, fi, frames, label]
				await RenderingServer.frame_post_draw
				cells[fi] = root.get_viewport().get_texture().get_image()
			fi += 1
		if fi > last:
			break
	# compose the grid
	var any: Image = null
	for k in cells:
		any = cells[k]
		break
	if any != null:
		var w := any.get_width()
		var h := any.get_height()
		var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
		var idx := 0
		for f in want:
			if cells.has(f):
				var im: Image = cells[f]
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((idx % cols) * w, (idx / cols) * h))
			idx += 1
		sheet.save_jpg(out_dir.path_join(file), 0.85)
		print("sheet %s (%d frames)" % [file, cells.size()])
	root.remove_child(z)
	z.free()

func _camera(z, r: Dictionary, s: Dictionary) -> void:
	var host = r.host
	var h: float = host.height()
	var span := 3.0
	var g: Dictionary = r.genome
	var zmin := INF
	var zmax := -INF
	for nd in g.get("nodes", []):
		zmin = minf(zmin, float(nd.z))
		zmax = maxf(zmax, float(nd.z))
	span = maxf(zmax - zmin, 1.0)
	var dist := clampf(maxf(h * 3.0 + 2.0, span * 1.5), 3.0, 40.0)
	var yaw := float(s.get("yaw", 0.0)) + 1.35
	var tgt: Vector3 = host.global_position + Vector3(0, h * 0.45, 0)
	var pitch := 0.18
	var pos: Vector3 = tgt + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	pos.y = maxf(pos.y, float(r.ground.call(pos.x, pos.z)) + 0.6)
	z.camera.position = pos
	z.camera.look_at(tgt)
