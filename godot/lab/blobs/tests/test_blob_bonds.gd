extends RefCounted
## Blob lab stage 3 tests (devtools suite): the four bonding styles with a perfect bot, a bot that does nothing and a bot that does the wrong thing;
## the song's timing windows; yields; the whole loop (meet, fight to yield, bond by song, the friend helps kill a second foe); marks; plug-in files.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_bonds

const Factory := preload("res://lab/blobs/core/factory.gd")
const Bots := preload("res://lab/blobs/tests/bond_bots.gd")
const Bot := preload("res://lab/blobs/core/bot.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Base := preload("res://lab/blobs/tests/test_blob_lab.gd")
const DT := 1.0 / 60.0

var times := {}                                   # style -> seconds a perfect bot needs (printed at the end)

func run(t) -> void:
	_registry(t)
	_wild(t)
	_song_timing(t)
	_song_rules(t)
	_song_bots(t)
	_mirror(t)
	_gift(t)
	_playfight(t)
	_yield(t)
	_hostile(t)
	_whole_loop(t)
	_marks(t)
	_plug_in(t)
	_lab_scene(t)
	print("BOND bots (perfect bot, seconds from J to friend): ", times)

func _key(lab, code: int, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	lab._input(ev)

func _ticks(lab, n: int) -> void:
	for i in n:
		lab._physics_process(1.0 / 60.0)
		lab._process(1.0 / 60.0)

func _step(sim, n: int) -> void:
	for i in n:
		sim.step(DT)
		sim.clear_events()

# ---------------------------------------------------------------------------------------------------------------------------

func _registry(t) -> void:
	var made := Factory.make()
	var reg = made.registry
	t.eq(reg.errors.size(), 0, "no plug-in fails to load: %s" % str(reg.errors))
	for s in ["song", "mirror", "gift", "playfight", "example"]:
		t.check(reg.get_item("bonds", s) != null, "bond %s is registered" % s)
	var bc = made.sim.bonding
	t.eq(bc.style_ids(), ["song", "mirror", "gift", "playfight", "copy"], "the cycle lists the five styles (example is not in it)")
	t.eq(bc.style_id, "", "no bonding style is on at the start")
	var order: Array = []
	for i in 7:
		order.append(bc.cycle(1))
	t.eq(order, ["song", "mirror", "gift", "playfight", "copy", "", "song"], "N cycles off, song, mirror, gift, playfight, copy, off, song")
	t.eq(bc.cycle(-1), "", "Shift+N goes back")
	for id in bc.style_ids():
		var s = reg.get_item("bonds", id)
		t.check(s.line().length() > 40 and s.line().length() <= 170, "%s has one line of text (%d characters)" % [id, s.line().length()])
		t.check(s.title() != "" and not s.help().is_empty(), "%s has a title and help lines" % id)
	for key in made.data.tunables:
		if key.begins_with("song.") or key.begins_with("mirror.") or key.begins_with("gift.") or key.begins_with("playfight.") or key.begins_with("bond."):
			if str(made.data.tunables[key].get("note", "")) == "":
				t.check(false, "%s has a note (source or starting value)" % key)
	t.check(made.data.tunables.has("song.perfect_ms") and made.tuning.get_f("song.perfect_ms") == 70.0 and made.tuning.get_f("song.good_ms") == 150.0, "A220 windows: Perfect 70 ms, Good 150 ms")
	# nothing happens without a style
	bc.set_style("")
	t.check(not bc.start(), "J without a bonding style starts nothing")

func _wild(t) -> void:
	var a := Bots.arena("song")
	var sim = a.sim
	var w = sim.blobs[1]
	var bc = a.bc
	t.check(w.wild and w.passive and w.team == "foe", "a blob with the wild brain is wild, passive and still a foe-team blob")
	t.check(w.color().g > w.color().r and w.color().r > 0.4, "the wild blob is grey-green")
	var p0: Vector2 = w.pos
	sim.player.pos = Vector2(-18, -18)                           # far away: it wanders
	var moved := 0.0
	for i in 60 * 20:
		sim.step(DT)
		moved = maxf(moved, w.pos.distance_to(p0))
	t.check(moved > 0.8 and moved < 8.0, "a calm wild blob wanders near where it was (%.1f m)" % moved)
	t.eq(w.mood, "calm", "...and is calm")
	sim.player.pos = w.pos + Vector2(-4, 0)
	sim.player.yaw = 0.0
	_step(sim, 30)
	t.check(absf(wrapf(w.yaw - atan2(-1.0, 0.0) - PI, -PI, PI)) < 0.5 or absf(w.yaw - atan2(sim.player.pos.x - w.pos.x, sim.player.pos.y - w.pos.y)) < 0.4, "close, it turns to look at you")
	sim.player.vel = Vector2(9.0, 0)
	_step(sim, 1)
	sim.player.vel = Vector2(9.0, 0)
	w.brain.ctrl(sim, w, DT)
	t.eq(w.mood, "wary", "a sprinting player close to it makes it wary")
	bc.set_mood(w, "scared", 3.0)
	var d0: float = w.pos.distance_to(sim.player.pos)
	sim.player.pos = w.pos + Vector2(0, -2)
	var d1: float = w.pos.distance_to(sim.player.pos)
	_step(sim, 60)
	t.check(w.pos.distance_to(sim.player.pos) > d1 + 3.0, "a scared wild blob runs away from you")
	# hit it with no bond running: it turns hostile
	var b := Bots.arena("song")
	var w2 = b.sim.blobs[1]
	b.sim.player.pos = w2.pos + Vector2(0, -1.2)
	b.sim.player.yaw = 0.0
	b.sim.start_move(b.sim.player, "bite")
	_step(b.sim, 40)
	t.check(not w2.wild and w2.brain_id == "brawler" and w2.mood == "angry" and w2.team == "foe", "hitting a wild blob turns it hostile (brawler brain, angry, red)")
	t.check(w2.color().r > 0.8, "...and it is red again")

# ---- song -------------------------------------------------------------------------------------------------------------------

func _song_start(seed_value := 5) -> Dictionary:
	var a := Bots.arena("song", seed_value)
	a.bc.start()
	return a

func _song_timing(t) -> void:
	var a := _song_start()
	var bc = a.bc
	var att: Dictionary = bc.att
	var n0: Dictionary = att.round.ans[0]
	var n1: Dictionary = att.round.ans[1]
	var n2: Dictionary = att.round.ans[2]
	t.eq(str(att.round.kind), "A", "the first phrase is cell A")
	t.eq([n0.lane, n1.lane, n2.lane, att.round.ans[3].lane], [1, 1, 0, 0], "cell A is mi mi do do (keys 2 2 1 1)")
	t.check(absf(float(n1.t) - float(n0.t) - 0.6) < 1e-6, "the notes of A are a beat (600 ms) apart")
	t.check(absf(float(n0.t) - float(att.round.t_ans) ) < 1e-6 and absf(float(att.round.t_ans) - float(att.round.t_count) - 1.2) < 1e-6, "the count-in is 2 beats (1.2 s)")
	t.check(absf(float(att.round.t_next) - float(att.round.t_end) - 1.2) < 1e-6, "the rest is 2 beats")
	t.check(absf(float(att.round.t_end) - float(att.round.t_ans) - 2.4) < 1e-6 and absf(float(att.round.t_count) - float(att.round.t0) - 2.4) < 1e-6, "call and answer are 4 beats (2.4 s) each")
	t.check(absf(float(n0.pw) - 0.070) < 1e-6 and absf(float(n0.gw) - 0.150) < 1e-6, "windows on quarter notes: Perfect 70 ms, Good 150 ms")
	# +60 ms is Perfect
	bc.on_key("2", float(n0.t) + 0.060)
	t.eq(n0.res, "perfect", "a press 60 ms late is Perfect")
	t.eq(int(att.trust), 8, "...and gives 8 trust")
	# 60 ms early is Perfect too
	bc.on_key("2", float(n1.t) - 0.060)
	t.eq(n1.res, "perfect", "60 ms early is Perfect")
	# +140 ms is Good
	var b := _song_start()
	var att2: Dictionary = b.bc.att
	b.bc.on_key("2", float(att2.round.ans[0].t) + 0.140)
	t.eq(att2.round.ans[0].res, "good", "140 ms late is Good")
	t.eq(int(att2.trust), 5, "...and gives 5 trust")
	# +71 ms is Good, +70 ms is Perfect (the edge)
	b.bc.on_key("2", float(att2.round.ans[1].t) + 0.0705)
	t.eq(att2.round.ans[1].res, "good", "70.5 ms is Good (the Perfect window is 70 ms)")
	b.bc.on_key("1", float(att2.round.ans[2].t) + 0.0699)
	t.eq(att2.round.ans[2].res, "perfect", "69.9 ms is Perfect")
	# +200 ms is a miss: the press is a stray, the note stays open and is judged a Miss when its window closes
	var c := _song_start()
	var att3: Dictionary = c.bc.att
	var m0: Dictionary = att3.round.ans[0]
	c.bc.on_key("2", float(m0.t) + 0.200)
	t.eq(m0.res, "", "a press 200 ms late is ignored (a stray press)")
	t.eq(int(att3.trust), 0, "...no trust")
	while float(att3.t) < float(m0.t) + 0.16:
		c.sim.step(DT)
	t.eq(m0.res, "miss", "...and the note is a Miss once 150 ms have passed")
	t.eq(int(att3.misses), 1, "one miss counted")
	# wrong lane is a miss
	var d := _song_start()
	var att4: Dictionary = d.bc.att
	d.bc.on_key("1", float(att4.round.ans[0].t))
	t.eq(att4.round.ans[0].res, "miss", "the wrong key on time is a Miss")
	# latency correction moves the stamp
	var e := _song_start()
	e.sim.tuning.set_value("song.latency_ms", 50)
	var att5: Dictionary = e.bc.att
	e.bc.on_key("2", float(att5.round.ans[0].t) + 0.050)
	t.check(att5.round.ans[0].res == "perfect" and absf(float(att5.round.ans[0].err)) < 1e-6, "song.latency_ms 50 puts a press stamped 50 ms late back on the beat")
	# the crowding rule: the eighths of cell B are 300 ms apart
	var f := _song_start()
	var s = f.bc.style()
	var rb: Dictionary = s._plan(f.bc, f.bc.att, 0.0) if false else {}
	f.bc.att.trust = 0.0
	f.bc.att.cell_i = 1
	rb = s._plan(f.bc, f.bc.att, 0.0)
	t.eq(str(rb.kind), "B", "the second phrase is cell B")
	t.check(absf(float(rb.ans[1].t) - float(rb.ans[0].t) - 0.3) < 1e-6, "B has an eighth: two notes 300 ms apart")
	t.check(absf(float(rb.ans[0].pw) - 0.036) < 1e-6 and absf(float(rb.ans[0].gw) - 0.090) < 1e-6, "crowding rule: close notes get Perfect 36 ms (12 % of the gap) and Good 90 ms (30 %)")
	t.check(float(rb.ans[3].pw) > 0.069, "the note after a rest keeps 70 ms")
	f.bc.att["round"] = rb
	f.bc.on_key("1", float(rb.ans[0].t) + 0.050)
	t.eq(rb.ans[0].res, "good", "50 ms is Good on a crowded note (Perfect is 36 ms)")
	f.bc.on_key("1", float(rb.ans[1].t) + 0.100)
	t.eq(rb.ans[1].res, "", "100 ms is outside the crowded Good window (90 ms)")
	# whole song
	f.bc.att.trust = 60.0
	var rw: Dictionary = s._plan(f.bc, f.bc.att, 0.0)
	t.check(str(rw.kind) == "whole" and rw.ans.size() == 8 and absf(float(rw.len) - 4.8) < 1e-6, "from trust 60 it sings the whole song: 8 notes, 8 beats")
	# guide ladder
	var g := _song_start()
	var gs = g.bc.style()
	t.eq(gs.guide_level(g.bc, g.bc.att), "full", "guide: the default is full")
	g.sim.tuning.set_value("song.guide", 1)
	t.eq(gs.guide_level(g.bc, g.bc.att), "full", "guide auto: the first time a cell is heard, full")
	g.bc.att.seen["A"] = true
	t.eq(gs.guide_level(g.bc, g.bc.att), "ghost", "guide auto: a cell heard before, ghost")
	g.sim.tuning.set_value("song.guide", 3)
	t.eq(gs.guide_level(g.bc, g.bc.att), "beat", "guide beat lines")
	g.bc.on_key("l", 0.0)
	t.eq(g.sim.tuning.get_i("song.guide"), 0, "L cycles the guide (3 -> 0)")

func _press_round(bc, att: Dictionary, skip := -1, err := 0.0) -> void:
	var r: Dictionary = att.round
	for i in r.ans.size():
		if i != skip:
			bc.on_key(str(int(r.ans[i].lane) + 1), float(r.ans[i].t) + err)

func _song_rules(t) -> void:
	# a miss in the whole song blocks the bond and sends it back to the parts
	var a := _song_start()
	var bc = a.bc
	var s = bc.style()
	bc.att.trust = 60.0
	bc.att["round"] = s._plan(bc, bc.att, 0.5)
	t.eq(str(bc.att.round.kind), "whole", "(setup) the whole song")
	_press_round(bc, bc.att, 3)
	var guard := 0
	while not bc.att.is_empty() and str(bc.att.round.kind) == "whole" and guard < 60 * 12:
		a.sim.step(DT)
		guard += 1
	t.check(not bc.att.is_empty() and bc.last.is_empty(), "a miss in the whole song: no bond, the attempt goes on")
	t.eq(str(bc.att.round.kind), "A", "...it teaches cell A again")
	t.check(float(bc.att.trust) <= 40.0, "...and trust goes back to 40 (%s)" % str(bc.att.trust))
	# a clean whole song bonds
	var b := _song_start()
	var bc2 = b.bc
	bc2.att.trust = 60.0
	bc2.att["round"] = bc2.style()._plan(bc2, bc2.att, 0.5)
	_press_round(bc2, bc2.att, -1, 0.05)                      # 50 ms late: Perfect on quarter notes, Good on the crowded eighths, no miss
	guard = 0
	while not bc2.att.is_empty() and guard < 60 * 12:
		b.sim.step(DT)
		guard += 1
	t.check(bc2.last.get("bonded", false), "a whole song with no miss bonds (Good counts)")
	t.eq(b.sim.blobs[1].team, "friend", "...the blob is a friend now")
	# trust never reaches 100 before the song ends
	var c := _song_start()
	c.bc.att.trust = 60.0
	c.bc.att["round"] = c.bc.style()._plan(c.bc, c.bc.att, 0.5)
	var rw: Dictionary = c.bc.att.round
	for i in 7:
		c.bc.on_key(str(int(rw.ans[i].lane) + 1), float(rw.ans[i].t))
	t.check(float(c.bc.att.trust) < 100.0 and not c.bc.att.is_empty(), "perfect notes inside the whole song do not bond before the last one (trust %.0f)" % float(c.bc.att.trust))
	# bored: 10 rounds with no bond (here 3 rounds: it plays the parts, never the whole song)
	var d := _song_start()
	d.sim.tuning.set_value("song.bored_rounds", 3)
	var guard2 := 0
	while not d.bc.att.is_empty() and guard2 < 60 * 60:
		var r: Dictionary = d.bc.att.round
		for n in r.ans:
			if n.res == "" and float(n.t) >= float(d.bc.att.t) and float(n.t) < float(d.bc.att.t) + DT:
				d.bc.on_key(str(int(n.lane) + 1), float(n.t) + 0.05)
		d.sim.step(DT)
		guard2 += 1
	t.check(d.bc.last.get("gave_up", false) and str(d.bc.last.reason).contains("bored"), "bored: it leaves after the allowed rounds with no bond (%s)" % str(d.bc.last.get("reason", "")))
	t.check(float(d.bc.last.trust) >= 80.0 and int(d.bc.last.misses) == 0, "...no trust lost when it gets bored (%.0f, no miss)" % float(d.bc.last.trust))
	# scare: a sprint close to it
	var e := _song_start()
	_step(e.sim, 150)
	e.sim.player.pos = e.sim.blobs[1].pos + Vector2(0, -6)
	e.sim.player.vel = Vector2(9, 0)
	e.bc.style().update(e.bc, e.bc.att, e.sim.blobs[1], DT)
	t.check(e.bc.last.get("gave_up", false) and str(e.bc.last.get("reason", "")).contains("sprint"), "sprinting near it scares it away")
	t.eq(e.sim.blobs[1].mood, "scared", "...and it is scared")
	# the first two seconds are a grace (a sprint or attack still going when J is pressed)
	var f := _song_start()
	f.sim.player.vel = Vector2(9, 0)
	f.bc.style().update(f.bc, f.bc.att, f.sim.blobs[1], DT)
	t.check(not f.bc.att.is_empty(), "a sprint right at the start (first 2 s) does not scare it")
	# sounds: the call notes sound as they cross the line
	var g := _song_start()
	var sounds: Array = []
	for i in 60 * 5:
		g.sim.step(DT)
		for ev in g.sim.events:
			if ev.type == "sound" and ev.who == "wild":
				sounds.append([snappedf(float(g.bc.att.t), 0.01), ev.lane])
		g.sim.clear_events()
	t.check(sounds.size() >= 6, "the wild blob's call and the count-in knocks made sound events (%d)" % sounds.size())
	t.check(sounds.size() > 0 and absf(float(sounds[0][0]) - 1.2) < 0.03 and sounds[0][1] == 1, "the first note (mi) sounds at 1.2 s, when it reaches the line (%s)" % str(sounds[0] if sounds.size() > 0 else []))

func _song_bots(t) -> void:
	var a := Bots.arena("song")
	var r := Bots.song(a.sim, "perfect")
	t.check(r.bonded, "song: a perfect bot bonds")
	times["song"] = r.seconds
	t.check(absf(r.seconds - 25.8) < 0.3, "song: the perfect bot needs 25.8 s (1.2 lead, A 6.0, B 6.0 + rests, whole 17.4 = last note): got %.1f" % r.seconds)
	t.eq(r.outcome.misses, 0, "...with no miss")
	t.eq(a.sim.fight.state, "bonded", "...the fight state is bonded")
	t.check(a.sim.blobs[1].team == "friend" and a.sim.blobs[1].brain_id == "friend", "...the wild blob is a friend with the friend brain")
	var b := Bots.arena("song")
	var i := Bots.song(b.sim, "idle")
	t.check(not i.bonded and i.outcome.gave_up and i.outcome.misses >= 3, "song: a bot that does nothing does not bond, it gives up after %d misses" % i.outcome.misses)
	var c := Bots.arena("song")
	var w := Bots.song(c.sim, "wrong_lane")
	t.check(not w.bonded and w.outcome.gave_up and float(w.outcome.trust) == 0.0, "song: a bot that plays the wrong lane gets no trust and it gives up")
	# 100 ms late every note: Good only, still bonds (slower: needs one more phrase)
	var d := Bots.arena("song")
	var g := Bots.song(d.sim, "perfect", 0.1, 120.0, true)
	t.check(g.bonded and g.seconds > r.seconds and d.sim.blobs[1].team == "friend", "song: a bot that is Good on every note (about 100 ms late) still bonds, one phrase later (%.1f s)" % g.seconds)
	# 200 ms late: all misses
	var e := Bots.arena("song")
	var m := Bots.song(e.sim, "perfect", 0.2)
	t.check(not m.bonded and m.outcome.gave_up, "song: a bot 200 ms late misses everything and it gives up")

# ---- mirror ---------------------------------------------------------------------------------------------------------------

func _mirror(t) -> void:
	var a := Bots.arena("mirror")
	var seqs: Array = []
	var bc = a.bc
	bc.start()
	var tell_at := -1.0
	var show_start := -1.0
	var guard := 0
	var perfect := Bots.mirror(a.sim, "perfect") if false else {}
	# run the perfect bot by hand to look at the sequence lengths and the tell
	var st := {"last": -9.0}
	var lens := {}
	while not bc.att.is_empty() and guard < 60 * 90:
		var att: Dictionary = bc.att
		lens[att.seq.size()] = true
		if str(att.ph) == "show" and int(att.i) == 0 and str(att.sub) == "tell" and show_start < 0.0 and float(att.ph_t) < 0.02:
			show_start = float(att.t)
		if str(att.ph) == "show" and str(att.sub) == "do" and tell_at < 0.0 and show_start >= 0.0:
			tell_at = float(att.t) - show_start
		if str(att.ph) == "copy" and float(att.ph_t) - float(st.last) > 0.5 and int(att.i) < att.seq.size():
			st.last = att.ph_t
			bc.on_key(Bots.MIRROR_KEY[att.seq[int(att.i)]], bc.now(0.5))
		if str(att.ph) != "copy":
			st.last = -9.0
		a.sim.step(DT)
		guard += 1
	t.check(bc.last.get("bonded", false), "mirror: a perfect bot bonds")
	t.eq(lens.keys(), [1, 2, 3], "mirror: the sequence grows from 1 to 3 moves")
	t.check(tell_at > 0.48 and tell_at < 0.55, "mirror: a gesture has a 0.5 s tell before the move (%.2f s)" % tell_at)
	times["mirror"] = float(bc.last.seconds)
	var b := Bots.arena("mirror")
	var i := Bots.mirror(b.sim, "idle")
	t.check(not i.bonded and i.outcome.gave_up and i.outcome.misses == 3, "mirror: a bot that does nothing does not bond, it gives up after 3 missed windows")
	var c := Bots.arena("mirror")
	var w := Bots.mirror(c.sim, "wrong")
	t.check(not w.bonded and w.outcome.gave_up and float(w.outcome.trust) == 0.0, "mirror: a bot that copies the wrong moves loses trust and it gives up")
	# the gestures are clear: hop lifts, bow squashes, spin turns a full circle, a step goes sideways and back
	var g := Bots.arena("mirror")
	g.bc.start()
	var s = g.bc.style()
	var w2 = g.sim.blobs[1]
	var pl = g.sim.player
	var gs := 0.6
	var max_lift := 0.0
	for k in 61:
		s.apply_gesture(g.bc, w2, "hop", float(k) / 60.0, DT, pl)
		max_lift = maxf(max_lift, w2.lift)
	t.check(max_lift > 0.8, "mirror: a hop lifts the body %.2f m" % max_lift)
	var min_sq := 1.0
	for k in 61:
		s.apply_gesture(g.bc, w2, "bow", float(k) / 60.0, DT, pl)
		min_sq = minf(min_sq, w2.squash)
	t.check(min_sq < 0.6, "mirror: a bow squashes the body to %.2f" % min_sq)
	var y0: float = w2.yaw
	var total := 0.0
	var prev: float = y0
	for k in 36:
		s.apply_gesture(g.bc, w2, "spin", float(k) / 36.0, DT, pl)
		total += absf(wrapf(w2.yaw - prev, -PI, PI))
		prev = w2.yaw
	t.check(absf(total - TAU) < 0.4, "mirror: a spin is one full turn in %.1f s (%.2f rad)" % [gs, total])
	var start: Vector2 = w2.pos
	var far := 0.0
	var dir_left := Vector2.ZERO
	for k in 37:
		s.apply_gesture(g.bc, w2, "left", float(k) / 36.0, 1.0 / 60.0, pl)
		far = maxf(far, w2.pos.distance_to(start))
		if k == 18:
			dir_left = (w2.pos - start).normalized()
	t.check(far > 0.9 and far < 1.5 and w2.pos.distance_to(start) < 0.35, "mirror: a step goes %.2f m sideways and comes back" % far)
	var to_w: Vector2 = (w2.pos - pl.pos).normalized()
	var left := Vector2(to_w.y, -to_w.x)
	t.check(dir_left.dot(left) > 0.9, "mirror: 'left' is the player's left as it faces the blob")

# ---- gift -------------------------------------------------------------------------------------------------------------------

func _gift(t) -> void:
	var a := Bots.arena("gift")
	var bc = a.bc
	var s = bc.style()
	bc.start()
	t.check(absf(s.comfort(bc, {"trust": 0.0}) - 8.0) < 1e-6 and absf(s.comfort(bc, {"trust": 100.0}) - 2.5) < 1e-6 and s.comfort(bc, {"trust": 50.0}) < s.comfort(bc, {"trust": 10.0}), "gift: the comfort distance shrinks from 8 m to 2.5 m as trust grows")
	var w = a.sim.blobs[1]
	var pl = a.sim.player
	var att: Dictionary = bc.att
	# standing still side-on near the comfort distance: trust rises
	att.trust = 10.0
	pl.pos = w.pos + Vector2(7.0, 0)
	pl.yaw = 0.0
	pl.vel = Vector2.ZERO
	var t0: float = att.trust
	for k in 60:
		att.t += DT
		s.update(bc, att, w, DT)
	t.check(float(att.trust) > t0 + 5.0 and att.posture.contains("calm"), "gift: stopped and side-on, trust rises (%.1f -> %.1f)" % [t0, float(att.trust)])
	# waiting alone never goes above the cap
	att.trust = 39.9
	for k in 120:
		att.t += DT
		s.update(bc, att, w, DT)
	t.check(float(att.trust) <= 40.0, "gift: waiting alone stops at 40 (%.1f)" % float(att.trust))
	# walking in fast: trust drops, mood wary
	att.trust = 30.0
	pl.pos = w.pos + Vector2(5.5, 0)
	pl.vel = Vector2(-4.0, 0)                                  # towards it at 4 m/s (walk is 2, run 6)
	pl.yaw = atan2(-1.0, 0.0)
	var before: float = att.trust
	for k in 30:
		pl.vel = Vector2(-4.0, 0)
		att.t += DT
		s.update(bc, att, w, DT)
	t.check(float(att.trust) < before - 3.0 and w.mood == "wary", "gift: walking in fast loses trust and makes it wary (%.1f -> %.1f)" % [before, float(att.trust)])
	# facing it head-on and approaching slowly: trust drops
	att.trust = 30.0
	pl.pos = w.pos + Vector2(5.5, 0)
	pl.vel = Vector2(-1.6, 0)
	before = att.trust
	for k in 30:
		pl.vel = Vector2(-1.6, 0)
		att.t += DT
		s.update(bc, att, w, DT)
	t.check(float(att.trust) < before - 1.0 and str(att.posture) == "head-on", "gift: facing it head-on while approaching loses trust (%.1f -> %.1f)" % [before, float(att.trust)])
	# approaching slowly at an angle (not head-on) loses nothing
	att.trust = 30.0
	pl.pos = w.pos + Vector2(5.5, 0)
	pl.yaw = 1.0                                               # about 57 degrees off the line to it
	pl.vel = Vector2(-1.6, 0)
	before = att.trust
	for k in 30:
		pl.vel = Vector2(-1.6, 0)
		att.t += DT
		s.update(bc, att, w, DT)
	t.check(float(att.trust) >= before - 0.01, "gift: walking in slowly and not head-on loses nothing (%.1f -> %.1f)" % [before, float(att.trust)])
	# a sprint
	att.trust = 50.0
	pl.vel = Vector2(-9.0, 0)
	att.sprint_cd = 0.0
	s.update(bc, att, w, DT)
	t.check(float(att.trust) <= 30.5 and w.mood == "scared", "gift: a sprint inside the zone costs 20 trust and scares it")
	# the food: E picks it up and drops it
	var b := Bots.arena("gift")
	var bc2 = b.bc
	_step(b.sim, 2)
	t.check(bc2.food != null and str(bc2.food.state) == "ground", "gift: one food prop is in the arena")
	b.sim.player.pos = bc2.food.pos + Vector2(0.5, 0)
	t.check(bc2.on_key("e", 0.0) and str(bc2.food.state) == "carried", "gift: E near the food picks it up")
	t.check(bc2.on_key("e", 0.0) and str(bc2.food.state) == "dropped", "gift: E again drops it")
	b.sim.player.pos = bc2.food.pos + Vector2(20, 0)
	t.check(not bc2.on_key("e", 0.0), "gift: E far from any food is not taken (it is a dodge)")
	# a gift raises trust by 35 once you back off; a drop far from it, or with you standing next to it, does nothing
	var c := Bots.arena("gift")
	var bc3 = c.bc
	var w3 = c.sim.blobs[1]
	var s3 = bc3.style()
	_step(c.sim, 2)
	bc3.start()
	bc3.att.trust = 10.0
	bc3.food.state = "dropped"
	bc3.food.pos = w3.pos + Vector2(3, 0)
	c.sim.player.pos = bc3.food.pos + Vector2(2.0, 0)             # only 2 m from the food: too close, it waits
	_step(c.sim, 120)
	t.check(str(bc3.food.state) == "dropped", "gift: it does not take the food while you stand 2 m from it")
	c.sim.player.pos = bc3.food.pos + Vector2(6.0, 0)
	for k in 60 * 8:
		c.sim.step(DT)
		c.sim.clear_events()
		if str(bc3.food.state) == "eaten":
			break
	t.check(str(bc3.food.state) == "eaten" and float(bc3.att.trust) >= 44.0, "gift: back off 4 m and it eats: trust %.0f" % float(bc3.att.trust))
	var d := Bots.arena("gift")
	_step(d.sim, 2)
	d.bc.start()
	d.bc.food.state = "dropped"
	d.bc.food.pos = d.sim.blobs[1].pos + Vector2(10, 0)
	d.sim.player.pos = d.bc.food.pos + Vector2(8, 0)
	_step(d.sim, 60 * 5)
	t.check(str(d.bc.food.state) == "dropped", "gift: a food dropped 10 m from it is not eaten")
	# the bots
	var e := Bots.arena("gift")
	var r := Bots.gift(e.sim, "perfect")
	t.check(r.bonded, "gift: a perfect bot bonds")
	times["gift"] = r.seconds
	t.check(int(r.outcome.misses) == 0 and r.seconds < 70.0, "gift: ...in %.1f s" % r.seconds)
	var f := Bots.arena("gift")
	var i := Bots.gift(f.sim, "idle")
	t.check(not i.bonded and i.outcome.gave_up, "gift: a bot that does nothing does not bond, it gives up (%s)" % str(i.outcome.get("reason", "")))
	var g := Bots.arena("gift")
	var w2 := Bots.gift(g.sim, "sprint")
	t.check(not w2.bonded and w2.outcome.gave_up and float(w2.outcome.trust) < 8.0, "gift: a bot that rushes and sprints at it loses its trust and it gives up (%s)" % str(w2.outcome.get("reason", "")))
	# it walks off after giving up
	var wb = g.sim.blobs[1]
	var d0: float = wb.pos.distance_to(g.sim.player.pos)
	_step(g.sim, 180)
	t.check(wb.pos.distance_to(g.sim.player.pos) > d0 - 0.5 or wb.mood != "calm", "gift: after giving up it moves away or stays wary")

# ---- playfight -----------------------------------------------------------------------------------------------------------

func _playfight(t) -> void:
	var a := Bots.arena("playfight")
	var bc = a.bc
	var s = bc.style()
	bc.start()
	var w = a.sim.blobs[1]
	var att: Dictionary = bc.att
	# a trade: a light hit within 0.7 s of its attack
	att.last_attack = 5.0
	att.t = 5.3
	att.ph = "engage"
	var hit := {"att": a.sim.player.id, "def": w.id, "dmg": 11.0, "move": "bite", "type": "hit"}
	s.on_hit(bc, att, w, hit)
	t.eq(int(att.trust), 10, "playfight: a light hit 0.3 s after its attack is a trade (+10)")
	att.t = 9.0
	var before: float = att.trust
	s.on_hit(bc, att, w, hit)
	t.eq(float(att.trust), before, "playfight: a hit far from its attack does nothing")
	# too hard
	att.t = 12.0
	att.last_attack = 12.0
	att.trust = 50.0
	before = att.trust
	s.on_hit(bc, att, w, {"att": a.sim.player.id, "def": w.id, "dmg": 30.0, "move": "charge", "type": "hit"})
	t.check(float(att.trust) <= before - 14.0 and int(att.hard) == 1, "playfight: a charge (30 damage) is too hard (-15)")
	# too often
	var b := Bots.arena("playfight")
	var bc2 = b.bc
	bc2.start()
	var att2: Dictionary = bc2.att
	att2.trust = 50.0
	att2.ph = "engage"
	att2.last_attack = 100.0
	var s2 = bc2.style()
	var w2 = b.sim.blobs[1]
	for k in 5:
		att2.t = 100.1 + 0.4 * float(k)
		s2.on_hit(bc2, att2, w2, hit)
	t.check(float(att2.trust) < 50.0 + 10.0 * 2.0 - 5.0, "playfight: five hits in 2 s are too often and cost trust (%.0f)" % float(att2.trust))
	# hitting it while it backs off
	var att3: Dictionary = att2
	att3.trust = 50.0
	att3.hits = []
	att3.ph = "back"
	s2.on_hit(bc2, att3, w2, hit)
	t.eq(int(att3.trust), 42, "playfight: hitting it while it backs off costs 8")
	# damage off: health is the same after trades; tiny: a little less
	var c := Bots.arena("playfight")
	var r := Bots.playfight(c.sim, "perfect")
	t.check(r.bonded, "playfight: a perfect bot bonds")
	times["playfight"] = r.seconds
	t.check(c.sim.player.hp >= c.sim.player.hp_max - 0.01 and c.sim.blobs[1].hp >= c.sim.blobs[1].hp_max - 0.01, "playfight: damage x0 (the default): both blobs are at full health after %d trades" % int(r.get("outcome", {}).get("misses", 0)))
	t.check(c.sim.blobs[1].hits_taken > 3, "playfight: ...although the wild blob was hit %d times" % c.sim.blobs[1].hits_taken)
	var d := Bots.arena("playfight")
	d.sim.tuning.set_value("playfight.damage_k", 0.1)
	var r2 := Bots.playfight(d.sim, "perfect")
	var lost: float = d.sim.blobs[1].hp_max - d.sim.blobs[1].hp
	t.check(r2.bonded and lost > 0.5 and lost < 20.0, "playfight: damage x0.1: it lost %.1f health over the whole play (tiny)" % lost)
	var e := Bots.arena("playfight")
	var i := Bots.playfight(e.sim, "idle")
	t.check(not i.bonded and i.outcome.gave_up and not i.outcome.turned_hostile, "playfight: a bot that does nothing does not bond, it walks off (%s)" % str(i.outcome.get("reason", "")))
	var f := Bots.arena("playfight")
	f.sim.set_kit(f.sim.player, "charger")
	var h := Bots.playfight(f.sim, "hard")
	t.check(not h.bonded and h.outcome.turned_hostile and f.sim.blobs[1].brain_id == "brawler" and not f.sim.blobs[1].wild, "playfight: a bot that hits hard loses its trust and the blob turns hostile (%s)" % str(h.outcome.get("reason", "")))
	t.eq(f.sim.fight.state, "on", "...the fight is on")
	# the same with the switch off: it only walks away
	var g := Bots.arena("playfight")
	g.sim.tuning.set_value("playfight.hostile", 0)
	g.sim.set_kit(g.sim.player, "charger")
	var h2 := Bots.playfight(g.sim, "hard")
	t.check(not h2.bonded and h2.outcome.gave_up and not h2.outcome.turned_hostile, "playfight.hostile 0: the same bot only makes it walk away")

# ---- yields -----------------------------------------------------------------------------------------------------------------

func _yield_arena(style := "song", foes := 1) -> Dictionary:
	var a := Bots.arena(style, 5, "biter", foes, "brawler")
	a.sim.blobs[1].hp = a.sim.blobs[1].hp_max * 0.25
	return a

func _yield(t) -> void:
	var a := _yield_arena()
	var foe = a.sim.blobs[1]
	_step(a.sim, 2)
	t.check(foe.yielding and foe.passive and foe.mood == "yield", "yield: a foe at 25 % yields when a bonding style is on")
	t.eq(foe.brain_id, "yield", "...its brain is the yield brain")
	var hp0: float = a.sim.player.hp
	a.sim.player.pos = foe.pos + Vector2(0, -1.0)
	_step(a.sim, 180)
	t.check(a.sim.player.hp >= hp0 and foe.move == "", "...it does not attack any more")
	t.check(a.sim.nearest_enemy(a.sim.player) == foe, "...but you can still finish it")
	var b := _yield_arena()
	b.sim.tuning.set_value("bond.yield_on", 0)
	_step(b.sim, 2)
	t.check(not b.sim.blobs[1].yielding, "yield: never when the switch (bond.yield_on) is 0")
	var c := Bots.arena("song", 5, "biter", 1, "brawler")
	c.sim.blobs[1].hp = c.sim.blobs[1].hp_max * 0.4
	_step(c.sim, 2)
	t.check(not c.sim.blobs[1].yielding, "yield: a foe at 40 % does not")
	var d := Bots.arena("song", 5, "biter", 1, "brawler")
	d.bc.set_style("")
	d.sim.blobs[1].hp = d.sim.blobs[1].hp_max * 0.25
	_step(d.sim, 2)
	t.check(not d.sim.blobs[1].yielding, "yield: never without a bonding style (the old fights are as they were)")
	# the threshold is a tunable
	var e := Bots.arena("song", 5, "biter", 1, "brawler")
	e.sim.tuning.set_value("bond.yield_hp", 0.5)
	e.sim.blobs[1].hp = e.sim.blobs[1].hp_max * 0.45
	_step(e.sim, 2)
	t.check(e.sim.blobs[1].yielding, "yield: the threshold is a tunable (bond.yield_hp 0.5)")
	# a friend does not hit a yielding foe
	var f := _yield_arena("song", 1)
	f.sim.add_friend()
	var fr = f.sim.blobs[f.sim.blobs.size() - 1]
	_step(f.sim, 2)
	t.check(f.sim.nearest_enemy(fr) == null, "yield: a friend leaves a yielding foe alone")
	# a bond started in a yield begins with the head start
	var g := _yield_arena()
	_step(g.sim, 2)
	t.check(g.bc.start(), "yield: J works on a yielding foe")
	t.eq(int(g.bc.att.trust), 30, "...the bond starts at trust 30 (the head start)")
	t.check(g.bc.att.from_yield, "...marked as from a yield")
	# ... which makes the song shorter
	var h := _yield_arena()
	_step(h.sim, 2)
	var r := Bots.song(h.sim, "perfect")
	times["song from a yield"] = r.seconds
	t.check(r.bonded and r.seconds < float(times.get("song", 99.0)) - 5.0, "yield: a song bond from a yield is shorter (%.1f s instead of %.1f s)" % [r.seconds, float(times.get("song", 0.0))])
	# the yield runs out and the fight goes on
	var i := _yield_arena()
	_step(i.sim, 2)
	var foe_i = i.sim.blobs[1]
	_step(i.sim, 60 * 13)
	t.check(not foe_i.yielding and not foe_i.passive and foe_i.brain_id == "brawler", "yield: after bond.yield_s (12 s) with no bond it fights again")
	# stopping a bond in a yield keeps the yield
	var j := _yield_arena()
	_step(j.sim, 2)
	j.bc.start()
	j.bc.stop()
	t.check(j.sim.blobs[1].yielding and j.bc.att.is_empty(), "yield: J again stops the bond, the foe still yields")
	# a failed bond on a yielding foe: it walks away as a wild blob (or fights, by the style switch)
	var k := _yield_arena()
	_step(k.sim, 2)
	var rk := Bots.song(k.sim, "idle")
	t.check(rk.outcome.gave_up and k.sim.blobs[1].wild and k.sim.blobs[1].brain_id == "wild", "yield: a yielding foe whose bond failed walks away as a wild blob")
	var l := _yield_arena()
	l.sim.tuning.set_value("song.hostile", 1)
	_step(l.sim, 2)
	var rl := Bots.song(l.sim, "idle")
	t.check(rl.outcome.turned_hostile and l.sim.blobs[1].brain_id == "brawler", "yield: with song.hostile 1 it fights again")

func _hostile(t) -> void:
	var a := Bots.arena("song")
	a.sim.tuning.set_value("song.hostile", 1)
	var r := Bots.song(a.sim, "idle")
	var w = a.sim.blobs[1]
	t.check(r.outcome.turned_hostile and not w.wild and w.brain_id == "brawler" and w.mood == "angry", "hostile: a failed bond turns the wild blob hostile when the style says so")
	var hp0: float = a.sim.player.hp
	a.sim.player.pos = w.pos + Vector2(0, -1.0)
	_step(a.sim, 240)
	t.check(a.sim.player.hp < hp0 or w.move != "", "...and the fight starts under the current fight style")
	# hitting the wild blob during a song ends the bond as hostile
	var b := Bots.arena("song")
	b.bc.start()
	var w2 = b.sim.blobs[1]
	b.sim.player.pos = w2.pos + Vector2(0, -1.2)
	b.sim.player.yaw = 0.0
	b.sim.start_move(b.sim.player, "bite")
	_step(b.sim, 40)
	t.check(b.bc.last.get("turned_hostile", false) and not w2.wild, "hostile: hitting it during a bond ends the bond and it turns on you")

# ---- the whole loop -------------------------------------------------------------------------------------------------------

func _whole_loop(t) -> void:
	var made := Factory.make("melee", "biter", "ground", 9, "bite_only", "brawler", 2)
	var sim = made.sim
	sim.auto_reset = false
	sim.bonding.set_style("song")
	var bc = sim.bonding
	sim.player.hp = 400.0
	sim.player.hp_max = 400.0
	var foe1 = sim.blobs[1]
	var foe2 = sim.blobs[2]
	foe2.pos = Vector2(8, 4)
	sim.set_brain(foe2, "dummy")
	foe2.hp = 160.0
	foe2.hp_max = 160.0
	# fight foe 1 with the player bot until it yields
	var brain = sim.registry.get_item("foes", "brawler")
	var guard := 0
	while not foe1.yielding and guard < 60 * 40:
		sim.player_ctrl = brain.ctrl(sim, sim.player, DT)
		sim.step(DT)
		sim.clear_events()
		guard += 1
	t.check(foe1.yielding, "loop: the player bot fights foe 1 until it yields (%.1f s, foe hp %.0f)" % [float(guard) * DT, foe1.hp])
	t.check(foe1.hp > 0.0 and sim.fight.state == "on", "loop: ...the fight is still on")
	# stop, wait until the attack in progress is over, start the bond
	sim.player_ctrl = {}
	while (sim.player.move != "" or sim.player.vel.length() > 0.5) and guard < 60 * 60:
		sim.step(DT)
		sim.clear_events()
		guard += 1
	t.check(bc.start(), "loop: J starts a bond with the yielding foe")
	t.eq(int(bc.att.trust), 30, "loop: ...at the head start")
	var r := Bots.run_until_done(sim, func(_n):
		var att: Dictionary = bc.att
		if att.is_empty():
			return
		for n in att.round.ans:
			var tp: float = float(n.t)
			if not n.has("pressed") and n.res == "" and tp >= float(att.t) and tp < float(att.t) + DT:
				n["pressed"] = true
				bc.on_key(str(int(n.lane) + 1), tp), 80.0)
	t.check(r.bonded, "loop: the song bond works on the yielded foe (%.1f s)" % r.seconds)
	t.check(foe1.team == "friend" and foe1.brain_id == "friend" and foe1.hp >= foe1.hp_max * 0.5 - 0.01, "loop: foe 1 is a friend with at least half its health")
	t.eq(sim.fight.state, "on", "loop: foe 2 is still alive, so the fight goes on")
	# the friend and the player kill foe 2
	guard = 0
	var hits_before: int = foe1.hits_given
	while sim.fight.state == "on" and guard < 60 * 60:
		sim.player_ctrl = brain.ctrl(sim, sim.player, DT)
		sim.step(DT)
		sim.clear_events()
		guard += 1
	t.eq(sim.fight.state, "won", "loop: foe 2 is killed and the fight is won (%.1f s)" % (float(guard) * DT))
	t.check(foe1.hits_given > hits_before, "loop: the friend helped (it dealt %d hits)" % (foe1.hits_given - hits_before))
	# the same with no second foe: the fight ends as bonded
	var a := Bots.arena("song")
	Bots.song(a.sim, "perfect")
	t.eq(a.sim.fight.state, "bonded", "loop: bonding the last foe ends the fight as bonded")

# ---- marks and the stats tool -----------------------------------------------------------------------------------------------

func _marks(t) -> void:
	var lab = LabScript.new()
	lab.args = "melee:biter:ground:song"
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = "user://blob_lab_test_bonds"
	DirAccess.remove_absolute(lab.marks.marks_path())
	t.eq(lab.sim.bonding.style_id, "song", "--blob-lab=melee:biter:ground:song starts with the song style")
	t.eq(lab.sim.config.foe_brain, "wild", "...and a wild blob")
	t.eq(lab.why_list(), ["too hard", "too easy", "cannot read what it wants", "too slow", "boring", "controls"], "B while a bond style is on screen gives the six bond reasons")
	_ticks(lab, 3)
	lab.sim.bonding.start()
	_key(lab, KEY_G)
	_key(lab, KEY_B)
	_key(lab, KEY_1)
	_key(lab, KEY_6)
	_key(lab, KEY_ENTER)
	var rows: Array = lab.marks.read_all()
	t.eq(rows.size(), 2, "G and B wrote two marks")
	if rows.size() == 2:
		t.eq(rows[0].bond, "song", "a mark names the bond style")
		t.check(rows[0].has("bond_outcome"), "a mark has bond_outcome")
		t.eq(rows[1].why, ["too hard", "controls"], "B 1 6 = too hard, controls (the bond reasons)")
	lab.sim.bonding.finish("bonded", "test")
	var ctx: Dictionary = lab.combo_ctx()
	t.check(ctx.bond_outcome.bonded == true and ctx.bond_outcome.has("seconds") and ctx.bond_outcome.has("misses") and ctx.bond_outcome.has("gave_up") and ctx.bond_outcome.has("turned_hostile"), "bond_outcome{bonded, seconds, misses, gave_up, turned_hostile}")
	lab.queue_free()
	var fx := Base.repo_path("godot/lab/blobs/tests/fixture")
	var out: Dictionary = {}
	var res: Array = []
	var rc := OS.execute("python3", PackedStringArray([Base.repo_path("tools/lab/blob_marks.py"), "stats", "--marks", fx + "/marks_bonds.jsonl", "--picks", fx + "/picks"]), res, true)
	t.eq(rc, 0, "blob_marks.py stats runs on the bond fixture")
	var s: String = str(res[0]) if not res.is_empty() else ""
	var song_ok := false
	var gift_ok := false
	var play_ok := false
	for line in s.split("\n"):
		var cols := line.split(" ", false)
		if cols.size() >= 8 and cols[0] == "song":
			song_ok = cols[1] == "2" and cols[2] == "1" and cols[4] == "2" and cols[5] == "1" and cols[7] == "28.0"
		if cols.size() >= 8 and cols[0] == "gift":
			gift_ok = cols[1] == "1" and cols[4] == "1" and cols[7] == "50.0"
		if cols.size() >= 8 and cols[0] == "playfight":
			play_ok = cols[2] == "1" and cols[6] == "1" and cols[7] == "-"
	t.check(song_ok, "stats: the song row is 2 good, 1 off, 2 bonded, 1 gave up, mean 28.0 s to bond")
	t.check(gift_ok and play_ok, "stats: gift 1 good, 1 bonded, 50.0 s; playfight 1 off, 1 hostile")
	t.check(s.contains("too hard x1") and s.contains("mean s to bond"), "stats shows the bond reasons and the mean-time column")

# ---- plug-in file -----------------------------------------------------------------------------------------------------------

func _plug_in(t) -> void:
	var path := Base.repo_path("godot/lab/blobs/bonds/zz_test_bond2.gd")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		t.check(false, "cannot write bonds/zz_test_bond2.gd (read-only checkout?)")
		return
	f.store_string("extends \"res://lab/blobs/core/bond_base.gd\"\nfunc title() -> String:\n\treturn \"zz\"\nfunc line() -> String:\n\treturn \"ZZ: stand near it and wait for it, a test file\"\nfunc update(bc, att, w, dt) -> void:\n\tbc.add_trust(att, 50.0 * dt)\n")
	f.close()
	var a := Bots.arena("zz_test_bond2")
	t.check(a.bc.style_ids().has("zz_test_bond2"), "plug-in: one new file is a new bonding style, in the N cycle")
	var r := Bots.run_until_done(a.sim, func(_n): pass, 10.0) if false else {}
	a.bc.start()
	for i in 60 * 5:
		a.sim.step(DT)
		a.sim.clear_events()
	t.check(a.bc.last.get("bonded", false) and a.sim.blobs[1].team == "friend", "plug-in: ...and it bonds with the rule it defines")
	DirAccess.remove_absolute(path)
	if FileAccess.file_exists(path + ".uid"):
		DirAccess.remove_absolute(path + ".uid")
	var b := Factory.make()
	t.check(not b.sim.bonding.style_ids().has("zz_test_bond2"), "plug-in: removing the file removes the style")

# ---- the lab scene: N, J and the keys ---------------------------------------------------------------------------------------

func _lab_scene(t) -> void:
	var lab = LabScript.new()
	lab.args = "melee:biter"
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = "user://blob_lab_test_bonds"
	_ticks(lab, 3)
	t.eq(lab.sim.bonding.style_id, "", "the lab starts with no bonding style")
	_key(lab, KEY_N)
	t.eq(lab.sim.bonding.style_id, "song", "N: the first press turns on the song style")
	t.check(lab.sim.config.foe_brain == "wild" and lab.sim.blobs[1].wild, "...and puts a wild blob in the arena")
	_key(lab, KEY_N)
	t.eq(lab.sim.bonding.style_id, "mirror", "N again: mirror")
	_key(lab, KEY_N, true)
	t.eq(lab.sim.bonding.style_id, "song", "Shift+N goes back")
	_ticks(lab, 5)
	_key(lab, KEY_J)
	t.check(not lab.sim.bonding.att.is_empty(), "J starts a bonding attempt with the nearest wild blob")
	var att: Dictionary = lab.sim.bonding.att
	var judged0: int = 0
	_key(lab, KEY_1)
	t.eq(lab.fire_buf, -1, "while the song runs, key 1 is the low note and does not fire an attack")
	t.eq(lab.sim.player.move, "", "...no attack started")
	var n_before: int = att.round.ans.size()
	# a press at the right time through the key event: step to the first answer note and press 2
	var n0: Dictionary = att.round.ans[0]
	var guard := 0
	while float(att.t) < float(n0.t) - 0.02 and guard < 60 * 12:
		_ticks(lab, 1)
		guard += 1
	_key(lab, KEY_2)
	_ticks(lab, 1)
	t.check(n0.res in ["perfect", "good"], "a key press through the lab's input is judged (%s, error %.0f ms)" % [n0.res, float(n0.err) * 1000.0])
	_key(lab, KEY_J)
	t.check(lab.sim.bonding.att.is_empty() and lab.sim.bonding.last.get("reason", "") == "you stopped", "J again stops it")
	_key(lab, KEY_1)
	t.eq(lab.fire_buf, 0, "with no attempt running, key 1 is the first attack again")
	lab.fire_buf = -1
	# E is a dodge unless there is food (gift)
	_key(lab, KEY_N)
	_key(lab, KEY_N)
	t.eq(lab.sim.bonding.style_id, "gift", "N: gift")
	lab.tuning.set_value("gift.classic", 1)                    # E picks up the food: the earlier rules (the new gift is in test_blob_lab_befriend.gd)
	lab.sim.player.pos = Vector2(-15, -15)
	_ticks(lab, 3)
	_key(lab, KEY_E)
	t.check(lab.edges.get("dodge", 0) == 1, "E far from the food is the dodge as before")
	lab.edges.clear()
	var food = lab.sim.bonding.food
	lab.sim.player.pos = food.pos + Vector2(0.4, 0)
	_key(lab, KEY_E)
	t.check(str(lab.sim.bonding.food.state) == "carried", "E near the food picks it up")
	_key(lab, KEY_N)
	_key(lab, KEY_N)
	_key(lab, KEY_N)
	t.eq(lab.sim.bonding.style_id, "", "N cycles back to off")
	var keys: Array = lab.tune_keys()
	t.check(not keys.is_empty() and not keys[0].begins_with("song."), "the number picker has no bond keys when the style is off")
	_key(lab, KEY_N)
	keys = lab.tune_keys()
	t.check(keys[0].begins_with("song.") and "bond.yield_hp" in keys, "[ ] picks the bond style's numbers first, then bond.*")
	lab.queue_free()
