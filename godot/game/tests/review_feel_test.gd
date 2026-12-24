extends "res://game/tests/goals_test.gd"
# review-feel F2-F7 on one whole prologue (goals_test plays it from what the screen says):
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/review_feel_test.gd -- seed=1 [stills=<dir>]
# F2 the leader's call sounds, one pitch a key; the answers sound the same notes and a wrong key sounds wrong. F3 the editor opens on the spines. F4 the end card's time is
# real play time (free play after it: goals_test). F5 two friends, two names, kept over save and load. F6 one mark on the singer. F7 no two pops on one place.
const CallNotes := preload("res://audio/call_notes.gd")
const Voice := preload("res://audio/song_voice.gd")
var heard := false
var opened := {}
var names_seen := {}                 # friend id -> name

func _play() -> void:
	_offline()
	_pops()
	await super._play()

func _audio() -> Node:
	return root.get_node("Audio")

func _count(n: String) -> int:
	return int(_audio().played.get(n, 0))

## What nobody has heard: the samples themselves. Each key's note has its pitch, no two alike, none silent or clipped.
func _offline() -> void:
	var all := PackedFloat32Array()
	for k in 4:
		var s: PackedFloat32Array = CallNotes.samples(k)
		var top := 0.0
		for v in s:
			top = maxf(top, absf(v))
		var hz := Voice.zero_crossing_hz(s)
		check(absf(hz / CallNotes.hz(k) - 1.0) < 0.03 and top > 0.2 and top <= 1.0, "key %d sounds %.0f Hz (wanted %.0f, peak %.2f)" % [k + 1, hz, CallNotes.hz(k), top])
		all.append_array(s)
	check(CallNotes.NOTE_MS * 0.001 < CallNotes.STEP_S, "two notes of the call never overlap")
	var w := CallNotes.stream(CallNotes.WRONG)
	check(w.data.size() > 0, "the wrong note has samples")
	if OS.has_environment("CALL_WAV"):
		for k in 4:
			CallNotes.stream("note-%d" % k).save_to_wav("%s/note-%d.wav" % [OS.get_environment("CALL_WAV"), k + 1])
		w.save_to_wav("%s/note-wrong.wav" % OS.get_environment("CALL_WAV"))

func _pops() -> void:
	var words = ui.words
	var was: Array = words._floats.duplicate()
	words._floats.clear()
	ui.show_pop(Vector3(1, 2, 3), "A", Color.WHITE, 1.5)
	ui.show_pop(Vector3(1, 2.2, 3), "46", Color.WHITE, 1.0)
	ui.show_pop(Vector3(9, 2, 3), "B", Color.WHITE, 1.0)
	var lanes: Array = words._floats.map(func(n): return int(n.lane))
	check(lanes == [0, 1, 0], "two pops at one place take two lines, one elsewhere does not (%s)" % str(lanes))
	words._floats = was

func _names() -> void:
	for m in state().pack:
		if int(m.id) > 0 and not bool(ent(int(m.id)).get("family", false)):
			names_seen[int(m.id)] = sui.info_for(int(m.id)).name

func _do(g: Dictionary) -> void:
	_names()                         # as soon as they join: on the merged tree both friends can fall at the mound before the growth
	if String(g.act) == "answer" and not heard:
		heard = true
		await _hear(int(g.id))
	await super._do(g)

func _hear(leader: int) -> void:
	var n: Dictionary = _grazer_nest()
	var notes: Array = n.call.slice(0, int(n.call_n))
	game.stage.timescale = 1.0
	await frames(int(60.0 * CallNotes.STEP_S * notes.size()) + 30)
	var want := {}
	for k in notes:
		want[int(k)] = int(want.get(int(k), 0)) + 1
	var ok := true
	for k in 4:
		ok = ok and _count("note-%d" % k) == int(want.get(k, 0))
	check(ok, "the leader's call %s sounds once, note by note (%s)" % [str(notes), str(range(4).map(func(k): return _count("note-%d" % k)))])
	var other: int = 2 if ui.marker.hover_id >= 0 and ui.marker.hover_id != leader else 0      # in a rendered run the mouse may rest on another animal: its own arrow and name
	check(sui.locked_id == leader and ui.marker.calm and ui.marker.last_marks == 1 + other, "one mark on the singing leader (%d)" % ui.marker.last_marks)
	check(not ui.bars._bars.has(leader), "and no health bar")
	if stills != "":
		await _still("cancion")
	var first := int(notes[0])
	var before := _count("note-%d" % first)
	sui._answer_sounds((first + 1) % 4)
	check(_count("note-wrong") == 1 and _count("note-%d" % ((first + 1) % 4)) == int(want.get((first + 1) % 4, 0)), "a wrong key sounds wrong")
	_key((KEY_1 + first) as Key)
	await frames(2)
	check(_count("note-%d" % first) == before + 1, "the right key sounds the leader's own note")
	last_act = tick()
	game.stage.timescale = 8.0
	key_tick = tick()

func _grow_body() -> void:
	if opened.is_empty():
		_names()
		_key(KEY_E)
		await frames(10)
		var ed = _editor()
		if ed != null:
			opened = {"tab": ed.current_category, "open": ed.palette_open, "part": ed.shown_part}
			check(opened == {"tab": "weapons", "open": true, "part": "pua"}, "the editor opens on the spines (%s)" % str(opened))
			check(not String(ed.done_button.text).begins_with("Evolucionar"), "nothing to pay yet: Done is Done")
			if stills != "":
				await frames(60)
				await _still("editor_abre")
			ed.request_cancel(false)
			await frames(20)
			last_act = -100
	await super._grow_body()

func _report() -> void:
	await super._report()
	check(heard and not opened.is_empty(), "the song and the editor were reached")
	var Slots = preload("res://ui/pack_slots.gd")
	var n: Dictionary = _grazer_nest()
	var given := {}
	for id in n.members:
		given[Slots.friend_name(seed_n, int(id))] = true
	check(given.size() == n.members.size(), "every grazer of the herd has its own name (%s)" % str(given.keys()))
	for id in given:
		check(not id in Slots.NAMES, "%s is no sibling's name" % id)
	check(not names_seen.is_empty(), "friends in the pack before evolving: %s" % str(names_seen))
	var kept := names_seen.keys().all(func(id): return not bool(ent(id).get("bonded", false)) or sui.info_for(id).name == names_seen[id])
	check(kept, "the names are the same after the hatch, which loads a saved world")
	var ticks_s: float = float(tick()) / 10.0
	check(fq.played_s > 0.0 and absf(fq.played_s - ticks_s) > 1.0, "the time played is its own clock (%.0f s, sim %.0f s at speed 8)" % [fq.played_s, ticks_s])
	var p0: float = fq.played_s
	ui.paused = true
	await frames(30)
	check(is_equal_approx(fq.played_s, p0), "the pause menu does not count")
	ui.paused = false
	await frames(60)
	check(absf(fq.played_s - p0 - 1.0) < 0.1, "a second of play is a second (%.2f)" % (fq.played_s - p0))
