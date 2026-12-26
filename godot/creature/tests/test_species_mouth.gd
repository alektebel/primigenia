extends SceneTree
## A renamed creature keeps its species' mouth, through the editor, JSON, both genome checks, the C core, and the nest siblings; and a name alone gives none.
## Run: godot --headless --audio-driver Dummy --path godot --script res://creature/tests/test_species_mouth.gd   (MOUTH_V3=0: nobody wears it)
const Model := preload("res://studio/model.gd")
const Genome := preload("res://creature/creature_genome.gd")
const Craneo := preload("res://creature/craneo.gd")
const Probe := preload("res://studio/stats_probe.gd")
const Family := preload("res://game/island/family.gd")
const FILES := {"Starter E: First loop": "starters/e_first", "Merodeador": "merodeador", "Garfio": "garfio", "Rondo": "rondo"}
var checks := 0
var failures := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		failures += 1
		print("  FAIL ", what)

func _initialize() -> void:
	_run.call_deferred()

func _v3(genome: Dictionary) -> bool:
	var c := Creature.new()
	root.add_child(c)
	c.build(genome)
	var v3: bool = c.jaw_bone >= 0
	c.free()
	return v3

func _load(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))

func _run() -> void:
	await process_frame
	var on := OS.get_environment("MOUTH_V3") != "0"
	for kind in FILES:
		var m := Model.new()
		ok(m.import_doc(_load(FILES[kind])).ok, kind + ": opens in the editor")
		var first: String = m.snapshot()
		ok(_v3(m.get_doc()) == on, kind + ": v3 mouth before the rename")
		m.set_name_("Rayo")
		m.set_name_("Rayo II")
		var text: String = m.to_json()
		ok(Genome.parse(text, m.parts_db.by_id).ok, kind + ": the creature module reads it")
		var back: Dictionary = JSON.parse_string(text)
		ok(back.name == "Rayo II" and back.get("species") == kind, kind + ": saved with its new name and its species")
		ok(m.validate().ok, kind + ": the editor accepts it")
		ok(_v3(back) == on, kind + ": v3 mouth after the rename and a save")
		ok(_v3(Family.varied_genome(back, 1, 0)) == on, kind + ": and on its siblings")
		var probe := Probe.new()
		var was: Dictionary = probe.measure(_load(FILES[kind]))
		var now: Dictionary = probe.measure(back)
		was.erase("ms")
		now.erase("ms")
		ok(was.ok and str(was) == str(now), kind + ": the C core reads it, with the same numbers as the original (%s)" % str(now.get("err", "")))
		var bad := back.duplicate(true)
		bad.species = "a<b"
		ok(not probe.measure(bad).ok and not Genome.parse(bad, m.parts_db.by_id).ok and not Model.Genome.validate(bad, m.parts_db.by_id).ok, kind + ": a bad species is refused by all three checks")
		m.set_name_(kind)
		ok(not m.get_doc().has("species") and m.snapshot() == first, kind + ": the old name gives the old document")
	var other := Model.new()
	other.new_from_seed("Babosa")
	other.set_name_("Garfio")
	ok(not _v3(other.get_doc()), "a Babosa called Garfio does not get Garfio's mouth")
	print("species mouth checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))
