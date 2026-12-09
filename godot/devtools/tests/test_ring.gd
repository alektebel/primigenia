extends RefCounted
# Fight ring (docs/briefs/fight-ring.md): the tracker against the real C world on flat terrain, the foes, the export, determinism.
# The scene tests (load time, overlays on/off, the F10 entry) are in test_ring_scene.gd.

const Session := preload("res://devtools/ring/ring_session.gd")
const Tracker := preload("res://devtools/ring/ring_tracker.gd")
const Foes := preload("res://devtools/ring/ring_foes.gd")
const Profile := preload("res://game/stage/profile.gd")

const BITE := 0

func _genome() -> Dictionary:
	return Profile.load_json("res://game/data/starters/b_runner.json")

## Runs `ticks` ticks; `press_at` = {tick: slot} presses. Collects the player's hits straight from the C events as the reference.
func _run(s, ticks: int, press_at: Dictionary, ref: Dictionary) -> void:
	ref["hits"] = int(ref.get("hits", 0))
	ref["damage"] = float(ref.get("damage", 0.0))
	ref["taken"] = int(ref.get("taken", 0))
	ref["kills"] = int(ref.get("kills", 0))
	s.stage.combat_events.connect(func(evs: Array) -> void:
		for e in evs:
			if int(e.type) == 1 and int(e.a) == 0 and int(e.b) == 1:
				ref.hits += 1
				ref.damage += float(e.amount)
			elif int(e.type) == 1 and int(e.a) == 1 and int(e.b) == 0:
				ref.taken += 1)
	for k in ticks:
		if press_at.has(k):
			s.press_slot(int(press_at[k]))
		s.stage.step_ticks(1)
	for e in s.stage.cur.get("social_events", []):
		pass

func run(t) -> void:
	_foes(t)
	_dummy_fight(t)
	_runner_fight(t)
	_rejections(t)
	_kiter(t)
	_faceoff(t)
	_lock_input(t)
	_export(t)
	_determinism(t)
	_presets(t)

func _foes(t) -> void:
	t.eq(Foes.kinds().size(), 13, "five scripted kinds and eight species")
	t.eq(Foes.describe("dummy").profile.speed, 0.5, "the dummy has the C minimum speed and is pinned")
	t.eq(Foes.describe("dummy").bot, 0, "the dummy fights with the idle bot")
	t.eq(Foes.describe("runner").species, 1, "the runner is a Zanco")
	t.eq(Foes.describe("charger").species, 3, "the charger is a Garfio")
	t.check(Foes.all_dummies([{"kind": "dummy"}, {"kind": "dummy"}]) and not Foes.all_dummies([{"kind": "dummy"}, {"kind": "runner"}]), "AI_OFF only for a list of dummies")
	t.check(Foes.wall().size() > 100, "the wall closes the plane (%d circles)" % Foes.wall().size())
	var keep = Foes.kite_step(Vector2(0, 10), Vector2(0, 0))
	t.check(keep == null, "inside 8..12 m the kiter stays")
	var away = Foes.kite_step(Vector2(0, 5), Vector2(0, 0))
	t.check(away != null and (away as Vector2).y > 5.0, "inside 8 m the kiter steps away")
	var closer = Foes.kite_step(Vector2(0, 20), Vector2(0, 0))
	t.check(closer != null and (closer as Vector2).y < 20.0, "beyond 12 m the kiter steps in")

func _dummy_fight(t) -> void:
	var s := Session.new()
	var err: String = s.start(_genome(), [{"kind": "dummy", "x": 0.0, "z": 8.0}])
	t.eq(err, "", "the ring builds")
	var ref := {}
	_run(s, 400, {2: 0}, ref)
	var tot: Dictionary = s.tracker.totals()
	t.eq(s.tracker.cancel_total(), 0, "a dummy fight has 0 cancels (rows: %s)" % [s.tracker.rows.slice(0, 3)])
	t.check(tot.presses == 1 and tot.started >= 1, "one press, cycles started: %s" % [tot])
	t.eq(tot.landed + tot.missed, tot.started, "every started cycle ended as landed or missed")
	t.eq(tot.landed > 0, true, "a dummy is hit")
	var hits := 0
	var dmg := 0.0
	for k in s.tracker.moves:
		hits += int(s.tracker.moves[k].hits)
		dmg += float(s.tracker.moves[k].damage)
	t.eq(hits, int(ref.hits), "the tracker's hits equal the C hit events (%d)" % ref.hits)
	t.check(absf(dmg - float(ref.damage)) < 0.01, "the tracker's damage equals the C damage (%.2f vs %.2f)" % [dmg, ref.damage])
	t.eq(s.tracker.fights.size(), 1, "one fight")
	if s.tracker.fights.size() > 0:
		var f: Dictionary = s.tracker.fights[0]
		t.eq(f.outcome, "victory", "the dummy dies")
		t.eq(f.hits_taken, int(ref.taken), "hits taken equal the C events (%d)" % ref.taken)
		t.check(f.time_to_kill_s > 0.0 and f.time_to_kill_s < 40.0, "time to kill %.1f s" % f.time_to_kill_s)
	var landed_rows := 0
	for r in s.tracker.rows:
		if r.outcome == "landed":
			landed_rows += 1
			t.check(r.press_to_hit_s >= 0.0 and r.range_hit >= 0.0 and r.range_press > 0.0, "a landed row has press-to-hit and both ranges: %s" % [r])
	t.eq(landed_rows, tot.landed, "rows equal counters")
	s.free_all()

func _runner_fight(t) -> void:
	var s := Session.new()
	s.start(_genome(), [{"kind": "runner", "x": 0.0, "z": 9.0}])
	var ref := {}
	_run(s, 500, {2: 0}, ref)
	var reasons := {}
	for k in s.tracker.moves:
		for r in s.tracker.moves[k].cancelled:
			reasons[r] = int(reasons.get(r, 0)) + int(s.tracker.moves[k].cancelled[r])
	t.check(int(reasons.get("target left range", 0)) > 0 or int(reasons.get("target fled", 0)) > 0, "a runner fight logs cancels from the target leaving: %s" % [reasons])
	t.check(int(reasons.get("target left range", 0)) > 0, "a runner fight logs 'target left range': %s (summary %s)" % [reasons, s.tracker.summary_line()])
	t.check(s.tracker.cancel_total() > 0, "the runner is never a clean fight")
	s.free_all()

func _rejections(t) -> void:
	var s := Session.new()
	s.start(_genome(), [{"kind": "dummy", "x": 0.0, "z": 3.0}])
	# a move the loadout does not carry is refused by C: mode wrong
	s.selected = 1
	s.tracker.press(4, 1, s.stage.cur)       # tail strike is not in the starter's loadout
	s.stage.queue_order({"verb": 5, "target": 1, "move": 4})
	s.stage.step_ticks(1)
	t.eq(s.tracker.cancels_of("mode wrong"), 1, "an unequipped move is cancelled as 'mode wrong' (err %d)" % int(s.stage.cur.error))
	# a press on a dead target
	s.free_all()
	s = Session.new()
	s.start(_genome(), [{"kind": "dummy", "x": 0.0, "z": 3.0}])
	s.debug({"op": 3, "id": 1})
	t.check(s.press_slot(0) != "", "no live target: the press is refused before C")
	s.free_all()

func _kiter(t) -> void:
	var s := Session.new()
	s.start(_genome(), [{"kind": "kiter", "x": 0.0, "z": 10.0}])
	# the player walks (Alt: the walk gait; the default is a run since CP_STAGE_VERSION 5) at the kiter: the gap must stay in the band once it settled
	s.keys_override = func() -> Dictionary: return {"verb": 3, "hx": 0, "hz": 32767, "sprint": 0, "walk": 1}
	var worst_lo := 99.0
	var worst_hi := 0.0
	for k in 120:
		s.stage.step_ticks(1)
		if k > 30:
			var g: float = s.player_pos().distance_to(s.foe_pos(1))
			worst_lo = minf(worst_lo, g)
			worst_hi = maxf(worst_hi, g)
	t.check(worst_lo > 6.0 and worst_hi < 14.0, "the kiter keeps the player about 8-12 m away (centre gap %.1f..%.1f)" % [worst_lo, worst_hi])
	s.free_all()

## A164 face-off counters (faceoff-3): a scripted fight against a Garfio and an Espinodo. The counters equal what C reports: every fighter tick is in exactly one
## band and one mode, the wind-up histogram keys are the lengths C runs the move with (`ticks[0]`) and its count is the number of wind-ups C began, the wild fighter
## faces away at most 2 % and stalks inside the circle band, and the CSV carries the section.
func _faceoff(t) -> void:
	for kind in ["Garfio", "Espinodo", "Rondo"]:
		var s := Session.new()
		var err: String = s.start(_genome(), [{"kind": kind, "x": 0.0, "z": 9.0}])
		t.eq(err, "", "%s: the ring builds" % kind)
		var ref := {"ticks": 0, "winds": 0, "wind_len": {}, "prev_phase": 0, "prev_move": -1, "bands": [0, 0, 0, 0]}
		var presses := {}
		for k in 80:
			presses[2 + k * 12] = 0       # the starter presses its first slot about every 1.2 s, so it fights back and the fight runs on
		for k in 900:
			if presses.has(k):
				s.press_slot(0)
			s.stage.step_ticks(1)
			var cur: Dictionary = s.stage.cur
			if int(cur.get("active", -1)) < 0:
				ref.prev_phase = 0
				continue
			for f in cur.combat.fighters:
				if int(f.get("world_id", -1)) != 1 or not bool(f.alive):
					continue
				ref.ticks += 1
				ref.bands[int(f.band)] += 1
				var ph := int(f.phase)
				var mv := int(f.move)
				if ph == 1 and (int(ref.prev_phase) != 1 or int(ref.prev_move) != mv) and mv != 2 and mv != 5 and mv != 12:
					ref.winds += 1
					var n := int((f.ticks as Array)[0])
					ref.wind_len[n] = int(ref.wind_len.get(n, 0)) + 1
				ref.prev_phase = ph
				ref.prev_move = mv
		var tr = s.tracker
		t.check(tr.fo.has(1) and tr.fo.has(0), "%s: the tracker has a face-off row for the player and the wild fighter" % kind)
		if not tr.fo.has(1):
			s.free_all()
			continue
		var row: Dictionary = tr.fo[1]
		t.eq(int(row.ticks), int(ref.ticks), "%s: the wild fighter's face-off ticks equal the C ticks (%d)" % [kind, ref.ticks])
		t.eq(row.bands, ref.bands, "%s: time in each band equals the C band of every tick %s" % [kind, ref.bands])
		var msum := 0
		for m in row.modes:
			msum += int(m)
		t.eq(msum, int(row.ticks), "%s: every tick is in exactly one mode" % kind)
		t.eq(int(row.winds), int(ref.winds), "%s: the wind-up count equals the wind-ups C began (%d)" % [kind, ref.winds])
		t.eq(row.wind, ref.wind_len, "%s: the wind-up lengths are C's own ticks %s" % [kind, ref.wind_len])
		for len in row.wind:
			t.check(int(len) >= 3, "%s: no wind-up shorter than 0.3 s (%d ticks)" % [kind, int(len)])
		t.check(tr.fo_rate(1, "away") <= 2.0, "%s: the wild fighter faces away %.2f %% (<= 2 %%)" % [kind, tr.fo_rate(1, "away")])
		# A222: 6 % (was 3 %): with the foe's bite at 6 ticks (not 3) Garfio's fight reads 5.26 % of ticks moving backward (at 3 ticks it was within 3 %); the other kinds are unchanged
		t.check(tr.fo_rate(1, "back") <= 6.0, "%s: the wild fighter moves backward %.2f %% (<= 6 %%)" % [kind, tr.fo_rate(1, "back")])
		if int(row.stalk) >= 30:
			t.check(tr.fo_rate(1, "stalk_band") >= 70.0, "%s: %.0f %% of the stalk ticks are in the circle band (%d ticks)" % [kind, tr.fo_rate(1, "stalk_band"), row.stalk])
			t.check(tr.fo_rate(1, "stalk_speed") >= 0.35, "%s: the stalk moves at %.2f rad/s around the player" % [kind, tr.fo_rate(1, "stalk_speed")])
		t.check(tr.fo_lines().size() >= 2, "%s: the HUD has a face-off line per fighter" % kind)
		var csv: String = tr.to_csv()
		t.check(csv.contains(Tracker.CSV_FO_HEAD), "%s: the CSV carries the face-off section" % kind)
		print("faceoff ring %s: wild %s | %s" % [kind, tr.fo_lines()[tr.fo_lines().size() - 1], tr.summary_line()])
		s.free_all()

## faceoff-4: in a fight the keys are relative to the line to the foe, not to the camera, so the lock camera (any view yaw) changes neither the input log
## nor the world: the same key script with two very different camera yaws gives the same log and the same hashes, and the log keeps its format.
func _lock_input(t) -> void:
	var PI_ := preload("res://game/player/player_input.gd")
	var logs: Array = []
	var hashes: Array = []
	var fights := 0
	for view in [0.0, 2.3]:
		var s := Session.new()
		s.start(_genome(), [{"kind": "Garfio", "x": 0.0, "z": 9.0}])
		var pi := PI_.new()
		pi.view_yaw = view
		pi.lock_frame_fn = func() -> Variant: return PI_.lock_bearing(s.stage.cur)
		var keys := {"forward": false, "back": false, "left": false, "right": false, "sprint": false}
		pi.keys_override = keys
		s.move_input = Callable(pi, "sample")
		for k in 400:
			var on: bool = int(s.stage.cur.get("active", -1)) >= 0       # the camera frame is only used outside a fight
			keys.forward = on and (k < 60 or (k >= 200 and k < 230))
			keys.right = on and k >= 60 and k < 140
			keys.back = on and k >= 140 and k < 200
			keys.left = on and k >= 230 and k < 300
			if k % 40 == 20:
				s.press_slot(0)
			s.stage.step_ticks(1)
			if int(s.stage.cur.get("active", -1)) >= 0:
				fights += 1
		logs.append(JSON.stringify(s.stage.log_inputs))
		hashes.append(s.stage.hashes.duplicate())
		s.free_all()
	t.check(fights > 100, "the scripted keys fight the Garfio (%d fight ticks)" % fights)
	t.check(logs[0] == logs[1], "the input log is the same whatever the camera yaw is in a lock")
	t.check(hashes[0] == hashes[1] and hashes[0].size() >= 400, "the world hashes are the same whatever the camera yaw is in a lock")
	var fmt_ok := true
	for e in JSON.parse_string(logs[0]):
		for key in (e as Dictionary):
			if not ["verb", "hx", "hz", "run", "walk", "jump", "sprint", "tick", "x", "z", "target", "move", "dir", "hold"].has(str(key)):
				fmt_ok = false
	t.check(fmt_ok, "the input log keeps its format (no new keys)")

func _export(t) -> void:
	var s := Session.new()
	s.start(_genome(), [{"kind": "dummy", "x": 0.0, "z": 8.0}])
	_run(s, 150, {2: 0}, {})
	var dir := "user://fight-ring-test"
	var path: String = s.tracker.export_session(dir, "unit")
	t.check(path != "" and FileAccess.file_exists(path), "the CSV is written to user://")
	var text := FileAccess.get_file_as_string(path)
	t.check(text.begins_with(Tracker.CSV_HEAD), "the CSV starts with its header")
	var lines := text.split("\n")
	t.check(lines.size() >= s.tracker.rows.size() + 2, "the CSV has a row per attack (%d rows)" % s.tracker.rows.size())
	var txt := FileAccess.get_file_as_string(dir.path_join("unit.txt"))
	t.check(txt.begins_with("presses 1, started"), "the one-line summary: %s" % txt.strip_edges())
	s.free_all()

## Two sessions with the same presses give the same hashes; so does a third with the tracker output printed (the overlays only read).
func _determinism(t) -> void:
	var hashes: Array = []
	for variant in 3:
		var s := Session.new()
		s.start(_genome(), [{"kind": "runner", "x": 0.0, "z": 9.0}, {"kind": "kiter", "x": 8.0, "z": 20.0}])
		_run(s, 200, {2: 0, 90: 0}, {})
		if variant == 2:
			for r in 50:
				s.tracker.lines()
				s.summary_line()
		hashes.append(s.stage.hashes.duplicate())
		s.free_all()
	t.check(hashes[0].size() == 200 and hashes[0] == hashes[1], "the same ring session replays to the same hashes")
	t.check(hashes[0] == hashes[2], "reading the tracker between ticks changes nothing")

func _presets(t) -> void:
	var s := Session.new()
	s.start(_genome(), [{"kind": "dummy", "x": 0.0, "z": 8.0}])
	for p in Session.PRESETS:
		var err: String = s.load_preset(p.id)
		if p.has("needs"):
			t.check(err != "" and not Session.preset_available(p.id), "preset '%s' is greyed: %s" % [p.id, err])
		else:
			t.eq(err, "", "preset '%s' loads" % p.id)
	s.free_all()
