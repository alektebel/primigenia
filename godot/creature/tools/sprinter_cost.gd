extends SceneTree
## Triangles of the whole sprinter leg (upper, lower, foot, hip marker) for each of the three forms at both tiers.
## godot --headless --path godot --script res://creature/tools/sprinter_cost.gd
const DB := preload("res://studio/parts_db.gd")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game := root.get_node("Game")
	for q in ["high", "low"]:
		game.settings.quality = q
		for form in 3:
			var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
			g.parts[2] = DB.new().defaults("leg_sprinter")
			while (hash(g.name) & 0x7fffffff) % 3 != form:
				g.name += "x"
			var a := Creature.new()
			root.add_child(a)
			a.build(g)
			var leg = a.legs[2]
			var tris := 0
			var draws := 0
			for seg in [leg.upper, leg.lower, leg.foot, leg.hip_marker]:
				for mi in seg.find_children("*", "MeshInstance3D", true, false):
					tris += mi.get_meta("geo").idx.size() / 3
					draws += 1
			print("sprinter ", q, " form ", form, " tris ", tris, " draws ", draws)
			a.free()
	quit()
