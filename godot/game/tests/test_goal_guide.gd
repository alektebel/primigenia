extends RefCounted
# goals-obvious: the goal of each open task from hand-made states (game/stage/goal_guide.gd), its words, which goal is in front, and the scout stopped on its way in.
const Guide := preload("res://game/stage/goal_guide.gd")
const Quest := preload("res://game/stage/quest.gd")
const Strings := preload("res://ui/strings.gd")
const GoalMark := preload("res://ui/goal_mark.gd")

func _state() -> Dictionary:
	var ents := [{"x": 0.0, "z": 0.0}]
	for i in 6:
		ents.append({"x": 60.0 + i, "z": 0.0, "dead": false, "hidden": false, "species": 0 if i < 3 else 2, "bonded": false})
	return {"tick": 100, "active": -1, "entities": ents, "pack": [{"id": 4}, {"id": 5}, {"id": 6}], "social": {"species": [], "dna_total": 20, "first_growth_dna": 60}, "social_events": [], "parts": {"discovered": []},
		"nests": [{"kind": "home", "x": 0.0, "z": 0.0}, {"kind": "grazer", "x": 60.0, "z": 0.0, "leader": 1, "members": [1, 2, 3], "beat": 0, "call_n": 0, "call_i": 0, "call": [0, 0, 0, 0], "scatter_t": 0, "food_x": 42.0, "food_z": 0.0, "food_left": 1, "carried_reed": false},
			{"kind": "raider", "state": "alive", "x": -60.0, "z": 0.0, "raid_kind": 3, "eggs_held": 0, "raiders": 0, "food_left": 0, "food_x": 0.0, "food_z": 0.0}]}

func _quest(done: Array) -> Quest:
	var q := Quest.new("res://game/data/quests/first.json")
	for id in done:
		q.done_at[id] = 1
		q.step += 1
	return q

func _key(st: Dictionary, q: Quest, i := 0) -> String:
	var g := Guide.goals(st, q)
	return String(g[i].key) if g.size() > i else ""

func run(t) -> void:
	for k in Strings.TABLE:
		if String(k).begins_with("goal_") or String(k).begins_with("end_did_"):
			var row: Array = Strings.TABLE[k]
			t.check(row.size() == 2 and String(row[0]) != "" and String(row[1]) != "" and String(row[1]).length() <= 95, "%s in English and Spanish, one short line" % k)
	var q := _quest(["egg_back"])
	var st := _state()
	t.eq(Guide.goals(st, q).size(), 2, "after the egg two goals are open")
	t.eq([_key(st, q), _key(st, q, 1)], ["herd_reed", "mound_go"], "the reed on the way to the herd, and the mound")
	st.nests[1].merge({"food_left": 0, "carried_reed": true}, true)
	t.eq(_key(st, q), "herd_walk", "then the herd")
	st.nests[1].beat = 1
	t.eq(_key(st, q), "herd_give", "the reed to give")
	st.nests[1].merge({"carried_reed": false, "beat": 2, "call_n": 3, "call_i": 1, "call": [2, 0, 3, 0]}, true)
	t.eq(Guide.goals(st, q)[0].args, ["1" + Guide.ARROW + "4"], "the notes still to answer")
	st.nests[1].singer = 2
	t.eq([int(Guide.goals(st, q)[0].id), Guide.mark_key(Guide.goals(st, q)[0])], [2, "goal_at_singer"], "the second friend calls for itself: the goal is there")
	st.nests[1].erase("singer")
	st.nests[1].scatter_t = 50
	t.eq(_key(st, q), "herd_scared", "a scared herd: wait")
	st = _state()
	st.entities[2].bonded = true
	t.eq(_key(st, q), "friend_slot", "a friend waits and the pack is full")
	st.pack.pop_back()
	t.eq(_key(st, q), "friend_join", "a free slot: U")
	st = _state()
	st.entities[2].dead = true
	st.entities[3].dead = true
	t.eq(_key(st, q), "herd_empty", "no grazer left: more are coming")
	# the scout got home, or got away with nothing
	st = _state()
	var q0 := _quest([])
	t.eq(_key(st, q0), "egg_gone", "the scout left with nothing: the mound")
	st.nests[2].eggs_held = 1
	t.eq(_key(st, q0), "egg_mound", "the egg is in the mound")
	# A265.3: the thief got away: the herd first, the mound once there is a friend; the mound at any time for who goes there
	st.nests[2].merge({"raid_kind": 2, "raiders": 1 << 5, "eggs_held": 1}, true)
	t.eq(Guide.goals(st, q0).map(func(x): return x.key), ["egg_scout"], "while it runs with the egg nothing else is asked")
	st.nests[2].merge({"raid_kind": 3, "raiders": 0}, true)
	var lost := Guide.goals(st, q0)
	t.eq(lost.map(func(x): return x.step), ["egg_back", "friend"], "the egg in the mound: both are open")
	t.eq(lost[Guide.focus(lost, "egg_back", Vector2.ZERO)].step, "friend", "the card goes to the herd")
	t.eq(lost[Guide.focus(lost, "friend", Vector2(-50, 0))].step, "egg_back", "at the mound it shows the mound")
	var q0f := _quest(["friend"])
	st.entities[2].bonded = true
	st.pack = [{"id": 2}, {"id": 4}, {"id": 5}]
	lost = Guide.goals(st, q0f)
	t.eq(lost[Guide.focus(lost, "friend", Vector2.ZERO)].key, "egg_mound", "with a friend it goes to the mound")
	# growing
	var q4 := _quest(["egg_back", "friend", "recruit", "nest"])
	st = _state()
	t.eq(_key(st, q4), "grow_dna", "DNA is missing")
	st.social.dna_total = 60
	t.eq(_key(st, q4), "grow_go", "go home")
	st.parts.can_edit = true
	t.eq(_key(st, q4), "grow_edit", "at home: E")
	t.eq(Guide.goals(st, Quest.new("res://game/data/quests/second.json")), [], "the second chain keeps its own hints")
	# which goal is in front
	st = _state()
	var g := Guide.goals(st, q)
	t.eq(Guide.focus(g, "", Vector2.ZERO), 0, "the first task is in front")
	t.eq(Guide.focus(g, "friend", Vector2(-50, 0)), 1, "near the mound the mound is in front")
	t.eq(Guide.focus(g, "nest", Vector2(-25, 0)), 1, "and it stays there round the mound")
	t.eq(Guide.focus(g, "nest", Vector2.ZERO), 0, "A265.3: away from it, the herd first: no friend yet")
	t.eq(Guide.focus(g, "nest", Vector2(50, 0)), 0, "until the herd is near")
	st.nests[2].raid_kind = 1
	st.nests[2].raiders = 0
	t.eq(Guide.focus(Guide.goals(st, q), "friend", Vector2.ZERO), 1, "while the raid runs the herd does not listen: the mound is in front")
	# the scout stopped before it took an egg
	st = _state()
	st.nests[2].raid_kind = 1
	st.nests[2].raiders = 1 << 5
	t.eq(q0.update(st), [], "the scout comes")
	st.entities[6].dead = true
	st.nests[2].raid_kind = 3
	st.nests[2].raiders = 0
	t.eq(q0.update(st), ["egg_back"], "stopped on its way in: the egg is safe and the task is done")
	var q1 := _quest([])
	st = _state()
	st.nests[2].raid_kind = 1
	st.nests[2].raiders = 1 << 5
	q1.update(st)
	st.nests[2].raid_kind = 2
	st.nests[2].eggs_held = 1
	q1.update(st)
	st.entities[6].dead = true
	st.nests[2].merge({"raid_kind": 3, "eggs_held": 0, "food_left": 1, "raiders": 0}, true)      # C clears the mask in the same step
	t.eq(q1.update(st), [], "once it took the egg, the egg must be picked up")
	# the mark on the screen
	var m = GoalMark.new()
	m.size = Vector2(1280, 720)
	m.project = func(w: Vector3) -> Variant: return Vector2(w.x, w.y)
	t.check(not m.place(Vector3(600, 300, 0)).off, "on screen the mark stands on the place")
	var p: Dictionary = m.place(Vector3(9000, 360, 0))
	t.check(p.off and Vector2(p.pos).distance_to(Vector2(1280 * 0.75, 360)) < 2.0 and Vector2(p.dir).x > 0.99, "off screen it is an arrow inside the edge, clear of the corner cards")
	for spot in [Vector2(1100, 260), Vector2(60, 400), Vector2(200, 100), Vector2(640, 690)]:
		t.check(m.place(Vector3(spot.x, spot.y, 0)).off, "a place under a card or a line of text (%s) gets the arrow" % spot)
	t.eq(m.text_of({"label": "X", "dist": 75.2}), "X · 75 m", "name and distance")
	t.eq(m.text_of({"label": "X", "dist": 3.0}), "X", "near: only the name")
	t.eq(m.text_of({"label": "", "dist": 75.2}), "75 m", "without a name (the card says it): only how far")
	t.eq(m.text_of({"label": "", "dist": 3.0}), "", "and near nothing at all")
	m.free()
