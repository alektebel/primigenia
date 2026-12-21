extends SceneTree
## ED-2. Test the same addresses, samples and transforms used by the real editor.
const Model := preload("../model.gd")
const Column := preload("../vertebrae.gd")
var checks := 0
var failures := 0

func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		if failures < 12:
			printerr("FAIL: ", what)
		failures += 1

func _init() -> void:
	var model := Model.new()
	var column := Column.new()
	for seed_name in ["Starter E", "Merodeador", "Hatchling", "Starter C"]:
		model.new_from_seed(seed_name)
		var original := model.snapshot()
		column.rebuild(model.doc.nodes)
		check(model.snapshot() == original, "sampling is read-only")
		var rest: Array = model.doc.nodes
		for i in range(1, column.points.size() - 1):
			model.begin()
			var address := column.addresses[i]
			for motion in [Vector3(0, .13, .04), Vector3(0, 1.8, -.6), Vector3(0, -.5, .4)]:
				var target: Vector3 = column.points[i] + motion * Model.chain_spacing(rest)
				model.pull(address, target)
				var nodes: Array = model.doc.nodes
				var actual := Column.sample(nodes, address)
				var grounded := false
				for j in nodes.size():
					grounded = grounded or nodes[j].y <= nodes[j].r + Model.CLEARANCE + .0001
					if j == 0:
						continue
					var link := Model.point(nodes[j]) - Model.point(nodes[j - 1])
					var before := Model.point(rest[j]) - Model.point(rest[j - 1])
					check(absf(link.length() - before.length()) < .00002, "no stretched link")
					check(link.x > 0, "positive longitudinal projection")
					if j > 1:
						var prev := Model.point(nodes[j - 1]) - Model.point(nodes[j - 2])
						check(absf(prev.angle_to(link)) <= model.bend_limit(j - 1, nodes.size()) + .0001, "joint limit")
				check(actual.distance_to(target) < .0001 or grounded, "fractional target")
				var drawn := Column.new()
				drawn.rebuild(nodes)
				check(drawn.points.size() == column.points.size(), "interior pull keeps every spool")
				check(drawn.points[drawn.closest(address)].distance_to(target) <= .65 * Column.pitch(model.local_radius(address / (nodes.size() - 1))) + .002 or grounded, "visible target")
			model.cancel()
		for tail in [true, false]:
			var end := 0 if tail else rest.size() - 1
			var axis := (Column.position(rest[end]) - Column.position(rest[1 if tail else end - 1])).normalized()
			column.rebuild(rest, tail)
			var count := column.points.size()
			var fixed := column.points[-1 if tail else 0]
			model.begin()
			for k in 241:
				var target := Column.position(rest[end]) + axis * (mini(k, 240 - k) * .02 * model.natural_spacing(rest))
				model.bend_end(end, target.y, target.z)
				column.rebuild(model.doc.nodes, tail)
				check(absi(column.points.size() - count) <= 1, "%s tail=%s step %d count %d -> %d" % [seed_name, tail, k, count, column.points.size()])
				check(column.points[-1 if tail else 0].distance_to(fixed) < .0001, "stationary end")
				count = column.points.size()
			model.cancel()
	model.new_from_seed("Merodeador")
	while model.can_add_vertebra():
		model.add_vertebra(3)
	model.begin()
	var start := Time.get_ticks_usec()
	for i in 300:
		model.pull(15.3, Vector3(0, 2.5 + .3 * sin(i * .05), 8))
		column.rebuild(model.doc.nodes)
	print("32 controls, solve and sample mean us: ", (Time.get_ticks_usec() - start) / 300.0)
	model.cancel()
	print("vertebra checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
