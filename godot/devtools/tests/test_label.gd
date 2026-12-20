extends RefCounted
# The movement labelling tool (devtools/zoo/label_core.gd, label_store.gd, label_mode.gd; docs/briefs/movement-label-tool.md).
# Decks, order, resume, repeats, changed labels, the store, and a headless bot run of the real tool.

const LC := preload("res://devtools/zoo/label_core.gd")
const LS := preload("res://devtools/zoo/label_store.gd")
const Mode := preload("res://devtools/zoo/label_mode.gd")

static func _entry_line(e: Dictionary, deck: String, n: int, verdict: String, extra: Dictionary = {}) -> Dictionary:
	var r := {"verdict": verdict, "where_keys": ["1"] if verdict == "off" else [], "marks": [], "text": "", "speeds": [1.0], "loops": 1, "seconds": 9.0}
	r.merge(extra)
	return LC.make_line(e, deck, "b1", LC.new_id("2026-12-08T10:00:00Z", n), "2026-12-08T10:00:00Z", r)

func run(t) -> void:
	var bodies: Array = Mode.set_a_bodies()
	var courses: Array = Mode.course_list()
	t.eq(bodies.size(), 17, "set (a) is the 2 starters and the 15 canon creatures")
	var fight: Array = LC.deck_cases("fight", bodies, courses)
	t.eq(fight.size(), 119, "the fight deck is 17 bodies x 7 courses")
	var keys := {}
	for c in fight:
		keys[LC.key_of(c)] = true
	t.eq(keys.size(), 119, "no case twice in the deck")
	var all_deck: Array = LC.deck_cases("all", bodies, courses)
	t.check(all_deck.size() > fight.size() and all_deck.size() % 17 == 0, "the all deck is every non-legacy course for the 17 bodies (%d)" % all_deck.size())
	var pairs: Array = LC.deck_cases("pairs", bodies, courses)
	t.check(pairs.size() > 0 and str(pairs[0].other_body) != "" and pairs[0].body != pairs[0].other_body and pairs[0].course == pairs[0].other_course, "the pairs deck has two bodies on one course")
	t.eq(LC.deck_cases("pairs", bodies, courses), pairs, "the pairs deck repeats from the seed")
	# order
	var o1: Array = LC.order(fight, 7)
	t.eq(o1, LC.order(fight, 7), "the order is the same for the same seed")
	t.check(o1 != LC.order(fight, 8), "another seed gives another order")
	t.check(o1 != fight, "the order is shuffled")
	# resume, repeats, changed labels: a simulated owner labelling the whole deck, stopping and resuming at 30
	var lines: Array = []
	var seen := []
	var stop_at := 30
	var n := 0
	var guard := 0
	while guard < 400:
		guard += 1
		var e: Dictionary = LC.next_entry(fight, LC.lines_for(lines, "fight", "b1"), 7)
		if e.is_empty():
			break
		lines.append(_entry_line(e, "fight", lines.size(), "good" if n % 3 else "off"))
		seen.append(e)
		n += 1
		if n == stop_at:
			var again: Dictionary = LC.next_entry(fight, LC.lines_for(lines, "fight", "b1"), 7)
			var fresh_session: Array = lines.duplicate()          # a new session reads the same lines
			t.eq(LC.next_entry(fight, LC.lines_for(fresh_session, "fight", "b1"), 7), again, "a resumed session continues with the same next clip")
	var reps := 0
	var misplaced := 0
	for i in lines.size():
		var is_rep: bool = lines[i].repeat_of != null
		if is_rep:
			reps += 1
		if is_rep != ((i + 1) % 10 == 0):
			misplaced += 1
	t.eq(misplaced, 0, "exactly every 10th line is a repeat (and no other)")
	t.eq(lines.size(), 119 + reps, "119 cases plus %d repeats labelled, then the deck is done" % reps)
	var firsts := {}
	var dup := 0
	for l in lines:
		if l.repeat_of == null:
			if firsts.has(LC.line_key(l)):
				dup += 1
			firsts[LC.line_key(l)] = true
	t.eq(dup, 0, "no case labelled twice except as a repeat")
	var by_id := {}
	for l in lines:
		by_id[l.id] = l
	var bad_rep := 0
	for l in lines:
		if l.repeat_of != null and (not by_id.has(l.repeat_of) or LC.line_key(by_id[l.repeat_of]) != LC.line_key(l)):
			bad_rep += 1
	t.eq(bad_rep, 0, "a repeat names an earlier line of the same case")
	t.eq(LC.next_entry(fight, LC.lines_for(lines, "fight", "b2"), 7).is_empty(), false, "a new build starts the deck again (labels are per build)")
	# a changed label
	var first: Dictionary = lines[0]
	var e0 := LC.single(str(first.body), str(first.course))
	var chg := _entry_line(e0, "fight", lines.size(), "off", {"replaces": first.id})
	t.eq(chg.replaces, first.id, "a changed label carries replaces")
	var all_lines := lines + [chg]
	var eff: Dictionary = LC.effective(all_lines)
	t.eq(str(eff[LC.line_key(first)].id), str(chg.id), "the changed label is the one that counts")
	t.eq(all_lines.size(), lines.size() + 1, "a changed label is one more line, nothing is rewritten")
	# where keys
	t.eq(LC.where_of(["1", "4"]), ["legs", "feet", "speed"], "the six choices map to stored keys")
	t.eq(LC.where_of([]), [], "off with no choice stores no where")
	# store
	var path := OS.get_user_data_dir().path_join("label_test_store.jsonl")
	DirAccess.remove_absolute(path)
	var st := LS.new(path)
	var l1 := _entry_line(LC.single("canon:x", "fight_bite"), "fight", 0, "off", {"marks": [12, 40], "text": "stiff"})
	t.check(st.append(l1), "a label is written")
	t.eq(LS.new(path).read_all(), [JSON.parse_string(JSON.stringify(l1))], "a label written is read back equal")
	st.append(_entry_line(LC.single("canon:y", "fight_bite"), "fight", 1, "good"))
	var f := FileAccess.open(path, FileAccess.READ_WRITE)         # the process dies in the middle of the third line
	f.seek_end()
	f.store_string("{\"schema\":\"primigenia.movement_label/1\",\"id\":\"ml-half")
	f.close()
	t.eq(LS.new(path).read_all().size(), 2, "a crash in the middle of a line loses nothing already written and is not an error")
	DirAccess.remove_absolute(path)
	# the bot, on the real tool
	var bot := OS.get_user_data_dir().path_join("label_test_bot.jsonl")
	DirAccess.remove_absolute(bot)
	var res: Dictionary = t.exec(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"), "--", "--label", "--label-bot=12", "--label-file=" + bot])
	var got := LS.new(bot).read_all()
	t.eq(got.size(), 12, "the bot run wrote 12 labels (rc %s)" % str(res.rc))
	var verdicts := {}
	var has_replace := false
	var has_marks := false
	var has_repeat := false
	for l in got:
		verdicts[l.verdict] = true
		has_replace = has_replace or l.has("replaces")
		has_marks = has_marks or not l.marks.is_empty()
		has_repeat = has_repeat or l.repeat_of != null
	t.check(verdicts.has("good") and verdicts.has("off") and verdicts.has("skip"), "the bot's file has good, off and skip")
	t.check(has_replace and has_marks and has_repeat, "the bot's file has a changed label, a marked frame and a repeat")
	DirAccess.remove_absolute(bot)
