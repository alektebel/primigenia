extends RefCounted
# The bite beat card (docs/briefs/bite-beat-1.md, BITE-1): the deck opens on the wind-up with eight locked beats, the wind-up is measured from the C state (300 ms, the C table), the grey-box and
# the looks switch, the tell is measured and long enough, the dodge counter reads, marks round-trip, and THE FIGHT IS THE SAME WITH EVERY LOOK: a scripted fight (same seed, same inputs) gives the same
# C event log and world hashes with each look, in grey-box or not, and without any look at all (no scene meshes). The data side is tools/decisions/tests/test_rule_cards.py (Beats).

const Scene := preload("res://devtools/arena/arena_scene.gd")
const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const BeatCards := preload("res://devtools/arena/beat_cards.gd")

const DIR := "user://devtools-test/beats"
const SCRIPT_TICKS := 260

func _scene(visuals: bool):
	var sc := Scene.new()
	sc.auto_build = false
	sc.with_visuals = visuals
	sc.matrix_on = true
	Engine.get_main_loop().root.add_child(sc)
	sc.matrix_open("beats", ["bite"])
	sc.note_log.write_csv = false
	sc.checks.write_file = false
	if visuals:
		sc.set_process(false)
		sc.session.stage.paused = true
	sc.beats.practice = false
	return sc

## One scripted fight: the same world and the same inputs every time. Returns the C log as text: per tick the events, every fighter's move, phase and hp, and the world hash.
## With visuals the scene draws four frames per tick (the layers run, the grey-box runs); without, the stage alone.
func _fight(visuals: bool, variant: int, grey: bool, foe_i := BeatCards.FOE_WINDUP_DEFAULT) -> String:
	var sc = _scene(visuals)
	sc.beats.variant_i = variant
	sc.beats.greybox = grey
	if foe_i != BeatCards.FOE_WINDUP_DEFAULT:        # A222: the same fight at another foe wind-up (the log is only compared at the same choice)
		sc.beats.foe_i = foe_i
		sc.beats_load()
		if visuals:
			sc.session.stage.paused = true
	var lines := PackedStringArray()
	var stg = sc.session.stage
	for k in SCRIPT_TICKS:
		if k == 14 or k == 70 or k == 150:
			stg.queue_order(BeatCards.dodge_order(1 if k != 70 else -1, k == 150))
		if k == 100:
			sc.session.press_slot(0)
		stg.acc = 0.0
		stg.step_ticks(1)
		if visuals:
			for j in 4:
				stg.acc = float(j + 1) * 0.025
				sc._process(0.025)
		var c: Dictionary = stg.cur.combat
		var fs := PackedStringArray()
		for f in c.fighters:
			fs.append("%d:%d/%d/%d/%.2f" % [int(f.world_id), int(f.move), int(f.phase), int(f.phase_tick), float(f.hp)])
		lines.append("%d %s %s %s" % [int(stg.cur.tick), JSON.stringify(c.events), ",".join(fs), str(stg.cur.hash)])
	var out := "\n".join(lines)
	sc.queue_free()
	return out

func run(t) -> void:
	var base := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(base)
	var marks_file := base.path_join("beat_checks.json")
	if FileAccess.file_exists(marks_file):
		DirAccess.remove_absolute(marks_file)
	BeatCards.marks_path_override = marks_file
	MatrixData.labels_path_override = base.path_join("labels.json")
	# --- the deck: nine beats, the wind-up open, eight locked
	var beats := BeatCards.load_beats()
	t.eq(beats.size(), 9, "nine beats of the bite")
	t.eq(str(beats[0].id), "windup", "the wind-up is the first")
	var locked := 0
	for b in beats:
		if str(b.status) == "locked":
			locked += 1
	t.eq(locked, 8, "eight are locked until the one before is picked")
	# --- the scene opens on it
	var sc = _scene(true)
	t.check(sc.beat_on and sc.beats != null and str(sc.beats.beat.id) == "windup", "--arena=beats:bite opens the wind-up card")
	t.eq(sc.session.error, "", "its world builds")
	t.eq(sc.session.foes.size(), 1, "one foe")
	t.check(sc.beat_panel != null and sc.beat_panel.visible, "the card has its own panel")
	var txt: String = sc.beats.panel_text()
	t.check(txt.contains("A164.5") and txt.contains("A71.1") and txt.contains("A222") and txt.contains("combat.c:57") and txt.contains("combat.h:322") and txt.contains("0.45 rad"), "the panel states the rules and the numbers with their lines")
	t.check(txt.contains("locked until this one is picked") and txt.contains("Siblings join"), "and lists the locked beats")
	t.check(sc.matrix_header() == "", "the matrix header stays off the picture")
	# --- grey-box toggles
	var stg = sc.session.stage
	t.check(not sc.beats.greybox and sc.beat_box != null and not sc.beat_box.visible, "full look at first, the grey-box hidden")
	t.check(sc.handle_key(KEY_B), "B is used")
	sc._process(0.01)
	t.check(sc.beats.greybox and sc.beat_box.visible, "B shows the grey-box")
	var any_host_visible := false
	for id in sc.hosts:
		any_host_visible = any_host_visible or sc.hosts[id].visible
	t.check(not any_host_visible, "and hides the creature bodies")
	t.eq(sc.beat_box.bodies.size(), 2, "two capsules: you and the foe")
	sc.handle_key(KEY_B)
	sc._process(0.01)
	t.check(not sc.beats.greybox and not sc.beat_box.visible and sc.hosts[0].visible, "B again is the full look")
	# --- variants switch (visual masks, today's is none)
	t.eq(sc.beats.variant_id(), "both", "today's look first")
	t.eq(sc.beats.mask().size(), 0, "today's look has no mask")
	sc.handle_key(KEY_V)
	sc._process(0.01)
	t.eq(sc.beats.variant_id(), "crouch", "V: crouch only")
	var lay = sc.hosts[0].layer()
	t.check(lay != null and lay.windup_mask.has("neck.coil") and float(lay.windup_mask["neck.coil"]) == 0.0, "its mask reaches the action layer (no neck coil)")
	sc.handle_key(KEY_V)
	t.eq(sc.beats.variant_id(), "draw_back", "V: draw-back only")
	for gid in ["gape25", "gape40", "gape60"]:
		sc.handle_key(KEY_V)
		t.eq(sc.beats.variant_id(), gid, "V: the jaw look %s" % gid)
		t.check(sc.beats.variant_gape() > 0.0 and sc.beats.mask().size() == 0, "%s sets a gape and keeps today's wind-up stance" % gid)
	sc.handle_key(KEY_V)
	t.eq(sc.beats.variant_id(), "both", "V: and round to today's look")
	t.eq(sc.beats.variant_gape(), -1.0, "today's look leaves the gape as the action data has it")
	sc._process(0.01)
	t.eq(sc.hosts[0].layer().windup_mask.size(), 0, "which clears the mask")
	# A223: a foe's bite hits x1.55 now; the probes need many bites, so the player cannot die in this test (god flag, bit 1, from the stage's debug ops)
	t.eq(int(stg.debug_now({"op": 6, "a": int(stg.cur.get("flags", 0)) | 1})), 0, "god flag set for the probes")
	# --- probes: the wind-up from the C state, the tell from the frames, the gaps and the dodge counter
	for look in ["grey", "both", "crouch"]:
		sc.beats.greybox = look == "grey"
		sc.beats.variant_i = 1 if look == "crouch" else 0
		var before: int = sc.beats.bites
		for k in 120:
			stg.acc = 0.0
			stg.step_ticks(1)
			for j in 4:
				stg.acc = float(j + 1) * 0.025
				sc._process(0.025)
			if sc.beats.bites >= before + 2:
				break
	t.check(sc.beats.bites >= 3, "the foe bit and the card saw it (%d)" % sc.beats.bites)
	var all600 := true
	var by_event := true
	for r in sc.beats.recs:
		all600 = all600 and int(r.windup_ms) == 600 and int(r.plen) == 6        # A222 (was 300 ms / 3 ticks): the foe's bite winds up 6 ticks by default
		by_event = by_event and (bool(r.by_event) or str(r.result) == "missed")
	t.check(all600, "every wind-up measured 600 ms: 6 ticks, the foe's bite under A222 (combat.c CB_FOE_BITE_WINDUP)")
	t.check(by_event, "and the C event of the landing tick (hit, blocked, dodged) agrees")
	for look in ["grey-box", "both", "crouch"]:
		var m = sc.beats.tell_min_of(look + " @600")
		t.check(m != null and float(m) >= float(BeatCards.TELL_MIN_MS), "tell_ms of %s is measured and at least 200 ms (%s)" % [look, str(m)])
	var last: Dictionary = sc.beats.last
	t.check(float(last.gap_start) > 0.0 and float(last.gap_active) > 0.0, "the gap at wind-up start and at the active tick is read (%.2f, %.2f m)" % [float(last.gap_start), float(last.gap_active)])
	t.check(sc.beats.panel_text().contains("windup_ms  600 ms") and sc.beats.panel_text().contains("OK"), "the card shows windup_ms 600 ms OK")
	t.check(sc.beats.panel_text().contains("dodge room") and sc.beats.panel_text().contains("[600]"), "and the dodge room and the choice (L)")
	# --- A222: L cycles the foe's wind-up 300 / 500 / 600 / 800; each is measured from the C state, with its tell (the table of docs/briefs/bite-windup-length-result.md)
	var per_choice := {}
	var keep_variant: int = sc.beats.variant_i
	var keep_grey: bool = sc.beats.greybox
	for step in 4:
		sc.handle_key(KEY_L)
		var want_ms: int = sc.beats.foe_ms()
		stg = sc.session.stage
		stg.paused = true
		sc.beats.reset_run(true)
		sc.beats.greybox = false
		sc.beats.variant_i = 0
		for k in 400:
			stg.acc = 0.0
			stg.step_ticks(1)
			for j in 4:
				stg.acc = float(j + 1) * 0.025
				sc._process(0.025)
			if sc.beats.bites >= 1:
				break
		var rr: Dictionary = sc.beats.last
		t.check(not rr.is_empty() and int(rr.windup_ms) == want_ms, "L: the foe's wind-up of %d ms is what C ran (%s)" % [want_ms, str(rr.get("windup_ms", "none"))])
		t.check(float(rr.get("tell_ms", 0.0)) >= float(BeatCards.TELL_MIN_MS) and float(rr.get("tell_first", -1.0)) >= 0.0, "and its tell is measured and at least 200 ms (%s)" % str(rr.get("tell_ms", "none")))
		per_choice[want_ms] = [int(rr.windup_ms), float(rr.tell_ms)]
		# bite-jaw: the card reports the foe's mouth for each bite length: gape, when it opens, shut on the hit
		var jw: Dictionary = rr.get("jaw", {})
		t.check(not jw.is_empty() and float(jw.max_gap_m) > 0.05, "%d ms bite: the card measured the foe's gape (%s m)" % [want_ms, str(snappedf(float(jw.get("max_gap_m", 0.0)), 0.001))])
		t.check(not jw.is_empty() and bool(jw.shut_on_hit), "%d ms bite: the mouth is shut on the hit frame (%s m of %s)" % [want_ms, str(snappedf(float(jw.get("hit_gap_m", -1.0)), 0.001)), str(snappedf(float(jw.get("max_gap_m", 0.0)), 0.001))])
		t.check(not jw.is_empty() and float(jw.t_first_ms) <= 100.0 and float(jw.t_full_ms) <= 0.6 * float(want_ms) + 20.0, "%d ms bite: starts opening within 100 ms (%d ms), full gape by 60 %% of the wind-up (%d ms)" % [want_ms, int(jw.get("t_first_ms", -1.0)), int(jw.get("t_full_ms", -1.0))])
		t.check(not jw.is_empty() and float(jw.share) >= BeatCards.JAW_GAPE_MIN, "%d ms bite: gape is %d %% of the head length (>= 25 %%)" % [want_ms, int(round(float(jw.get("share", 0.0)) * 100.0))])
		var ptxt: String = sc.beats.panel_text()
		t.check(ptxt.contains("shut on the hit: YES") and ptxt.contains("mouth      gape"), "%d ms bite: the card's readout says the gape and 'shut on the hit: YES'" % want_ms)
	# the jaw looks: the lips end up the chosen share of the head length apart (the same measure as the readout)
	var shares := {}
	for gid in ["gape25", "gape60"]:
		sc.beats.reset_run(true)
		for i in sc.beats.variants().size():
			if str(sc.beats.variants()[i].id) == gid:
				sc.beats.variant_i = i
		stg = sc.session.stage
		stg.paused = true
		for k in 400:
			stg.acc = 0.0
			stg.step_ticks(1)
			for j in 4:
				stg.acc = float(j + 1) * 0.025
				sc._process(0.025)
			if sc.beats.bites >= 1:
				break
		var jg: Dictionary = sc.beats.last.get("jaw", {})
		shares[gid] = float(jg.get("share", -1.0))
	t.check(absf(float(shares["gape25"]) - 0.25) < 0.06, "look gape25: the lips are 25 %% of the head apart (%.0f %%)" % (float(shares["gape25"]) * 100.0))
	t.check(absf(float(shares["gape60"]) - 0.60) < 0.08, "look gape60: the lips are 60 %% of the head apart (%.0f %%)" % (float(shares["gape60"]) * 100.0))
	t.check(float(shares["gape60"]) > float(shares["gape25"]) + 0.2, "and gape60 opens clearly wider than gape25")
	sc.beats.variant_i = keep_variant
	sc.beats.greybox = keep_grey
	t.eq(sc.beats.foe_ms(), 600, "four presses of L come back to 600 ms")
	t.check(float(per_choice[300][1]) < float(per_choice[800][1]), "the tell grows with the wind-up (300 ms: %s, 800 ms: %s)" % [str(per_choice[300][1]), str(per_choice[800][1])])
	print("BEAT_TELL ", JSON.stringify(per_choice))
	# the dodge counter: E at the first tick of a wind-up
	sc.beats_load()                                   # a fresh world: the player of the loops above may be dead
	stg = sc.session.stage
	stg.paused = true
	var tries0: int = sc.beats.tries
	for k in 200:
		var w: Dictionary = sc.beats.foe_windup()
		if not w.is_empty() and int(w.start) == int(stg.cur.tick):
			sc.handle_key(KEY_E)
		stg.acc = 0.0
		stg.step_ticks(1)
		for j in 4:
			stg.acc = float(j + 1) * 0.025
			sc._process(0.025)
		if sc.beats.tries > tries0:
			break
	t.check(sc.beats.tries > tries0, "a dodge pressed in a wind-up counts as a try (%d)" % sc.beats.tries)
	t.check(sc.beats.beaten <= sc.beats.tries, "dodge beat the bite %d / %d" % [sc.beats.beaten, sc.beats.tries])
	# --- marks round-trip
	var fresh := BeatCards.new()
	t.check(fresh.mark("holds") != "", "Y before a bite was seen is refused")
	t.check(sc.handle_key(KEY_Y), "Y is used")
	var f = JSON.parse_string(FileAccess.get_file_as_string(marks_file))
	t.check(typeof(f) == TYPE_DICTIONARY and f.has("windup") and str(f.windup.mark) == "holds", "Y writes holds for the wind-up")
	t.eq(str(f.windup.variant), sc.beats.variant_id(), "with the look in use")
	t.eq(f.windup.rules, ["A71.1"], "and the rules it certifies")
	t.check(str(f.windup.date).length() == 10, "and the date")
	sc.handle_key(KEY_V)
	sc.handle_key(KEY_X)
	f = JSON.parse_string(FileAccess.get_file_as_string(marks_file))
	t.check(str(f.windup.mark) == "no" and str(f.windup.variant) == "draw_back", "X changes it to no, with the new look")
	var again := BeatCards.new()
	t.eq(again.mark_of(), "no", "a new card reads the marks back")
	t.eq(str(sc.matrix_meta().beat), "windup", "N's meta names the beat")
	t.eq(str(sc.matrix_meta().variant), "draw_back", "and the look")
	# --- G leaves the card and comes back round the decks
	sc.handle_key(KEY_G)
	t.check(not sc.beat_on and sc.m_kind == "matrix", "G leaves the card for the matrix")
	sc.queue_free()
	await Engine.get_main_loop().process_frame
	# --- THE FIGHT IS THE SAME WITH EVERY LOOK
	var ref := _fight(false, 0, false)
	t.check(ref.length() > 1000, "the scripted fight logged (%d chars)" % ref.length())
	t.check(ref.contains("\"type\":1"), "and it has hits in it")
	var same := 0
	var cfgs := 0
	for fi in [BeatCards.FOE_WINDUP_DEFAULT, 0]:        # at the same wind-up choice: 600 ms (the rule) and 300 ms (the old one)
		var ref_c: String = ref if fi == BeatCards.FOE_WINDUP_DEFAULT else _fight(false, 0, false, fi)
		t.check(ref_c.length() > 1000 and (fi == BeatCards.FOE_WINDUP_DEFAULT or ref_c != ref), "the scripted fight at choice %d ms logged%s" % [int(BeatCards.FOE_WINDUPS[fi]) * 100, "" if fi == BeatCards.FOE_WINDUP_DEFAULT else " and differs from the 600 ms one"])
		for v in 3:
			for g in [false, true]:
				cfgs += 1
				var log := _fight(true, v, g, fi)
				var ok: bool = log == ref_c
				same += 1 if ok else 0
				t.check(ok, "C event log at %d ms with look %d grey-box %s equals the log with no look at all" % [int(BeatCards.FOE_WINDUPS[fi]) * 100, v, str(g)])
	print("BEAT_LOG identical %d / %d looks (at the same wind-up choice, 2 choices), %d ticks, sha256 of the 600 ms log %s" % [same, cfgs, SCRIPT_TICKS, ref.sha256_text().left(16)])
	BeatCards.marks_path_override = ""
	MatrixData.labels_path_override = ""
