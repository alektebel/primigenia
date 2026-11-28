extends SceneTree
# Loop lab evidence (LL-1, software GL): scripted plays of both arenas, stills as JPG sheets, the note log beside the C event-39 lines, and the numbers.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/arena/tests/arena_evidence.gd -- <out dir>
# Writes fight_sheet.jpg, song_sheet.jpg, recruit_sheet.jpg, note_log.txt and numbers.json. The stage is stepped by hand (paused), so a still is the state of a tick.

const SongVoice := preload("res://audio/song_voice.gd")
var Scene = null
var PlayerInput = null
const TW := 640
const TH := 360

var out := ""
var numbers := {}
var keys := {"forward": false, "back": false, "left": false, "right": false, "sprint": false, "run": false}

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	PlayerInput = load("res://game/player/player_input.gd")
	_run.call_deferred()

func _spawn(preset: String):
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	var err: String = sc.build(preset)
	if err != "":
		printerr("arena evidence: ", err)
	sc.checks.write_file = false
	sc.note_log.write_csv = false
	sc.session.stage.paused = true
	await process_frame
	return sc

## One tick, then a few rendered frames so the animation layers advance (0.1 s of presentation time).
func _tick(sc, frames := 3) -> void:
	sc.session.stage.step_ticks(1)
	for i in frames:
		sc._process(0.1 / float(frames))

func _grab(sc, label: String) -> Image:
	sc.caption = label
	sc._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	sc.caption = ""
	print("  still: ", label)
	return img

func _sheet(shots: Array, cols: int, path: String) -> void:
	var rows := (shots.size() + cols - 1) / cols
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, TW, TH), Vector2i((i % cols) * TW, (i / cols) * TH))
	sheet.save_jpg(path, 0.85)
	print("wrote ", path)

func _names(sc, id: int) -> Array:
	return sc.action_names(id)

func _siblings_fighting(sc) -> bool:
	for p in sc.session.stage.cur.get("pack", []):
		if bool(p.get("fighting", false)):
			return true
	return false

func _any_name(sc, want: Array, ids: Array) -> bool:
	for id in ids:
		for n in _names(sc, id):
			if want.has(str(n)):
				return true
	return false

# ----------------------------------------------------------------------------------------------------------------------------------
# the fight arena: eight beats, one still each
# ----------------------------------------------------------------------------------------------------------------------------------
func _fight() -> void:
	var sc = await _spawn("lab_fight")
	sc.labels_on = true
	sc.player_input.keys_override = keys
	var st = sc.session.stage
	var got := {}
	var shots := {}
	var order := ["notice", "lockon", "windup", "lunge", "dodge", "punish", "flee_kill", "eat"]
	var sib_tick := -1
	var first_blow := -1
	var all_ids := [0, 1, 2, 3]
	var tick_dodge := -1
	var fight_ticks := 0
	var eat_sent := false
	for k in 700:
		var cur: Dictionary = st.cur
		var active: bool = int(cur.get("active", -1)) >= 0
		var foe: Dictionary = cur.entities[1]
		keys.forward = false
		if not bool(foe.dead):
			if int(cur.tick) == 6:
				sc.session.press_slot(0)          # the bite: the player runs in and bites, like pressing 1 on the selected foe
			elif active:
				fight_ticks += 1
				if fight_ticks == 3 or fight_ticks == 33 or fight_ticks == 58:
					sc.session.cancel_attack()      # a player does not hold the key: one bite, then watch
				if fight_ticks % 25 == 0 and fight_ticks > 20:
					sc.session.press_slot(0)
				if fight_ticks in [10, 36, 61] and not got.has("dodge"):
					st.queue_order({"verb": 9, "dir": 1})
			elif int(cur.tick) % 20 == 0 and int(cur.tick) > 6:
				sc.session.press_slot(0)
		elif not eat_sent and not got.has("eat"):
			sc.session.selected = 1
			sc.eat()
			eat_sent = true
		_tick(sc)
		var ids := all_ids
		var checks := {
			"notice": _any_name(sc, ["notice"], [1]),
			"lockon": PlayerInput.lock_target(st.cur) != null,
			"windup": _any_name(sc, ["windup"], ids),
			"lunge": _any_name(sc, ["bite", "pounce", "charge", "bite_walk", "bite_gallop", "pounce_walk", "pounce_gallop", "spit", "spit_walk"], [0, 1]),
			"dodge": _any_name(sc, ["dodge"], [0]),
			"punish": _any_name(sc, ["hit", "stagger"], [1]),
			"flee_kill": _any_name(sc, ["flee_cue", "death"], [1]),
			"eat": _any_name(sc, ["eat"], [0]),
		}
		if first_blow < 0 and _any_name(sc, ["bite", "hit"], [0, 1]):
			first_blow = int(st.cur.tick)
		if sib_tick < 0 and _siblings_fighting(sc):
			sib_tick = int(st.cur.tick)
		for b in order:
			if checks[b] and not got.has(b):
				got[b] = int(st.cur.tick)
				shots[b] = await _grab(sc, {"notice": "1 notice", "lockon": "2 lock-on", "windup": "3 wind-up", "lunge": "4 lunge", "dodge": "5 dodge", "punish": "6 punish", "flee_kill": "7 flee or kill", "eat": "8 eat"}[b])
		if got.size() == order.size() and sib_tick >= 0:
			break
	numbers["fight_beats_tick"] = got
	numbers["fight_first_blow_tick"] = first_blow
	numbers["fight_siblings_fighting_tick"] = sib_tick
	numbers["fight_siblings_join_delay_s"] = float(sib_tick - first_blow) / 10.0 if sib_tick >= 0 and first_blow >= 0 else -1.0
	var missing := []
	for b in order:
		if not got.has(b):
			missing.append(b)
	numbers["fight_beats_missing"] = missing
	print("fight beats: ", got, " missing: ", missing)
	var ordered: Array = []
	for b in order:
		if shots.has(b):
			ordered.append(shots[b])
		else:
			var blank := Image.create(TW, TH, false, Image.FORMAT_RGB8)
			blank.fill(Color(0.1, 0.1, 0.12))
			ordered.append(blank)
	_sheet(ordered, 4, out.path_join("fight_sheet.jpg"))
	sc.free()

# ----------------------------------------------------------------------------------------------------------------------------------
# the song arena: song mode, the phrase, the answer (Perfect, Miss), trust, bond, then the recruit with the full slots
# ----------------------------------------------------------------------------------------------------------------------------------
func _answer_now(sc, err_by_note: Array) -> Array:
	## presses the notes of the current phrase at their target + err (an err of 9999 skips the note). Returns the ticks it needs to be driven.
	return err_by_note

func _song() -> void:
	var sc = await _spawn("lab_song")
	var st = sc.session.stage
	st.debug_now({"op": 1, "id": 0, "x": 0.0, "z": 5.0})
	_tick(sc)
	var shots: Array = []
	var recruit_shots: Array = []
	sc.toggle_song()
	for i in 6:
		_tick(sc)
	shots.append(await _grab(sc, "song mode on: planted, the lane bar"))
	var log_lines: Array = []
	var seen := {}
	var sent := {}
	var phrase_n := 0
	var bonded_tick := -1
	var phrases_to_bond := 0
	var ev_lines: Array = []
	st.ticked.connect(func(s: Dictionary) -> void:
		for ev in s.get("social_events", []):
			if int(ev.type) == 39:
				ev_lines.append("tick %d  event 39/%d  value %s  x %s  z %s  by %d" % [int(ev.tick), int(ev.move), str(ev.value), str(ev.x), str(ev.z), int(ev.by)]))
	var first_miss_done := false
	var trust_log: Array = []
	for k in 2200:
		var s: Dictionary = st.cur.get("song", {})
		var tick := int(st.cur.tick)
		var press := -1
		var ms := 0
		if not s.is_empty() and str(s.phase) != "idle" and int(st.cur.get("social", {}).get("bonded", 0)) >= 0:
			for i in s.lanes.size():
				var key := "%d_%d" % [int(s.phrase), i]
				var err := 0
				# the first phrase: the middle note is missed on purpose (a Miss pop), the others are Perfect
				if int(s.phrase) == 1 and i == 1:
					err = 9999
				var p := int(s.at_ms[i]) + err
				if not sent.has(key) and int(s.judge[i]) == 0 and err != 9999 and p / 100 == tick:
					sent[key] = true
					press = int(s.lanes[i])
					ms = p % 100
		if press >= 0:
			st.acc = float(ms) / 1000.0
			sc.press_lane(press)
			st.acc = 0.0
		_tick(sc)
		var s2: Dictionary = st.cur.get("song", {})
		if s2.is_empty():
			continue
		if str(s2.phase) == "sing" and not seen.has("sing") and int(s2.get("phrase", 0)) == 1 and (float(s2.now_ms) - float(s2.start_ms)) >= 700.0:
			seen["sing"] = true
			shots.append(await _grab(sc, "phrase heard: glyphs from its mouth"))
		if str(s2.phase) == "countin" and not seen.has("countin"):
			seen["countin"] = true
			for q in 6:
				_tick(sc)
			shots.append(await _grab(sc, "count-in: the notes scroll down the track"))
		var judged_now := int(s2.get("last_j", 0))
		if sc.pops.size() > 0 and not seen.has("perfect") and judged_now == 1:
			seen["perfect"] = true
			shots.append(await _grab(sc, "a Perfect at the hit line, trust filling"))
		if sc.pops.size() > 0 and not seen.has("miss") and judged_now == 3:
			seen["miss"] = true
			shots.append(await _grab(sc, "a Miss at the hit line"))
		if int(s2.get("phrase", 0)) != phrase_n:
			phrase_n = int(s2.phrase)
			trust_log.append({"phrase": phrase_n, "trust_at_start": int(s2.trust)})
		if int(st.cur.get("social", {}).get("bonded", 0)) == 0:
			pass
		for p in st.cur.get("pack", []):
			pass
		if not seen.has("bond") and _bonded(sc):
			seen["bond"] = true
			bonded_tick = tick
			phrases_to_bond = phrase_n
			for q in 4:
				_tick(sc)
			shots.append(await _grab(sc, "bonded: the hop"))
			break
	numbers["song_bonded_tick"] = bonded_tick
	numbers["song_phrases_to_bond"] = phrases_to_bond
	numbers["song_trust_log"] = trust_log
	print("song: bonded at tick ", bonded_tick, " after ", phrases_to_bond, " phrases (the first had a deliberate miss)")
	_sheet(shots, 3, out.path_join("song_sheet.jpg"))
	# ---- the recruit with full slots
	for i in 10:
		_tick(sc)
	sc.recruit_singer()
	for i in 6:
		_tick(sc)
	recruit_shots.append(await _grab(sc, "U refused: the slots panel pulses, hint: send one home first"))
	var sib := int(sc.session.family_ids()[2])
	sc._recruit(sib)
	for i in 14:
		_tick(sc)
	recruit_shots.append(await _grab(sc, "send home: the sibling trots to the nest stone"))
	for i in 200:
		_tick(sc, 1)
	sc.recruit_singer()
	for i in 8:
		_tick(sc)
	recruit_shots.append(await _grab(sc, "U: the unbonded kin of your species joins on U alone, no song"))
	for i in 30:
		_tick(sc, 1)
		await process_frame
	recruit_shots.append(await _grab(sc, "recruited: its portrait fills the slot"))
	numbers["kin_in_pack"] = int(sc.session.family_ids()[3]) in sc.session.stage.cur.get("pack", []).map(func(m): return int(m.id))
	sc._recruit(int(sc.session.family_ids()[1]))
	for i in 220:
		_tick(sc, 1)
	sc._recruit(sc._singer_id())
	for i in 8:
		_tick(sc)
	recruit_shots.append(await _grab(sc, "recruit: the bonded Rondo trots to your side"))
	for i in 30:
		_tick(sc, 1)
		await process_frame
	recruit_shots.append(await _grab(sc, "recruited: its portrait fills the slot"))
	numbers["recruit_pack_after"] = st.cur.get("pack", []).size()
	_sheet(recruit_shots, 2, out.path_join("recruit_sheet.jpg"))
	# ---- the note log beside the C events
	var lines: Array = []
	lines.append("# loop lab LL-1: one echo run. Left: the note log (godot/audio/song_voice.gd NoteLog, also user://song_log.csv). Below: the C event 39 lines of the same run.")
	lines.append("# kind: sung = the Rondo's phrase notes at their sim time, press = the player's key, judged = one line per event 39/1 (target lane, judgement)")
	lines.append("tick,ms,who,kind,lane,hz,judge")
	for l in sc.note_log.ring:
		lines.append("%d,%d,%d,%s,%d,%.2f,%s" % [int(l.tick), int(l.ms), int(l.who), str(l.kind), int(l.lane), float(l.hz), str(l.judge)])
	lines.append("")
	lines.append("# C events 39 (move 0 phrase start: value = lanes packed 4 bits each; 1 note judged: value = judgement*16 + lane, x = error ms or -1; 2 walk-off; 3 scare; 4 song mode)")
	lines.append_array(ev_lines)
	var f := FileAccess.open(out.path_join("note_log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(lines)) + "\n")
	f.close()
	print("wrote note_log.txt (", lines.size(), " lines)")
	sc.free()

func _bonded(sc) -> bool:
	var s: Dictionary = sc.session.stage.cur.get("song", {})
	return float(s.get("trust", 0)) >= 60.0

func _pitches() -> void:
	var rows := []
	for mass in [8.0, 30.0, 120.0]:
		for lane in 3:
			var want := SongVoice.lane_hz(3, lane, SongVoice.tonic_hz(mass))
			var got := SongVoice.zero_crossing_hz(SongVoice.render({"voice_n": 3, "mass": mass, "seed_pct": 0.0}, lane, 600))
			rows.append({"mass_kg": mass, "lane": lane, "hz_wanted": snappedf(want, 0.01), "hz_zero_crossing": snappedf(got, 0.01), "error_pct": snappedf(100.0 * absf(got - want) / want, 0.01)})
	numbers["LT10_render_pitch"] = rows

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/arena-evidence"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	_pitches()
	await _fight()
	await _song()
	var f := FileAccess.open(out.path_join("numbers_godot.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(numbers, "\t"))
	f.close()
	quit(0)
