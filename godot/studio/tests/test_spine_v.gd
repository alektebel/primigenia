extends SceneTree
## SPINE-V (owner 2026-12-21): short fixed-size vertebrae, drag-to-bend with no rotation handle, scroll = thickness only, old saves unchanged.
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_spine_v.gd
const Model := preload("../model.gd")
const Column := preload("../vertebrae.gd")
const OUTLINE_TOLERANCE := 1e-6   # genome units: loading never touches the control nodes, so the body outline must not move at all
var checks := 0
var fails := 0
var ui
var m

func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		fails += 1
		if fails < 20:
			printerr("FAIL: ", msg)

func _frames(n: int) -> void:
	for i in n:
		ui._idle = 0.0
		await process_frame

func spine_length(N: Array) -> float:
	var l := 0.0
	for i in range(1, N.size()):
		l += Model.point(N[i]).distance_to(Model.point(N[i - 1]))
	return l

func angles(N: Array) -> Array:
	var out := []
	for i in range(1, N.size()):
		out.append((Model.point(N[i]) - Model.point(N[i - 1])).angle())
	return out

func sizes(c: Column) -> Array:
	var out := []
	for i in c.points.size():
		out.append(c.transform_at(i, .68).basis.get_scale())
	return out

func _init() -> void:
	await process_frame
	t_old_saves()
	t_fixed_size()
	t_drag_chain()
	await t_ui()
	print("spine-v checks: %d, failures: %d" % [checks, fails])
	quit(1 if fails else 0)

## Every shipped creature file with a spine: loads, exports and re-reads with the same control nodes (body outline difference 0 <= tolerance),
## and its short vertebrae lie on the same curve with the fixed spacing.
func t_old_saves() -> void:
	var model := Model.new()
	var files := 0
	for f in DirAccess.get_files_at("res://game/data"):
		if not f.ends_with(".json"):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/" + f))
		if typeof(d) != TYPE_DICTIONARY or not d.has("nodes"):
			continue
		files += 1
		var res: Dictionary = model.import_doc(d)
		ok(res.ok, f + " imports")
		if not res.ok:
			continue
		var before: Array = d.nodes
		var after: Array = JSON.parse_string(model.to_json()).nodes
		ok(before.size() == after.size(), f + " same control count")
		var worst := 0.0
		for i in mini(before.size(), after.size()):
			for k in ["y", "z", "r"]:
				worst = maxf(worst, absf(float(before[i][k]) - float(after[i][k])))
		ok(worst <= OUTLINE_TOLERANCE, "%s outline difference %.9f" % [f, worst])
		var c := Column.new()
		c.rebuild(model.doc.nodes)
		var len_ := spine_length(model.doc.nodes)
		ok(absi(c.points.size() - roundi(len_ / Column.PITCH) - 1) <= 1, "%s vertebra count %d for length %.2f" % [f, c.points.size(), len_])
		for i in range(1, c.points.size()):
			var gap := c.points[i].distance_to(c.points[i - 1])
			ok(gap > .45 * Column.PITCH and gap < 1.55 * Column.PITCH, "%s gap %d %.4f" % [f, i, gap])
		# every vertebra sits on the curve the body is built from
		for p in c.points:
			var near := INF
			for k in range(1, c.curve.size()):
				near = minf(near, p.distance_to(Geometry3D.get_closest_point_to_segment(p, c.curve[k - 1], c.curve[k])))
			ok(near < .002, "%s vertebra off the curve by %.4f" % [f, near])
	ok(files >= 8, "found the creature files (%d)" % files)
	# an old save with a few long segments (three segments, each 1.2 long, thick): the same body, many short vertebrae
	var legacy := {"schema": "cpore.genome/4", "name": "legacy", "nodes": [{"y": .8, "z": 0.0, "r": .5}, {"y": .8, "z": 1.2, "r": .6}, {"y": .8, "z": 2.4, "r": .6}, {"y": .8, "z": 3.6, "r": .5}], "parts": [], "skin": {}, "regions": []}
	var lc := Column.new()
	lc.rebuild(legacy.nodes)
	ok(lc.points.size() >= 40 and lc.points.size() <= 50, "legacy long segments resample to short vertebrae (%d)" % lc.points.size())

## Vertebra size and count do not depend on thickness; a fixed pitch.
func t_fixed_size() -> void:
	var model := Model.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for seed_name in ["Starter E", "Merodeador", "Hatchling", "Starter C"]:
		model.new_from_seed(seed_name)
		var c := Column.new()
		c.rebuild(model.doc.nodes)
		var count := c.points.size()
		var base := sizes(c)
		for step in 40:
			model.set_node_radius(rng.randi() % model.doc.nodes.size(), rng.randf_range(.03, 1.7))
			var d := Column.new()
			d.rebuild(model.doc.nodes)
			ok(d.points.size() == count, "%s thickness changes the count (%d -> %d)" % [seed_name, count, d.points.size()])
			var now := sizes(d)
			for i in count:
				ok((now[i] - base[i]).length() < .0005, "%s vertebra %d size changed with thickness" % [seed_name, i])
		if seed_name != "Merodeador":
			ok(count >= 11 and count <= 20, "%s shows %d vertebrae" % [seed_name, count])

## 700 random drag sequences: chain stays contiguous and inextensible, a pulled vertebra drags its neighbours' angles.
func t_drag_chain() -> void:
	var model := Model.new()
	var changed_angles := 0
	for sq in 700:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + sq
		model.new_from_seed(["Starter E", "Merodeador", "Hatchling", "Starter C"][sq % 4])
		var rest: Array = model.doc.nodes.duplicate(true)
		var len0 := spine_length(rest)
		var a0 := angles(rest)
		var address := rng.randf_range(1.0, rest.size() - 2.0)
		model.begin()
		var c := Column.new()
		for k in 8:
			var target := Column.sample(rest, address) + Vector3(0, rng.randf_range(-.4, .8), rng.randf_range(-.3, .3)) * (k + 1) / 8.0
			model.pull(address, target)
			var N: Array = model.doc.nodes
			ok(absf(spine_length(N) - len0) < 1e-3, "total length changed %.5f -> %.5f" % [len0, spine_length(N)])
			ok(Model.chain_violations(N, Model.chain_spacing(N)).is_empty(), "chain violation seq %d step %d" % [sq, k])
			c.rebuild(N)
			for i in range(1, c.points.size()):
				var gap := c.points[i].distance_to(c.points[i - 1])
				ok(gap > .4 * Column.PITCH and gap < 1.6 * Column.PITCH, "vertebra gap %.4f seq %d" % [gap, sq])
		var a1 := angles(model.doc.nodes)
		var moved := 0
		for j in a0.size():
			if absf(angle_difference(a0[j], a1[j])) > .01:
				moved += 1
		if moved >= 2:
			changed_angles += 1
		model.cancel()
	ok(changed_angles > 600, "a drag turns the neighbours too (%d of 700)" % changed_angles)

func t_ui() -> void:
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	m.new_from_seed("Starter E")
	m.select(-1)
	ui.frame_creature()
	await _frames(25)
	ok(ui._handles().is_empty(), "no handle (no rotation bead, no circle) is shown on the spine when no part is selected")
	var v = ui.view
	var mid := -1
	var at := Vector2.ZERO
	for i in range(v.column.points.size() / 2, v.column.points.size()):
		at = ui.camera.unproject_position(v.to_global(v.column.points[i]))
		if ui._pick(at).kind == "node" and ui._pick(at).node == i:
			mid = i
			break
	ok(mid >= 0, "found a vertebra with no part over it")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	ui._stage_input(press)
	ok(ui._drag.get("kind") == "node", "pressing a vertebra starts a drag, not a rotation")
	ok(not ui._handles().has("rot"), "pressing a vertebra does not make a rotation handle")
	press.pressed = false
	ui._stage_input(press)
	m.cancel()
	# scroll over the vertebra: thickness of the body there changes, vertebrae do not
	var count: int = v.column.points.size()
	var base := sizes(v.column)
	var control: int = v.control_for(mid)
	var r0: float = m.doc.nodes[control].r
	for i in 5:
		ui._stage_wheel(1, at)
	ui._close_wheel_tx()
	await _frames(3)
	ok(m.doc.nodes[control].r > r0 * 1.3, "scroll thickens the body there (%.3f -> %.3f)" % [r0, m.doc.nodes[control].r])
	ok(v.column.points.size() == count, "scroll leaves the vertebra count")
	var now := sizes(v.column)
	var same := true
	for i in count:
		same = same and (now[i] - base[i]).length() < .0005
	ok(same, "scroll leaves every vertebra's size")
	for i in 10:
		ui._stage_wheel(-1, at)
	ui._close_wheel_tx()
	ok(m.doc.nodes[control].r < r0, "scroll the other way thins it")
