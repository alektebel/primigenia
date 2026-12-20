extends SceneTree
# ED-2 item 5: every bar and meter names itself on hover, in both languages (game: vitals, calcium, rock armour, DNA counter,
# pack-card health; editor: the DNA card and its bar).
# godot --headless --audio-driver Dummy --path godot --script res://game/tests/bar_names_test.gd
const Signs := preload("res://ui/quiet_signs.gd")
const Strings := preload("res://ui/strings.gd")
const Pack := preload("res://ui/pack_slots.gd")
const Style := preload("res://ui/style.gd")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var game = root.get_node_or_null("Game")
	var signs = Signs.new()
	root.add_child(signs)
	signs.size = Vector2(1280, 720)
	await process_frame
	signs.stamina_visible = true
	signs.run_visible = true
	signs.recipe_seen = true
	signs.calcium = 40
	signs.mineral = 30
	signs.dna_balance = 12
	signs.pips_total = 4
	signs.pips_filled = 2
	for lang in ["es", "en"]:
		if game != null:
			game.settings["language"] = lang
		check(Strings.language() == lang, "language set to " + lang)
		for sign in ["health", "hunger", "stamina", "run", "calcium", "mineral", "dna"]:
			var pos: Vector2
			if sign == "dna":
				pos = signs.dna_center() + Vector2(8, 0)
			else:
				pos = Vector2(Style.u(Signs.LINE_X) + 20.0, signs.line_y(sign))
			var found: String = signs.sign_at(pos)
			check(found == sign, "[%s] hovering the %s line finds it (got '%s')" % [lang, sign, found])
			var tip: Array = signs.tip_lines(sign)
			check(tip.size() == 2 and str(tip[0]).strip_edges() != "" and str(tip[1]).strip_edges() != "", "[%s] %s has a name line and a why line" % [lang, sign])
			if tip.size() == 2:
				check(not str(tip[0]).begins_with("vital_") and not str(tip[1]).begins_with("vital_"), "[%s] %s tip is a translated sentence, not a key (%s)" % [lang, sign, tip[0]])
	# the two languages differ for each tip (a missing translation would repeat the English)
	for key in ["vital_calcium", "vital_mineral", "vital_dna", "vital_calcium_tip", "vital_mineral_tip", "vital_dna_tip", "vital_dna_rings"]:
		check(Strings.has(key) and Strings.TABLE[key][0] != Strings.TABLE[key][1], key + " exists in both languages")
	signs.queue_free()
	# pack cards: the health bar says "Health"
	var panel = Pack.new()
	root.add_child(panel)
	if panel.rows.is_empty():
		panel._ready()
	var ents := [{"x": 0.0, "z": 0.0, "hp": 10, "hp_max": 10, "species": 0, "family": false}, {"x": 2.0, "z": 0.0, "hp": 7, "hp_max": 20, "species": 0, "family": true, "lineage_species_id": 0}]
	var st := {"entities": ents, "pack": [{"slot": 0, "id": 1}], "active": -1}
	for lang in ["es", "en"]:
		if game != null:
			game.settings["language"] = lang
		panel.refresh(st, {}, 1)
		var tip: String = panel.rows[0].health.tooltip_text
		check(tip.contains(Strings.t("vital_health")) and tip.contains("7") and tip.contains("20"), "[%s] pack card health bar names itself: '%s'" % [lang, tip])
	panel.free()
	# editor: the DNA card and bar
	var ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await process_frame
	await process_frame
	for lang in ["es", "en"]:
		ui.set_lang(lang)
		await process_frame
		var card: Control = ui._dna_panel()
		check(card != null and card.tooltip_text != "" and card.tooltip_text.contains("320"), "[%s] the editor's DNA card names itself with its numbers: '%s'" % [lang, card.tooltip_text if card != null else ""])
		check(ui.dna_track.tooltip_text == card.tooltip_text, "[%s] and so does the bar" % lang)
	check(ui.dna_tip_text().contains("ADN") or ui.dna_tip_text().contains("DNA"), "tip text mentions DNA")
	print("bar names: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
