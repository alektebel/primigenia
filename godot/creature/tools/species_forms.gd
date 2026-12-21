extends SceneTree
## Which look variant each defined species gets today (form = hash(name) % 3, pupil from diet).
func _initialize() -> void:
	for id in ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "merodeador", "hatchling", "flyer", "cuarteta"]:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		root.add_child(c)
		var r := c.load_genome(g)
		print("FORM ", id, " name=", g.name, " ok=", r.ok, " form=", int(c.bio.seed) % 3, " pupil=", c.bio.pupil, " diet=", c.bio.diet, " types=", c.genome.parts.map(func(p): return p.type).filter(func(t): return t in ["ojo", "pata", "cuerno", "fauces", "zanca", "tallo"]))
	quit()
