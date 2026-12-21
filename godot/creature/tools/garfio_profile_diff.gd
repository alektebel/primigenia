extends SceneTree
## Garfio's sim profile (Profile.from_studio + garfio-combat overwrite, as StageSetup.garfio_profile does) for each genome path given;
## prints the dictionaries as sorted JSON and EQUAL / DIFFERENT against the first.
##   godot --headless --path godot --script res://creature/tools/garfio_profile_diff.gd -- <genome.json> [<genome.json> ...]
const Profile := preload("res://game/stage/profile.gd")

func _initialize() -> void:
	var manifest: Dictionary = Profile.load_json("res://game/data/parts.json")
	var tiers: Dictionary = Profile.load_json("res://game/data/garfio-combat.json")
	var first := ""
	for path in OS.get_cmdline_user_args():
		var genome: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var base: Dictionary = Profile.from_studio(genome, manifest).profile
		for k in tiers:
			base[k] = tiers[k]
		var s := JSON.stringify(base, "", true)
		print("== ", path)
		print(s)
		if first == "":
			first = s
		else:
			print("EQUAL key by key" if s == first else "DIFFERENT")
	quit()
