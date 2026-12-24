extends SceneTree
## Pictures of the shape survey: each body standing and in mid-stride, one row per body. Software GL under xvfb only:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/creator_shape_shots.gd -- list=<file.json> out=<dir>
## list: [["file name", "base", {shape}], ...] -> <dir>/<file name>_0.jpg (standing) and _1.jpg (walking). `cam` metres of view: one scale for every body.

const Lib := preload("res://game/tests/creator_shape_lib.gd")
const CELL := Vector2i(560, 420)

var args := {"list": "", "out": "", "cam": "3.0", "glue": "1"}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var H = load("res://actions/test/harness.gd")
	var Motions = load("res://devtools/collide/collide_motions.gd")
	var Preview = load("res://creature/tools/creature_preview.gd")
	var raw: Dictionary = H.load_raw()
	DirAccess.make_dir_recursive_absolute(args.out)
	for j in JSON.parse_string(FileAccess.get_file_as_string(args.list)):
		var r := Lib.shaped(Lib.base(j[1]), j[2], args.glue != "0")
		if not r.ok:
			print("refused ", j[0], " ", r.error)
			continue
		var prev = Preview.new(self, CELL)
		var h = H.new()
		h.genome_override = r.genome
		h.build(prev.world_root, "shape", raw)
		var mot = Motions.new(h)
		for k in 2:
			var stop := 8 if k == 1 else 3
			await mot.play("walk" if k == 1 else "idle", func(i: int, _t: float, _inf: Dictionary) -> bool: return i < stop)
			var box: AABB = h.c.rest_aabb()
			var at: Vector3 = h.pos + Vector3(0, .42, box.get_center().z)
			prev.orbit(at, 1.25, .16, float(args.cam))
			var img: Image = await prev.capture(self, 3)
			img.save_jpg("%s/%s_%d.jpg" % [args.out, j[0], k], .88)
		print("shot ", j[0])
		prev.viewport.queue_free()
		await process_frame
	quit()
