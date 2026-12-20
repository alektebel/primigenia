extends SceneTree
# make godot-nest-edit-test: alpha note 154540..154752 (docs/briefs/alpha-playfix.md part B).
#   1. a refused evolve never shows a raw code: below 60 lifetime DNA the first growth says why, in ES and EN
#   2. "Done" with a paid edit below that threshold does not offer an Evolve that cannot succeed
#   3. an eye part starts on the head and an eye dropped on the head stays where it was dropped (ALPHA-4: no snap to a fixed slot)
#   4. a new player can finish the nest edit: one free apply, then one legal evolve once the 60 lifetime DNA are in, back at the nest
# godot --headless --audio-driver Dummy --path godot --script res://game/tests/nest_edit_test.gd
const Parts := preload("res://studio/parts_db.gd")
const Studio := preload("res://studio/ui/studio.gd")
const Profile := preload("res://game/stage/profile.gd")
const Genome := preload("res://studio/genome.gd")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)

func _init() -> void:
	call_deferred("run")

func has_code(t: String) -> bool:
	for tok in ["-24", "-23", "(-"]:
		if t.contains(tok):
			return true
	return false

func run() -> void:
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	setup["family"] = [Vector2(-4, 2), Vector2(4, 2), Vector2(0, 7)]
	var nests: Array = setup.get("nests", [])
	nests.append({"kind": 0, "x": 0.0, "z": 0.0, "hp": 0.0, "leader": -1, "members": []})
	setup["nests"] = nests
	var rc0: int = w.reset(setup)
	print("reset rc ", rc0, " ", w.last_error())
	check(rc0 == 0, "world resets with a nest family (first growth gate on)")
	check(w.quest_award(0, 45) == 0 and int(w.state().social.dna_balance) == 45 and int(w.state().social.dna_total) == 45 and int(w.state().social.first_growth_dna) == 60, "45 DNA earned (the task rewards before the growth) and the core says the first growth needs 60 (A242.11)")
	var db := Parts.new()
	var genome: Dictionary = Genome.parse(Profile.load_json("res://game/data/merodeador.json"), db.by_id).genome
	var starter: Dictionary = genome.duplicate(true)
	starter.parts = [{"type": "pico", "t": 1.0, "ang": 0.0, "size": 1.0, "level": 1, "tier": 0}]
	var counts: Array = []
	counts.resize(64)
	counts.fill(0)
	counts[2] = 1
	var profile := Profile.from_studio(starter, Profile.load_json("res://game/data/parts.json"))
	check(w.lineage_form(JSON.stringify(starter), profile.profile, counts, starter.name, false) == 0, "the starter body is the lineage's first form")
	var editor := Studio.new()
	editor.nest_world = w
	editor.nest_genome = genome
	root.add_child(editor)
	await process_frame
	check(editor.model.import_doc(starter).ok, "the editor holds the starter")
	editor.set_lang("es")
	# a priced edit: level an owned part up
	editor.nest_choice.select(0)
	editor._nest_try(0)
	check(editor.nest_pending_cost() > 0 and editor.nest_pending_cost() <= 45, "the edit costs %d, which 45 DNA pays" % editor.nest_pending_cost())
	editor._nest_confirm()
	var es: String = editor.nest_status.text
	check(not has_code(es) and es.contains("60") and es.contains("45"), "ES: refusal says why, no raw code ('%s')" % es)
	editor.set_lang("en")
	editor._nest_confirm()
	var en: String = editor.nest_status.text
	check(not has_code(en) and en.contains("60") and en.contains("45"), "EN: refusal says why, no raw code ('%s')" % en)
	check(JSON.parse_string(w.lineage()).generations.size() == 1 and int(w.state().social.dna_balance) == 45, "nothing was spent or created by the refusal")
	editor.request_done(false)
	await process_frame
	var panel = editor.get("_confirm")
	var texts := []
	if panel != null:
		for b in panel.find_children("*", "Button", true, false):
			texts.append(b.text)
	check(panel != null and texts.size() == 2 and not texts.any(func(t): return t.begins_with("Evolve") or t.begins_with("Evolucionar")), "Done offers no Evolve that cannot succeed (%s)" % str(texts))
	editor._close_confirm()
	# the free apply works from the same state
	editor._nest_try(1)
	var paint: Dictionary = editor.model.get_doc()
	paint.skin.cA = "#00ff00"
	editor.model.import_doc(paint)
	check(editor._nest_apply() == 0 and editor.applied_genome.skin.cA == "#00ff00", "a free paint change applies at 45 DNA")
	# 60 lifetime DNA: the same edit is legal
	check(w.quest_award(1, 15) == 0, "15 more DNA earned (60 in total)")
	editor._nest_try(0)
	var confirmed := [false]
	editor.nest_confirmed.connect(func(_g: Dictionary) -> void: confirmed[0] = true)
	editor._nest_confirm()
	check(confirmed[0] and JSON.parse_string(w.lineage()).generations.size() == 2, "with 60 lifetime DNA the edit evolves and the editor hands back to the nest")
	editor.queue_free()
	await process_frame
	# eyes
	check(db.defaults("ojo").t >= .86 and db.defaults("ojo").t <= .94, "a fresh eye starts on the head (t %.2f)" % db.defaults("ojo").t)
	var m = load("res://studio/model.gd").new(db)
	m.import_doc(genome.duplicate(true))
	var i: int = m.add_part("ojo", .78, .9)
	check(is_equal_approx(m.doc.parts[i].t, .78), "an eye dropped on the head stays where it was put (t %.2f)" % m.doc.parts[i].t)
	var j: int = m.add_part("ojo", .3, .9)
	check(is_equal_approx(m.doc.parts[j].t, .3), "an eye dropped on the tail stays where it was put")
	var k: int = m.add_part("pua", .8, .9)
	check(is_equal_approx(m.doc.parts[k].t, .8), "other parts are not moved")
	# the task card says how much DNA is missing
	var fq = load("res://game/stage/first_quest.gd").new()
	var ev := {"type": "all", "of": [{"type": "evolved"}, {"type": "part_owned", "id": "pua"}]}
	check(fq.dna_gap(ev, {"social": {"dna_total": 45, "first_growth_dna": 60}}) == 15, "the card counts 15 DNA missing at 45")
	check(fq.dna_gap(ev, {"social": {"dna_total": 120, "first_growth_dna": 60}}) == 0 and fq.dna_gap({"type": "kill"}, {}) == 0, "no line once covered, none for other tasks")
	for lang in ["en", "es"]:
		root.get_node("Game").settings["language"] = lang
		var line: String = load("res://ui/strings.gd").t("quest_dna_missing", [37])
		check(line.contains("37") and not line.contains("{"), "the missing-DNA line reads in %s: %s" % [lang, line])
	fq.free()
	print("nest edit test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
