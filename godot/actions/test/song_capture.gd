extends SceneTree
## Evidence for the song duel's animations (docs/briefs/song-world.md): frame strips of each action on several bodies from the creator, side view,
## the real action layer over a real Creature (the harness of capture.gd). Rows = bodies, columns = frames after the trigger; a stance row (sing, listen) is
## shown after 0.8 s in the stance, with a throat pulse for sing.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://actions/test/song_capture.gd -- out=<dir> creatures=Merodeador,Zancuda,Babosa
## Writes anim_<name>.jpg per row below.

const H := preload("res://actions/test/harness.gd")

var out_dir := "res://../docs/evidence/song-world"
var creatures := ["Merodeador", "Zancuda", "Babosa"]
var cell := Vector2i(300, 225)
## name, stance mode of the layer, action triggered (or ""), seconds after the trigger for each frame, trigger args
const ROWS := [
	["sing", "sing", "throat_pulse", [0.0, 0.06, 0.12, 0.2, 0.32, 0.5], {"amp": 1.0}],
	["listen", "listen", "", [0.0, 0.3, 0.6, 0.9, 1.2, 1.5], {}],
	["dance_step", "", "dance_step", [0.0, 0.1, 0.2, 0.35, 0.5, 0.75], {}],
	["dance_step_front", "", "dance_step", [0.0, 0.1, 0.2, 0.35, 0.5, 0.75], {}],
	["listen_front", "listen", "", [0.0, 0.3, 0.6, 0.9, 1.2, 1.5], {}],
	["show_off", "", "show_off", [0.0, 0.2, 0.4, 0.8, 1.2, 1.6], {}],
	["mirror", "listen", "mirror", [0.0, 0.05, 0.12, 0.2, 0.3, 0.45], {}],
	["bond_hop", "", "bond_hop", [0.0, 0.1, 0.2, 0.32, 0.45, 0.7], {}],
]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"out": out_dir = kv[1]
			"creatures": creatures = kv[1].split(",")
	_run()

func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p).simplify_path() if p.begins_with("res://") else p

func _frame_cam(r: Dictionary) -> void:
	var h = r.h
	var box: AABB = h.c.rest_aabb()
	var z0: float = box.position.z
	var z1: float = box.end.z
	var ymax: float = maxf(box.end.y, 1.2) + 0.5
	var d := maxf((z1 - z0) / 0.7, ymax / 0.55) * 1.15
	r.prev.orbit(Vector3(0, ymax * 0.5, (z0 + z1) * 0.5), 1.45, 0.08, d, 40.0)       # a side view

func _run() -> void:
	await process_frame
	var raw := H.load_raw()
	DirAccess.make_dir_recursive_absolute(_abs(out_dir))
	var Preview = load("res://creature/tools/creature_preview.gd")
	var rigs := {}
	for name in creatures:
		var prev = Preview.new(self, cell)
		var layer := CanvasLayer.new()
		prev.viewport.add_child(layer)
		var label := Label.new()
		label.position = Vector2(6, 4)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_font_size_override("font_size", 13)
		layer.add_child(label)
		var h = H.new()
		h.target_h = 1.8
		h.build(prev.world_root, name, raw)
		h.layer.idle_on = false
		rigs[name] = {"prev": prev, "h": h, "label": label}
		_frame_cam(rigs[name])
	for row in ROWS:
		var action_id: String = str(row[2])
		var front: bool = str(row[0]).ends_with("_front")
		for name in creatures:
			var rr: Dictionary = rigs[name]
			if front:
				var box: AABB = rr.h.c.rest_aabb()
				var ymax: float = maxf(box.end.y, 1.2) + 0.5
				rr.prev.orbit(Vector3(0, ymax * 0.5, (box.position.z + box.end.z) * 0.5), 0.55, 0.08, maxf((box.end.z - box.position.z) / 0.7, ymax / 0.55) * 0.95, 40.0)    # a front three-quarter view: side steps and head tilts show
			else:
				_frame_cam(rr)
		if not raw.has(action_id) and action_id != "":
			printerr("unknown action ", row[2])
			continue
		var cells := []
		for name in creatures:
			var r: Dictionary = rigs[name]
			var h = r.h
			h.ctx_extra = {"mode": row[1]}
			h.layer.clear()
			h.run(0.9)                                   # into the stance
			if row[2] != "":
				h.layer.trigger(row[2], row[4])
			var t0: float = h.sim_t
			for at in row[3]:
				while h.sim_t - t0 < float(at) - 1e-6:
					h.frame(1.0 / 60.0)
				r.label.text = "%s  %s  +%.2f s" % [name, row[0], float(at)]
				var img: Image = await r.prev.capture(self, 2)
				img.convert(Image.FORMAT_RGB8)
				cells.append(img)
			h.ctx_extra = {"mode": ""}
			h.run(0.6)
		var ncol: int = row[3].size()
		var sheet := Image.create(cell.x * ncol, cell.y * creatures.size(), false, Image.FORMAT_RGB8)
		for i in cells.size():
			sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, cell), Vector2i((i % ncol) * cell.x, (i / ncol) * cell.y))
		var path := _abs(out_dir).path_join("anim_%s.jpg" % row[0])
		sheet.save_jpg(path, 0.88)
		print("wrote ", path)
	quit()
