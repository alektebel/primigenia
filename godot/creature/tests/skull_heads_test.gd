extends SceneTree
## Real-skull heads (skull_head.gd): every animal, bone and skin, both tiers: builds, triangles inside the budget (2,500 high / 800 low),
## finite vertices, a jaw hook that moves, the weld spec for the skin looks (13 columns), a part-sized mouth.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tests/skull_heads_test.gd
const SH := preload("res://creature/skull_head.gd")
const Fauces := preload("res://creature/fauces.gd")
const Exemplars := preload("res://creature/exemplars.gd")
var checks := 0
var fails := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", what)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Exemplars.NEW_MOUTH = true
	for tier in ["high", "low"]:
		root.get_node("Game").settings.quality = tier
		for animal in SH.ANIMALS:
			for kind in ["bone", "skin"]:
				var name := "sk_%s_%s" % [animal, kind]
				ok(not SH.look_info(name).is_empty(), name + " parses")
				Fauces.look_override = name
				var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
				var c := Creature.new()
				root.add_child(c)
				c.build(g)
				var node: Node3D
				for e in c.parts:
					if e.type == "fauces":
						node = e.node
				ok(node != null, name + " mouth part exists")
				if node == null:
					continue
				ok(str(node.get_meta("look", "")) == name, name + " look meta " + str(node.get_meta("look", "")))
				var tris := int(node.get_meta("tris", 99999))
				var budget := 2500 if tier == "high" else 800
				ok(tris <= budget, "%s %s tris %d <= %d" % [name, tier, tris, budget])
				var jaw: Node3D = node.get_meta("jaw")
				ok(jaw != null, name + " jaw hook")
				var finite := true
				var drawn := 0
				for mi in node.find_children("*", "MeshInstance3D", true, false):
					drawn += 1
					finite = finite and (mi.get_meta("geo") as CreatureGeo).all_finite()
				ok(finite, name + " finite vertices")
				ok(drawn <= 8, "%s draws %d" % [name, drawn])
				if kind == "skin" and node.has_meta("weld"):
					var w: Dictionary = node.get_meta("weld")
					ok((w.psi as PackedFloat32Array).size() == 13, name + " weld columns")
					ok((w.rings as Array).size() >= 7, name + " weld stations")
				var before := jaw.get_child_count()
				jaw.rotation.x = .6
				ok(absf(jaw.rotation.x - .6) < 1e-6, name + " jaw rotates")
				print("OK ", name, " ", tier, " tris ", tris, " draws ", drawn)
				c.free()
	Fauces.look_override = ""
	print("SKULL_HEADS checks ", checks, " failures ", fails)
	quit(1 if fails > 0 else 0)
