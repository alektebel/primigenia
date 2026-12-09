extends RefCounted
# The rule-card deck, Godot side (docs/briefs/rule-cards.md, DR-2a): the deck loads and filters, every arena stage resolves, every card loads without an error,
# Y and X write user://rule_checks.json (Y is refused on a card the game does not do), the header names the rule, G cycles into and out of the deck, N's meta carries
# the rule id. The data side (rules exist, active, same text; stages are real) is tools/decisions/tests/test_rule_cards.py.

const Scene := preload("res://devtools/arena/arena_scene.gd")
const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const RuleCards := preload("res://devtools/arena/rule_cards.gd")

const DIR := "user://devtools-test/rules"

func _scene():
	var sc := Scene.new()
	sc.auto_build = false
	sc.with_visuals = false
	sc.matrix_on = true
	return sc

func run(t) -> void:
	var base := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(base)
	var marks_file := base.path_join("rule_checks.json")
	if FileAccess.file_exists(marks_file):
		DirAccess.remove_absolute(marks_file)
	RuleCards.marks_path_override = marks_file
	MatrixData.labels_path_override = base.path_join("labels.json")
	# --- the deck
	var deck := RuleCards.load_deck()
	t.check(deck.size() >= 30 and deck.size() <= 50, "the deck has 30-50 cards (%d)" % deck.size())
	var a211 := RuleCards.load_deck("A211")
	t.eq(a211.size(), 13, "rules:A211 is the 13 cards of A211 (A211.12 is a process rule)")
	var combat := RuleCards.load_deck("combat")
	t.check(combat.size() > 0 and combat.all(func(c): return str(c.area) == "combat"), "rules:combat holds only combat cards (%d)" % combat.size())
	t.eq(RuleCards.load_deck("A211.14").size(), 1, "a rule id filters to its card")
	# --- the scene on A211
	var sc = _scene()
	Engine.get_main_loop().root.add_child(sc)
	sc.matrix_open("rules", ["A211"])
	t.check(sc.rules_on and sc.r_deck.size() == 13, "--arena=rules:A211 opens the 13 cards")
	t.eq(str(sc.matrix_meta().rule), str(sc.r_deck[0].rule), "N's meta carries the rule id")
	var seen := {}
	for i in sc.r_deck.size():
		var card: Dictionary = sc.r_deck[sc.r_i]
		seen[str(card.rule)] = true
		t.check(sc.session.error == "", "%s loads (%s)" % [str(card.rule), str(card.stage)])
		t.check(sc.matrix_header().contains(str(card.rule)) and sc.matrix_header().contains(RuleCards.wrap_text(str(card.text))), "%s: the header shows the rule and its text" % str(card.rule))
		if str(card.state) != "live":
			t.check(sc.matrix_header().contains("NOT BUILT" if str(card.state) == "not_built" else "DIFFERS"), "%s: the header says its state" % str(card.rule))
		sc.handle_key(KEY_TAB)
	t.eq(seen.size(), 13, "Tab walked all 13 cards and came back")
	t.eq(sc.r_i, 0, "Tab from the last card wraps to the first")
	sc.key_shift = true
	sc.handle_key(KEY_TAB)
	sc.key_shift = false
	t.eq(sc.r_i, 12, "Shift+Tab from the first card wraps to the last")
	# --- the marks
	var live_i := -1
	var differs_i := -1
	for i in sc.r_deck.size():
		if str(sc.r_deck[i].state) == "live" and live_i < 0:
			live_i = i
		if str(sc.r_deck[i].state) == "differs" and differs_i < 0:
			differs_i = i
	sc.rules_go(live_i)
	var live_rule := str(sc.r_deck[live_i].rule)
	t.check(sc.handle_key(KEY_Y), "Y is used")
	var f = JSON.parse_string(FileAccess.get_file_as_string(marks_file))
	t.check(typeof(f) == TYPE_DICTIONARY and str(f.get(live_rule, {}).get("mark", "")) == "holds", "Y on a live card writes holds to the file")
	t.check(str(f[live_rule].date).length() == 10, "with the date")
	t.check(sc.matrix_header().contains("HOLDS"), "and the card shows your mark")
	sc.handle_key(KEY_X)
	f = JSON.parse_string(FileAccess.get_file_as_string(marks_file))
	t.eq(str(f[live_rule].mark), "no", "X changes the mark to no")
	sc.rules_go(differs_i)
	var differs_rule := str(sc.r_deck[differs_i].rule)
	sc.handle_key(KEY_Y)
	f = JSON.parse_string(FileAccess.get_file_as_string(marks_file))
	t.check(not f.has(differs_rule), "Y on a card where the game differs is refused")
	sc.handle_key(KEY_X)
	f = JSON.parse_string(FileAccess.get_file_as_string(marks_file))
	t.eq(str(f[differs_rule].mark), "no", "X on it is allowed")
	t.check(not sc.m_card_open, "no rating card opens in the deck")
	# --- G leaves the deck and comes back
	sc.handle_key(KEY_G)
	t.check(not sc.rules_on and sc.beat_on, "G leaves the deck for the beat card")
	sc.handle_key(KEY_G)
	t.check(not sc.beat_on and sc.m_kind == "matrix", "and on to the matrix")
	sc.handle_key(KEY_G)
	sc.handle_key(KEY_G)
	sc.handle_key(KEY_G)
	t.check(sc.rules_on, "G cycles matrix, gallery, grid and back to the rules")
	sc.queue_free()
	await Engine.get_main_loop().process_frame
	# --- every card of the whole deck loads
	var sc2 = _scene()
	Engine.get_main_loop().root.add_child(sc2)
	sc2.matrix_open("rules", [])
	for i in sc2.r_deck.size():
		t.check(sc2.session.error == "", "%s loads" % str(sc2.r_deck[sc2.r_i].rule))
		sc2.handle_key(KEY_TAB)
	# --- the probes read a state dictionary and write nothing
	var rc := RuleCards.new()
	rc.reset_probe({"probe": "pack_size"})
	rc.observe({"pack": [{}, {}, {}]})
	t.eq(int(rc.probe.value), 3, "pack_size reads the pack of the state")
	rc.reset_probe({"probe": "gait_speeds"})
	rc.observe({"tick": 1, "active": -1, "entities": [{"x": 0.0, "z": 0.0}], "player": {"gait": "run"}})
	rc.observe({"tick": 2, "active": -1, "entities": [{"x": 0.6, "z": 0.0}], "player": {"gait": "run"}})
	t.check(absf(float(rc.probe.run) - 6.0) < 0.01, "gait_speeds: 0.6 m in one tick is 6 m/s run")
	sc2.queue_free()
	await Engine.get_main_loop().process_frame
	RuleCards.marks_path_override = ""
	MatrixData.labels_path_override = ""
