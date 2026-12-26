extends RefCounted
## Builds one of the 15 review creatures the way tools/media/criaturas.py's renders do (`criaturas.gd`): skull mouths on or off for this run, and for a
## creature whose own mouth is a pico / romo / jaw_nipper the skull preview replaces that part (a preview only: no data file is touched).
## Shared by the tuner and its tests, so what the tests build is what the owner sees.
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Schema := preload("res://devtools/look_tuner/look_schema.gd")
const Over := preload("res://creature/look_overrides.gd")

static func genome(rec: Dictionary) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % rec["id"]))

## Returns the built Creature (added under `parent`). The caller frees it.
static func build(parent: Node, rec: Dictionary, new_mouth: bool) -> Creature:
	var g := genome(rec)
	Exemplars.NEW_MOUTH = new_mouth
	if new_mouth and rec["swap"] != "":
		var swap: String = Over.wears(rec["gname"], rec["swap"])
		var done := false
		for i in g.parts.size():
			if g.parts[i].type in Schema.MOUTH_PARTS:
				var old: Dictionary = g.parts[i]
				g.parts[i] = {"type": "fauces", "t": old.t, "ang": old.get("ang", 0.0), "size": .5}
				done = true
				break
		if not done:
			g.parts.append({"type": "fauces", "t": 1.0, "ang": 0.0, "size": .5})
		Fauces.look_override = swap
	var c := Creature.new()
	parent.add_child(c)
	# The tuner's mouth sliders edit mouth_looks.gd, which the v3 mouths (craneo.gd, the default of the alpha's four species) do not read: without this
	# they would move nothing on Merodeador. The tuner shows the mouth it edits.
	var v3 := OS.get_environment("MOUTH_V3")
	OS.set_environment("MOUTH_V3", "0")
	c.load_genome(g)
	OS.set_environment("MOUTH_V3", v3)
	Fauces.look_override = ""
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()
	return c

## Sanity of a built creature: {"ok", "tris", "area", "extent", "why"}. NaN or inf anywhere, no triangles, no area, or a body that exploded fail it.
static func sanity(c: Node3D) -> Dictionary:
	var tris := 0
	var area := 0.0
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for p in v:
				if is_nan(p.x) or is_nan(p.y) or is_nan(p.z) or is_inf(p.x) or is_inf(p.y) or is_inf(p.z):
					return {"ok": false, "why": "NaN or inf vertex in " + str(m.get_path())}
				var q: Vector3 = m.global_transform * p
				lo = lo.min(q)
				hi = hi.max(q)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and not idx.is_empty():
				var i := 0
				while i + 2 < idx.size():
					area += .5 * (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]).length()
					tris += 1
					i += 3
			else:
				var i := 0
				while i + 2 < v.size():
					area += .5 * (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length()
					tris += 1
					i += 3
	if tris == 0 or area <= 1e-6:
		return {"ok": false, "why": "no triangles or zero area"}
	var ext := hi - lo
	return {"ok": true, "tris": tris, "area": area, "extent": maxf(ext.x, maxf(ext.y, ext.z)), "why": ""}
