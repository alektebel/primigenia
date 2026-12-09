extends SceneTree
## Bond lab evidence (software GL): one still per bonding style in the middle of a bond, and one of a yielding foe.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/bond_evidence.gd -- <out dir>
const DT := 1.0 / 60.0
var out := ""
var lab = null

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
	lab.hud.size = Vector2(root.size)                    # the script window has no layout pass: give the HUD the screen
	return lab

## Steps the sim n ticks and draws every 2nd frame; `fn` (optional) runs before each tick.
func _frames(n: int, fn: Callable = Callable()) -> void:
	for i in n:
		if fn.is_valid():
			fn.call()
		lab.sim.step(DT)
		lab.sim.clear_events()
		if i % 2 == 0 or i == n - 1:
			lab._process(DT)
			await process_frame

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.88)
	print("wrote ", path)

func _place(player_pos: Vector2, wild_pos: Vector2) -> void:
	var s = lab.sim
	s.player.pos = player_pos
	s.player.yaw = atan2(wild_pos.x - player_pos.x, wild_pos.y - player_pos.y)
	var w = s.blobs[1]
	w.pos = wild_pos
	w.yaw = atan2(player_pos.x - wild_pos.x, player_pos.y - wild_pos.y)
	w.brain_mem["home"] = wild_pos
	w.brain_mem["goal"] = wild_pos
	lab.chase.cut()
	lab.chase.yaw = PI
	lab.chase.view_yaw = PI

func _run() -> void:
	out = "docs/evidence/lab/blobs/bonds"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	await _song()
	await _mirror()
	await _gift()
	await _playfight()
	await _yield()
	quit()

func _song() -> void:
	await _make("melee:biter:ground:song")
	var bc = lab.sim.bonding
	_place(Vector2(0, 0), Vector2(0, 6))
	await _frames(30)
	bc.start()
	var att: Dictionary = bc.att
	var fn := func():
		for n in att.round.ans:
			if n.res == "" and float(n.t) >= float(att.t) and float(n.t) < float(att.t) + DT and float(n.t) < float(att.round.t_ans) + 1.0:
				bc.on_key(str(int(n.lane) + 1), float(n.t) + 0.02)
	while float(att.t) < float(att.round.t_ans) + 0.32:
		await _frames(1, fn)
	await _grab(out + "/still_song.jpg")

func _mirror() -> void:
	await _make("melee:biter:ground:mirror")
	var bc = lab.sim.bonding
	_place(Vector2(0, 0), Vector2(0, 6))
	await _frames(30)
	bc.start()
	var att: Dictionary = bc.att
	att["seq"] = ["hop", "bow"]
	att["stage"] = 2
	bc.add_trust(att, 34.0)
	var guard := 0
	while not (str(att.ph) == "show" and int(att.i) == 0 and str(att.sub) == "do" and float(att.ph_t) > 0.2) and guard < 600:
		await _frames(1)
		guard += 1
	await _grab(out + "/still_mirror_watch.jpg")
	guard = 0
	while str(att.ph) != "copy" and guard < 900:
		await _frames(1)
		guard += 1
	bc.on_key("1", bc.now(0.5))
	await _frames(14)
	await _grab(out + "/still_mirror_copy.jpg")

func _gift() -> void:
	await _make("melee:biter:ground:gift")
	var bc = lab.sim.bonding
	_place(Vector2(5.5, 4.0), Vector2(0, 6))
	lab.sim.player.yaw = 0.0
	await _frames(20)
	bc.start()
	bc.att.trust = 45.0
	bc.food.pos = Vector2(3.2, 3.2)
	bc.food.state = "ground"
	lab.sim.player.pos = Vector2(4.6, 6.2)
	lab.sim.player.yaw = 0.0
	await _frames(40, func(): lab.sim.player_ctrl = {"face": 0.0})
	# it keeps its comfort distance: the ring is on the ground around the blob
	await _grab(out + "/still_gift.jpg")

func _playfight() -> void:
	await _make("melee:biter:ground:playfight")
	var bc = lab.sim.bonding
	_place(Vector2(0, 0), Vector2(0, 5))
	await _frames(20)
	bc.start()
	var att: Dictionary = bc.att
	var brain = lab.registry.get_item("foes", "brawler")
	var fn := func():
		var p = lab.sim.player
		var w = lab.sim.blobs[1]
		var u: Vector2 = (w.pos - p.pos).normalized()
		var g: float = lab.sim.gap(p, w)
		var c := {"face": atan2(u.x, u.y), "gait": 0}
		if g > 1.0:
			c["move"] = u
		if w.move != "" and w.phase == 1 and p.move == "" and g < 1.7:
			c["fire"] = 0
		lab.sim.player_ctrl = c
	var guard := 0
	while int(att.trades) < 2 and guard < 60 * 40:
		await _frames(1, fn)
		guard += 1
	await _frames(8, fn)
	await _grab(out + "/still_playfight.jpg")

func _yield() -> void:
	await _make("melee:biter:ground")
	lab.sim.bonding.set_style("song")
	lab.sim.reset_fight()
	var s = lab.sim
	_place(Vector2(0, 0), Vector2(0, 4))
	s.blobs[1].hp = s.blobs[1].hp_max * 0.25
	await _frames(70)
	await _grab(out + "/still_yield.jpg")
