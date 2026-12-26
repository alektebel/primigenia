extends SceneTree
# Ship check, run on the pack itself and not on the tree (build.sh): what the game reads by itself really opens there. The editor's Godot runs it, a release build has no --script.
#   godot --headless --audio-driver Dummy --main-pack <primigenia.pck> --script <this file, absolute path>
var bad := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	bad += int(not ok)

func _initialize() -> void:
	var lib: Dictionary = load("res://creature/creature_parts.gd").library()
	check(lib.ok and lib.templates.values().all(func(t): return not t.is_empty()), "every part of a creature has its mesh (missing: %s)" % [lib.failures])
	var far := FileAccess.get_file_as_bytes("res://game/stage/cine/far_island.bin")
	check(far.size() > 1000, "the island of the closing image (%d bytes)" % far.size())
	for p in ["res://game/data/islands/greybox.isl", "res://game/data/islands/star_massif.isl"]:
		check(FileAccess.get_file_as_bytes(p).size() > 1000, p)
	quit(int(bad > 0))
