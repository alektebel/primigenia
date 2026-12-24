extends SceneTree
## Headless tests for godot/ui and godot/audio. Run: make godot-ui-test

const Modes := preload("res://ui/modes.gd")
const JournalData := preload("res://ui/journal_data.gd")
const JournalModel := preload("res://ui/journal_model.gd")
const JournalView := preload("res://ui/journal_view.gd")
const Note := preload("res://ui/field_note.gd")
const Mock := preload("res://ui/mock_source.gd")
const GameUI := preload("res://ui/game_ui.gd")
const Ring := preload("res://ui/mode_ring.gd")
const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Glyphs := preload("res://ui/glyphs.gd")
const Strings := preload("res://ui/strings.gd")
const CreatureBars := preload("res://ui/creature_bars.gd")
const Onboarding := preload("res://ui/onboarding.gd")
const AudioManager := preload("res://audio/audio_manager.gd")
const Settings := preload("res://audio/audio_settings.gd")

var fails := 0
var checks := 0

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", msg)

func test_camera_page() -> void:
	# brief camera-free: the Camera page of the menu
	var cm = preload("res://ui/menu.gd").new()
	root.add_child(cm)          # in the tree, so it reads and writes Game.settings
	cm._build_rows()
	var picked := []
	cm.camera_action.connect(func(id: String) -> void: picked.append(id))
	var gs: Dictionary = root.get_node("Game").settings
	var gsave: bool = root.get_node("Game").persist_settings
	root.get_node("Game").persist_settings = false
	ok(cm.item_ids().has("camera"), "camera page: the menu lists Camera")
	cm.activate("camera")
	ok(cm.column == 1 and cm.page == "camera" and cm.rows.any(func(r): return r.key == "camera/follow") and cm.rows.any(func(r): return r.key == "camera/fov"), "camera page: Camera opens its own rows (follow, sliders)")
	var all_labelled := true
	for r in cm.rows:
		all_labelled = all_labelled and Strings.t(r.label) != r.label
		for o in r.get("options", []):
			all_labelled = all_labelled and Strings.t(o) != o
	ok(all_labelled, "camera page: every row and option has a label in both languages' table")
	ok(cm.value_of("camera/fov") == 48.0 and cm.value_of("camera/follow") == "stays" and cm.choice_index(cm.row_by_key("camera/follow")) == 1, "camera page: defaults are today's camera")
	cm.set_choice("camera/follow", 2)
	ok(gs["camera/follow"] == "running", "camera page: the follow choice writes the setting")
	var fov_row: Dictionary = cm.row_by_key("camera/fov")
	cm.row_focus = cm.rows.find(fov_row)
	cm._change(fov_row, 1)
	ok(gs["camera/fov"] > 48.0 and gs["camera/fov"] <= 90.0, "camera page: a key press moves the slider (%s)" % str(gs["camera/fov"]))
	cm.row_focus = cm.rows.find(cm.row_by_key("cam_view_2"))
	cm._key(_key_ev(KEY_RIGHT))
	cm._key(_key_ev(KEY_ENTER))
	cm.row_focus = cm.rows.find(cm.row_by_key("cam_views"))
	cm._key(_key_ev(KEY_ENTER))
	ok(picked == ["go_2", "landscape"], "camera page: the pick rows send their action (%s)" % str(picked))
	cm.activate("settings")
	ok(cm.page == "settings" and cm.rows.any(func(r): return r.key == "edit_anywhere"), "camera page: Settings still opens the old rows")
	gs["camera/follow"] = "stays"
	gs["camera/fov"] = 48.0
	root.get_node("Game").persist_settings = gsave
	cm.free()

func _key_ev(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e

func ids(list: Array) -> Array:
	return list.map(func(a): return a["id"])

func _initialize() -> void:
	root.get_node("Game").persist_settings = false           # the tests never write the player's settings
	root.get_node("Game").settings["language"] = "en"      # the tests read English strings whatever the OS language
	test_foundations()
	test_modes()
	test_journal_data()
	test_field_note()
	test_ring_geometry()
	test_minimap()
	test_social_ui()
	test_creature_bars()
	test_volumes()
	test_sounds()
	call_deferred("_finish")

func _finish() -> void:
	await test_ui_tags()
	await test_marker_redraw()
	await test_ui_flow()
	await test_loadout_ui()
	await test_signs_and_words()
	await test_menu_and_onboarding()
	await test_camera_page()
	await test_journal()
	await test_audio_manager()
	await test_first_quest_ui()
	print("ui tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)

func test_modes() -> void:
	ok(ids(Modes.abilities_for(Modes.ATTACK)) == ["bite", "charge", "spit", "tail_strike"], "attack abilities")
	ok(ids(Modes.abilities_for(Modes.BEFRIEND)) == ["sing", "dance", "charm", "pose"], "befriend abilities")
	ok(ids(Modes.abilities_for(Modes.OBSERVE)) == ["observe"], "observe abilities")
	ok(ids(Modes.abilities_for(Modes.INTIMIDATE)) == ["roar", "display"], "intimidate abilities")
	for m in Modes.ALL:
		ok(Modes.abilities_for(m).size() <= 4, "%s fits keys 1-4" % m)

func test_journal_data() -> void:
	# the old creature card's rows live in the journal data now
	var seen := {}
	for info in Mock.all_combinations():
		var s := JournalData.page(info)
		ok(s.temperament == JournalData.TEMPERAMENTS[info.temperament], "temperament text %s" % s.temperament)
		ok(s.relationship == JournalData.RELATIONSHIPS[info.relationship], "relationship text %s" % s.relationship)
		ok(s.diet != "" and s.species != "" and s.resolved.contains("/"), "diet/species/resolved shown")
		ok(s.likes.begins_with("Likes:"), "likes hint shown")
		seen["%s/%s" % [s.temperament, s.relationship]] = true
	ok(seen.size() == 12, "the page renders all 3x4 temperament/relationship pairs (%d)" % seen.size())
	var s2 := JournalData.page({"species": "X", "temperament": "aggressive", "diet": "omnivore", "relationship": "ally"})
	ok(s2.temperament == "Aggressive" and s2.diet == "Omnivore" and s2.relationship == "Ally", "string enums accepted")
	ok(s2.likes.contains("unknown"), "missing likes handled")
	var s3 := JournalData.page({"species": "Rondo", "temperament": 0, "diet": 0, "relationship": 2, "trust": 42, "mood": 25, "likes": ["sing", "fruit"], "dislikes": ["meat"], "resolved": 1, "resolved_total": 4})
	ok(s3.trust.begins_with("42") and s3.mood.begins_with("Joyful") and s3.likes.contains("sing, fruit") and s3.likes.contains("Dislikes: meat") and s3.resolved == "1 / 4", "page shows trust, mood, likes, dislikes and species resolved")
	ok(JournalData.page({"species": "Rondo", "carcass_meat": 3}).note.contains("3 bites"), "the page of a carcass shows the bites left")

func test_field_note() -> void:
	var note := Note.new()
	note.set_info({"id": 5, "species": "Rondo", "name": "Rondo", "diet": 0, "relationship": 2})
	var sn := note.snapshot()
	ok(sn.name == "Rondo" and sn.diet == "Herbivore" and sn.relationship == 2 and sn.sub == "", "the field note carries name, diet and relationship only")
	note.set_info({"id": 6, "species": "Rondo", "carcass_meat": 3})
	var sc := note.snapshot()
	ok(sc.sub == "remains" and sc.diet == "", "a carcass says remains")
	note.free()

func test_ring_geometry() -> void:
	var ring = Ring.new()
	ring.centre = Vector2(400, 300)
	ring.body_half_height = 70.0
	var r: float = ring.radius()
	ok(is_equal_approx(r, clampf(1.6 * 70.0, 84.0, 150.0)), "ring radius follows the body height (%.1f)" % r)
	ok(ring.sector_at(Vector2(0, -r)) == 0, "north = observe")
	ok(ring.sector_at(Vector2(r, 0)) == 1, "east = attack")
	ok(ring.sector_at(Vector2(0, r)) == 2, "south = intimidate")
	ok(ring.sector_at(Vector2(-r, 0)) == 3, "west = befriend")
	ok(ring.sector_at(Vector2(r * 0.7, -r * 0.7)) == 1 and ring.sector_at(Vector2(-r * 0.7, -r * 0.7)) == 3, "the whole east and west halves count, not only the axes")
	ok(ring.sector_at(Vector2(5, 5)) == -1 and ring.sector_at(Vector2(0, -r * 3.0)) == -1, "the centre and far outside are none")
	ok(ring.mode_at(0) == Modes.OBSERVE and ring.mode_at(1) == Modes.ATTACK and ring.mode_at(2) == Modes.INTIMIDATE and ring.mode_at(3) == Modes.BEFRIEND, "modes by side")
	ring.free()

func test_social_ui() -> void:
	# C2: the Eat mode, the carcass radial, the card's trust fields, the beat window
	ok(ids(Modes.abilities_for(Modes.EAT)) == ["eat"] and Modes.is_mode(Modes.EAT), "eat mode")
	ok(Modes.VERB_NUMBERS.befriend == 11 and Modes.VERB_NUMBERS.eat == 15 and Modes.ITEMS == ["plant", "fruit", "meat", "bone"], "verb numbers match world.h")
	var ring = Ring.new()
	ring.carcass = true
	ok(ring.mode_at(1) == Modes.EAT and ring.mode_at(0) == Modes.OBSERVE, "carcass ring: Eat east, Observe north")
	ok(ring.enabled_at(0) and ring.enabled_at(1) and not ring.enabled_at(2) and not ring.enabled_at(3), "carcass ring has no Befriend or Intimidate")
	var chosen := []
	ring.chosen.connect(func(m): chosen.append(m))
	ring.choose(3)
	ring.choose(1)
	ok(chosen == [Modes.EAT], "only Eat is chosen on a carcass")
	ring.free()
	var Gm = load("res://game/island/ground_marks.gd")
	ok(Gm.in_window(0) and Gm.in_window(2) and Gm.in_window(10) and Gm.in_window(11) and not Gm.in_window(3) and not Gm.in_window(9), "beat window is +-2 ticks of a 12 tick beat")

func test_volumes() -> void:
	var path := "user://test_settings_%d.cfg" % Time.get_ticks_usec()
	var s = Settings.new(path)
	ok(is_equal_approx(s.values.master, 0.7), "default master")
	s.set_value("master", 0.25)
	s.set_value("music", 2.0)
	s.set_value("sfx", 0.1)
	s.set_value("ambience", 0.9)
	s.set_value("mute", true)
	var s2 = Settings.new(path)
	ok(is_equal_approx(s2.values.master, 0.25), "master persisted")
	ok(is_equal_approx(s2.values.music, 1.0), "music clamped and persisted")
	ok(is_equal_approx(s2.values.sfx, 0.1) and is_equal_approx(s2.values.ambience, 0.9), "sfx/ambience persisted")
	ok(s2.values.mute == true, "mute persisted")
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("video", "vsync", true)
	cf.save(path)
	s2.set_value("master", 0.5)
	cf.load(path)
	ok(cf.get_value("video", "vsync", false) == true, "other settings sections preserved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_sounds() -> void:
	var text := FileAccess.get_file_as_string("res://audio/sounds/CREDITS.md")
	var re := RegEx.new()
	re.compile("\\| `([a-z0-9\\-]+\\.ogg)` \\|")
	var files: Array[String] = []
	for m in re.search_all(text):
		files.append(m.get_string(1))
	ok(files.size() == 15, "CREDITS lists 15 sounds (%d)" % files.size())
	var am := AudioManager.new("user://unused.cfg")
	for f in files:
		ok(am.load_stream(f.get_basename()) != null, "loads %s" % f)
		ok(AudioManager.NAMES.has(f.get_basename()), "manager knows %s" % f)
	ok(AudioManager.NAMES.size() == files.size(), "manager list equals credits")
	am.free()

func test_ui_flow() -> void:
	var ui := GameUI.new()
	root.add_child(ui)
	await process_frame
	var presses := []
	ui.ability_pressed.connect(func(i, a): presses.append(a["id"]))
	var modes := []
	ui.mode_changed.connect(func(m): modes.append(m))
	ok(ui.mode == Modes.NONE and ui.abilities.is_empty(), "no default mode: nothing on keys 1-4")
	ui._unhandled_input(_key_event(KEY_1))
	ok(presses.is_empty(), "key 1 does nothing before a mode is chosen")
	ui.set_mode(Modes.BEFRIEND)
	ok(ui.mode == Modes.BEFRIEND and ids(ui.abilities) == ["sing", "dance", "charm", "pose"], "befriend sets abilities")
	ok(ui.petals.count() == 4 and ui.petals.id_at(0) == "sing" and ui.petals.glyph_at(0) == "sing" and ui.petals.id_at(3) == "pose", "the petals show the befriend skills with their glyphs")
	ui.set_mode(Modes.OBSERVE)
	ok(ui.petals.count() == 1 and ui.petals.glyph_at(0) == "observe", "observe shows one petal")
	ui.set_mode(Modes.INTIMIDATE)
	ok(ui.petals.count() == 2 and ui.petals.glyph_at(0) == "roar" and ui.petals.glyph_at(1) == "display", "intimidate shows two petals")
	ok(ids(ui.abilities) == ["roar", "display"], "intimidate abilities in ui")
	ok(modes == [Modes.BEFRIEND, Modes.OBSERVE, Modes.INTIMIDATE], "mode_changed emitted")
	ui.set_mode("bogus")
	ok(ui.mode == Modes.INTIMIDATE, "unknown mode ignored")
	ui.select(Mock.creature(1), true, Vector2(500, 380))
	ok(ui.mode == Modes.NONE and ui.abilities.is_empty() and ui.petals.count() == 0, "select() sets no mode and shows no petals")
	ok(not ui.defence.shown, "no guard and dodge marks without a fight or Attack mode")
	ok(ui.note.visible and ui.ring.visible, "select shows the field note and opens the ring")
	var nsnap: Dictionary = ui.note.snapshot()
	ok(nsnap.name == "Rondo" and nsnap.has("diet") and nsnap.has("relationship"), "the field note carries the species")
	presses.clear()
	ui._unhandled_input(_key_event(KEY_1))
	ok(presses.is_empty(), "keys 1-4 do nothing until a mode is chosen")
	# mouse only: the move keys do not choose a mode
	ui._unhandled_input(_key_event(KEY_A))
	ui._unhandled_input(_key_event(KEY_W))
	ok(ui.mode == Modes.NONE and ui.ring.visible, "W A S D do not choose on the ring (they keep walking)")
	# a click on the west side chooses Befriend; the click is consumed, one outside is not
	var c: Vector2 = ui.ring.centre
	var r: float = ui.ring.radius()
	var outside := _mouse(c + Vector2(0, -r * 4.0), true)
	ok(not ui.ring.handle_input(outside) and ui.ring.visible, "a click outside the hit zones is not consumed")
	var west := _mouse(c + Vector2(-r, 0), true)
	ok(ui.ring.handle_input(west), "a click on the west arc is consumed")
	ok(ui.mode == Modes.BEFRIEND and not ui.ring.visible, "the west side chooses Befriend and closes the ring")
	ok(ui.ring.handle_input(_mouse(c + Vector2(-r, 0), false)), "the release of that click is consumed too")
	ui._unhandled_input(_key_event(KEY_TAB))
	ok(ui.ring.visible, "Tab reopens the ring")
	ui.ring.choose_mode(Modes.ATTACK)
	ok(ui.mode == Modes.ATTACK and not ui.ring.visible, "choose_mode(Attack)")
	ok(ui.defence.shown, "Attack mode shows guard and dodge at your feet")
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.physical_keycode = KEY_2   # the InputMap actions match physical keys
	key.pressed = true
	ui._unhandled_input(key)
	ok(presses == ["charge"], "key 2 presses ability 2 (%s)" % [presses])
	ui.set_abilities([{"id": "x", "name": "X", "enabled": false}])
	ui._press(0)
	ok(presses.size() == 1, "disabled ability does not fire")
	ui.show_message("Hello")
	ui.show_dna(10)
	ui.show_damage(Vector2(300, 200), 17)
	ui.flash("hit")
	ui.set_windup(0.5, "Charge")
	ui.set_player("Test", 40, 100, 20, 50)
	await process_frame
	ok(ui.words.whisper_text == "Hello", "a message is a whisper line (%s)" % ui.words.whisper_text)
	ui.set_paused(true)
	ok(ui.pause_screen.visible and ui.pause_screen.open and not ui.menu.open and ui.veil.flat_amount > 0.5, "the pause screen opens over the veil")
	ui.set_paused(false)
	# Esc: closes the ring, keeps the selection; then deselects; then the menu
	ui.select(Mock.creature(2), true, Vector2(500, 380))
	ui._unhandled_input(_key_event(KEY_ESCAPE))
	ok(not ui.ring.visible and not ui.selected.is_empty() and not ui.paused, "Esc closes the ring and keeps the selection")
	ui._unhandled_input(_key_event(KEY_ESCAPE))
	ok(ui.selected.is_empty() and not ui.paused, "a second Esc deselects")
	ui._unhandled_input(_key_event(KEY_ESCAPE))
	ok(ui.paused, "a third Esc opens the menu")
	ui.set_paused(false)
	ui.select(Mock.creature(1))
	ui.clear_selection()
	ok(not ui.note.visible or ui.note.info.is_empty(), "clear selection hides the field note")
	# a fight starts: select(info, false) with fight goes straight to attack
	var fi := Mock.creature(3)
	fi["fight"] = true
	ui.select(fi, false)
	ok(ui.mode == Modes.ATTACK and not ui.ring.visible, "a fight selects the attacker in attack mode with no ring")
	ui.queue_free()

func _mouse(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.position = pos
	m.pressed = pressed
	return m

func test_signs_and_words() -> void:
	var g = root.get_node("Game")
	g.settings["numbers"] = false
	g.settings["reduced_motion"] = false
	var ui := GameUI.new()
	root.add_child(ui)
	await process_frame
	var s = ui.signs
	ui.set_player("X", 100, 100, 50, 50)
	s._process(3.0)
	ui.set_player("X", 80, 100, 50, 50)
	ok(s.sign_alpha("health") > 0.99 and absf(s.hp_frac - 0.8) < 0.001, "a change brightens the health line (hp_frac %.2f)" % s.hp_frac)
	for k in 8:
		s._process(0.5)
	ok(is_equal_approx(s.sign_alpha("health"), Style.REST_ALPHA), "the resting opacity returns after REST (%.3f)" % s.sign_alpha("health"))
	ok(not s.stamina_visible, "the stamina line is hidden at full")
	ui.set_player("X", 80, 100, 20, 50)
	s._process(0.1)
	ok(s.stamina_visible, "the stamina line shows below full")
	ui.set_player("X", 80, 100, 50, 50)
	for k in 6:
		s._process(0.5)
	ok(not s.stamina_visible, "and hides 2 s after it is full again")
	ok(not s.run_visible, "the run line is hidden at full")
	ui.set_run(400, true)
	s._process(0.1)
	ok(s.run_visible and absf(s.run_frac - 0.4) < 0.001 and s.running, "the run line shows while running, at 40 %% (%.2f)" % s.run_frac)
	ui.set_run(1000, false)
	for k in 6:
		s._process(0.5)
	ok(not s.run_visible, "and hides 2 s after the run stamina is full again")
	ui.set_fight(true)
	s.set_fight(true)
	s._process(0.1)
	ok(s.stamina_visible, "a fight shows the stamina line")
	s.set_fight(false)
	ok(not s.low_health and ui.veil.low_health == 0.0, "no low health at 80 %")
	ui.set_player("X", 20, 100, 50, 50)
	ok(s.low_health and ui.veil.low_health > 0.0, "below 30 % sets low_health and the ember vignette")
	ok(ui.veil.edge_now() > 0.0, "the ember vignette is on")
	ui.set_player("X", 100, 100, 50, 50)
	# DNA: the spendable balance, species rings, a mote
	ui.set_meters(9, 4, 1, 4, 70, 100)
	ok(s.dna_text() == "4" and s.dna_total == 9, "the DNA sign shows the spendable balance, the total is the journal's (%s)" % s.dna_text())
	ok(s.pips_total == 4 and s.pips_filled == 1, "one ring per species present, filled when resolved")
	ui.set_meters(12, 7, 1, 4, 70, 100)
	ui.show_dna(3, "carcass", Vector3(0, 1, 0))
	ok(ui.motes.active() == 1 and s.dna_text() == "4" and ui.last_dna_source == "carcass", "a DNA gain creates one mote and the number waits for it (%s)" % s.dna_text())
	ui.motes._process(0.9)
	ok(ui.motes.active() == 0 and s.dna_text() == "7", "the number changes when the mote lands (%s)" % s.dna_text())
	g.settings["reduced_motion"] = true
	ui.set_meters(15, 10, 1, 4, 70, 100)
	ui.show_dna(3, "kill")
	ok(ui.motes.active() == 0 and s.dna_text() == "10", "with Less motion the number changes at once")
	g.settings["reduced_motion"] = false
	# the seed
	var pauses := []
	ui.pause_toggled.connect(func(p): pauses.append(p))
	s.size = Vector2(1280, 720)
	var down := _mouse(s.seed_center(), true)
	ok(s.handle_input(down), "a click on the seed is consumed")
	ok(pauses == [true] and ui.paused, "the seed opens the menu (pause_toggled(true))")
	ui.set_paused(false)
	# words: one whisper at a time, a moment line queues, numbers only with Numbers: On
	ui.show_message("A")
	ui.show_message("B")
	ok(ui.words.whisper_text == "B", "one whisper at a time: the newer replaces the older")
	ui.show_moment("First", "bone")
	ui.show_moment("Second")
	ok(ui.words.moment_text == "First" and ui.words._m_queue.size() == 1, "a moment line queues")
	ui.show_float(Vector3(0, 1, 0), "+9", Palette.LICHEN)
	ui.show_damage(Vector2(300, 200), 17)
	ok(ui.words._floats.is_empty(), "no numbers on screen with Numbers: Off")
	g.settings["numbers"] = true
	ui.show_damage(Vector2(300, 200), 17)
	ok(ui.words._floats.size() == 1, "damage numbers appear with Numbers: On")
	g.settings["numbers"] = false
	ui.flash("hit")
	ok(ui.veil.hit > 0.9, "a hit flashes the edge veil")
	ui.queue_free()

func test_minimap() -> void:
	var Mm := load("res://ui/minimap.gd")
	var mm = Mm.new()
	mm.player = Vector2(10, 20)
	mm.size = Vector2(1280, 720)
	var p: Vector2 = mm.world_to_map(Vector2(10 + Mm.WORLD_RADIUS, 20))
	ok(is_equal_approx(p.x, Style.u(Mm.RADIUS_U)) and is_zero_approx(p.y), "the map is centred on the player, its edge is WORLD_RADIUS away")
	var c: Vector2 = mm.map_centre()
	ok(c.x > 1100 and c.y < 100, "the round map sits top-right (%s)" % c)
	mm.free()

func test_menu_and_onboarding() -> void:
	var g = root.get_node("Game")
	var am := AudioManager.new("user://test_menu_%d.cfg" % Time.get_ticks_usec())
	root.add_child(am)
	var ui := GameUI.new()
	root.add_child(ui)
	await process_frame
	ui.bind_audio(am)
	var m = ui.menu
	m.size = Vector2(1280, 720)
	ui.open_full_menu()
	ok(ui.paused and not ui.pause_screen.open and m.open and m.column == 0 and m.focused_id() == "resume", "the menu opens on Resume")
	# keyboard reaches every item
	var seen := {}
	for i in m.item_ids().size():
		seen[m.focused_id()] = true
		m.handle_input(_key_event(KEY_DOWN))
	ok(seen.size() == m.item_ids().size(), "Down reaches every item (%d)" % seen.size())
	ok(m.focused_id() == "resume", "and wraps")
	m.handle_input(_key_event(KEY_UP))
	ok(m.focused_id() == "main_menu", "Up wraps to the last item")
	# the settings column: rows reachable, a choice changes a visible string at once
	m.focus = m.item_ids().find("settings")
	m.handle_input(_key_event(KEY_ENTER))
	ok(m.column == 1, "Enter on Settings opens the second column")
	var reached := {}
	for i in m.rows.size():
		reached[m.rows[m.row_focus].key] = true
		m.handle_input(_key_event(KEY_S))
	ok(reached.size() == m.rows.size(), "keyboard reaches every setting row (%d)" % reached.size())
	g.settings["language"] = "en"
	var en: String = Strings.t("resume")
	m.row_focus = 0
	m.handle_input(_key_event(KEY_RIGHT))
	ok(g.settings["language"] == "es" and Strings.t("resume") != en and Strings.t("resume") == "Seguir", "changing Language switches a visible string at once")
	m.handle_input(_key_event(KEY_LEFT))
	ok(g.settings["language"] == "en", "and back")
	# the size of the signs changes Style.u
	var old = g.settings.get("ui_scale", 1.0)
	m.set_value("ui_scale", 1.5)
	ok(is_equal_approx(Style.u(10.0), 15.0), "ui_scale changes Style.u(10)")
	m.set_value("ui_scale", old)
	# audio sliders write through the audio manager by bus key
	m.set_value("sfx", 0.35)
	ok(is_equal_approx(am.get_volume("sfx"), 0.35) and is_equal_approx(float(m.value_of("sfx")), 0.35), "the sound sliders write through AudioManager")
	m.set_value("mute", true)
	ok(AudioServer.is_bus_mute(0), "Mute writes through")
	m.set_value("mute", false)
	m.set_choice("renderer", 2)
	ok(g.settings["renderer"] == "compatibility" and m.choice_index(m.row_by_key("renderer")) == 2, "the Renderer row writes the [game] renderer key (applies on restart)")
	m.set_choice("renderer", 0)
	# Numbers, outlines and less motion are plain settings
	m.set_choice("numbers", 1)
	ok(g.settings["numbers"] == true and Style.numbers(), "Numbers: On is a setting")
	m.set_choice("numbers", 0)
	# "Show the hints again" clears the onboarding progress
	ui.onboarding.done_mask = 0b101
	m.row_focus = m.rows.size() - 1
	m.handle_input(_key_event(KEY_ENTER))
	ok(ui.onboarding.done_mask == 0, "Show the hints again resets the onboarding")
	# Esc goes back one level, then resumes
	m.handle_input(_key_event(KEY_ESCAPE))
	ok(m.column == 0 and ui.paused, "Esc goes back to the list")
	m.handle_input(_key_event(KEY_ESCAPE))
	ok(not ui.paused and not m.open, "Esc on the list resumes")
	# save and load availability, loadout away from the nest
	ok(not m.item_enabled("loadout") and m.item_enabled("save"), "Loadout is disabled away from the nest")
	ui.set_loadout_available(true)
	ok(m.item_enabled("loadout"), "and enabled at the nest")
	var reqs := []
	ui.journal_requested.connect(func(): reqs.append("journal"))
	ui.family_tree_requested.connect(func(): reqs.append("tree"))
	ui._unhandled_input(_key_event(KEY_J))
	ok(reqs == ["journal"] and ui.journal.open and not ui.stub.open, "J opens the field journal")
	ui.journal.handle_input(_key_event(KEY_ESCAPE))
	ok(not ui.journal.open, "Esc closes it")
	ui._unhandled_input(_key_event(KEY_T))
	ok(reqs == ["journal", "tree"] and not ui.stub.open and not ui.journal.open, "T asks for the family tree (the real view, game/stage/lineage_controller.gd, opens it; the stub is only a fallback)")
	ui.close_view()
	# onboarding
	var ob = Onboarding.new(null)
	ok(ob.pick() == 0, "the first hint is walking")
	ok(ob.update(0.1, {"fight": false}).get("text", "") == Strings.t("hint_walk"), "hint 1 shows at start")
	ob.notify("walk")
	ok(ob.pick() == 0, "one walk is not enough")
	ob.notify("walk")
	ok(ob.pick() == 1, "it advances after the action is done twice")
	ob.notify("look")
	ob.notify("look")
	ok(ob.pick() == 2, "then selecting")
	ob.notify("select")
	ob.notify("select")
	ok(ob.pick() == 8, "ring and keys wait for their situation (next is the F1 hint)")
	ok(ob.update(0.1, {"ring": true, "fight": false}).get("text", "") == Strings.t("hint_ring"), "with the ring open the hint is about the ring")
	ok(ob.update(0.1, {"ring": true, "fight": true}).get("keys", "") == "Space" or ob.pick() != 3, "never a hint in a fight except the fight one")
	var ob2 = Onboarding.new(null)
	ob2.update(0.1, {"fight": true})
	ok(ob2.pick() == 5, "in a fight only the guard hint can show")
	ob2.update(30.0, {"fight": false})
	ok(ob2.is_done(0) and ob2.pick() == 1, "a hint expires after 25 s")
	ob2.done_mask = (1 << Onboarding.STEPS.size()) - 1
	ok(ob2.complete() and ob2.update(1.0, {}).is_empty(), "silent when everything is learned")
	ui.queue_free()
	am.queue_free()

func _key_event(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key

# --- the field journal (G38) -------------------------------------------------------------------------------------------

func _journal_state() -> Dictionary:
	# the shape of state().species (docs/SECRETS-REPORT.md): eight entries, resolution as a word
	var species_rows := [
		{"id": 0, "name": "Rondo", "activity": 0, "temperament": 0, "seen": true, "resolution": "open", "bonded": 2, "kills": 0, "observed": 2, "present": true, "hidden_now": false},
		{"id": 1, "name": "Zanco", "activity": 0, "temperament": 0, "seen": true, "resolution": "ally", "bonded": 3, "kills": 0, "observed": 3, "present": true, "hidden_now": false},
		{"id": 2, "name": "Espinodo", "activity": 0, "temperament": 1, "seen": false, "resolution": "open", "bonded": 0, "kills": 0, "observed": 0, "present": true, "hidden_now": false},
		{"id": 3, "name": "Garfio", "activity": 0, "temperament": 2, "seen": true, "resolution": "hunted", "bonded": 0, "kills": 3, "observed": 1, "present": true, "hidden_now": false},
		{"id": 4, "name": "Acechalunas", "activity": 1, "temperament": 1, "seen": true, "resolution": "open", "bonded": 1, "kills": 0, "observed": 3, "present": true, "hidden_now": true},
		{"id": 5, "name": "Babosa", "activity": 2, "temperament": 0, "seen": false, "resolution": "open", "bonded": 0, "kills": 0, "observed": 0, "present": true, "hidden_now": false},
		{"id": 6, "name": "Brujula", "seen": true, "observed": 3},
		{"id": 7, "name": "Corona", "seen": true, "observed": 3}]
	return {"species": species_rows, "social": {"dna_total": 137},
		"entities": [{"species": 0, "dead": false, "likes": ["sing", "fruit"], "dislikes": ["bone"]}],
		"parts": {"clues": 1, "recipes": 0, "discovered": [
			{"id": "pico", "owned": true, "level": 2, "tier": 0}, {"id": "pata", "owned": true, "level": 1, "tier": 0},
			{"id": "ojo", "owned": true, "level": 1, "tier": 0}, {"id": "cuerno", "owned": false, "level": 0, "tier": 0}],
			"nodes": [{"kind": 3, "inspected": true}, {"kind": 3, "inspected": false}, {"kind": 4, "inspected": false}]}}

# state().shards as the C world reports it: the story lines exist only once a shard is found
func _shards_state(found: int) -> Dictionary:
	var items := []
	for k in 5:
		var d := {"id": 3100 + k, "index": k, "name": ["Spark", "Trail", "Seed", "Echo", "Threshold"][k], "found": k < found, "x": 10.0 * k, "z": 5.0}
		if k < found:
			d["line"] = "English line %d." % k
			d["line_es"] = "Linea en espanol %d." % k
		items.append(d)
	return {"total": 5, "found": found, "mask": (1 << found) - 1, "items": items, "toward_crater": {"x": 600.0, "z": 20.0}}

func _species_table() -> Array:
	return [{"name": "Rondo", "roam": 22.0, "temperament": 0, "diet": "herbivore", "activity": 0, "nocturnal": false},
		{"name": "Zanco", "roam": 26.0, "temperament": 0, "diet": "herbivore", "activity": 0, "nocturnal": false},
		{"name": "Espinodo", "roam": 24.0, "temperament": 1, "diet": "carnivore", "activity": 0, "nocturnal": false},
		{"name": "Garfio", "roam": 30.0, "temperament": 2, "diet": "carnivore", "activity": 0, "nocturnal": false},
		{"name": "Acechalunas", "roam": 28.0, "temperament": 1, "diet": "omnivore", "activity": 1, "nocturnal": true},
		{"name": "Babosa", "roam": 12.0, "temperament": 0, "diet": "herbivore", "activity": 2, "nocturnal": false},
		{"name": "Brujula", "roam": 10.0, "temperament": 1, "diet": "omnivore", "activity": 0},
		{"name": "Corona", "roam": 8.0, "temperament": 0, "diet": "carnivore", "activity": 2}]

func _chains_table() -> Array:
	var c := []
	for i in 8:
		c.append({"observe": ["first clue %d" % i, "second clue %d" % i, "third clue %d" % i]})
	return c

func _catalogue() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://game/data/parts.json")).parts

func test_journal() -> void:
	var g = root.get_node("Game")
	g.settings["language"] = "en"
	# the model: pure functions of the world state
	var st := _journal_state()
	var m := JournalModel.build(st, _species_table(), _chains_table(), _catalogue())
	ok(m.species.size() == 8 and m.species[0].seen and not m.species[2].seen, "journal: eight species, seen and unseen")
	ok(m.species[0].clues == ["first clue 0", "second clue 0"] and m.species[3].clues == ["first clue 3"], "journal: the revealed clues are the first n of the chain")
	ok(m.species[0].likes == ["sing", "fruit"] and m.species[1].likes.is_empty(), "journal: likes come from a living creature of the species")
	ok(m.species[1].resolution == 1 and m.species[3].resolution == 2 and m.species[3].kills == 3 and m.species[0].resolution == 0, "journal: the Q43 state of each species (resolution words from state.species)")
	ok(m.species[2].diet == 1 and m.species[0].diet == 0 and m.species[3].roam == 30 and m.species[4].diet == 2, "journal: diet (a word in the species table) and home range")
	ok(m.species[4].name == "Acechalunas" and m.species[4].activity == 1 and m.species[4].nocturnal and m.species[4].seen and m.species[4].clues.size() == 3, "journal: Acechalunas is the nocturnal sixth-roster page")
	ok(m.species[5].name == "Babosa" and m.species[5].activity == 2 and not m.species[5].nocturnal and not m.species[5].seen and m.species[0].activity == 0, "journal: Babosa is crepuscular and unseen until met")
	ok(m.species[6].name == "Brujula" and m.species[6].diet == 2 and m.species[7].name == "Corona" and m.species[7].activity == 2, "journal: both radial species have pages and lore diets")
	var old_shape := {"social": {"species": [{"seen": true, "resolution": 2, "kills": 1}]}}
	ok(JournalModel.build(old_shape, _species_table(), _chains_table(), _catalogue()).species[0].resolution == 2, "journal: state.social.species (numeric resolution) is still read when state.species is missing")
	ok(m.parts.size() == 47 and m.parts_found == 4 and m.parts_owned == 3, "journal: 47 catalogue parts, 4 found, 3 owned")
	var by := {}
	for t in m.parts:
		by[t.id] = t
	ok(by.pico.found and by.pico.owned and by.pico.level == 2 and by.cuerno.found and not by.cuerno.owned and not by.fauces.found, "journal: found, owned, level and undiscovered parts")
	ok(m.shards.is_empty() and m.cave == "", "journal: no shards and no cave while the world reports none (the sections hide)")
	ok(JournalModel.cave({"cave": {"enabled": false, "entered": true}}) == "", "journal: a world with the cave off reports no cave")
	ok(m.fossils.size() == 3 and m.fossils[0].studied and not m.fossils[1].studied, "journal: fossils and old carcasses from the nodes")
	ok(m.recipes.size() == 1 and m.recipes[0].state == "hinted" and m.recipes[0].clues_seen == 1, "journal: bone spines hinted after one clue (until state.recipes exists)")
	st.parts.clues = 2
	ok(JournalModel.recipes(st)[0].state == "known", "journal: two clues make the recipe known")
	st["shards"] = _shards_state(2)
	st["cave"] = {"enabled": true, "entered": true, "chamber_entered": false, "inside": 1}
	st["recipes"] = [{"id": "rock_armour", "state": "mastered", "clues_seen": 3, "clues_total": 3}, {"id": "x", "state": "bogus"}]
	var m2 := JournalModel.build(st, _species_table(), _chains_table(), _catalogue())
	ok(m2.shards.size() == 5 and m2.shards[0].found and m2.shards[1].found and not m2.shards[2].found and m2.shards[4].name == "Threshold", "journal: five shards from state.shards.items, two found")
	ok(JournalModel.text_of(m2.shards[0].line, "es") == "Linea en espanol 0." and JournalModel.text_of(m2.shards[0].line, "en") == "English line 0." and m2.shards[3].line == "", "journal: the shard line is en/es once found (line_es), empty before")
	ok(m2.cave == "entered", "journal: cave entered, chamber not yet")
	st.cave.chamber_entered = true
	ok(JournalModel.cave(st) == "chamber" and JournalModel.cave({"cave": {"enabled": true}}) == "unknown", "journal: cave chamber found, and a cave not yet entered is unknown")
	ok(m2.recipes[0].state == "mastered" and m2.recipes[1].state == "unknown", "journal: recipes come from state.recipes, a bad state reads unknown")
	# strings in both languages
	var bad := []
	for k in Strings.TABLE:
		if (k.begins_with("j_") or k.begins_with("jt_")) and (String(Strings.TABLE[k][0]) == "" or String(Strings.TABLE[k][1]) == ""):
			bad.append(k)
	ok(bad.is_empty(), "journal: every string has English and Spanish %s" % [bad])
	# the view through the game UI
	var ui := GameUI.new()
	root.add_child(ui)
	await process_frame
	var jv = ui.journal
	jv.size = Vector2(1280, 720)
	jv.source = func() -> Dictionary: return m
	ui._unhandled_input(_key_event(KEY_J))
	await process_frame
	await process_frame
	ok(jv.open and jv.tab == 0 and jv.page == 0 and jv.page_count() == 4, "journal: J opens on Species, four spreads for eight species")
	ok(jv.hit_rect("tab", 3).size.x > 0.0 and jv.hit_rect("next").size.x > 0.0 and jv.hit_rect("prev").size.x == 0.0, "journal: tabs and next arrow are drawn, no previous arrow on the first spread")
	jv.handle_input(_key_event(KEY_RIGHT))
	ok(jv.page == 1, "journal: Right turns the page")
	jv.handle_input(_key_event(KEY_RIGHT))
	jv.handle_input(_key_event(KEY_RIGHT))
	jv.handle_input(_key_event(KEY_RIGHT))
	ok(jv.page == 3, "journal: the last spread stays")
	jv.handle_input(_key_event(KEY_LEFT))
	jv.handle_input(_key_event(KEY_LEFT))
	jv.handle_input(_key_event(KEY_LEFT))
	ok(jv.page == 0, "journal: Left turns back")
	jv.handle_input(_key_event(KEY_TAB))
	ok(jv.tab == 1 and jv.page == 0 and jv.page_count() >= 3, "journal: Tab goes to Parts, which has several spreads (%d)" % jv.page_count())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = jv.hit_rect("tab", 2).get_center()
	jv.handle_input(click)
	ok(jv.tab == 2, "journal: a click on a tab changes section")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	jv.handle_input(wheel)
	ok(jv.page == 0, "journal: Secrets is one spread, the wheel does not run past it")
	var shift_tab := _key_event(KEY_TAB)
	shift_tab.shift_pressed = true
	jv.handle_input(shift_tab)
	ok(jv.tab == 1, "journal: Shift+Tab goes back")
	# every section and spread in both languages draws without cutting anything short on a normal sheet
	jv.set_model(m2)
	for lang in ["en", "es"]:
		g.settings["language"] = lang
		for t in 4:
			jv.set_tab(t)
			for pg in jv.page_count():
				jv.page = pg
				jv.queue_redraw()
				await process_frame
				ok(jv.truncated == 0, "journal: %s section %d spread %d fits without ellipsis (%d cut)" % [lang, t, pg, jv.truncated])
	g.settings["language"] = "en"
	# sheet geometry on the two small-laptop canvases (the canvas expands to 1280 x 720 or taller)
	for sz in [Vector2(1280, 720), Vector2(1280, 750), Vector2(1280, 960)]:
		jv.size = sz
		var sheet: Rect2 = jv._compute_sheet()
		var pr: Array = jv.pages_rects(sheet)
		var inside := Rect2(Vector2.ZERO, sz).encloses(sheet.grow(Style.u(40.0)))
		ok(inside and pr[0].end.x < pr[1].position.x and pr[0].size.y > Style.u(300.0), "journal: the sheet and its two pages fit a %s canvas" % sz)
	jv.size = Vector2(1280, 720)
	# wrapping: bounded lines, an ellipsis when cut, nothing wider than the column
	var f := Style.font_sans()
	var lines: Array = jv.wrap_text(f, "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen", 16.0, 160.0, 2)
	ok(lines.size() == 2 and String(lines[1]).ends_with("…"), "journal: wrap cuts at max_lines with an ellipsis")
	var wide := false
	for l in lines:
		wide = wide or f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(Style.u(16.0)))).x > 160.5
	ok(not wide, "journal: wrapped lines are not wider than the column")
	ok(jv.wrap_text(f, "short", 16.0, 160.0, 2) == ["short"], "journal: a short line is untouched")
	var seven := m2.duplicate(true)
	seven["shards"] = []
	for i in 7:
		seven.shards.append({"index": i, "found": i < 3, "line": {"en": "x", "es": "x"}, "name": ""})
	jv.set_model(seven)
	jv.set_tab(2)
	ok(jv.secret_pages().size() == 3 and jv.page_count() == 2, "journal: seven shards take two pages, the fossils a third (two spreads)")
	jv.set_model(m2)
	ok(jv.page_count(2) == 1, "journal: five shards and the rest fit one spread")
	# empty world sections hide; a very long shard line is cut, not spilled
	var long_line := ""
	for i in 80:
		long_line += "word%d " % i
	var m3 := JournalModel.build(_journal_state(), _species_table(), _chains_table(), _catalogue())
	m3["shards"] = [{"index": 0, "found": true, "line": {"en": long_line, "es": long_line}, "name": ""}, {"index": 1, "found": false, "line": "", "name": ""}]
	jv.set_model(m3)
	jv.set_tab(2)
	jv.queue_redraw()
	await process_frame
	ok(jv.truncated >= 1, "journal: an overlong shard story is cut with an ellipsis, not spilled (%d)" % jv.truncated)
	jv.set_model({})
	for t in 4:
		jv.set_tab(t)
		jv.queue_redraw()
		await process_frame
	ok(jv.open, "journal: an empty model draws every section (the empty line) without errors")
	# closing: Esc, J, and a click outside the sheet
	jv.set_model(m)
	jv.handle_input(_key_event(KEY_ESCAPE))
	ok(not jv.open, "journal: Esc closes")
	ui._unhandled_input(_key_event(KEY_J))
	ok(jv.open, "journal: J opens again")
	ui._unhandled_input(_key_event(KEY_J))
	ok(not jv.open, "journal: J closes")
	ui.open_view("journal")
	var out := InputEventMouseButton.new()
	out.button_index = MOUSE_BUTTON_LEFT
	out.pressed = true
	out.position = Vector2(4, 4)
	jv.handle_input(out)
	ok(not jv.open, "journal: a click outside the sheet closes")
	# from the menu: the menu steps aside and comes back
	ui.open_full_menu()
	ui.open_view("journal")
	ok(jv.open and is_zero_approx(ui.menu.modulate.a), "journal: opened from the menu, the menu hides")
	jv.close_view()
	ok(not jv.open and is_equal_approx(ui.menu.modulate.a, 1.0) and ui.paused, "journal: closing returns to the menu")
	ui.set_paused(false)
	ui.queue_free()
	await process_frame

# A21: keys 1-4 fire the loadout slots (not fixed moves); role shapes, cooldown rings, the loadout sheet.
func test_loadout_ui() -> void:
	var ui := GameUI.new()
	root.add_child(ui)
	await process_frame
	var kit := [
		{"id": "tail_strike", "name": "Tail", "move": 4, "role": "control", "stamina": 10, "cooldown": 50},
		{"id": "bite", "name": "Bite", "move": 0, "role": "basic", "stamina": 9, "cooldown": 0},
		{"id": "", "name": "-", "empty": true, "enabled": false, "move": -1},
		{"id": "spit", "name": "Spit", "move": 3, "role": "poke", "stamina": 12, "cooldown": 0},
	]
	ui.set_mode(Modes.ATTACK)
	ui.set_loadout_abilities(kit)
	ok(ids(ui.abilities) == ["tail_strike", "bite", "", "spit"], "Attack mode shows the loadout slots in order (%s)" % [ids(ui.abilities)])
	var fired := []
	ui.ability_pressed.connect(func(i, a): fired.append([i, a["id"], a["move"]]))
	for code in [KEY_1, KEY_2, KEY_3, KEY_4]:
		ui._unhandled_input(_key_event(code))
	ok(fired == [[0, "tail_strike", 4], [1, "bite", 0], [3, "spit", 3]], "keys 1-4 fire slots 1-4 and an empty slot fires nothing (%s)" % [fired])
	await create_timer(0.3).timeout      # the pressed highlight of the key presses above ends
	ok(ui.petals.glyph_at(0) == "tail" and ui.petals.id_at(0) == "tail_strike" and ui.petals.glyph_at(2) == "" and ui.petals.state_at(2) == &"empty", "the petal shows the glyph of its move; an empty slot is a dashed circle with no glyph")
	var shapes := {}
	for role in ["basic", "engage", "poke", "control", "defence", "signature"]:
		shapes[Palette.ROLE_SHAPES[role]] = true
	ok(shapes.size() == 6, "the six roles have six different outline shapes")
	ok(ui.petals.shape_at(0) == &"square" and ui.petals.shape_at(1) == &"circle" and ui.petals.shape_at(3) == &"diamond", "petal outlines carry the role: control square, basic circle, poke diamond")
	ui.set_cooldowns([0.5, 0.0, 0.0, 0.0])
	ok(ui.petals.state_at(0) == &"cooling" and is_equal_approx(ui.petals.cooldown_at(0), 0.5) and ui.petals.state_at(1) == &"ready", "a cooling petal shows the part still to wait")
	ui.set_cooldowns([0.0, 0.0, 0.0, 0.0])
	ok(ui.petals.state_at(0) == &"ready", "and is ready when the move is")
	_attack_bar_checks(ui)
	ui.set_mode(Modes.BEFRIEND)
	ok(ids(ui.abilities) == ["sing", "dance", "charm", "pose"], "other modes keep their own abilities")
	ui.set_mode(Modes.ATTACK)
	ok(ids(ui.abilities) == ["tail_strike", "bite", "", "spit"], "back to Attack restores the loadout petals")
	# a click on a petal presses its move
	ui.petals.centre = Vector2(640, 360)
	ui.petals.body_half_height = 70.0
	fired.clear()
	var p0: Vector2 = ui.petals.petal_pos(1)
	ok(ui.petals.handle_input(_mouse(p0, true)), "a click on a petal is consumed")
	ui.petals.handle_input(_mouse(p0, false))
	ok(fired == [[1, "bite", 0]], "a click on a petal presses the move (%s)" % [fired])
	ok(not ui.petals.handle_input(_mouse(Vector2(10, 10), true)), "a click elsewhere is not consumed")
	# the gift petal: item glyph and count, only in Befriend
	ui.set_gift(1, 2)
	ok(not ui.petals.gift_visible(), "no gift petal outside Befriend")
	ui.set_mode(Modes.BEFRIEND)
	ok(ui.petals.gift_visible() and ui.petals.gift_item == 1 and ui.petals.gift_count == 2, "Befriend shows the gift petal with the item and the count")
	var gifts := []
	ui.gift_pressed.connect(func(): gifts.append(true))
	ui.petals.handle_input(_mouse(ui.petals.gift_pos(), true))
	ok(gifts.size() == 1, "a click on the gift petal gives the gift")
	ui.set_gift(3, 1)
	ok(Glyphs.for_item(ui.petals.gift_item) == "bone", "H changes the glyph of the gift petal")
	# guard and dodge marks: a click presses them
	var gd := []
	ui.guard_pressed.connect(func(): gd.append("guard"))
	ui.dodge_pressed.connect(func(d): gd.append(d))
	ui.set_mode(Modes.ATTACK)
	ui.defence.centre = Vector2(640, 500)
	ui.defence.ring_radius = 56.0
	ui.defence.handle_input(_mouse(ui.defence.mark_pos("guard"), true))
	ui.defence.handle_input(_mouse(ui.defence.mark_pos("dodgeL"), true))
	ui.defence.handle_input(_mouse(ui.defence.mark_pos("dodgeR"), true))
	ok(gd == ["guard", -1, 1], "the marks at your feet emit guard and dodge (%s)" % [gd])
	ui.set_mode(Modes.NONE)
	ok(not ui.defence.shown, "the marks hide when no mode and no fight")
	ui.set_fight(true)
	ok(ui.defence.shown, "a fight shows the marks whatever the mode")
	ui.set_fight(false)
	# the sheet
	var panel = ui.loadout_panel
	var moves: Array = CporeWorld.moves()
	panel.setup(moves)
	var asked := []
	ui.loadout_assign.connect(func(slot, move): asked.append([slot, move]))
	var lo := {"slots": [4, 0, -1, 3], "known": 0b10011, "can_edit": true, "signature_slot": -1, "nest_radius": 12.0}
	panel.refresh(lo)
	ok(not panel.visible_open, "the sheet starts closed")
	var req := []
	ui.loadout_requested.connect(func(): req.append(true))
	ui._unhandled_input(_key_event(KEY_L))
	ok(req.size() == 1, "key L asks for the loadout sheet")
	panel.open_panel()
	ok(ui.veil.flat_amount > 0.3 and ui.veil.flat_amount < 0.5, "a light veil (0.42) comes with the sheet")
	ok(panel.token_count() == 13, "one token per slottable move, not guard or dodge (%d)" % panel.token_count())
	var names := []
	for i in panel.token_count():
		names.append(panel.token_id(i))
	ok(names == ["bite", "charge", "spit", "tail_strike", "claw_swipe", "peck", "pounce", "quill_volley", "roar", "stomp", "curl_up", "spine_volley", "flame"], "tokens are the four attack moves (%s)" % [names])
	ok(panel.token_glyph(0) == "bite" and panel.token_glyph(1) == "charge" and panel.token_glyph(2) == "", "a known move is a token with a glyph; one not learned has none (no spoiler)")
	ok(panel.token_enabled(0) and not panel.token_enabled(2), "a move not known cannot be chosen")
	var shapes2 := {}
	for role in ["basic", "engage", "poke", "control", "defence", "signature"]:
		shapes2[Palette.ROLE_SHAPES[role]] = true
	ok(shapes2.size() == 6 and panel.token_shape(0) == &"circle" and panel.token_shape(1) == &"triangle", "the role is the outline shape: basic circle, engage triangle")
	panel.choose(2, 1)
	ok(asked == [[2, 1]], "choosing a move asks for loadout SLOT MOVE (slot 0-based, move id) (%s)" % [asked])
	panel.choose(0, -1)
	ok(asked.back() == [0, -1], "choosing empty asks for -1")
	panel.choose(1, 4)
	ok(asked.back() == [1, 4], "a move the body cannot do still goes to C, which refuses it")
	asked.clear()
	panel.refresh(lo)
	ok(asked.is_empty(), "refreshing the sheet from the world sends nothing")
	# keys: Left/Right focus a token, 1-4 put it in that slot, Backspace empties
	panel.focus = 0
	panel.handle_input(_key_event(KEY_RIGHT))
	panel.handle_input(_key_event(KEY_3))
	ok(panel.focus == 1 and asked == [[2, 1]], "Right focuses the next token and key 3 puts it in slot 3 (%s)" % [asked])
	panel.focus = 2
	panel.handle_input(_key_event(KEY_1))
	ok(asked.size() == 1, "a token that is not learned ignores the slot keys")
	# mouse: click a token then a slot
	asked.clear()
	panel.size = Vector2(1280, 720)
	panel.handle_input(_mouse(panel.token_pos(0), true))
	panel.handle_input(_mouse(panel.slot_pos(3), true))
	ok(asked == [[3, 0]] and panel.picked == -1, "click a token then a slot assigns it (%s)" % [asked])
	lo["can_edit"] = false
	panel.refresh(lo)
	ok(not panel.token_enabled(0), "away from the nest the sheet is read-only")
	panel.handle_input(_key_event(KEY_ESCAPE))
	ok(not panel.visible_open and is_equal_approx(ui.veil.flat_amount, 0.0), "Esc closes the sheet and the veil")
	ui.queue_free()

func test_audio_manager() -> void:
	var path := "user://test_audio_%d.cfg" % Time.get_ticks_usec()
	var am := AudioManager.new(path)
	root.add_child(am)
	await process_frame
	for b in ["Master", "Music", "SFX", "Ambience"]:
		ok(AudioServer.get_bus_index(b) >= 0, "bus %s exists" % b)
	ok(am.errors.is_empty(), "all sounds loaded in manager")
	am.set_volume("sfx", 0.3)
	ok(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))), 0.3), "sfx bus volume applied")
	am.set_mute(true)
	ok(AudioServer.is_bus_mute(0), "mute applied")
	am.set_mute(false)
	am.footstep(Vector3.ZERO, 3.0, 60)
	am.cry("aggro", Vector3(1, 0, 1), 200)
	am.combat_event(1, Vector3.ZERO)
	am.combat_event(4, Vector3.ZERO)
	am.spit(Vector3.ZERO)
	am.ui_click()
	ok(am.played.get("step-0", 0) == 1 and am.played.get("aggro", 0) == 1 and am.played.get("hit", 0) == 1, "positional sounds played")
	ok(am.played.get("dodge", 0) == 1 and am.played.get("spit", 0) == 1 and am.played.get("click", 0) == 1, "dodge/spit/click played")
	ok(AudioManager.size_rate(200) < AudioManager.size_rate(30), "big creatures pitch lower")
	ok(AudioManager.wind_gain(60) > AudioManager.wind_gain(2), "wind louder on high ground")
	ok(AudioManager.rustle_gain(10, 0.2, 5) > 0.0 and AudioManager.rustle_gain(60, 0.2, 5) == 0.0, "rustle only on grass")
	am.footstep(Vector3.ZERO, 0.0)
	ok(am.played.get("step-1", 0) == 0, "standing still makes no footstep")
	var am2 := AudioManager.new(path)
	ok(is_equal_approx(am2.get_volume("sfx"), 0.3), "volume persisted across managers")
	am2.free()
	am.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

# S0: fonts, glyphs, strings, sizes.
func test_foundations() -> void:
	for n in Glyphs.NAMES:
		ok(Glyphs.has(n), "glyph %s loads" % n)
	ok(Glyphs.NAMES.size() == 35, "35 glyphs")
	for id in ["bite", "charge", "spit", "tail_strike", "sing", "dance", "charm", "pose", "roar", "display", "observe", "eat", "guard", "dodge"]:
		ok(Glyphs.has(Glyphs.for_move(id)), "move %s has a glyph" % id)
	for i in 4:
		ok(Glyphs.has(Glyphs.for_item(i)), "item %d has a glyph" % i)
	for m in Modes.ALL + [Modes.EAT]:
		ok(Glyphs.has(Glyphs.for_mode(m)), "mode %s has a glyph" % m)
	ok(Glyphs.for_move("no_such_move") == "attack", "an unknown move falls back to attack")
	for k in Strings.TABLE:
		var row: Array = Strings.TABLE[k]
		ok(row.size() == 2 and str(row[0]) != "" and str(row[1]) != "", "string %s has both languages" % k)
		ok(str(row[1]).length() <= int(1.6 * str(row[0]).length()) + 4, "string %s: es is not much longer than en (%s)" % [k, row[1]])
	var g = root.get_node("Game")
	var old_lang = g.settings.get("language", "")
	g.settings["language"] = "es"
	ok(Strings.t("befriend") == "Amistad" and Strings.t("learned", ["Salto"]) == "Aprendido: Salto", "Spanish strings with arguments")
	g.settings["language"] = "en"
	ok(Strings.t("befriend") == "Befriend" and Strings.t("learned", ["Pounce"]) == "Learned: Pounce", "English strings with arguments")
	# every observe clue of the core chains has a Spanish text (read from the C table; sim state is untouched)
	var src := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../core/src/stage_social.c"), FileAccess.READ)
	if src != null:
		var rx := RegEx.new()
		rx.compile("\"((?:watch|see) [^\"]+)\"")
		var found := 0
		g.settings["language"] = "es"
		for m in rx.search_all(src.get_as_text()):
			var en := m.get_string(1)
			found += 1
			ok(Strings.clue(en) != en and Strings.clue(en) != "", "clue in Spanish: %s" % en)
		g.settings["language"] = "en"
		ok(found == 24 and Strings.CLUES_ES.size() == 24, "24 observe clues found in core and all in the table (%d)" % found)
		ok(Strings.clue("watch it purse its mouth and shoot a thread of sap at a pursuer") == "watch it purse its mouth and shoot a thread of sap at a pursuer", "English clue unchanged")
	g.settings["language"] = old_lang
	var old_scale = g.settings.get("ui_scale", 1.0)
	g.settings["ui_scale"] = 1.0
	var u1 := Style.u(10.0)
	g.settings["ui_scale"] = 1.5
	ok(is_equal_approx(u1, 10.0) and is_equal_approx(Style.u(10.0), 15.0), "Style.u scales with ui_scale")
	g.settings["ui_scale"] = old_scale
	ok(Style.font_sans() != null and Style.font_sans(true) != null and Style.font_italic() != null, "fonts load")
	for f in ["OFL-AlegreyaSans.txt", "OFL-Alegreya.txt"]:
		ok(FileAccess.file_exists("res://ui/fonts/" + f), "licence %s sits next to the fonts" % f)
	ok(Modes.NONE == &"" and Modes.is_mode(Modes.NONE), "Modes.NONE exists")

# Health lines over hostile / fighting / selected creatures (brief creature-fixes 2).
func test_creature_bars() -> void:
	var B = CreatureBars.BarState
	var b = B.new()
	b.set_value(0.5)
	ok(b.shown == 1.0 and b.lost == 1.0, "bar: a hit does not jump, the value starts where it was")
	b.tick(0.1)
	ok(b.shown < 1.0 and b.shown > 0.5, "bar: 100 ms into the tick-down it is between (%.3f)" % b.shown)
	ok(b.shown < 1.0 - 0.5 * 0.5, "bar: ease-out is more than half way at half the time (%.3f)" % b.shown)
	b.tick(0.1)
	ok(is_equal_approx(b.shown, 0.5), "bar: 200 ms later it has arrived (%.3f)" % b.shown)
	ok(b.lost > 0.99, "bar: the lost segment is still there after the value arrives (%.3f)" % b.lost)
	b.tick(0.3)
	ok(b.lost > 0.5, "bar: the lost segment waits ~0.35 s (%.3f at 0.4 s)" % b.lost)
	for i in 30:
		b.tick(0.05)
	ok(is_equal_approx(b.lost, 0.5), "bar: and then closes (%.3f)" % b.lost)
	b.set_value(0.9)
	ok(b.lost == 0.9 or b.lost >= 0.9, "bar: healing raises the lost end with it, no ghost below")
	ok(is_equal_approx(CreatureBars.distance_alpha(10.0, false), 1.0) and CreatureBars.distance_alpha(60.0, false) == 0.0, "bars: fade by distance (full near, gone far)")
	ok(CreatureBars.distance_alpha(60.0, true) >= 0.8, "bars: the fight or the selection keeps its bar at any distance")
	var bars = CreatureBars.new()
	root.add_child(bars)
	var rows := []
	for i in range(1, 21):
		rows.append({"id": i, "hp": 10.0, "hp_max": 20.0, "hostile": i <= 10, "focus": i == 15, "dist": 5.0 + i * 3.0})
	bars.set_creatures(rows)
	for i in 30:
		bars._process(0.05)
	ok(bars.visible_count() <= CreatureBars.MAX_BARS, "bars: a crowd draws at most %d (%d)" % [CreatureBars.MAX_BARS, bars.visible_count()])
	ok(bars._bars.has(15), "bars: the selected creature always has its bar")
	ok(not bars._bars.has(18), "bars: a far, peaceful creature has none")
	bars.set_creatures([])
	for i in 30:
		bars._process(0.05)
	ok(bars._bars.is_empty(), "bars: they fade out and go when nothing qualifies")
	bars.free()
	# brief creature-fixes 4: the pause settings have an "Edit anywhere" row (default on) and the menu's creature edit follows the world, not the loadout
	var mn = preload("res://ui/menu.gd").new()
	mn._build_rows()
	ok(mn.rows.any(func(r): return r.key == "edit_anywhere"), "settings: the Edit anywhere row exists")
	ok(Strings.t("edit_anywhere") != "edit_anywhere", "settings: the Edit anywhere row has a label")
	ok(bool(mn.value_of("edit_anywhere")) == bool(root.get_node("Game").settings.get("edit_anywhere", true)) and not bool(root.get_node("Game").settings.get("edit_anywhere", false)), "settings: Edit anywhere is off by default (ALPHA-2)")
	mn.loadout_available = false
	mn.nest_edit_available = true
	ok(mn.item_enabled("nest_edit") and not mn.item_enabled("loadout"), "menu: Edit creature is enabled by the world's can_edit, the loadout by the nest")
	mn.free()
	# brief creature-fixes 6: the journal has a Plants section, four to a spread
	var jv = JournalView.new()
	ok(JournalView.TABS.has("plants") and Strings.t("jt_plants") != "" and Strings.t("j_plants_empty") != "" and Strings.t("plant_new", ["x"]).contains("x"), "journal: the Plants tab and its strings exist")
	var plants := []
	for i in 5:
		plants.append({"id": "p%d" % i, "name": {"en": "P", "es": "P"}, "habitat_text": {"en": "h", "es": "h"}, "lore": {"en": "l", "es": "l"}})
	jv.model = {"plants": plants}
	jv.set_tab(JournalView.TABS.find("plants"))
	ok(jv.page_count() == 2, "journal: five plants take two spreads (%d)" % jv.page_count())
	jv.model = {}
	ok(jv.page_count() == 1, "journal: no plants is one empty spread")
	jv.free()

# first quest: the task card, the dig chip, the Tareas tab and the minimap ping
func test_first_quest_ui() -> void:
	var QuestCard := preload("res://ui/quest_card.gd")
	var DigChip := preload("res://ui/dig_chip.gd")
	var jv = JournalView.new()
	ok(JournalView.TABS.has("tasks") and JournalView.TABS[JournalView.TABS.size() - 1] == "tasks", "journal: the Tasks tab is last, so the others keep their positions")
	var rows := []
	for i in 5:
		rows.append({"title": {"en": "T%d" % i, "es": "T%d" % i}, "hint": {"en": "h", "es": "h"}, "done": {"en": "d", "es": "d"}, "reward": 5, "status": "now" if i == 1 else ("done" if i < 1 else "later")})
	jv.model = {"tasks": rows}
	jv.set_tab(JournalView.TABS.find("tasks"))
	ok(jv.page_count() == 1, "journal: five tasks fit one spread (%d)" % jv.page_count())
	jv.model = {"tasks": rows + rows}
	ok(jv.page_count() == 2, "journal: ten tasks take two spreads")
	jv.free()
	ok(Strings.t("jt_tasks") == "Tasks" and Strings.t("j_task_now") == "now", "strings: the tab and the status words (English)")
	var card = QuestCard.new()
	root.add_child(card)
	var model := {"title": "First steps", "index": 1, "total": 5, "marks": [true, false, false, false, false], "finished": false,
		"step_title": "Make a friend", "hint": "Befriend a creature of another species: sing, dance, offer a leaf.", "parts": []}
	await process_frame
	card.set_model(model)
	var open_rect: Rect2 = card.card_rect()
	ok(open_rect.position.x > 0.0 and open_rect.position.y > 0.0 and open_rect.size.x >= 280.0 and open_rect.end.x < 420.0, "task card: top-left, about 300 px wide (%s)" % open_rect)
	card.toggle()
	var folded: Rect2 = card.card_rect()
	ok(card.collapsed and folded.size.y < open_rect.size.y and folded.size.x < open_rect.size.x, "task card: K folds it to a tab (%s)" % folded)
	card.toggle()
	ok(not card.collapsed and card.card_rect().size.y == open_rect.size.y, "task card: and opens it again, at once")
	model.parts = [{"text": "a", "done": true}, {"text": "b", "done": false}]
	card.set_model(model)
	ok(card.card_rect().size.y > open_rect.size.y, "task card: a task with parts grows by a row each")
	ok(card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "task card: never takes the mouse")
	card.free()
	var chip = DigChip.new()
	root.add_child(chip)
	chip.centre = Vector2(400, 300)
	await process_frame
	ok(not chip.visible, "dig ring: nothing on screen while not digging (A54: no dig button or prompt)")
	chip.digging = 0.5
	for _i in 20:
		chip._process(0.05)
	ok(chip.visible, "dig ring: the progress ring shows while digging")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(405, 302)
	ok(not chip.handle_input(click), "dig ring: it takes no clicks, the world keeps them")
	chip.free()
	var mm = preload("res://ui/minimap.gd").new()
	root.add_child(mm)
	ok(mm.quest_ping.x > 1e8, "minimap: no ping by default")
	mm.quest_ping = Vector2(30.0, 40.0)
	ok(mm.quest_ping.x < 1e8, "minimap: a ping can be set")
	mm.free()

# Playtest P2 (docs/briefs/ui-tags.md): no name over a creature that is only near the cursor, plain E prompts, the stamina ring.
func test_ui_tags() -> void:
	var g: Node = root.get_node("Game")
	# 990d7d: the prompts at a find say what E does
	for k in ["spined_fossil", "quill_wounds", "eat_bones", "stones", "fossil", "bones", "shard"]:
		for lang in ["en", "es"]:
			g.settings["language"] = lang
			var t: String = Strings.t("act_" + k)
			ok(t.begins_with("E: ") and not t.contains("·") and t.length() > 8, "prompt act_%s (%s): %s" % [k, lang, t])
	g.settings["language"] = "en"
	ok(Strings.t("act_spined_fossil") == "E: examine the spined fossil", "spined fossil prompt reads as an action")
	# 870702: the stamina ring
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 2, 8)
	await process_frame
	var anchor := {"pos": Vector3.ZERO, "height": 1.6}
	var sr_script = load("res://ui/stamina_ring.gd") if ResourceLoader.exists("res://ui/stamina_ring.gd") else null
	ok(sr_script != null, "the stamina ring exists")
	if sr_script == null:
		cam.free()
		return
	var sr = sr_script.new()
	sr.camera = cam
	sr.anchor_fn = func(_id: int) -> Dictionary: return anchor
	var vp := Vector2(1280, 720)
	sr.set_run(1000, false)
	ok(not sr.wanted(), "full and idle: no ring")
	sr.set_run(1000, true)
	ok(sr.wanted(), "running: ring")
	sr.set_run(600, false)
	ok(sr.wanted(), "refilling: ring")
	sr.map_fade = 1.0
	ok(not sr.wanted(), "hidden in the map view")
	sr.map_fade = 0.0
	sr.calm = false
	ok(not sr.wanted(), "hidden while paused")
	sr.calm = true
	var c: Vector2 = sr.place(vp)
	ok(c != Vector2.INF and c.x > 640.0 and c.x < vp.x and c.y > 0.0 and c.y < vp.y, "ring sits to the right of the creature on screen: %s" % [c])
	var body_mid: Vector2 = cam.unproject_position(Vector3(0, 0.8, 0))
	ok(c.x - body_mid.x > 25.0 and c.x - body_mid.x < 100.0, "ring hugs the body's outline, not floating off it: %f px from the middle" % (c.x - body_mid.x))
	anchor.pos = Vector3(60, 0, 0)               # at the right edge: flips to the left, stays on screen
	var e: Vector2 = sr.place(vp)
	ok(e.x >= 0.0 and e.x <= vp.x and e.y >= 0.0 and e.y <= vp.y, "ring stays on screen at the edge: %s" % [e])
	anchor.pos = Vector3.ZERO
	cam.position = Vector3(0, 2, 3)                # closer zoom: still beside the body, not on it
	var near: Vector2 = sr.place(vp)
	ok(near.x > 640.0 and near.x < vp.x, "ring follows at a closer zoom: %s" % [near])
	sr.alpha = 1.0
	sr.set_run(1000, false)
	sr._process(0.1)
	ok(sr.alpha < 1.0 and sr.alpha > 0.0, "fades out, not a pop: %f" % sr.alpha)
	sr._process(0.15)
	ok(sr.alpha <= 0.002, "gone within 250 ms")
	sr.alpha = 0.0
	sr.set_run(500, false)
	sr._process(0.01)
	ok(sr.alpha > 0.0, "fades in")
	g.settings["reduced_motion"] = true
	sr.alpha = 1.0
	sr.set_run(1000, false)
	sr._process(0.1)
	ok(sr.alpha < 0.002 or sr.alpha < 0.51, "reduced motion: not slower")
	g.settings["reduced_motion"] = false
	sr.free()
	cam.free()

# Ghost tags (playtest b8dde2 and others): a hover or lock that ends, or whose body vanishes, must trigger a real draw that puts nothing
# on the canvas, otherwise the last chevron and name stay at a fixed pixel. Counted on the canvas item's own `draw` signal.
func test_marker_redraw() -> void:
	var marker_script = load("res://ui/target_marker.gd")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 2, 8)
	await process_frame
	var anchors := {5: {"pos": Vector3.ZERO, "height": 1.6, "radius": 0.8}}
	var m = marker_script.new()
	m.camera = cam
	m.anchor_fn = func(id: int) -> Dictionary: return anchors.get(id, {})
	root.add_child(m)
	var draws := [0]
	m.draw.connect(func() -> void: draws[0] += 1)
	ok("last_marks" in m, "the marker reports what its last draw put on the canvas")
	await _frames(3)
	m.set_hover(5, Modes.ATTACK, "Zanco")
	await _frames(3)
	ok(_marks(m) >= 2, "a hovered creature gets a chevron and a name")
	draws[0] = 0
	m.set_hover(-1, Modes.NONE, "")
	await _frames(3)
	ok(draws[0] >= 1, "the hover ends: at least one draw follows (%d)" % draws[0])
	ok(_marks(m) == 0, "the hover ends: that draw puts nothing on the canvas")
	# the anchor disappears under a hover
	m.set_hover(5, Modes.ATTACK, "Zanco")
	await _frames(3)
	draws[0] = 0
	anchors.erase(5)
	await _frames(3)
	ok(draws[0] >= 1 and _marks(m) == 0, "the anchor vanishes: a draw wipes the chevron (%d draws)" % draws[0])
	m.set_hover(-1, Modes.NONE, "")
	await _frames(3)
	# a lock, then its fade to nothing
	anchors[5] = {"pos": Vector3.ZERO, "height": 1.6, "radius": 0.8}
	m.set_lock(5, Modes.ATTACK, "Zanco", "prey")
	for i in 60:
		await process_frame
	ok(_marks(m) >= 4, "a lock draws its ring and arrows")
	draws[0] = 0
	m.clear_lock()
	for i in 90:
		await process_frame
	ok(draws[0] >= 1, "the lock ends: draws follow (%d)" % draws[0])
	ok(_marks(m) == 0, "the lock fade is over: nothing is left on the canvas")
	m.free()
	cam.free()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _marks(m) -> int:
	return int(m.get("last_marks")) if "last_marks" in m else -1


# A142/A143: the attack bar at the bottom centre, its fill, states and shake (headless: model and geometry only; the pixel
# checks are in tests/attack_bar_test.gd).
func _attack_bar_checks(ui) -> void:
	var pt = ui.petals
	var QuestCard := preload("res://ui/quest_card.gd")
	var Signs := preload("res://ui/quiet_signs.gd")
	for vs in [Vector2(1280, 720), Vector2(1024, 600), Vector2(1920, 1080), Vector2(3440, 1440)]:
		pt.view_size = vs
		var rect: Rect2 = pt.bar_rect()
		var xs := []
		for i in 4:
			xs.append(pt.petal_pos(i).x)
		ok(xs[0] < xs[1] and xs[1] < xs[2] and xs[2] < xs[3], "bar slots run left to right in slot order at %s" % [vs])
		ok(absf((xs[0] + xs[3]) * 0.5 - vs.x * 0.5) < 0.5 and pt.petal_pos(0).y > vs.y * 0.7, "the bar is centred in the bottom part at %s" % [vs])
		ok(Rect2(Vector2(Style.u(24.0), Style.u(24.0)), vs - Vector2(Style.u(48.0), Style.u(48.0))).encloses(rect), "the bar keeps safe margins at %s (%s)" % [vs, rect])
		for i in 3:
			ok(pt.petal_pos(i + 1).x - pt.petal_pos(i).x >= Style.u(24.0) * 2.0, "slots do not overlap each other at %s" % [vs])
		var quest: Rect2 = Rect2(Vector2(Style.u(QuestCard.MARGIN), Style.u(QuestCard.MARGIN)), Vector2(Style.u(QuestCard.WIDTH), Style.u(260.0)))
		var stats := Rect2(Vector2(0, vs.y - Style.u(110.0)), Vector2(Style.u(Signs.LINE_X + Signs.LINE_LEN + 60.0), Style.u(110.0)))
		var nest := Rect2(Vector2(Style.u(34.0), vs.y - Style.u(130.0)), Vector2(Style.u(180.0), Style.u(48.0)))
		var map := Rect2(Vector2(vs.x - Style.u(190.0), 0), Vector2(Style.u(190.0), Style.u(190.0)))
		var whisper := Rect2(Vector2(vs.x * 0.5 - Style.u(260.0), vs.y - Style.u(66.0)), Vector2(Style.u(520.0), Style.u(66.0)))
		for pair in [["quest text", quest], ["stats and health", stats], ["nest prompt", nest], ["minimap", map], ["whisper", whisper]]:
			ok(not rect.intersects(pair[1]), "the bar does not cover the %s at %s" % [pair[0], vs])
	pt.view_size = Vector2(1280, 720)
	# the fill rises from the bottom: charge = 1 - fraction left; a move without a cooldown has none
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		pt.set_cooldowns([f, 0.0, 0.0, 0.0])
		var c: float = pt.charge_at(0)
		var level: float = pt.fill_level(0, pt.bar_pos(0), Style.u(24.0))
		var sp: Vector2 = pt.shape_span(0, pt.bar_pos(0), Style.u(24.0))
		ok(is_equal_approx(c, 1.0 - f) and is_equal_approx((sp.y - level) / (sp.y - sp.x), 1.0 - f), "fill at cooldown %.2f is %.2f of the icon, measured from the bottom" % [f, 1.0 - f])
	ok(pt.has_cooldown(0) and not pt.has_cooldown(2) and pt.charge_at(2) < 0.0, "an empty slot has no fill")
	pt.set_items([{"id": "bite", "name": "Bite", "move": 0, "role": "basic", "stamina": 9, "cooldown": 0}, {"id": "spit", "name": "Spit", "move": 3, "role": "poke", "stamina": 12, "cooldown": 30}], Modes.ATTACK)
	pt.set_cooldowns([0.4, 0.4])
	ok(pt.charge_at(0) < 0.0, "no fill on a move without a cooldown")
	ok(pt.charge_at(1) > 0.59 and pt.charge_at(1) < 0.61, "a cooldown move shows its charge")
	# distinct states
	pt.set_items(ui.loadout_abilities, Modes.ATTACK)
	pt.set_cooldowns([0.0, 0.0, 0.0, 0.0])
	pt.set_conditions(["stamina", "range", "", ""])
	ok(pt.state_at(0) == &"tired" and pt.state_at(1) == &"far" and pt.state_at(3) == &"ready" and pt.state_at(2) == &"empty", "stamina, range, ready and empty are four states")
	pt.set_cooldowns([0.5, 0.0, 0.0, 0.0])
	ok(pt.state_at(0) == &"cooling", "cooling beats the condition badge for the state")
	# an early press shakes, a ready press lights
	pt.set_cooldowns([0.0, 0.0, 0.0, 0.0])
	pt.set_conditions(["", "", "", ""])
	pt.press(0)
	ok(pt.state_at(0) == &"active" and pt._shake[0] == 0.0, "a ready press lights the slot")
	pt._pressed_t[0] = 0.0
	pt.set_cooldowns([0.5, 0.0, 0.0, 0.0])
	pt.press(0)
	ok(pt._shake[0] > 0.0 and pt.state_at(0) == &"cooling", "an early press shakes the slot and does not light it")
	# the ready flash fires when the cooldown ends
	pt.set_cooldowns([0.0, 0.0, 0.0, 0.0])
	ok(pt._flash[0] > 0.0 and pt._flash[0] <= 0.25, "a soft flash (<= 250 ms) when the move is ready again")
	ok(Strings.t("bar_stamina") != "bar_stamina" and Strings.t("bar_range") != "bar_range", "the bar's state words exist in the table")
	# the bar is Attack only: Befriend keeps its arc above the target
	var bar0: Vector2 = pt.petal_pos(0)
	ui.set_mode(Modes.BEFRIEND)
	ok(not pt.bar_mode() and pt.petal_pos(0) != bar0, "Befriend keeps the petals around the target")
	ui.set_mode(Modes.ATTACK)
