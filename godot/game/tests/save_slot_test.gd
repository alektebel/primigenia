extends SceneTree
# The files of a save (game/safe_file.gd, game/stage/save_slot.gd) and the start screen over them.  make godot-save-slot-test
#   -- hammer=<dir>    writes saves for ever, after checking that what the last kill left can be read and is not older than the last one it finished (tools/save_resume/run.py hammer)
const Scenario := preload("res://devtools/scenario.gd")
const SafeFile := preload("res://game/safe_file.gd")
const SaveSlot := preload("res://game/stage/save_slot.gd")
const Fixture := preload("res://game/tests/save_fixture.gd")
var Strings = load("res://ui/strings.gd")
var checks := 0
var fails := 0
var game

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _tag() -> int:
	var p: Dictionary = SaveSlot.open()
	return int(p.dict.tag) if not p.is_empty() else -1

func _names() -> Array:
	return Array(DirAccess.get_files_at(Scenario.save_dir)).filter(func(n): return n.begins_with("slot1"))

func _clean() -> void:
	for n in DirAccess.get_files_at(Scenario.save_dir):
		DirAccess.remove_absolute(Scenario.save_dir + "/" + n)

func _store(path: String, s: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(s)
	f.close()

func _menu() -> Control:
	var m: Control = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m)
	for i in 3:
		await process_frame
	return m

func _run() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings["language"] = "en"
	game.settings["skip_opening"] = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("hammer="):
			return _hammer(a.substr(7))
	DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
	_clean()
	var one := Fixture.text(Callable(), 1)
	var two := Fixture.text(Callable(), 2)
	var slot := SaveSlot.path()
	# --- a kill at each step of the second write
	for step in ["half of the new text", "all of it", "the old one moved", "the new one in place"]:
		_clean()
		_store(slot, one)
		_store(slot + ".tmp", two.left(two.length() / 2) if step == "half of the new text" else two)
		if step in ["the old one moved", "the new one in place"]:
			DirAccess.rename_absolute(slot, slot + ".bak")
		if step == "the new one in place":
			DirAccess.rename_absolute(slot + ".tmp", slot)
		var want := 2 if step == "the new one in place" else 1
		ok(SaveSlot.exists() and _tag() == want, "killed after: %s -> save %d (got %d)" % [step, want, _tag()])
		ok(SafeFile.write(slot, two) and _tag() == 2, "and the next save works (%s)" % step)
	# --- damage
	_clean()
	SafeFile.write(slot, one)
	SafeFile.write(slot, two)
	_store(slot, two.left(two.length() / 2))
	ok(_tag() == 1, "a cut save: the one before it")
	ok(_names().any(func(n): return n.begins_with("slot1.old-")) and not _names().has("slot1.json"), "the cut one is set aside, not deleted (%s)" % str(_names()))
	_clean()
	SafeFile.write(slot, one)
	var i := two.find("\"state_z\":\"") + 600
	SafeFile.write(slot, two.left(i) + ("A" if two[i] != "A" else "B") + two.substr(i + 1))
	ok(_tag() == 1, "one wrong letter in the world: the save before it")
	_store(slot, "")
	ok(_tag() == 1, "an empty file: the save before it")
	# --- the safe point
	_clean()
	SaveSlot.write(one, true, true)
	SaveSlot.write(two, false, true)
	ok(_tag() == 2 and int(SaveSlot.open(true).dict.tag) == 1, "Continue takes the save, Load the safe point")
	for p in [slot, slot + ".bak"]:            # what the power cut of 2026-12-25 left
		_store(p, "")
	ok(_tag() == 1, "a power cut that emptied the save and its backup: the safe point")
	ok(CporeWorld.sync_file(ProjectSettings.globalize_path(SaveSlot.path(".safe"))) and not CporeWorld.sync_file("/nowhere"), "a file can be forced to the disk")
	SaveSlot.write(two, false, true)
	SaveSlot.back_to_safe()
	ok(_tag() == 1, "the lineage is over: Continue takes the safe point too")
	SaveSlot.begin_new()
	ok(not SaveSlot.exists() and _names().has("slot1.prev.json") and _names().all(func(n): return n.contains(".prev") or n.contains(".old-")), "a new game clears the slot and keeps the old game aside (%s)" % str(_names()))
	# --- the two-file save of packages 4 to 8, same world version
	_clean()
	var stage = load("res://game/stage/stage_world.gd").new()
	stage.reset({"terrain": 0})
	ok(Scenario.save(stage, {"first_loop": true}, slot, "save", "") == "" and FileAccess.file_exists(slot.trim_suffix(".json") + ".cpstate"), "the old form is two files")
	stage.free()
	ok(not SaveSlot.open().is_empty(), "and is still read")
	# --- the start screen
	_clean()
	var m: Control = await _menu()
	ok(m.continue_button == null, "nothing saved: no Continue")
	m.queue_free()
	Fixture.put(Fixture.another_version)
	m = await _menu()
	ok(m.continue_button == null and m.play_button.text == "Start", "a save of another version: no Continue, only Start")
	ok(_names().size() == 1 and _names()[0].begins_with("slot1.old-"), "its file is set aside (%s)" % str(_names()))
	m.queue_free()
	_clean()
	Fixture.put()
	m = await _menu()
	ok(m.start.primary() == m.continue_button and m.continue_button.has_focus(), "a good save: Continue is the default action")
	m.play_button.grab_focus()
	m.play_creature()
	ok(not m.fading and m.play_button.text == Strings.t("start_over"), "Start asks (%s)" % m.play_button.text)
	m.play_creature()
	ok(not m.fading, "a double click does not answer")
	m.continue_button.grab_focus()
	ok(m.play_button.text == "Start", "moving away takes the question back")
	m.play_button.grab_focus()
	m.play_creature()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 <= m.ASK_MS:
		await process_frame
	m.play_creature()
	ok(m.fading and SaveSlot.exists(), "the second press starts; the old save stays until the new game stands")
	m.free()
	# --- the settings
	var cfg: String = Scenario.save_dir + "/settings.cfg"
	SafeFile.write(cfg, "[game]\n\nlanguage=\"es\"\n")
	DirAccess.rename_absolute(cfg, cfg + ".bak")
	var c := ConfigFile.new()
	ok(c.load(SafeFile.readable(cfg)) == OK and c.get_value("game", "language") == "es", "settings survive a kill between the two renames")
	print("save_slot_test: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)

func _hammer(dir: String) -> void:
	Scenario.save_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	var log := dir + "/finished"
	var finished := int(FileAccess.get_file_as_string(log)) if FileAccess.file_exists(log) else 0
	var set_aside := _names().filter(func(n): return n.contains("old")).size()
	var found := _tag()
	if finished > 0 and (found < finished or _names().filter(func(n): return n.contains("old")).size() != set_aside):
		printerr("FAIL: the last save finished was %d, on disk is %d" % [finished, found])
		quit(1)
		return
	var f := FileAccess.open(log, FileAccess.WRITE)
	var base := Fixture.text()
	var n := maxi(found, 0)
	print("HAMMER found %d, finished %d" % [found, finished])
	while true:
		n += 1
		SaveSlot.write(base.replace("\"tag\":0", "\"tag\":%d" % n), n % 3 == 0, true)
		f.seek(0)
		f.store_string("%08d" % n)
		f.flush()
