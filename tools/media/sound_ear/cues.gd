extends SceneTree
# Every sound the alpha can ask for, one after another through the game's own mixer at the default volumes, with the camera where the chase camera is (7 m away), then the bed alone.
# loudness_mix.py measures the movie, so the table says what reaches the player and not only what is in the file.
#   xvfb-run ... godot --fixed-fps 30 --write-movie <out>.avi --path godot --script <abs>/cues.gd -- log=<out>.jsonl
const CAMERA_M := 7.0                # the chase camera to the creature, about
const GAP := 90                      # frames for each cue
var audio
var out: FileAccess

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("log="):
			out = FileAccess.open(a.substr(4), FileAccess.WRITE)
	root.size = Vector2i(64, 64)
	audio = root.get_node("Audio")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 0, CAMERA_M)
	cam.make_current()
	var click := AudioStreamPlayer.new()
	click.volume_db = -8.0
	click.stream = load("res://audio/sounds/click.ogg")
	root.add_child(click)
	var o := Vector3.ZERO
	var kid := 40.0                      # radius in cm of the starter's kind of body: rate and volume follow it
	await _wait(20)
	await _cue("step, thief running (4 m/s)", func(): audio.footstep(o, 4.0, 64.0))
	await _cue("step, walking (1 m/s)", func(): audio.footstep(o, 1.0, kid))
	await _cue("step, running (3 m/s)", func(): audio.footstep(o, 3.0, kid))
	await _cue("bite on a foe, light: punch", func(): audio.hit(o, 60.0))
	await _cue("bite on a foe, light: its cry", func(): audio.cry("hurt", o, 60.0, 0.35))
	await _cue("bite, heavy; every bite on the mound", func(): audio.pointer_cue("hit_heavy", o))
	await _cue("you are hurt: cry", func(): audio.pointer_cue("hurt_player", o))
	await _cue("you dodge", func(): audio.pointer_cue("dash", o))
	await _cue("a foe dodges", func(): audio.dodge(o))
	await _cue("block", func(): audio.block(o))
	await _cue("the thief warns", func(): audio.pointer_cue("windup_tick", o))
	await _cue("a foe gives up", func(): audio.pointer_cue("gave_up", o))
	await _cue("a foe is open; a task is done", func(): audio.pointer_cue("open", o))
	await _cue("a foe dies", func(): audio.cry("death", o, 60.0, 0.7))
	await _cue("a bite of a meal", func(): audio.eat_bite(o))
	await _cue("landing from a jump", func(): audio.play_at("step-1", o, 0.5, 0.7))
	for k in 4:
		await _cue("note %d" % (k + 1), func(): audio.call_note(k, o))
	await _cue("wrong note", func(): audio.call_note(-1, o))
	await _cue("a button", func(): audio.ui_click())
	await _cue("the creator's click", func(): click.play())
	await _cue("the giant throws you back, 12 m", func(): audio.play_at("aggro", Vector3(0, 5, -6), 1.0, 0.5), 180)
	await _cue("the giant's roar, 95 m", func(): audio.play_at("aggro", Vector3(0, 5, -88), 1.0, 0.5), 180)
	await _cue("the giant's roar, from the nest (172 m)", func(): audio.play_at("aggro", Vector3(0, 5, -165), 1.0, 0.5), 180)
	audio._meadow.volume_db = linear_to_db(0.5)
	await _cue("birds", func(): audio._meadow.play(), 600)
	audio._meadow.stop()
	audio._wind.volume_db = linear_to_db(0.12)
	await _cue("wind, valley floor", func(): audio._wind.play(), 600)
	audio._wind.stop()
	audio._rustle.volume_db = linear_to_db(0.12)
	await _cue("grass rustle, running", func(): audio._rustle.play(), 180)
	audio._meadow.play()
	audio._wind.play()
	await _cue("the bed: birds, wind and rustle", func(): pass, 600)
	quit()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _cue(name: String, play: Callable, frames := GAP) -> void:
	out.store_line(JSON.stringify({"name": name, "f0": Engine.get_process_frames(), "f1": Engine.get_process_frames() + frames}))
	out.flush()
	play.call()
	await _wait(frames)
