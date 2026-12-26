extends SceneTree
# Plays a stretch of a recording's log again, through the game's own audio manager, buses and 3D mixer, with some sounds replaced: how the page makes the A, B and C of one moment.
# No world and no picture: a camera that moves as it moved, the bed of birds and wind at the levels it had, and every sound at the same frame, place, volume and pitch.
#   xvfb-run ... godot --fixed-fps 30 --write-movie <out>.avi --path godot --script <abs>/booth.gd -- job=<job.json>
# job: {log, f0, f1, swap: {name: {file, gain_db}}, only: [names] ([]: all), own: [names], extra: [{f, name, p, v, r, far}]}
#   own: these sounds get a player of their own; in the game they share 16 with every footstep and in a fight most of them are cut short (voices_used.py)
#   far: the voice of a thing that must cross the valley. The game's players are silent beyond 100 m (audio_manager.gd max_distance), so this one gets its own reach.
const Manager := preload("res://audio/audio_manager.gd")

var audio
var cam: Camera3D
var frames := {}                     # movie frame -> camera and bed
var plays := {}                      # movie frame -> sounds
var click: AudioStreamPlayer
var job: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("job="):
			job = JSON.parse_string(FileAccess.get_file_as_string(a.substr(4)))
	root.size = Vector2i(64, 64)
	var old = root.get_node("Audio")
	root.remove_child(old)
	old.queue_free()
	audio = Manager.new()
	audio.name = "Audio"
	root.add_child(audio)
	click = AudioStreamPlayer.new()          # as in studio.gd: straight to the master bus
	click.volume_db = -8.0
	click.stream = load("res://audio/sounds/click.ogg")
	root.add_child(click)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for i in 4:
		audio.streams["note-%d" % i] = audio.CallNotes.stream("note-%d" % i)
	audio.streams["note-wrong"] = audio.CallNotes.stream("note-wrong")
	audio.streams["open"] = Manager.make_chime()
	for n in job.swap:
		audio.streams[n] = AudioStreamOggVorbis.load_from_file(String(job.swap[n].file))
	var f0 := int(job.f0)
	var f1 := int(job.f1)
	var file := FileAccess.open(String(job.log), FileAccess.READ)
	while not file.eof_reached():
		var line := file.get_line()
		if line == "":
			continue
		var d: Dictionary = JSON.parse_string(line)
		var at := int(d.f)
		if at < f0 or at >= f1:
			continue
		if d.k == "frame":
			frames[at] = d
		elif d.k == "play" and bool(d.ok) and (job.only.is_empty() or job.only.has(String(d.name))):
			plays[at] = plays.get(at, []) + [d]
	for e in job.extra:
		plays[int(e.f)] = plays.get(int(e.f), []) + [e]
	_scene(frames[frames.keys().min()], true)
	print("booth start ", Engine.get_process_frames())
	for i in range(f0, f1):
		if frames.has(i):
			_scene(frames[i], false)
		for d in plays.get(i, []):
			_play(d)
		await process_frame
	quit()

func _scene(d: Dictionary, first: bool) -> void:
	var c: Array = d.cam
	cam.global_transform = Transform3D(Basis(Vector3(c[3], c[4], c[5]), Vector3(c[6], c[7], c[8]), Vector3(c[9], c[10], c[11])), Vector3(c[0], c[1], c[2]))
	audio._wind.volume_db = float(d.wind)
	audio._rustle.volume_db = float(d.rustle)
	audio._rustle.global_position = Vector3(d.rp[0], d.rp[1], d.rp[2])
	if float(d.bed) >= 0.0 and not audio._meadow.playing:
		audio.start_ambience()
		audio._meadow.play(float(d.bed))
		audio._wind.play(fmod(float(d.bed), 20.0))

func _play(d: Dictionary) -> void:
	var name := String(d.name)
	var v := float(d.v)
	if job.swap.has(name):
		v *= db_to_linear(float(job.swap[name].get("gain_db", 0.0)))
	if name == "creator_click":
		click.play()
	elif name == "ui_click":
		audio.ui_click()
	elif bool(d.get("far", false)) or job.own.has(name):
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.stream = audio.streams[name]
		p.unit_size = 5.0            # as audio_manager.gd
		p.max_distance = 100.0
		if bool(d.get("far", false)):
			p.unit_size = 60.0
			p.max_distance = 0.0
			p.attenuation_filter_db = 0.0
		p.pitch_scale = float(d.r)
		p.volume_db = linear_to_db(v)
		root.add_child(p)
		p.global_position = Vector3(d.p[0], d.p[1], d.p[2])
		p.play()
	else:
		var p = audio.play_at(name, Vector3(d.p[0], d.p[1], d.p[2]), 0.5, float(d.r))
		if p != null:
			p.volume_db = linear_to_db(maxf(v, 0.001))
