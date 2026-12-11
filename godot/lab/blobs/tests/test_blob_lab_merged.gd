extends RefCounted
## Blob lab, the merge of stage 2 (movement modes) and stage 3 (bonding): the two layers run together.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_merged
## Launch string, bonds from fly / dig / swim / canopy / climb, foes in other modes yielding, a friend made by a bond when you change mode,
## the keys in each context, the hint lines, marks with every field, the stats tables.

const Factory := preload("res://lab/blobs/core/factory.gd")
const Bots := preload("res://lab/blobs/tests/bond_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Base := preload("res://lab/blobs/tests/test_blob_lab.gd")
const Modes := preload("res://lab/blobs/tests/test_blob_lab_modes.gd")
const DT := 1.0 / 60.0

func run(t) -> void:
	_launch(t)
	_bond_from_modes(t)
	_blocked(t)
	_foe_modes_yield(t)
	_friend_and_modes(t)
	_keys(t)
	_hints(t)
	_marks(t)

func _key(lab, code: int, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	lab._input(ev)

func _ticks(lab, n: int) -> void:
	for i in n:
		lab._physics_process(DT)
		lab._process(DT)

func _step(sim, n: int) -> void:
	for i in n:
		sim.step(DT)
		sim.clear_events()

func _lab(args: String):
	var lab = LabScript.new()
	lab.args = args
	Engine.get_main_loop().root.add_child(lab)
	lab.marks.dir = "user://blob_lab_test_merged"
	_ticks(lab, 3)
	return lab

## A sim with your blob in `mode`, a bond style, one wild blob 14 m north (the stage 3 arena) and optionally foes in `foe_mode`.
func _arena(mode: String, style := "song", foe_mode := "ground", foes := 0) -> Dictionary:
	var made := Factory.make("melee", "biter", mode, 5, "bite_only", "brawler", foes)
	var sim = made.sim
	sim.auto_reset = false
	sim.config.foe_mode = foe_mode
	var fm = sim.registry.get_item("modes", foe_mode)
	if foe_mode != "ground":
		sim.config.foe_kit = sim.mcall(fm, "kit_id", [], "bite_only")
		sim.config.foe_brain = sim.mcall(fm, "foe_brain", [], "brawler")
	sim.tuning.set_value("gift.classic", 1)                      # these tests play the earlier gift rules (the food prop, E)
	sim.bonding.set_style(style)
	sim.config.n_wild = 1
	sim.reset_fight()
	return {"made": made, "sim": sim, "bc": sim.bonding}

## Your blob on the ground (not on a branch) 6 m from the wild blob.
func _near_wild(sim) -> void:
	var p = sim.player
	p.z = 0.0
	p.ms["on"] = -1
	p.ms["air"] = false
	p.pos = _wild(sim).pos + Vector2(0, -6)

func _wild(sim):
	for b in sim.blobs:
		if b.wild:
			return b
	return null

# ---- the launch string --------------------------------------------------------------------------------------------------------

func _launch(t) -> void:
	var a = _lab("melee:biter:fly:ground:song")
	t.eq(a.sim.mode.id, "fly", "launch style:kit:mode:foe_mode:bond: your mode is fly")
	t.eq(a.sim.bonding.style_id, "song", "...the bond style is song")
	t.check(a.sim.blobs.size() > 1 and a.sim.blobs[1].wild and a.sim.config.foe_brain == "wild", "...foes on the ground are wild blobs")
	a.queue_free()
	var b = _lab("melee:biter:ground:dig:mirror")
	t.eq(str(b.sim.config.foe_mode), "dig", "launch: the 4th part is the foes' mode")
	t.eq(b.sim.bonding.style_id, "mirror", "...the 5th part is the bond style")
	t.eq(int(b.sim.config.n_wild), 1, "...foes in another mode keep their mode and one extra wild blob walks the ground")
	var wb = _wild(b.sim)
	t.check(wb != null and b.sim.mode_of(wb).id == "ground" and b.sim.blobs[1].brain_id == "burrower", "...the wild blob is a ground blob, the foe is a burrower")
	b.queue_free()
	var c = _lab("melee:biter:ground:song")
	t.eq(c.sim.bonding.style_id, "song", "the stage 3 form style:kit:mode:bond still works")
	t.eq(str(c.sim.config.foe_mode), "ground", "...with the foe mode left alone")
	c.queue_free()
	var d = _lab("duel::swim:fly:gift")
	t.check(d.sim.mode.id == "swim" and str(d.sim.config.foe_mode) == "fly" and d.sim.bonding.style_id == "gift", "each part is optional: duel::swim:fly:gift")
	d.queue_free()
	var e = _lab("melee:biter:climb::playfight")
	t.check(e.sim.mode.id == "climb" and e.sim.bonding.style_id == "playfight" and e.sim.blobs[1].wild, "an empty foe mode: melee:biter:climb::playfight")
	e.queue_free()
	var f = _lab("melee:biter")
	t.check(f.sim.bonding.style_id == "" and f.sim.mode.id == "ground", "no 3rd to 5th part: ground, no bond")
	f.queue_free()

# ---- bonding while in another mode --------------------------------------------------------------------------------------------

func _bond_from_modes(t) -> void:
	# fly mode, landed: the song bond works (perfect bot)
	var a := _arena("fly", "song")
	t.eq(a.sim.mode.id, "fly", "bond: you are in fly mode")
	t.check(not a.sim.mcall(a.sim.mode_of(a.sim.player), "aloft", [a.sim.player], true), "...landed (not aloft)")
	var r: Dictionary = Bots.song(a.sim, "perfect")
	t.check(r.bonded, "bond: the song bond works from fly mode on the ground (%.1f s)" % r.seconds)
	t.check(a.sim.blobs.any(func(b): return b.team == "friend" and b.brain_id == "friend"), "...and a friend stands there")
	# the same for the other three styles
	for st in ["mirror", "gift", "playfight"]:
		var b := _arena("fly", st)
		var bot: Dictionary = {}
		match st:
			"mirror": bot = Bots.mirror(b.sim, "perfect")
			"gift": bot = Bots.gift(b.sim, "perfect")
			"playfight": bot = Bots.playfight(b.sim, "perfect")
		t.check(bot.bonded, "bond: %s works from fly mode on the ground (%.1f s)" % [st, bot.seconds])
	# the other modes while standing still on the ground
	for m in ["canopy", "dig", "swim", "climb"]:
		var c := _arena(m, "song")
		_near_wild(c.sim)
		t.check(c.bc.start(), "bond: J starts in %s mode on the ground" % m)
	# a foe in the fly mode and a wild blob together: the wild one can be bonded while the flyer is around
	var d := _arena("ground", "song", "fly", 1)
	t.check(d.sim.blobs[1].brain_id == "flyer" and d.sim.blobs[1].z > 1.0, "a foe in fly mode flies while a wild blob walks")
	d.sim.blobs[1].hp = 1.0e6
	t.check(d.bc.start(), "bond: J works with a flyer in the arena (it picks the wild blob)")

func _blocked(t) -> void:
	# airborne
	var a := _arena("fly", "song")
	var p = a.sim.player
	p.ms["fly"] = true
	p.z = 5.0
	t.check(not a.bc.start(), "bond: it does not start while you are flying")
	t.check(a.bc.note.contains("land first"), "...a one-line reason is on screen: '%s'" % a.bc.note)
	t.check(a.bc.att.is_empty(), "...no attempt runs")
	# dug in
	var b := _arena("dig", "song")
	b.sim.player.under = true
	b.sim.player.ms["dig"] = "under"
	t.check(not b.bc.start() and b.bc.note.contains("hidden"), "bond: it does not start while you are dug in: '%s'" % b.bc.note)
	b.sim.player.under = false
	b.sim.player.ms["dig"] = "in"
	t.check(not b.bc.start() and b.bc.note.contains("digging"), "...nor while digging in: '%s'" % b.bc.note)
	# under water
	var c := _arena("swim", "song")
	c.sim.player.under = true
	t.check(not c.bc.start(), "bond: it does not start under water")
	# on a wall / a branch
	var d := _arena("climb", "song")
	d.sim.player.z = 3.0
	t.check(not d.bc.start() and d.bc.note.contains("land"), "bond: it does not start on a wall: '%s'" % d.bc.note)
	# take off during a bond: it stops with the reason
	var e := _arena("fly", "gift")
	t.check(e.bc.start(), "bond: a gift bond starts while landed")
	e.sim.player.ms["fly"] = true
	e.sim.player.z = 4.0
	_step(e.sim, 2)
	t.check(e.bc.att.is_empty() and str(e.bc.last.get("reason", "")).contains("land"), "bond: taking off during a bond stops it ('%s')" % str(e.bc.last.get("reason", "")))
	# the gift style starts by itself: not while you are flying
	var f := _arena("fly", "gift")
	f.sim.player.pos = _wild(f.sim).pos + Vector2(0, -6)
	f.sim.player.ms["fly"] = true
	f.sim.player.z = 4.0
	_step(f.sim, 120)
	t.check(f.bc.att.is_empty(), "bond: the gift bond does not start by itself while you are in the air")
	# through the key: J says why
	var lab = _lab("melee:biter:fly:ground:song")
	lab.sim.player.ms["fly"] = true
	lab.sim.player.z = 5.0
	_key(lab, KEY_J)
	t.check(lab.sim.bonding.att.is_empty() and lab.sim.bonding.note != "", "J in the air: nothing starts and the screen says '%s'" % lab.sim.bonding.note)
	lab.queue_free()

# ---- foes in other modes yield ------------------------------------------------------------------------------------------------

func _foe_modes_yield(t) -> void:
	for fm in ["fly", "canopy", "dig", "swim", "climb"]:
		var a := _arena("ground", "song", fm, 1)
		var sim = a.sim
		var foe = sim.blobs[1]
		sim.set_mode(sim.blobs[1], fm)
		foe.hp = foe.hp_max * 0.25
		_step(sim, 3)
		t.check(foe.yielding and foe.passive, "yield: a foe in %s mode at 25 %% yields" % fm)
		t.check(foe.z <= 0.01 and not foe.under and sim.mode_of(foe).id == "ground", "...it comes down to the ground (%s, z %.1f)" % [sim.mode_of(foe).id, foe.z])
		sim.player.pos = foe.pos + Vector2(0, -3)
		_step(sim, 10)
		t.check(a.bc.start(foe), "...and J can start a bond with it")
		t.check(float(a.bc.att.trust) >= 29.9, "...with the head start")
	# a dig foe that is underground when it yields surfaces
	var d := _arena("ground", "song", "dig", 1)
	var f = d.sim.blobs[1]
	_step(d.sim, 5)
	f.under = true
	f.ms["dig"] = "under"
	f.hp = f.hp_max * 0.2
	_step(d.sim, 3)
	t.check(f.yielding and not f.under and not d.sim.hidden(f), "yield: an underground foe surfaces when it yields")

# ---- the friend made by a bond and your mode -----------------------------------------------------------------------------------

func _friend_and_modes(t) -> void:
	var a := _arena("ground", "song")
	var sim = a.sim
	sim.config.n_foes = 0
	var r: Dictionary = Bots.song(sim, "perfect")
	t.check(r.bonded, "friend: the bond works")
	var fr = null
	for b in sim.blobs:
		if b.team == "friend":
			fr = b
	t.check(fr != null, "friend: there is a friend")
	if fr == null:
		return
	sim.fight.state = "on"
	for m in ["fly", "canopy", "dig", "swim", "climb", "ground"]:
		sim.set_player_mode(m)
		sim.player.pos = Vector2(0, -7)
		_step(sim, 120)
		t.check(fr.alive and fr.team == "friend" and fr.hp > 0.0, "friend: it is still there after you change to %s" % m)
		t.check(sim.mode_of(fr).id == "ground", "...it stays on the ground (%s)" % sim.mode_of(fr).id)
		t.check(fr.pos.distance_to(sim.player.pos) < 14.0, "...and follows you (%.1f m away)" % fr.pos.distance_to(sim.player.pos))
	# it fights: a foe next to the friend takes hits, whatever mode you are in
	for m in ["fly", "dig"]:
		sim.set_player_mode(m)
		sim.player.pos = Vector2(0, -7)
		sim.config.foe_mode = "ground"
		var foe = sim.spawn("foe", "bite_only", "medium", "dummy", fr.pos + Vector2(0, 1.5), PI)
		foe.mode = sim.registry.get_item("modes", "ground")
		foe.hp = 100000.0
		foe.hp_max = 100000.0
		var h0: int = fr.hits_given
		_step(sim, 240)
		t.check(fr.hits_given > h0, "friend: it fights a foe while you are in %s mode (%d hits)" % [m, fr.hits_given - h0])
		sim.blobs.erase(foe)

# ---- keys by context -------------------------------------------------------------------------------------------------------------

func _keys(t) -> void:
	# duel, ground: Q / E dodge
	var a = _lab("duel:biter:ground")
	_key(a, KEY_Q)
	t.eq(a.edges.get("dodge", 0), -1, "keys: duel + ground: Q is the dodge")
	a.edges.clear()
	a.queue_free()
	# duel, canopy: Q / E are the lean, not the dodge
	var b = _lab("duel:biter:canopy")
	_key(b, KEY_E)
	t.check(not b.edges.has("dodge"), "keys: duel + canopy: E is the lean, not a dodge")
	t.check(b.mode_names("Q") and b.mode_names("E") and b.mode_names("Space") and b.mode_names("X"), "...canopy names Q E Space X")
	b.queue_free()
	# melee: Space dash on the ground; in fly mode Space is the mode's
	var c = _lab("melee:biter:ground")
	_key(c, KEY_SPACE)
	t.check(c.edges.get("dash", false), "keys: melee + ground: Space is the dash")
	c.queue_free()
	var d = _lab("melee:biter:fly")
	_key(d, KEY_SPACE)
	t.check(not d.edges.has("dash") and d.edges.get("jump", false), "keys: melee + fly: Space is take off / climb, not a dash")
	d.queue_free()
	var d2 = _lab("melee:biter:dig")
	_key(d2, KEY_SPACE)
	t.check(d2.edges.get("dash", false), "keys: melee + dig: Space is still the dash (dig names only X)")
	d2.queue_free()
	# mirror: Q / E / 1 / 2 / 3 are the bond's while it runs, also in canopy
	var e = _lab("duel:biter:canopy::mirror")
	var sim = e.sim
	_near_wild(sim)
	sim.bonding.start()
	t.check(not sim.bonding.att.is_empty(), "keys: a mirror bond runs (canopy, duel)")
	e.edges.clear()
	_key(e, KEY_E)
	t.check(not e.edges.has("dodge"), "keys: mirror running: E is the step, not a dodge")
	t.check(sim.bonding.claims_key("e") and sim.bonding.claims_key("q") and sim.bonding.claims_key("3"), "...the bond claims Q E 3")
	_key(e, KEY_3)
	t.eq(e.fire_buf, -1, "keys: mirror running: 3 is the spin, not attack 3")
	sim.bonding.stop()
	t.check(not sim.bonding.claims_key("e"), "keys: after J stops it Q / E are the mode's again")
	e.queue_free()
	# song: 3 and 4 still attack while it runs
	var f = _lab("melee:biter:ground::song")
	f.sim.bonding.start()
	_key(f, KEY_3)
	t.eq(f.fire_buf, 2, "keys: song running: 3 is still attack 3 (the song uses 1 and 2)")
	f.fire_buf = -1
	_key(f, KEY_1)
	t.eq(f.fire_buf, -1, "keys: song running: 1 is the low note")
	f.queue_free()
	# gift: E near the food in canopy picks it up, and does not lean
	var g = _lab("duel:biter:canopy::gift")
	g.tuning.set_value("gift.classic", 1)
	g._physics_process(1.0 / 60.0)
	g._physics_process(1.0 / 60.0)
	g.sim.player.z = 0.0
	g.sim.player.pos = g.sim.bonding.food.pos + Vector2(0.4, 0)
	_key(g, KEY_E)
	t.check(str(g.sim.bonding.food.state) == "carried", "keys: gift + canopy: E near the food picks it up")
	t.check(not g.edges.has("dodge") and g.sim.bonding.claims_key("e"), "...it is not also a dodge, and the held lean is off while the food is carried")
	g.queue_free()
	# N J L are free in every mode; M cycles modes; Shift+I adds a mode foe; O cycles brains
	var h = _lab("melee:biter:fly")
	_key(h, KEY_N)
	t.eq(h.sim.bonding.style_id, "song", "keys: N turns the bond on while you fly")
	t.check(h.sim.blobs.any(func(b): return b.wild), "...with a wild blob")
	_key(h, KEY_M)
	t.eq(h.sim.mode.id, "canopy", "keys: M still cycles your mode with a bond style on")
	_key(h, KEY_M, true)
	t.eq(str(h.sim.config.foe_mode), "fly", "keys: Shift+M sets the foes' mode (with the bond on, one wild blob stays)")
	t.check(h.sim.config.n_wild == 1 and _wild(h.sim) != null, "...the wild blob is still there")
	_key(h, KEY_I, true)
	t.check(h.sim.config.n_wild == 1 and _wild(h.sim) != null, "keys: Shift+I adds a foe in the next mode and the wild blob stays")
	h.queue_free()

# ---- the lines on screen -----------------------------------------------------------------------------------------------------------

func _hints(t) -> void:
	var a = _lab("melee:biter:fly")
	var s := " | ".join(a.hint_lines())
	t.check(not s.contains("Space dash"), "hints: melee + fly: the key line does not promise a Space dash")
	t.check(s.contains("Space is the mode's key"), "...it says Space is the mode's")
	a.queue_free()
	var b = _lab("duel:biter:canopy")
	s = " | ".join(b.hint_lines())
	t.check(not s.contains("Q / E dodge") and s.contains("Q / E lean"), "hints: duel + canopy: Q / E are the lean")
	b.queue_free()
	var c = _lab("duel:biter:ground")
	s = " | ".join(c.hint_lines())
	t.check(s.contains("Q / E dodge"), "hints: duel + ground: Q / E dodge")
	c.queue_free()
	var d = _lab("melee:biter:ground::mirror")
	d.sim.bonding.start()
	s = " | ".join(d.hint_lines())
	t.check(s.contains("1 hop") and s.contains("Q step left"), "hints: a mirror bond running: the key line is the bond's")
	t.check(not s.contains("1-4 attack"), "...and it does not say 1-4 attack")
	d.sim.bonding.stop()
	s = " | ".join(d.hint_lines())
	t.check(s.contains("1-4 attack") and not s.contains("1 hop"), "hints: after J stops it, the fight's lines are back")
	d.queue_free()
	var e = _lab("melee:biter:ground::gift")
	e.tuning.set_value("gift.classic", 1)
	e._physics_process(1.0 / 60.0)
	e._physics_process(1.0 / 60.0)
	e.sim.player.pos = e.sim.bonding.food.pos + Vector2(0.4, 0)
	s = " | ".join(e.hint_lines())
	t.check(s.contains("E: pick up"), "hints: gift, food at hand: E is named")
	e.queue_free()
	# the help page text exists and the hud has a size fallback
	var hud = load("res://lab/blobs/view/hud.gd").new()
	t.check(hud != null, "the HUD script loads")
	hud.free()

# ---- marks ------------------------------------------------------------------------------------------------------------------------

func _marks(t) -> void:
	var lab = _lab("duel:charger:fly:dig:song")
	DirAccess.remove_absolute(lab.marks.marks_path())
	_ticks(lab, 3)
	_key(lab, KEY_G)
	var rows: Array = lab.marks.read_all()
	t.eq(rows.size(), 1, "marks: G wrote a mark")
	if rows.size() == 1:
		var m: Dictionary = rows[0]
		t.check(m.style == "duel" and m.kit == "charger" and m.mode == "fly" and m.foe_mode == "dig" and m.bond == "song", "marks: style, kit, mode, foe_mode and bond are in one mark (%s %s %s %s %s)" % [m.get("style"), m.get("kit"), m.get("mode"), m.get("foe_mode"), m.get("bond")])
		t.check(m.has("bond_outcome") and m.has("outcome"), "...with the bond outcome and the fight outcome")
	lab.queue_free()
	# stats on a fixture with every field
	var path := "user://blob_lab_test_merged/marks_all.jsonl"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line('{"verdict":"good","style":"melee","kit":"biter","mode":"fly","foe_mode":"ground","bond":"song","why":[],"bond_outcome":{"bonded":true,"seconds":20.0,"misses":0,"gave_up":false,"turned_hostile":false}}')
	f.store_line('{"verdict":"off","style":"duel","kit":"charger","mode":"dig","foe_mode":"fly","bond":"gift","why":["too slow"],"bond_outcome":{"bonded":false,"seconds":9.0,"misses":0,"gave_up":true,"turned_hostile":false}}')
	f.store_line('{"verdict":"good","style":"melee","kit":"biter","mode":"canopy","foe_mode":"dig","why":[]}')
	f.close()
	var res: Array = []
	var rc := OS.execute("python3", PackedStringArray([Base.repo_path("tools/lab/blob_marks.py"), "stats", "--marks", ProjectSettings.globalize_path(path), "--picks", ProjectSettings.globalize_path("user://blob_lab_test_merged/none")]), res, true)
	var s: String = str(res[0]) if not res.is_empty() else ""
	t.eq(rc, 0, "stats runs on a merged fixture")
	t.check(s.contains("why (off)") and s.contains("foe mode") and s.contains("mean s to bond") and s.contains("bonded") and s.contains("saved picks"), "stats prints the style x kit table, the mode x foe mode table, the bond table and the bond x mode table")
	var tables := 0
	for line in s.split("\n"):
		if line.begins_with("style ") or line.begins_with("mode ") or line.begins_with("bond "):
			tables += 1
	t.eq(tables, 4, "stats: four table headers (style x kit, mode x foe mode x style, bond, bond x mode)")
	t.check(s.contains("canopy   dig") and s.contains("song       fly"), "stats: rows from marks with and without a bond are both counted")
