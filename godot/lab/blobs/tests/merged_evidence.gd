extends SceneTree
## Merged lab evidence (software GL): three stills. Fly over a foe with a wild blob in view and the bond style on screen; the song panel while you are in
## ground mode and a foe is dug in; the help page.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/merged_evidence.gd -- <out dir>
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
	return lab

func _frames(n: int, ctrl := {}, fn: Callable = Callable()) -> void:
	for i in n:
		if fn.is_valid():
			fn.call()
		lab.sim.player_ctrl = ctrl.duplicate()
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

func _cam(look_yaw: float, zoom_out := 3.0) -> void:
	lab.chase.cut()
	lab.chase.yaw = look_yaw
	lab.chase.view_yaw = look_yaw
	lab.chase.set_zoom(minf(lab.START_ZOOM + zoom_out * 0.06, 0.55), true)
	for i in 3:
		lab._process(DT)

func _wild():
	for b in lab.sim.blobs:
		if b.wild:
			return b
	return null

func _put_wild(w, at: Vector2) -> void:
	w.pos = at
	w.prev_pos = at
	w.draw_pos = at
	w.brain_mem = {}                                  # the wild brain takes `at` as its home on the next step

func _run() -> void:
	out = "docs/evidence/lab/blobs/merged"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	await _fly_over_foe()
	await _song_dug_in()
	await _help()
	quit()

func _fly_over_foe() -> void:
	await _make("melee:biter:fly:ground:gift")
	var s = lab.sim
	var foe = s.spawn("foe", "bite_only", "medium", "dummy", Vector2(0, 3.0), PI)
	foe.name = "foe"
	foe.mode = s.registry.get_item("modes", "ground")
	foe.ms = {}
	foe.hp = 1e5
	foe.hp_max = 1e5
	_put_wild(_wild(), Vector2(-5.5, 6.5))
	var p = s.player
	p.pos = Vector2(1.4, -2.5)
	p.yaw = 0.0
	p.ms["fly"] = true
	p.ms["speed"] = 9.0
	p.z = 5.5
	p.vel = p.fwd() * 9.0
	_cam(PI, 4.0)
	await _frames(20, {"move": Vector2(0, 1)})
	s.bonding.start()                                # J while flying: the screen says why not
	lab.last_mark = "merged: fly over a foe (red), a wild blob (grey-green) at the right, bond style gift; J in the air is refused with a reason"
	await _frames(6, {"move": Vector2(0, 1)})
	await _grab(out + "/still_fly_foe_wild.jpg")

func _song_dug_in() -> void:
	await _make("melee:biter:ground:dig:song")
	var s = lab.sim
	var w = _wild()
	_put_wild(w, Vector2(-3.0, 5.0))
	var p = s.player
	p.pos = Vector2(0, -1.0)
	p.yaw = 0.0
	var foe = s.blobs[1]
	foe.hp = 1e5
	foe.hp_max = 1e5
	foe.brain = null
	foe.pos = Vector2(-7.5, 4.0)
	foe.under = true
	foe.ms["dig"] = "under"
	foe.ms["u_t"] = 1.0
	_cam(PI, 3.0)
	await _frames(20)
	s.bonding.start()
	var att: Dictionary = s.bonding.att
	var guard := 0
	while str(s.bonding.style().phase(att)) != "answer" and guard < 900:
		await _frames(1)
		guard += 1
	await _frames(20)
	lab.last_mark = "merged: song bond in ground mode while a foe is dug in (its label says UNDERGROUND, at the right)"
	await _grab(out + "/still_song_foe_dug_in.jpg")

func _help() -> void:
	await _make("melee:biter:fly:ground:song")
	_cam(PI, 3.0)
	await _frames(10)
	lab.ui = "help"
	await _frames(4)
	await _grab(out + "/still_help.jpg")
