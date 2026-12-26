extends SceneTree
# ALPHA-2 unit checks: free editing off, dev keys and flags off in release, old-save line, pause-menu notes, end card, version.
#   nice -n 10 timeout 300 godot --headless --audio-driver Dummy --path godot --script res://game/tests/alpha_release_test.gd
const Strings := preload("res://ui/strings.gd")
var MainMenu
var Menu
var EndCard
var Scenario
var CliArgs

var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	MainMenu = load("res://game/menu/main_menu.gd")
	Menu = load("res://ui/menu.gd")
	EndCard = load("res://ui/end_card.gd")
	Scenario = load("res://devtools/scenario.gd")
	CliArgs = load("res://devtools/cli_args.gd")
	var game = root.get_node("Game")
	# 1. free editing
	check(not bool(game.settings.get("edit_anywhere", true)), "edit_anywhere defaults to false")
	game.settings["edit_anywhere"] = true
	game.apply_release_rules(true)
	check(bool(game.settings.edit_anywhere), "a debug run keeps the stored value")
	game.apply_release_rules(false)
	check(not bool(game.settings.edit_anywhere), "a release build forces it off (an old settings file cannot keep it on)")
	# 2. dev tools in release
	var dev = root.get_node("Dev")
	check(not dev.compute_enabled(PackedStringArray(["--dev"]), false), "--dev does nothing in a release build")
	check(dev.compute_enabled(PackedStringArray(), true), "a debug build keeps the dev tools")
	var all := PackedStringArray(["--fast", "--arena=fight", "--blob-lab", "--label", "--label=fight", "--play", "--agent", "--scenario=x", "--cell", "--zoo-case=a:b", "--genome=g", "--dev", "--opts=a=b", "--ship-check", "--menu"])
	var rel: PackedStringArray = CliArgs.user_args(false, all)
	check(rel == PackedStringArray(["--ship-check", "--menu"]), "release keeps only the allow-listed flags: %s" % [rel])
	check(CliArgs.user_args(true, all) == all, "a debug run sees every flag")
	var keys := 0
	for a in ProjectSettings.get_property_list():
		if str(a.name).begins_with("input/dev_"):
			keys += 1
	check(keys > 0 and (dev.get("notes_on") == true), "the player note key stays (notes_on) while the other dev actions need Dev.enabled")
	# 3. old save
	var good := PackedByteArray()
	good.resize(48)
	for i in 7:
		good[i] = "CPSTAGE".unicode_at(i)
	var old := good.duplicate()
	old.encode_u32(8, 3)
	old.encode_u32(12, CporeWorld.version() + 1)
	check(Scenario.state_is_old(old), "a snapshot of another engine version is old")
	var cur := good.duplicate()
	cur.encode_u32(12, CporeWorld.version())
	var lay := str(CporeWorld.new().layout())
	cur.encode_u32(16, ("0x" + lay.substr(8)).hex_to_int())
	cur.encode_u32(20, ("0x" + lay.substr(0, 8)).hex_to_int())
	check(not Scenario.state_is_old(cur), "a snapshot of this engine and layout is not old")
	check(not Scenario.state_is_old(PackedByteArray([1, 2, 3])), "garbage is left to the normal error path")
	var real: PackedByteArray = CporeWorld.new().snapshot()
	check(not Scenario.state_is_old(real), "a snapshot saved by this very build is not reported as old (ALPHA-2 blocker: layout() is a hex String)")
	var other := real.duplicate()
	other.encode_u32(16, other.decode_u32(16) ^ 1)
	check(Scenario.state_is_old(other), "a snapshot with another layout fingerprint is old")
	var d := DirAccess.open("user://")
	DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
	var base := "%s/%s" % [Scenario.save_dir, Scenario.SAVE_SLOT]
	var snap := base + ".cpstate"
	var f := FileAccess.open(snap, FileAccess.WRITE)
	f.store_buffer(old)
	f = null
	var j := {"format": "primigenia.scenario/1", "name": "t", "stage": "creature", "kind": "save", "state": Scenario.SAVE_SLOT + ".cpstate", "tick": 1, "hash": "0", "setup": {}}
	f = FileAccess.open(base + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(j))
	f = null
	var before := FileAccess.get_file_as_bytes(snap)
	var mm = MainMenu.new()
	root.add_child(mm)
	await process_frame
	check(mm.version_label != null and mm.version_label.text == game.VERSION and game.VERSION == "0.1.0-alpha", "the main menu shows the one version constant")
	game.settings.language = "en"
	mm.continue_game()
	check(mm.notice_label.text == "This save is from an older version. Start a new game.", "old save: one English line: '%s'" % mm.notice_label.text)
	game.settings.language = "es"
	mm.notice_label.text = ""
	mm.continue_game()
	check(mm.notice_label.text == Strings.t("save_old") and mm.notice_label.text.begins_with("Esta partida"), "old save: the Spanish line")
	check(game.pending_scenario.is_empty() and FileAccess.get_file_as_bytes(snap) == before, "old save: nothing loaded, file untouched")
	check(not mm.notice_label.text.contains("newer"), "no engine text")
	mm.queue_free()
	DirAccess.remove_absolute(base + ".json")
	DirAccess.remove_absolute(snap)
	# 4. pause menu
	var m = Menu.new()
	root.add_child(m)
	await process_frame
	var was: bool = dev.enabled
	dev.enabled = false
	check(m.notes_slot() and m.item_enabled("questions"), "without dev tools the questions slot is the notes-folder button")
	check(Strings.t("end_notes").contains("N") and Strings.t("notes_folder") != "notes_folder", "the menu says how to leave a note and has the folder label")
	check(m.notes_folder().ends_with("notes") and m.notes_folder() != "", "notes folder path: %s" % m.notes_folder())
	check(game.FEEDBACK_URL == "", "no feedback URL given: the menu shows no link")
	dev.enabled = was
	check(not m.notes_slot(), "with dev tools the slot stays the owner questions")
	m.queue_free()
	# 5. end card
	var c = EndCard.new()
	root.add_child(c)
	await process_frame
	var fired := {"keep": 0, "menu": 0}
	c.keep_playing.connect(func() -> void: fired.keep += 1)
	c.main_menu_requested.connect(func() -> void: fired.menu += 1)
	for lang in ["en", "es"]:
		game.settings.language = lang
		c.show_card()
		check(c.open and c.visible and game.modal_open, "end card opens (%s)" % lang)
		check(c.title.text.contains("alpha" if lang == "en" else "alfa") and c.body.text != "", "end card text (%s): %s" % [lang, c.title.text])
		check(c.notes.text.contains("N"), "end card says how to send notes (%s)" % lang)
		c.keep_button.pressed.emit()
		check(not c.open and not game.modal_open, "keep playing closes it (%s)" % lang)
	c.show_card()
	c.menu_button.pressed.emit()
	check(fired.keep == 2 and fired.menu == 1, "buttons: keep %d, menu %d" % [fired.keep, fired.menu])
	game.modal_open = false
	print("alpha_release_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
