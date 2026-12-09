extends SceneTree
## Stills of the five experiences mid-fight (software GL): a bot plays each until its special rule is on screen, then the frame is saved.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/experiences_evidence.gd -- <out dir> [experience ...]
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const DT := 1.0 / 60.0
var out := ""
var lab = null
var need_spread := true

func _initialize() -> void:
	_run.call_deferred()

func _make(args: String):
	if lab != null:
		lab.queue_free()
		await process_frame
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = args
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.sim.auto_reset = false
	lab.marks.dir = "user://blob_lab_evidence"
	await process_frame
	lab.chase.set_zoom(0.4, true)                  # one more notch out than the lab's start: both fighters and their rings are in view
	lab.chase.cut()
	for i in 3:
		lab._process(DT)
	return lab

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.88)
	print("wrote ", path)

## Plays with the bot `kind` until `until` is true (or `max_s`), drawing every second tick; then a few more frames so the screen is current.
func _play(kind: String, until: Callable, max_s: float, seed_value := 1000) -> bool:
	var sim = lab.sim
	var mem := {}
	var n := 0
	var ok := false
	while sim.fight.state == "on" and sim.fight.t < max_s:
		sim.player_ctrl = Bots.ctrl(sim, kind, mem)
		sim.step(DT)
		sim.clear_events()
		n += 1
		if n % 2 == 0:
			lab._process(DT)
			await process_frame
		if until.call() and _clear():
			ok = true
			break
	for i in 4:
		sim.player_ctrl = Bots.ctrl(sim, kind, mem)
		sim.step(DT)
		sim.clear_events()
		lab._process(DT)
		await process_frame
	return ok

## No blob label sits under the experience panel (top right), so the still shows the whole fight.
func _clear() -> bool:
	var live: Array = lab.sim.blobs.filter(func(b): return b.alive) if need_spread else []
	for i in live.size():
		for j in range(i + 1, live.size()):
			if live[i].pos.distance_to(live[j].pos) < 1.3:              # blobs apart, so their name labels do not stack
				return false
	for b in lab.sim.blobs:
		var sp = lab.cam.unproject_position(Vector3(b.draw_pos.x, 2.0, b.draw_pos.y))
		if sp.x > 660.0 and sp.y < 380.0:
			return false
		if sp.x < 660.0 and sp.y < 215.0:
			return false
	return true

func _foes() -> Array:
	return lab.sim.blobs.filter(func(b): return b.team == "foe" and b.alive)

func _run() -> void:
	out = "docs/evidence/lab/blobs/experiences"
	var only: Array = []
	var args: Array = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = str(args[0])
	for i in range(1, args.size()):
		only.append(str(args[i]))
	DirAccess.make_dir_recursive_absolute(out)
	if only.is_empty() or "duelist" in only:
		await _make("x:duelist")
		var pr = lab.sim.rule("punish")
		var ok: bool = await _play("careful", func(): return _foes().any(func(f): return pr.is_open(lab.sim, f)), 60.0)
		print("duelist rule on screen: ", ok)
		await _grab(out + "/still_duelist.jpg")
	if only.is_empty() or "brawler" in only:
		await _make("x:brawler")
		var ok2: bool = await _play("mash", func(): return int(lab.sim.player.rs.get("chain", 0)) >= 2 and lab.sim.time - float(lab.sim.player.rs.get("chain_t", -9.0)) < 0.5, 30.0)
		print("brawler rule on screen: ", ok2)
		await _grab(out + "/still_brawler.jpg")
	if only.is_empty() or "hunter" in only:
		await _make("x:hunter")
		var rr = lab.sim.rule("run_up")
		var fl = lab.sim.rule("flee")
		var ok3: bool = await _play("careful", func(): return lab.sim.player.vel.length() > 7.5 and lab.sim.player.hp > 100.0 and float(lab.sim.player.rs.get("sprint", 100.0)) < 80.0, 60.0)
		print("hunter rule on screen: ", ok3, " run-up x", rr.k_of(lab.sim, lab.sim.player))
		await _grab(out + "/still_hunter.jpg")
	if only.is_empty() or "pack_leader" in only:
		await _make("x:pack_leader")
		var ok4: bool = await _play("careful", func(): return lab.sim.call_state.mode == "focus" and lab.sim.fight.t > 4.0, 60.0)
		print("pack_leader rule on screen: ", ok4)
		await _grab(out + "/still_pack_leader.jpg")
	if only.is_empty() or "jaws" in only:
		need_spread = false                                                 # a latched biter is on the foe by definition
		await _make("x:jaws")
		var lr = lab.sim.rule("latch")
		var ok5: bool = await _play("careful", func(): return lr.is_latched(lab.sim.player) and float(_foes()[0].rs.get("thrash", 0.0)) > 0.45, 60.0)
		print("jaws rule on screen: ", ok5)
		await _grab(out + "/still_jaws.jpg")
	if only.is_empty() or "card" in only:
		await _make("x:duelist")
		lab.card_shown = true
		await _play("careful", func(): return false, 120.0)             # a whole fight, then its card
		lab._check_card()
		lab.chase.yaw += 0.9                                              # turn the camera so the fallen foe's label is clear of the card
		lab.chase.view_yaw += 0.9
		lab.chase.cut()
		for i in 3:
			lab._process(DT)
		await process_frame
		await _grab(out + "/still_card.jpg")
	quit()
