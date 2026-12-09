extends RefCounted
## A207 canon-card owner test. Sizes are documented starting interpretations,
## since lore has no numeric dimensions. Measure built geometry, not clamped combat radii.
const Creature := preload("res://creature/creature.gd")
const Model := preload("res://studio/model.gd")
const IDS := ["vinagron", "odrero", "trampero", "saltarroca", "hondero", "aguijon", "atalaya", "aceitera", "lanudo", "cierzo", "tizon", "arponera", "tragarenas", "globo", "tejedora"]
const BUILD_DIR := "res://data/creatures/canon/"
const MANIFEST := "res://data/creatures/canon_builds.json"

func run(t) -> void:
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not t.check(manifest is Dictionary, "canon scale manifest loads"):
		return
	var rows: Array = manifest.get("creatures", [])
	t.eq(rows.size(), IDS.size(), "15 scale/palette records")
	var files := Array(DirAccess.get_files_at(BUILD_DIR)).filter(func(f): return f.ends_with(".json"))
	t.eq(files.size(), IDS.size(), "exactly 15 genome files")
	var seen := {}
	var model := Model.new()
	for row in rows:
		var id: String = row.get("id", "")
		if not t.check(id in IDS and not seen.has(id), "expected unique creature: " + id):
			continue
		seen[id] = true
		var path := BUILD_DIR + id + ".json"
		var text := FileAccess.get_file_as_string(path)
		var doc = JSON.parse_string(text)
		if not t.check(doc is Dictionary, id + ": JSON loads"):
			continue
		var imported: Dictionary = model.import_doc(doc)
		if not t.check(imported.ok, "%s: creator import (%s)" % [id, imported.get("error", "")]):
			continue
		t.check(model.validate().ok, id + ": creator validation")
		var lore_path := ProjectSettings.globalize_path("res://").path_join("../" + row.lore).simplify_path()
		var lore = JSON.parse_string(FileAccess.get_file_as_string(lore_path))
		if t.check(lore is Dictionary, id + ": lore loads"):
			t.eq(lore.get("status"), "canon", id + ": source remains canon")
			t.eq(doc.name, lore.get("name", {}).get("es"), id + ": lore name")
		for i in 3:
			t.eq(doc.skin[["cA", "cB", "cC"][i]], row.palette[i], id + ": recorded palette")
		t.check(not row.approximations.is_empty(), id + ": explicit approximation list")
		var c := Creature.new()
		t.root.add_child(c)
		var result: Dictionary = c.load_genome(text)
		if t.check(result.ok, "%s: runtime import/build (%s)" % [id, result.get("error", "")]):
			t.check(is_instance_valid(c.body_mesh) and c.body_mesh.mesh != null, id + ": body mesh built")
			if is_instance_valid(c.body_mesh) and c.body_mesh.mesh != null:
				var box := c.body_mesh.get_aabb()
				var radius_cm := maxf(box.size.x, box.size.z) * 50.0
				var expected := float(row.radius_cm)
				t.check(expected > 0.0 and is_finite(radius_cm) and absf(radius_cm - expected) <= expected * .2,
					"%s: built body radius %.1f cm within 20%% of %.1f cm starting lore interpretation" % [id, radius_cm, expected])
				print("CANON %s body_radius_cm=%.2f target=%.1f body_height_cm=%.2f" % [id, radius_cm, expected, box.size.y * 100.0])
				var vertices: PackedVector3Array = c.body_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				t.check(not vertices.is_empty(), id + ": nonempty body vertices")
				t.check(Array(vertices).all(func(v): return v.is_finite()), id + ": finite body vertices")
			t.check(c.body_volume() > 0.0 and is_finite(c.body_volume()), id + ": positive finite body volume")
			var expected_legs := 0
			for p in doc.parts:
				if c.maker.is_leg(p.type):
					expected_legs += 2
			t.eq(c.legs.size(), expected_legs, id + ": all mirrored limbs built")
			if lore is Dictionary and lore.get("body_plan", {}).get("arms", 0) == 8:
				t.eq(c.legs.size(), 8, id + ": lore eight-legged body")
			var expected_parts := 0
			for p in doc.parts:
				if not c.maker.is_leg(p.type):
					expected_parts += 1 if absf(sin(float(p.ang))) < .14 else 2
			t.eq(c.parts.size(), expected_parts, id + ": all non-leg parts built")
			for mi in c.mesh_instances():
				t.check(mi.mesh != null and mi.get_aabb().size.is_finite(), id + ": valid part/growth mesh")
		c.free()
	for id in IDS:
		t.check(seen.has(id), "manifest includes " + id)
