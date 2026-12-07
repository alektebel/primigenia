extends RefCounted
# The attack gallery and the grid's cells, Godot side (CR-0, docs/briefs/cr0-gallery.md): AG1 every card of the plan's table is there, marked BUILT, STAND-IN or
# NOT BUILT; Tab and Shift+Tab walk them, V switches the two runs, every built attack builds and shows its tell and status; the grid opens on the cell the launch
# argument names, every cell builds, a stand-in is marked, F jumps to the next flagged cell, G switches the lists. The C side is tools/combatgrid/test_grid.py.

const Scene := preload("res://devtools/arena/arena_scene.gd")
const MatrixData := preload("res://devtools/arena/matrix_data.gd")

const DIR := "user://devtools-test/gallery"

func _scene():
	var sc := Scene.new()
	sc.auto_build = false
	sc.with_visuals = false
	sc.matrix_on = true
	return sc

func run(t) -> void:
	var base := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(base)
	MatrixData.labels_path_override = base.path_join("labels.json")
	var grid := MatrixData.load_grid()
	t.check(bool(grid.ok), "the grid data loads (%s)" % str(grid.error))
	var cards := MatrixData.gallery_cycle(grid)
	t.check(cards.size() >= 45 and cards.size() <= 50, "about 45 gallery cards (%d)" % cards.size())
	var seen := {}
	var built := 0
	var standin := 0
	var notbuilt := 0
	for c in cards:
		t.check(str(c.id).begins_with("ag_") and not seen.has(str(c.id)), "%s: an ag_ id, once" % str(c.id))
		seen[str(c.id)] = true
		match str(c.status):
			"BUILT":
				built += 1
				t.check(not MatrixData.is_standin(c), "%s: built is not a stand-in" % str(c.id))
				t.check(c.atk.body != null, "%s: a built card has a body" % str(c.id))
			"STAND-IN":
				standin += 1
				t.check(MatrixData.standin_text(c).begins_with("STAND-IN"), "%s shows STAND-IN" % str(c.id))
			"NOT BUILT":
				notbuilt += 1
				t.check(c.atk.body == null, "%s: nothing to run" % str(c.id))
		var lines := MatrixData.gallery_lines(c)
		t.check(lines.size() >= 2 and " ".join(lines).contains("tell:") and " ".join(lines).contains("status:"), "%s shows its tell and status" % str(c.id))
		t.eq(c.variants.size(), 2, "%s has two runs" % str(c.id))
	t.check(built >= 12 and standin >= 3 and notbuilt >= 20, "built %d, stand-in %d, not built %d" % [built, standin, notbuilt])
	var ids := {}
	for k in ["bite", "claw_swipe", "peck", "pounce", "charge", "tail_strike", "stomp", "roar", "guard_curl", "spit", "quill_volley", "spine_volley", "flame", "flamethrower",
			"oil_vomit", "acid_spray", "frost_breath", "ice_spike", "sling", "web_shot", "venom_sting", "venom_harpoon", "stoop", "tentacle_lift", "swarm_pin", "song_phrases", "legendary"]:
		ids["ag_" + k] = true
	for k in ids:
		t.check(seen.has(k), "the card %s exists" % k)
	var cells := MatrixData.grid_cycle(grid)
	t.eq(cells.size(), 25 * 38, "the grid has 25 x 38 cells")
	var real := 0
	for c in cells:
		if not MatrixData.is_standin(c):
			real += 1
			t.check(not str(c.id).begins_with("si_"), "%s: real" % str(c.id))
		else:
			t.check(str(c.id).begins_with("si_") and MatrixData.standin_text(c).begins_with("STAND-IN"), "%s: a stand-in is marked" % str(c.id))
	t.eq(real, 13 * 8, "104 real cells (13 built attacks x 8 species)")
	t.check(grid.results.size() > 900, "grid.json is read (%d cells)" % grid.results.size())
	# --- the scene
	var sc1 = _scene()
	Engine.get_main_loop().root.add_child(sc1)
	sc1.matrix_open("gallery")
	t.check(sc1.matrix_on and sc1.m_kind == "gallery" and sc1.m_list.size() == cards.size(), "the gallery opens on its cards")
	t.eq(str(sc1.matrix_scenario().id), "ag_bite", "it starts on bite")
	t.check(sc1.matrix_header().contains("BUILT") and sc1.matrix_header().contains("tell:"), "the header shows BUILT and the tell")
	sc1.key_shift = false
	t.check(sc1.handle_key(KEY_TAB), "Tab is used")
	t.eq(str(sc1.matrix_scenario().id), "ag_claw_swipe", "Tab goes to the next card")
	sc1.key_shift = true
	sc1.handle_key(KEY_TAB)
	t.eq(str(sc1.matrix_scenario().id), "ag_bite", "Shift+Tab goes back")
	sc1.handle_key(KEY_TAB)
	t.eq(str(sc1.matrix_scenario().id), "ag_" + str(cards[cards.size() - 1].attack), "Shift+Tab wraps to the last card")
	sc1.key_shift = false
	# every card builds in both runs; the run (a) foe is a standing dummy, the body carries only the card's attack
	for i in cards.size():
		for v in [0, 1]:
			sc1.m_variant = v
			sc1.matrix_load(i)
			var c: Dictionary = cards[i]
			t.check(sc1.session.error == "" and sc1.session.foes.size() == 1, "%s run %d builds (%s)" % [str(c.id), v, sc1.session.error])
			if v == 0:
				t.eq(str(sc1.session.foes[0].kind), "dummy", "%s run a: a standing dummy" % str(c.id))
	sc1.m_variant = 0
	# the bite card: the body has a bite and no other attack
	sc1.matrix_load(0)
	var pp: Dictionary = sc1.session.player_profile
	t.check(int(pp.mouth) == 2 and int(pp.charge) == 0 and int(pp.spit) == 0 and int(pp.tail) == 0, "the bite card's body has the bite only")
	# V switches the run, W and P the player
	var before: String = str(sc1.session.foes[0].kind)
	t.check(sc1.handle_key(KEY_V), "V is used in the gallery")
	t.check(sc1.m_variant == 1 and str(sc1.session.foes[0].kind) != before, "V switches to run b (a real foe)")
	sc1.handle_key(KEY_V)
	t.eq(sc1.m_variant, 0, "and back")
	sc1.handle_key(KEY_W)
	t.check(sc1.m_watch, "W watches")
	sc1.session.stage.step_ticks(80)
	sc1.handle_key(KEY_P)
	t.check(not sc1.m_watch, "P plays")
	# a not-built card shows the plan as text and a dummy only
	for i in cards.size():
		if str(cards[i].status) == "NOT BUILT":
			sc1.matrix_load(i)
			t.check(sc1.matrix_header().contains("NOT BUILT") and sc1.matrix_header().contains("nothing to play"), "%s shows NOT BUILT and the planned text" % str(cards[i].id))
			break
	# a built card kills the dummy in watch mode (the move works)
	sc1.m_watch = true
	sc1.matrix_load(0)
	sc1.session.stage.step_ticks(900)
	t.check(bool(sc1.session.stage.cur.entities[1].dead) or float(sc1.session.stage.cur.entities[1].hp) < float(sc1.session.foes[0].profile.hp), "the watched bite hurts the dummy")
	sc1.m_watch = false
	t.check(sc1.m_card_open, "the dummy going down opens the rating card")
	sc1.m_card_open = false
	# G: gallery -> grid -> rules -> beats -> matrix -> gallery (each list keeps its place)
	sc1.handle_key(KEY_G)
	t.check(sc1.m_kind == "grid" and sc1.m_list.size() == 950, "G goes to the grid's cells")
	sc1.handle_key(KEY_G)
	t.check(sc1.rules_on and not sc1.r_deck.is_empty(), "G goes on to the rule cards")
	sc1.handle_key(KEY_G)
	t.check(not sc1.rules_on and sc1.beat_on, "G goes on to the beat card")
	sc1.handle_key(KEY_G)
	t.check(not sc1.rules_on and not sc1.beat_on and sc1.m_kind == "matrix", "G goes to the matrix")
	sc1.handle_key(KEY_G)
	t.eq(sc1.m_kind, "gallery", "and round to the gallery (it keeps its place)")
	sc1.queue_free()
	await Engine.get_main_loop().process_frame
	# --- the grid opens on the named cell
	var sc2 = _scene()
	Engine.get_main_loop().root.add_child(sc2)
	sc2.matrix_open("grid", ["flame", "babosa"])
	t.eq(str(sc2.matrix_scenario().id), "gc_flame__babosa", "grid:flame:babosa opens that cell")
	t.check(sc2.session.error == "" and str(sc2.session.foes[0].kind) == "Babosa", "and builds it against a Babosa")
	t.check(int(sc2.session.player_profile.fire) == 2 and int(sc2.session.player_profile.mouth) == 0, "with the flame body only")
	t.check(sc2.matrix_header().contains("GRID") and sc2.matrix_header().contains("the table: W fire") and sc2.matrix_header().contains("grid: kill"), "the header shows the table and what the grid measured")
	sc2.matrix_open("grid", ["acid_spray", "espinodo"])
	t.eq(str(sc2.matrix_scenario().id), "si_gc_acid_spray__espinodo", "a stand-in cell has the si_ id")
	t.check(sc2.matrix_header().contains("STAND-IN"), "and says STAND-IN")
	# every cell of a few columns builds: Tab through the first 60, then jump to the flagged ones
	sc2.matrix_load(0)
	for i in 60:
		sc2.handle_key(KEY_TAB)
		t.check(sc2.session.error == "", "cell %s builds" % str(sc2.matrix_scenario().id))
	var flagged := MatrixData.grid_flagged(sc2.m_list)
	t.check(flagged.size() > 0, "the grid has flagged cells (%d)" % flagged.size())
	sc2.matrix_load(0)
	sc2.handle_key(KEY_F)
	t.eq(sc2.m_i, int(flagged[0]), "F jumps to the first flagged cell")
	sc2.handle_key(KEY_F)
	t.eq(sc2.m_i, int(flagged[1]), "and the next")
	# the cell id goes to the notes and the labels
	t.eq(str(sc2.matrix_meta().scenario), str(sc2.m_list[sc2.m_i].id), "N would write the cell id")
	t.eq(str(sc2.matrix_meta().view), "grid", "and the view")
	sc2.queue_free()
	await Engine.get_main_loop().process_frame
	MatrixData.labels_path_override = ""
