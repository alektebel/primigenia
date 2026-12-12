extends SceneTree
## Angry titan evidence (software GL): angry with the meter, eating, wary, copy your turn, win card, loss card.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/titan_angry_evidence.gd -- <out dir>
const Bots := preload("res://lab/blobs/tests/titan_angry_bots.gd")
const DT := 1.0 / 60.0
var out := ""
var lab = null
var mem := {}

func _initialize() -> void:
	_run.call_deferred()

func _make(args: String) -> void:
	if lab != null:
		lab.queue_free()
		await process_frame
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = args
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.marks.dir = "user://blob_lab_evidence_titan"
	lab.sim.auto_reset = false
	mem = {}
	await process_frame

func _quiet(kind: String, secs: float, until: Callable = Callable()) -> void:
	var n := 0
	while n < int(secs * 60.0):
		if until.is_valid() and until.call():
			break
		lab.sim.player_ctrl = Bots.ctrl(lab.sim, kind, mem)
		lab.sim.step(DT)
		lab.sim.clear_events()
		n += 1

func _show(n := 4) -> void:
	for i in n:
		lab.sim.step(DT)
		lab.sim.clear_events()
		lab._process(DT)
		await process_frame

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.88)
	print("wrote ", path)

func _run() -> void:
	out = str(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else "docs/evidence/lab/blobs/titan_angry"
	DirAccess.make_dir_recursive_absolute(out)
	await _make("x:titan_angry")
	var sim = lab.sim
	var ar = sim.rule("titan_angry")
	lab.note_input()
	lab.chase.cut()
	_quiet("patient", 7.0)
	await _show()
	await _grab(out + "/still_1_angry_meter.jpg")
	ar.anger = 40.0
	_quiet("patient", 120.0, func(): return str(ar.eat.get("phase", "")) == "eat")
	await _show()
	await _grab(out + "/still_2_eating.jpg")
	ar.eat = {}
	ar.strike_end(sim, false)
	ar.anger = 0.5
	ar.strike_end(sim, false)
	_quiet("patient", 2.0)
	await _show()
	await _grab(out + "/still_3_wary.jpg")
	_quiet("patient", 60.0, func(): return not sim.bonding.att.is_empty() and str(sim.bonding.att.ph) == "copy")
	await _show()
	await _grab(out + "/still_4_copy_your_turn.jpg")
	_quiet("patient", 200.0, func(): return sim.fight.state != "on")
	lab.card_shown = true
	await _show(6)
	await _grab(out + "/still_5_win_card.jpg")
	await _make("x:titan_angry")
	lab.note_input()
	lab.chase.cut()
	await _show(2)
	lab.sim.player.hp = 0.0
	lab.sim.player.alive = false
	await _show(6)
	lab.card_shown = true
	await _show(4)
	await _grab(out + "/still_6_loss_card.jpg")
	quit()
