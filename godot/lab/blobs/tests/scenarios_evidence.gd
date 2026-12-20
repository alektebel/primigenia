extends SceneTree
## One still per scenario (software GL): the scenario played by the careful bot until `STILL_S` seconds in, plus the gold OPEN ring in the pair scenario.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/scenarios_evidence.gd -- <out dir> [scenario ids]
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const DT := 1.0 / 60.0
const STILL_S := {"duel": 9.0, "pair": 11.0, "swarm": 6.0, "pack": 9.0, "nest": 7.0, "hunt": 5.0, "ambush": 1.2, "titan": 20.0, "titan_pack": 20.0, "titan_flee": 14.0}
var lab = null
var out := "../docs/evidence/lab/blobs/scenarios"

func _initialize() -> void:
	_run.call_deferred()

func _grab(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(out.path_join(name), 0.88)
	print("wrote ", name)

func _start(id: String) -> void:
	if lab != null:
		lab.free()
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = "x:" + id
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.sim.auto_reset = false
	lab.marks.dir = "user://blob_lab_evidence"
	lab.sim.seed_it(1003)
	await process_frame

func _play(secs: float, kind: String, mem: Dictionary, stop_when_open := false) -> void:
	var n := int(secs / DT)
	for i in n:
		lab.sim.player_ctrl = Bots.ctrl(lab.sim, kind, mem)
		lab.sim.step(DT)
		lab.fx.on_events(lab.sim.events)
		lab.sim.clear_events()
		if i % 3 == 0:
			lab._process(DT)
			await process_frame
		if lab.sim.fight.state != "on":
			break
		if stop_when_open:
			for e in lab.sim.enemies_of(lab.sim.player):
				if lab.sim.impact.opening_left(e) > 0.5:
					return

func _run() -> void:
	var a: Array = OS.get_cmdline_user_args()
	if a.size() > 0:
		out = str(a[0])
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = ["duel", "pair", "swarm", "pack", "nest", "hunt", "ambush", "titan", "titan_pack", "titan_flee"]
	if a.size() > 1:
		ids = a.slice(1)
	for id in ids:
		await _start(id)
		var mem := {}
		await _play(float(STILL_S.get(id, 8.0)), "careful", mem)
		for i in 4:
			lab._process(DT)
			await process_frame
		await _grab("still_%s.jpg" % id)
	if "pair" in ids:
		await _start("pair")
		var mem2 := {}
		await _play(40.0, "opening", mem2, true)
		for i in 4:
			lab.sim.player_ctrl = {}
			lab.sim.step(DT)
			lab._process(DT)
			await process_frame
		await _grab("still_pair_open.jpg")
	quit()
