extends SceneTree
## Screenshots and a frame sequence of the look tuner itself, software GL. Not the owner's launcher (tools/look-tuner.sh is).
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x900 --path godot \
##     --script res://devtools/look_tuner/tests/look_tuner_shots.gd -- <job.json>
## job: {"out": dir, "creature": "merodeador", "steps": [ {"do": "view", "v": "head"}, {"do": "jaw", "on": true}, {"do": "select", "type": "ojo"},
##       {"do": "set", "key": "mouth:jaw_depth", "v": 1.4}, {"do": "shot", "name": "a"}, {"do": "frames", "n": 30, "from": 0.4, "to": 1.4, "key": "mouth:jaw_depth", "name": "seq"} ], "overrides": "none"}
const Tuner := preload("res://devtools/look_tuner/look_tuner.tscn")
var tuner: Control
var job: Dictionary
var n_frames := 0

func _initialize() -> void:
	_run.call_deferred()

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, .92)

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	DirAccess.make_dir_recursive_absolute(job.out)
	if job.has("overrides"):
		preload("res://creature/look_overrides.gd").use_file(job.overrides)
	tuner = Tuner.instantiate()
	root.add_child(tuner)
	for i in 6:
		await process_frame
	var ci := 0
	for i in tuner.Schema.ROSTER.size():
		if tuner.Schema.ROSTER[i]["id"].ends_with(str(job.get("creature", "merodeador"))):
			ci = i
	tuner.select_creature(ci)
	for st in job.steps:
		match str(st["do"]):
			"view": tuner.set_view(st.v)
			"jaw": tuner.chk_jaw.button_pressed = bool(st.on)
			"walk": tuner.set_walking(bool(st.on))
			"new_mouth": tuner.chk_new.button_pressed = bool(st.on)
			"select":
				for i in tuner.c.parts.size():
					if str(tuner.c.parts[i].type) == str(st.type):
						tuner.sel_part = i
						break
				tuner._highlight()
				tuner._build_panel()
				tuner._update_status()
			"set":
				if not tuner.drag_slider(st.key, float(st.v), bool(st.get("final", true))):
					push_error("no slider " + str(st.key))
				tuner._rebuild_now()
			"look": tuner.state.set_wears(tuner._rec()["gname"], st.v, tuner.Schema.default_wear(tuner._rec()["gname"])); tuner._rebuild_now(); tuner._build_panel()
			"scroll": (tuner.panel_box.get_parent() as ScrollContainer).scroll_vertical = int(st.v)
			"wait":
				for i in int(st.n):
					await process_frame
			"thumb":
				for i in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				tuner.thumb_vp.get_texture().get_image().save_jpg("%s/%s.jpg" % [job.out, st.name], .92)
			"shot":
				for i in 4:
					await process_frame
				await _shot("%s/%s.jpg" % [job.out, st.name])
			"frames":
				var n := int(st.n)
				for k in n:
					var v := lerpf(float(st["from"]), float(st["to"]), float(k) / maxf(n - 1, 1))
					tuner.drag_slider(st.key, v, false)
					tuner._rebuild_now()
					for i in 2:
						await process_frame
					await _shot("%s/%s-%04d.jpg" % [job.out, st.name, k])
				tuner.state.commit()
	quit()
