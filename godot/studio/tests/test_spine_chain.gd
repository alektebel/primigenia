extends SceneTree
## ED-2 item 2: the spine chain stays one unbroken chain at every edit (property test, fixed seeds, 600 random edit sequences).
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_spine_chain.gd
const Model := preload("../model.gd")
const SEQUENCES := 600
const STEPS := 30
var fails := 0
var checks := 0

func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		fails += 1
		if fails < 25:
			printerr("FAIL: " + msg)

func _init() -> void:
	var m = Model.new()
	var seeds := ["Merodeador", "Starter E", "Zancuda", "Babosa", "Hatchling", "Starter C"]
	for sq in SEQUENCES:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + sq
		m.new_from_seed(seeds[sq % seeds.size()])
		var log := []
		for step in STEPS:
			var N: Array = m.doc.nodes
			var s_before: float = Model.chain_spacing(N)
			var op := rng.randi() % 8
			var i := rng.randi() % N.size()
			var what := ""
			match op:
				0: m.add_vertebra(mini(i, N.size() - 2)); what = "add%d" % i
				1: m.remove_vertebra(i); what = "rem%d" % i
				2:
					# an interior or end vertebra drag as the studio does it: one open edit, many pointer positions
					m.begin()
					var tgt := Vector2(N[i].y, N[i].z)
					for k in 6:
						tgt += Vector2(rng.randf_range(-.5, .5), rng.randf_range(-.5, .5)) * s_before * 1.5
						i = m.move_node(i, tgt.x, tgt.y)
					m.end()
					what = "drag%d" % i
				3:
					m.begin()
					var head := rng.randi() % 2 == 0
					var idx: int = m.doc.nodes.size() - 1 if head else 0
					for k in 5:
						var e: Dictionary = m.doc.nodes[idx]
						idx = m.bend_end(idx, clampf(float(e.y) + rng.randf_range(-1, 1) * s_before * 2.0, .3, 19), float(e.z) + rng.randf_range(-1, 1) * s_before * 3.0)
					m.end()
					what = "bend"
				4: m.set_node_radius(i, N[i].r * rng.randf_range(.4, 2.2)); what = "radius%d" % i
				5: m.undo(); what = "undo"
				6: m.redo(); what = "redo"
				7:
					m.begin()
					var idx2: int = m.doc.nodes.size() - 1
					m.bend_end(idx2, m.doc.nodes[idx2].y + s_before * rng.randf_range(0, 5), m.doc.nodes[idx2].z + rng.randf_range(-2, 2))
					m.end()
					what = "extend"
			log.append(what)
			var v: Array = Model.chain_violations(m.doc.nodes, Model.chain_spacing(m.doc.nodes))
			ok(v.is_empty(), "seq %d step %d (%s): %s | %s" % [sq, step, what, str(v), " ".join(log.slice(maxi(0, log.size() - 6)))])
			ok(m.doc.nodes.size() >= 4 and m.doc.nodes.size() <= 32, "seq %d node count %d" % [sq, m.doc.nodes.size()])
			var vres: Dictionary = m.validate()
			ok(vres.get("ok", false), "seq %d step %d (%s) validator: %s" % [sq, step, what, str(vres.get("error", ""))])
	print("spine chain checks: %d, failures: %d (sequences %d)" % [checks, fails, SEQUENCES])
	quit(1 if fails > 0 else 0)
