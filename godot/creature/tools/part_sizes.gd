extends SceneTree
## Prints size, mount radius and the radii the old and new eye, horn and boss take, for each species.
## godot --headless --path godot --script res://creature/tools/part_sizes.gd -- [types]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var types: Array = Array(a) if not a.is_empty() else ["ojo", "cuerno", "romo", "tail_hammer", "jaw_nipper"]
	for id in ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "merodeador", "hatchling", "brujula", "corona"]:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		for p in g.parts:
			if p.type in types:
				var c := Creature.new()
				root.add_child(c)
				c.load_genome(g)
				var mr: float = c.mount_radius(p.t)
				var s: float = p.get("size", 1.0)
				print("%-12s %-12s t=%.2f size=%.2f len=%s mount_r=%.3f  old_eye=%.3f new_eye=%.3f" % [id, p.type, p.t, s, str(p.get("len", "-")), mr, .2 * s, .53 * mr * pow(s, .72)])
				c.queue_free()
	quit()
