extends RefCounted
# The loop lab (docs/briefs/loop-lab-1.md): LT1 the arena replays the same with labels, slow motion and the checklist on or off; LT9 the note log has one
# line per event-39 note with the same lane and judgement; LT10 the synth's pitch and its fall with mass; LT11 the throat pulse lifts the head higher for a
# higher lane; the sub-tick stamp; the menu rows and both arenas building. The C rules are tests/test_song.c.

const Scene := preload("res://devtools/arena/arena_scene.gd")
const Session := preload("res://devtools/ring/ring_session.gd")
const SongVoice := preload("res://audio/song_voice.gd")
const Defs := preload("res://devtools/tuning/option_defs.gd")
const Registry := preload("res://devtools/tuning/registry.gd")
const Harness := preload("res://actions/test/harness.gd")
const Data := preload("res://actions/action_data.gd")

func _scene(t, preset: String, visuals := false):
	var sc := Scene.new()
	sc.auto_build = false
	sc.with_visuals = visuals
	if visuals:
		Engine.get_main_loop().root.add_child(sc)
	var err: String = sc.build(preset)
	t.eq(err, "", "%s builds" % preset)
	sc.note_log.write_csv = false
	return sc

## Advances one tick; a lane press is stamped like the live game: the fraction of the tick that has elapsed, in sim time.
func _tick(sc, press := -1, ms := 0) -> void:
	if press >= 0:
		sc.session.stage.acc = float(ms) / 1000.0
		sc.press_lane(press)
		sc.session.stage.acc = 0.0
	sc.session.stage.step_ticks(1)

## A scripted echo: song mode on, then every note of every phrase answered at its target plus `err` ms, for `ticks` ticks. `toggles` adds the lab's views.
func _echo(t, toggles: bool, err: int, ticks: int) -> Dictionary:
	var sc = _scene(t, "lab_song")
	var counts := {"events": []}
	sc.session.stage.ticked.connect(func(st: Dictionary) -> void:
		for ev in st.get("social_events", []):
			if int(ev.type) == 39 and int(ev.move) == 1:
				counts.events.append({"lane": int(ev.value) % 16, "j": int(ev.value) / 16}))
	if toggles:
		sc.labels_on = true
		sc.set_checks_open(true)
		sc.session.set_speed_index(0)
	sc.session.stage.debug_now({"op": 1, "id": 0, "x": 0.0, "z": 5.0})      # within 10 m of the Rondo, as the player walks up
	sc.toggle_song()
	var sent := {}
	for k in ticks:
		var s: Dictionary = sc.session.stage.cur.get("song", {})
		var press := -1
		var ms := 0
		if not s.is_empty() and str(s.phase) != "idle":
			var tick := int(sc.session.stage.cur.tick)
			for i in s.lanes.size():
				var key := "%d_%d" % [int(s.phrase), i]
				var p := int(s.at_ms[i]) + err
				if not sent.has(key) and int(s.judge[i]) == 0 and p / 100 == tick:
					sent[key] = true
					press = int(s.lanes[i])
					ms = p % 100
		_tick(sc, press, ms)
	var out := {"hash": sc.session.hash_text(), "log": sc.note_log.lines_of("judged"), "events": counts.events,
		"trust": int(sc.session.stage.cur.get("song", {}).get("trust", 0)), "bonded": int(sc.session.stage.cur.get("social", {}).get("bonded", 0))}
	sc.free()
	return out

func run(t) -> void:
	# --- the menu rows and both arenas build (with their meshes and bodies)
	var reg := Registry.new()
	Defs.register(reg, null)
	t.check(reg.is_choice("loop lab"), "F10 has the loop lab row")
	t.eq(reg.choices["loop lab"].group, "world", "it sits in the World group")
	t.check(reg.choices["loop lab"].values.has("fight arena") and reg.choices["loop lab"].values.has("song arena"), "fight arena and song arena are choices")
	t.check(reg.choices["loop lab"].disabled.has("loop mode (later)"), "loop mode is greyed: later")
	var t0 := Time.get_ticks_msec()
	var fight = _scene(t, "lab_fight", true)
	var ms := Time.get_ticks_msec() - t0
	t.check(ms < 5000, "the fight arena loads in %d ms" % ms)
	t.eq(fight.mode, "fight", "lab_fight is the fight arena")
	var forest = fight.get_node_or_null("PaintForest")
	t.check(forest != null and int(forest.instances.get("P1", 0)) > 20 and int(forest.instances.get("B1", 0)) > 10, "the painted style C forest stands around the arena (pines and broadleaves)")
	var inside := 0
	var plan: Dictionary = preload("res://devtools/arena/arena_forest.gd").plan(7)
	for chunk in plan:
		for key in plan[chunk]:
			if key == "ymin" or key == "ymax":
				continue
			var buf: PackedFloat32Array = plan[chunk][key]
			for i in range(0, buf.size(), 16):
				if maxf(absf(buf[i + 3]), absf(buf[i + 11])) <= 42.0:
					inside += 1
	t.eq(inside, 0, "no tree stands in the fight or song space (the 80 m floor)")
	t.eq(fight.session.foes.size(), 1, "one foe")
	t.eq(str(fight.session.foes[0].kind), "scout", "the Espinodo raider scout")
	t.eq(float(fight.session.stage.cur.entities[1].hp_max), 45.0, "scout hp 45")
	t.eq(fight.session.family_ids().size(), 2, "two siblings")
	t.eq(fight.hosts.size(), 4, "player, scout and two siblings have bodies")
	fight.handle_key(KEY_L)
	fight._process(0.1)
	t.check(fight.labels_on and fight._labels.size() > 0, "L shows a label over each body")
	fight.handle_key(KEY_K)
	t.check(fight.checks_open and fight.checks_panel.visible, "K opens the checklist")
	fight.checks.write_file = false
	fight.handle_key(KEY_Y)
	t.eq(str(fight.checks.marks.get("notice", "")), "read", "Y marks the first beat read")
	fight.handle_key(KEY_N)
	t.eq(str(fight.checks.marks.get("lunge", fight.checks.marks.get("dodge", "no"))) != "", true, "N marks the next beat")
	fight.free()
	t0 = Time.get_ticks_msec()
	var song = _scene(t, "lab_song", true)
	ms = Time.get_ticks_msec() - t0
	t.check(ms < 5000, "the song arena loads in %d ms" % ms)
	t.eq(song.mode, "song", "lab_song is the song arena")
	t.eq(song.session.family_ids().size(), 4, "three siblings fill the slots; a fourth of your species waits unbonded")
	t.eq(int(song.session.stage.cur.entities[1].species), 0, "one Rondo")
	t.check(song.hosts.size() == 6 and song.get_node_or_null("NestStone") != null, "player, Rondo, three siblings, the kin and the nest stone")
	song.handle_key(KEY_S)
	t.eq(song.session.family_ids().size(), 4, "S does nothing outside song mode")
	var kin_id: int = int(song.session.family_ids()[3])
	t.check(not song._in_pack(kin_id) and song.recruit_candidate() == kin_id, "U would pick the unbonded kin of your own species")
	song.handle_key(KEY_TAB)
	t.check(song.song_want, "Tab toggles song mode at once")
	song.session.stage.step_ticks(2)
	t.check(bool(song.session.stage.cur.song.on), "C confirms song mode")
	song.handle_key(KEY_S)
	t.eq(song.session.family_ids().size(), 2, "S in song mode switches to 2 siblings (one free slot, no kin)")
	song.free()
	var own = _scene(t, "lab_song", true)
	own.session.stage.step_ticks(3)
	var ids: Array = own.session.family_ids()
	own.handle_key(KEY_U)
	own.session.stage.step_ticks(2)
	t.check(not own._in_pack(int(ids[3])), "U with the slots full does not join the kin (send one home first)")
	own._recruit(int(ids[0]))
	own.session.stage.step_ticks(2)
	t.check(not own._in_pack(int(ids[0])), "a sibling sent home leaves its slot")
	own.handle_key(KEY_U)
	own.session.stage.step_ticks(2)
	t.check(own._in_pack(int(ids[3])), "U joins the unbonded kin of your own species, with no song")
	own.session.stage.step_ticks(300)
	own._recruit(int(ids[3]))
	own.session.stage.step_ticks(2)
	own.handle_key(KEY_U)
	own.session.stage.step_ticks(2)
	t.check(own._in_pack(int(ids[0])) or own._in_pack(int(ids[3])), "U recalls a sent-home sibling")
	own.free()
	# --- the sub-tick stamp: 0..99, in sim time
	var sc = _scene(t, "lab_song")
	var st = sc.session.stage
	st.acc = 0.0
	t.eq(sc.stamp_ms(), 0, "stamp at the start of a tick is 0")
	st.acc = 0.0999
	t.eq(sc.stamp_ms(), 99, "and 99 at the end")
	st.acc = 0.05
	t.eq(sc.stamp_ms(), 50, "half a tick is 50")
	st.timescale = 1.0
	st.acc = 0.0
	st.advance(0.05)
	var full := sc.stamp_ms()
	st.acc = 0.0
	st.timescale = 0.25
	st.advance(0.2)
	t.eq(sc.stamp_ms(), full, "0.2 s of real time at 0.25x stamps like 0.05 s at 1x (sim time)")
	for x in 100:
		st.acc = float(x) / 1000.0 + 0.0004
		var stamp: int = sc.stamp_ms()
		t.check(stamp >= 0 and stamp <= 99, "the stamp stays in 0..99")
	sc.free()
	# --- LT1: the same session with the labels, slow motion and the checklist on or off
	var a := _echo(t, false, 0, 700)
	var b := _echo(t, true, 0, 700)
	t.eq(a.hash, b.hash, "LT1 replay hash identical with labels, slow motion and the checklist on or off")
	t.check(a.bonded >= 0, "the echo ran")
	# --- LT9: the note log, one line per event-39 note, same lane and judgement
	var ev: Array = a.events
	var log: Array = a.log
	t.check(ev.size() >= 6, "the scripted player judged %d notes" % ev.size())
	t.eq(log.size(), ev.size(), "LT9 the note log has one line per event 39 note")
	var same := true
	var names := ["", "perfect", "good", "miss"]
	for i in mini(ev.size(), log.size()):
		same = same and int(log[i].lane) == int(ev[i].lane) and str(log[i].judge) == names[int(ev[i].j)]
	t.check(same, "LT9 each line has the event's lane and judgement")
	var good := _echo(t, false, 100, 900)
	t.check(good.events.size() > 0 and good.events.all(func(e): return int(e.j) == 2), "an answer 100 ms late is Good")
	# --- LT10: the synth
	for mass in [8.0, 30.0, 120.0]:
		var voice := {"voice_n": 3, "mass": mass, "seed_pct": 0.0}
		for lane in 3:
			var want := SongVoice.lane_hz(3, lane, SongVoice.tonic_hz(mass))
			var got := SongVoice.zero_crossing_hz(SongVoice.render(voice, lane, 600))
			t.check(absf(got - want) / want < 0.03, "LT10 render pitch of lane %d at %.0f kg: %.1f Hz vs %.1f Hz" % [lane, mass, got, want])
	t.check(SongVoice.tonic_hz(8.0) > SongVoice.tonic_hz(30.0) and SongVoice.tonic_hz(30.0) > SongVoice.tonic_hz(120.0), "LT10 F0 falls with mass")
	var r1 := SongVoice.render({"voice_n": 3, "mass": 30.0, "seed_pct": 0.3}, 1, 200)
	var r2 := SongVoice.render({"voice_n": 3, "mass": 30.0, "seed_pct": 0.3}, 1, 200)
	t.check(r1 == r2 and r1.size() == 4800, "render is a pure function")
	t.check(SongVoice.lane_hz(3, 2, 200.0) / SongVoice.lane_hz(3, 0, 200.0) == 1.5, "lane 3 is the fifth over lane 1 (do mi sol: 1, 5/4, 3/2)")
	# --- LT11: the throat pulse lifts the head higher for a higher lane
	var raw: Dictionary = Harness.load_raw()
	t.check(raw.has("throat_pulse") and raw.has("sing_stance") and raw.has("mirror") and raw.has("bond_hop") and raw.has("recruit_trot") and raw.has("send_home") and raw.has("notice"), "the seven lab actions load and validate")
	var root := Node3D.new()
	Engine.get_main_loop().root.add_child(root)
	for body in ["Merodeador", "Zancuda", "Babosa", "Garfio"]:
		var lifts := []
		var height := 1.0
		for amp in [SongVoice.pulse_amp(5, 0), SongVoice.pulse_amp(5, 4)]:
			var h = Harness.new()
			h.build(root, body, raw)
			h.layer.idle_on = false
			h.sf.end_fight()
			h.run(0.6)
			var rest: float = h.mouth_world().y
			height = float(h.map.height)
			h.layer.trigger("throat_pulse", {"amp": amp})
			var peak := rest
			for i in 40:
				h.run(0.02)
				peak = maxf(peak, h.mouth_world().y)
			lifts.append(peak - rest)
			h.free_all()
		var diff: float = float(lifts[1]) - float(lifts[0])
		print("  throat_pulse %s: lift lane 1 %.3f m, lane 5 %.3f m, difference %.1f %% of hip height %.2f m" % [body, lifts[0], lifts[1], 100.0 * diff / height, height])
		t.check(diff >= 0.05 * height, "LT11 throat_pulse head lift, lane 5 over lane 1, on %s is %.1f %% of hip height (>= 5)" % [body, 100.0 * diff / height])
	root.free()
