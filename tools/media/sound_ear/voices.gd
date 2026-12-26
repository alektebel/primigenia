extends SceneTree
# Writes the sounds the game makes with code (the notes of the herd's call, the wrong note, the two-note chime) to WAV files, to measure them.
#   godot --headless --audio-driver Dummy --path godot --script <abs>/voices.gd -- <folder>
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var notes = load("res://audio/call_notes.gd")
	for n in ["note-0", "note-1", "note-2", "note-3", "note-wrong"]:
		notes.stream(n).save_to_wav(dir.path_join(n + ".wav"))
	load("res://audio/audio_manager.gd").make_chime().save_to_wav(dir.path_join("open.wav"))
	quit()
