extends RefCounted
# Dig look (docs/briefs/dig-look.md): the marks lie on the visual ground on any slope up to the 51.6 degree rest ceiling, and the dig
# animation (actions/dig_anim.gd) starts, runs and stops cleanly on 0, 2, 4, 6 and 8 legs, in each of the three versions.
# DIG_SITE=res://path overrides the script under test (used to show the old marks fail).

const DigAnim := preload("res://actions/dig_anim.gd")

class FakeStage extends Node:
	signal ticked(state)
	var cur := {}

static func _slope(deg: float) -> Callable:
	var m := tan(deg_to_rad(deg))
	return func(x: float, z: float) -> float: return m * x + 0.15 * sin(0.9 * z)

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

func _marks(t, deg: float) -> void:
	var ground := _slope(deg)
	var path := OS.get_environment("DIG_SITE")
	var site: Node3D = load(path if path != "" else "res://game/stage/dig_site.gd").new()
	var st := FakeStage.new()
	st.cur = {"dig": {"beds": [{"id": 1, "x": 3.0, "z": 2.0, "r": 2.0, "kind": 1, "dug": false}], "holes": [{"x": -4.0, "z": 5.0, "kind": 0}]}}
	site.setup(st, ground)
	var meshes := []
	_meshes(site, meshes)
	t.check(meshes.size() >= 10, "%.1f deg: the bed pieces and the hole exist (%d meshes)" % [deg, meshes.size()])
	var worst_bed := 0.0
	var worst_edge := 0.0
	var below := 0.0
	var rim_max := 0.0
	for mi in meshes:
		var is_hole := (mi.get_parent() as Node3D).position != Vector3.ZERO
		var is_flat: bool = (mi.mesh as Mesh).get_aabb().size.y <= 0.06 and (mi.mesh as Mesh).get_aabb().size.x > 0.3     # a patch or a crack
		if (is_hole and not (mi.mesh is ArrayMesh)) or (not is_hole and not is_flat):
			continue                                          # bone splinters, glass chips, clods: small and stand up from the ground on purpose
		var verts: PackedVector3Array = (mi.mesh as Mesh).get_faces()
		for v in verts:
			var w: Vector3 = (mi.get_parent() as Node3D).transform * (mi.transform * v)
			var dy := w.y - float(ground.call(w.x, w.z))
			below = minf(below, dy)
			if is_hole:
				rim_max = maxf(rim_max, dy)
				if Vector2(v.x, v.z).length() > 1.25:
					worst_edge = maxf(worst_edge, absf(dy))
			else:
				worst_bed = maxf(worst_bed, absf(dy))
	var floating := 0.0
	var buried := 0
	for mi in meshes:                                         # every piece, small ones too: its lowest point touches, it is not buried
		var up: Transform3D = (mi.get_parent() as Node3D).transform * (mi as Node3D).transform
		var lo := 1e9
		var hi := -1e9
		for v in (mi.mesh as Mesh).get_faces():
			var w: Vector3 = up * v
			var dy := w.y - float(ground.call(w.x, w.z))
			lo = minf(lo, dy)
			hi = maxf(hi, dy)
		floating = maxf(floating, lo)
		if hi < 0.0 or lo < -0.12:
			buried += 1
	t.check(floating <= 0.03, "%.1f deg: no piece (clod, splinter, chip, patch, crack) floats: lowest point at most 3 cm up (worst %.1f cm)" % [deg, floating * 100.0])
	t.check(buried == 0, "%.1f deg: no piece is buried whole or sunk more than 12 cm (%d)" % [deg, buried])
	t.check(worst_bed <= 0.03, "%.1f deg: bed patches and cracks stay within 3 cm of the ground (worst %.1f cm)" % [deg, worst_bed * 100.0])
	t.check(worst_edge <= 0.03, "%.1f deg: the hole's outer edge stays within 3 cm of the ground (worst %.1f cm)" % [deg, worst_edge * 100.0])
	t.check(below >= -0.01, "%.1f deg: nothing sinks under the ground (%.1f cm)" % [deg, below * 100.0])
	t.check(rim_max <= 0.22, "%.1f deg: the rim is no higher than 22 cm above the ground under it (%.1f cm)" % [deg, rim_max * 100.0])
	site.free()
	st.free()

func _desc(n_legs: int) -> Dictionary:
	var legs := []
	for i in n_legs:
		var row := i / 2
		var z := 0.5 - (0.9 * row / maxf(1.0, float(n_legs / 2 - 1))) if n_legs > 2 else 0.0
		legs.append({"hip": Vector3(0.12 if i % 2 == 0 else -0.12, 0.5, z), "upper": 0.3, "lower": 0.3, "side": 1 if i % 2 == 0 else -1})
	return {"legs": legs, "unit": 1.0}

func _pose(desc: Dictionary) -> Dictionary:
	var feet := []
	var hips := PackedVector3Array()
	var contact := []
	var swing := []
	for l in desc.legs:
		var h: Vector3 = l.hip
		hips.append(h)
		feet.append(Vector3(h.x, 0.05, h.z))
		contact.append(true)
		swing.append(0.0)
	return {"root": Transform3D(Basis.IDENTITY, Vector3.ZERO), "feet": feet, "hips": hips, "contact": contact, "swing_u": swing}

func _anim(t) -> void:
	var ground := func(x: float, z: float) -> float: return 0.0
	var traces := {}
	for ver in DigAnim.VERSIONS:
		DigAnim.version = ver
		for n in [0, 2, 4, 6, 8]:
			var d := _desc(n)
			var a := DigAnim.new()
			var base := _pose(d)
			var lowest := 0.0
			var moved := 0.0
			var tr := []
			for f in 90:                                     # 1.5 s at 60 fps of C digging
				var p := _pose(d)
				a.apply(p, d, ground, null, 1.0 / 60.0, {"on": true})
				lowest = minf(lowest, (p.root as Transform3D).origin.y)
				for j in n:
					moved = maxf(moved, (p.feet[j] as Vector3).distance_to(base.feet[j]))
					if (p.feet[j] as Vector3).y < -0.001:
						t.check(false, "%s %d legs: a paw went under the ground" % [ver, n])
				tr.append(snappedf(p.root.origin.y + float((p.feet[0] as Vector3).z if n > 0 else 0.0), 0.0001))
			t.check(a.active() and lowest < -0.01, "%s %d legs: the body lowers while digging (%.1f cm)" % [ver, n, lowest * 100.0])
			t.check(n < 4 or moved > 0.1, "%s %d legs: the paws rake (%.0f cm travel)" % [ver, n, moved * 100.0])
			t.check(n >= 4 or moved < 0.001, "%s %d legs: legs are left alone on a body with fewer than four" % [ver, n])
			t.check(a.kick.on and DigAnim.source() == a, "%s %d legs: soil flies while digging, from this creature" % [ver, n])
			var other := DigAnim.new()
			other.apply(_pose(d), d, ground, null, 1.0 / 60.0, {"on": false})
			t.check(DigAnim.source() == a and not other.kick.on, "%s %d legs: a creature that is not digging neither writes nor clears another's soil" % [ver, n])
			# C ends or cancels the dig: it eases out and then touches nothing
			for f in 40:
				var p2 := _pose(d)
				a.apply(p2, d, ground, null, 1.0 / 60.0, {"on": false})
			t.check(not a.active() and not a.kick.on and DigAnim.source() == null, "%s %d legs: stops cleanly within 0.4 s of the end or a cancel" % [ver, n])
			var p3 := _pose(d)
			a.apply(p3, d, ground, null, 1.0 / 60.0, {"on": false})
			t.check((p3.root as Transform3D).origin == Vector3.ZERO and (n == 0 or p3.feet[0] == base.feet[0]), "%s %d legs: after the dig the pose is the controller's, untouched" % [ver, n])
			if n == 4:
				traces[ver] = tr
	t.check(traces["A rake"] != traces["B scoop"] and traces["B scoop"] != traces["C kick"] and traces["A rake"] != traces["C kick"], "the three versions move differently")
	DigAnim.version = DigAnim.VERSIONS[0]

## The head dip is shared along the chain and never beyond the joints' limits (the two-legged body used to curl into a ring).
class FakeMap extends RefCounted:
	var head_chain := [3, 4, 5, 6, 7]
	var head_arc := PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	var head_limit := PackedFloat32Array([0.3, 0.3, 0.3, 0.3, 0.3])
class FakeLayer extends RefCounted:
	var map := FakeMap.new()
	var _mouth_world := Vector3.ZERO

func _bend(t) -> void:
	var ground := func(x: float, z: float) -> float: return 0.0
	for ver in DigAnim.VERSIONS:
		DigAnim.version = ver
		for n in [0, 2, 4]:
			var d := _desc(n)
			var a := DigAnim.new()
			var worst := 0.0
			var worst_joint := 0.0
			for f in 120:
				var p := _pose(d)
				p["act"] = {"bone_dp": PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])}
				a.apply(p, d, ground, FakeLayer.new(), 1.0 / 60.0, {"on": true})
				var sum := 0.0
				for i in range(3, 8):
					sum += p.act.bone_dp[i]
					worst_joint = maxf(worst_joint, absf(p.act.bone_dp[i]))
				worst = maxf(worst, absf(sum))
			t.check(worst <= DigAnim.MAX_NOD + 0.001 and worst_joint <= 0.3 + 0.001, "%s %d legs: the head dip stays under %.2f rad in all (%.2f) and each joint within its limit (%.2f)" % [ver, n, DigAnim.MAX_NOD, worst, worst_joint])
	DigAnim.version = DigAnim.VERSIONS[0]

func _free(t) -> void:
	var ground := func(x: float, z: float) -> float: return 0.0
	var d := _desc(4)
	var a := DigAnim.new()
	for f in 30:
		a.apply(_pose(d), d, ground, null, 1.0 / 60.0, {"on": true})
	t.check(DigAnim.source() == a, "a digging creature is the soil source")
	a = null
	t.check(DigAnim.source() == null, "a freed driver (death, scene change) leaves no soil source behind")

func run(t) -> void:
	_bend(t)
	_free(t)
	for deg in [0.0, 25.0, 45.0, 51.6]:
		_marks(t, deg)
	_anim(t)
