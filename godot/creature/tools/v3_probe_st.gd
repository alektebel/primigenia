extends SceneTree
## Mouth v3 debug: prints one station's section points and its lining chain (H frame) and weights.
const Ex := preload("res://creature/exemplars.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	Ex.NEW_MOUTH = true
	root.get_node("Game").settings.quality = "high"
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/merodeador.json"))
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	for p in c.parts:
		if p.type == "fauces" and (p.node as Node3D).has_meta("v3_craneo"):
			var cr = p.node.get_meta("v3_craneo")
			for kk in [3, 6, 9]:
				var st: Dictionary = cr.stations[kk]
				print("station ", kk, " z ", snappedf(st.z, .001))
				print("  lo_out ", (st.st.lo_out as Array).map(func(v): return v.snappedf(.001)))
				print("  lo_in  ", (st.st.lo_in as Array).map(func(v): return v.snappedf(.001)))
				var ws := []
				for id in st.lin_lo:
					ws.append(snappedf(cr.lin_weights[id * 4 + 1], .01))
					ws.append((cr.Hb.inverse() * (cr.lining.pos[id] - cr.O)).snappedf(.001))
				print("  lin_lo ", ws)
	quit()
