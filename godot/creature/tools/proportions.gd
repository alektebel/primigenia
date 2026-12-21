extends SceneTree
## Proportion table. godot --headless --path godot --script res://creature/tools/proportions.gd -- <csv out> [mouth]
## One row per head-end/head part: head diameter at the attach point (2 x local ring radius) and the drawn part's extents as a fraction of it.
const Ex := preload("res://creature/exemplars.gd")
const HEAD := ["ojo", "fauces", "pico", "cuerno", "cresta", "romo", "jaw_nipper", "asta", "pinzas", "oreja"]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	Ex.NEW_MOUTH = a.size() > 1 and a[1] == "mouth"
	var rows := ["creature,body_len,head_d,neck_d,part,side,t,size,w_over_head,h_over_head,len_over_head"]
	var ids := {"rondo": "res://game/data/rondo.json", "zanco": "res://game/data/zanco.json", "espinodo": "res://game/data/espinodo.json", "garfio": "res://game/data/garfio.json", "acechalunas": "res://game/data/acechalunas.json",
		"babosa": "res://game/data/babosa.json", "merodeador": "res://game/data/merodeador.json", "hatchling": "res://game/data/hatchling.json"}
	for s in ["a_grazer", "b_runner", "c_sprawler", "d_knuckle", "e_first"]:
		ids["starter_" + s] = "res://game/data/starters/%s.json" % s
	for id in ids:
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(JSON.parse_string(FileAccess.get_file_as_string(ids[id])))
		var blen: float = c.rest[0].distance_to(c.rest[Creature.NS - 1])
		var head_d: float = c.rad[Creature.NS - 1 - Creature.NC] * 2.0
		var neck_d: float = c.rad[Creature.NS - 1 - Creature.NC - 8] * 2.0
		for p in c.parts:
			if not (p.type in HEAD):
				continue
			var hd: float = c.mount_radius(p.t) * 2.0
			var box := AABB()
			var first := true
			for mi in (p.node as Node).find_children("*", "MeshInstance3D", true, false):
				if mi.mesh == null:
					continue
				var b: AABB = mi.global_transform * mi.mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
			rows.append("%s,%.2f,%.3f,%.3f,%s,%s,%.2f,%.2f,%.2f,%.2f,%.2f" % [id, blen, hd, neck_d, p.type, p.side, p.t, p.size, box.size.x / hd, box.size.y / hd, box.size.z / hd])
		c.queue_free()
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()
	quit()
