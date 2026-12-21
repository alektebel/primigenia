extends SceneTree
## SP-1 walking clip frames: one body (a genome file) walks or runs on the zoo's flat "uturn" course with the real rig (C sim + ActorHost),
## host scaled by the species scale as the island does, camera at the animal's side. One JPG per frame.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 --fixed-fps 30 --path godot \
##     --script res://creature/tools/sp1_walk.gd -- <genome.json> <walk|gallop> <out_dir> <species_scale> [frames=150] [near=0.4] [view=side|front34]
const TW := 640
const TH := 360
var _cam: Camera3D
var _zoo
var _scale := 1.0
var _near := 0.4
var _view := "side"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var Core = load("res://devtools/zoo/loco_score_core.gd")
	var Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	var a := OS.get_cmdline_user_args()
	var scen: String = a[1]
	var out: String = a[2]
	_scale = float(a[3])
	var frames := int(a[4]) if a.size() > 4 else 150
	_near = float(a[5]) if a.size() > 5 else 0.4
	_view = a[6] if a.size() > 6 else "side"
	DirAccess.make_dir_recursive_absolute(out)
	Genomes.INFO["sp1"] = {"label": "sp1", "speed": 4.0, "file": a[0]}
	root.size = Vector2i(TW, TH)
	_zoo = Zoo.new()
	_zoo.course_name = "uturn"
	_zoo.morph_ids = ["sp1"]
	_zoo.run_speed = Core.SCEN[scen].run
	root.add_child(_zoo)
	await process_frame
	var r = _zoo.runners[0]
	Core.sp1_wild(r.sw, int(r.radius_cm))      # env SP1_WILD=1 / SP1_VSCALE: the game's wild speeds, M as the stage sets it
	_zoo.step_ticks(int(Core.SCEN[scen].skip) + 20)
	_zoo.hud.get_parent().visible = false
	r.label.visible = false
	var h: float = r.host.height() * _scale
	if OS.get_environment("SP1_CAMH") != "":      # a fixed framing height (m), so clips of different sizes share one camera
		h = float(OS.get_environment("SP1_CAMH"))
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.1
	_cam.far = 800.0
	root.add_child(_cam)
	_cam.current = true
	for f in frames + 10:
		r.host.scale = Vector3.ONE * _scale
		_place(r, h)
		await process_frame
		if f >= 10:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.save_jpg("%s/%04d.jpg" % [out, f - 10], .88)
	print("frames ", frames, " in ", out, " scale ", r.host.scale, " camh ", h, " env ", OS.get_environment("SP1_CAMH"))
	quit()

func _place(r, h: float) -> void:
	var s: Dictionary = r.sw.sample(0)
	var yaw := float(s.get("yaw", 0.0)) + (1.5708 if _view == "side" else .6)
	var gnd: Vector3 = r.host.global_position
	var rel := Vector3(0, h * .4, 0)
	var dist := (h * 3.0 + 2.0) * _near
	var off := Vector3(sin(yaw), .1, cos(yaw)) * dist
	var k := 1.0
	if OS.get_environment("SP1_CAMSCALE") == "1":
		# preview-only size: the zoo's host ignores a scale on the host node, so the whole camera offset from the ground point under the animal is
		# divided by k. A similarity transform of the world about that point: the animal looks k times its size, the ground line stays put.
		k = _scale
	_cam.position = gnd + (rel + off) / k
	_cam.look_at(gnd + rel / k)
