extends SceneTree
## Hatch clip of the peck version for one body, real time (movie maker, software GL):
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 800x450x24" godot --rendering-driver opengl3 --resolution 640x360 \
##     --fixed-fps 30 --write-movie /tmp/x.avi --path godot --script res://game/tests/hatch_clip.gd -- body=starter
const Sheet := preload("res://game/tests/hatch_sheet.gd")
var seq
var left := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var body := "starter"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("body="):
			body = a.substr(5)
	var sh = Sheet.new()
	sh.Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	sh.ActorHost = load("res://game/actors/actor_host.gd")
	var Seq = load("res://game/stage/hatch_sequence.gd")
	Seq.version = "peck"
	var world: Node3D = sh.build_scene(root)
	var isl = Sheet.FakeIsland.new()
	world.add_child(isl)
	var host = sh.make_host(isl, sh.body_genome(body))
	var cam := Camera3D.new()
	isl.add_child(cam)
	cam.current = true
	var fwd := Vector3(sin(0.5), 0, cos(0.5))
	cam.global_position = -fwd * 5.5 + Vector3(0, 2.2, 0)
	cam.look_at(Vector3(0, 0.4, 0))
	isl.camera = cam
	isl.hosts[0] = host
	seq = Seq.new()
	seq.start(isl, true)
	left = 0.5 + seq._anim.duration

func _process(delta: float) -> bool:
	if seq == null:
		return false
	left -= delta
	if left <= 0.0:
		quit()
	return false
