extends RefCounted
# A257: the giant at the end of the prologue, on the real valley with the real rules (prologue_lab.gd, no scene): the overlook can be walked to and shows the giant, looking
# is safe, walking up to it or biting it costs nothing and never gets past it, the way home is always open, and a save before, beside and after it goes on the same.
const Lab := preload("res://game/tests/prologue_lab.gd")
const Places := preload("res://game/stage/pass_places.gd")
const Cache := preload("res://game/island/terrain_cache.gd")
const Valley := preload("res://game/tests/test_first_loop_valley.gd")
const EYE_M := 5.4                   # the chase camera over the player (valley-terrain)
const LOOK_T := 600                  # a minute at the overlook
const TRY_T := 300

func _at(lab) -> Vector2:
	return Vector2(float(lab.me().x), float(lab.me().z))

func _go(lab, p: Vector2, near: float, budget: int) -> bool:
	for i in budget:
		if _at(lab).distance_to(p) <= near:
			return true
		lab.step({"verb": Lab.V_GO, "x": p.x, "z": p.y} if i % 100 == 0 else {})
	return false

func _to_the_giant(lab) -> void:      # everything before the last task is taken as done
	for i in 5:
		lab.quest.skip()

func run(t) -> void:
	t.eq(Places.giant_post("star"), Vector2.INF, "no giant on another island")
	t.check(Places.seen({"entities": [{}]}, "star"), "and no task that waits for it")
	for seed_n in [1, 7, 42]:
		var lab = Lab.new(seed_n)
		var post := Places.giant_post("greybox")
		var over := Places.overlook("greybox")
		t.check(lab.world.get_setup().get("obstacles", []).size() == 1, "one giant in the setup")
		_view(t, seed_n, over, post)
		_near(t, seed_n, over, post)
		_to_the_giant(lab)
		t.check(not lab.finished(), "one task left seed %d" % seed_n)
		var hp := float(lab.me().hp)
		var before: PackedByteArray = lab.world.snapshot()
		t.check(_go(lab, over, 4.0, 900), "the overlook can be walked to seed %d (at %s)" % [seed_n, _at(lab)])
		t.check(lab.finished() and lab.log_done.filter(func(r): return r.id == "giant").size() == 1, "the giant is seen, once, seed %d" % seed_n)
		print("giant seed=%d nest to overlook %d ticks, %.0f m from the giant" % [seed_n, lab.tick(), over.distance_to(post)])
		lab.steps(LOOK_T)
		t.check(_at(lab).distance_to(over) < 6.0 and float(lab.me().hp) >= hp and not lab.in_fight(), "a minute of looking: nothing happens seed %d" % seed_n)
		var here: PackedByteArray = lab.world.snapshot()
		lab.world.debug({"op": 3, "id": 1})        # Garfio dens near the pass on some seeds: only the giant is measured here (Garfio's turn comes below)
		# up to it and past it: clicks and held keys, aimed at five points across the pass
		var shoves := 0
		var past := -INF
		for k in 10:
			var aim := Vector2(-6.0 + 3.0 * (k % 5), post.y - 40.0)
			if _at(lab).distance_to(post) > 25.0:
				_go(lab, post + (Vector2.ZERO - post).normalized() * 20.0, 4.0, 400)
			for i in TRY_T:
				var d := (aim - _at(lab)).normalized() * 32767.0
				lab.step({"verb": Lab.V_HEADING, "hx": int(d.x), "hz": int(d.y)} if k < 5 else ({"verb": Lab.V_GO, "x": aim.x, "z": aim.y} if i % 20 == 0 else {}))
				shoves += lab.cur.social_events.filter(func(e): return int(e.type) == 38 and int(e.by) == 0).size()
				past = maxf(past, post.y - _at(lab).y)
			if k == 2:                       # saved in front of it: the same future
				var copy := CporeWorld.new()
				copy.set_field(Cache.build(Cache.game_params(seed_n, "greybox"), CporeTerrain.new(), "", false))
				var bytes: PackedByteArray = lab.world.snapshot()
				if copy.restore(bytes) == 0:
					var same := true
					for i in 100:
						same = same and copy.step({"verb": Lab.V_HEADING, "hx": 0, "hz": -32767}) == lab.world.step({"verb": Lab.V_HEADING, "hx": 0, "hz": -32767})
					lab.cur = lab.world.state()
					t.check(same, "saved beside the giant: the same hashes seed %d" % seed_n)
				else:
					t.check(false, "the save beside the giant loads seed %d" % seed_n)
		t.check(shoves > 0 and past < 2.0, "ten tries to get past it seed %d: %d shoves, %.1f m past" % [seed_n, shoves, past])
		t.check(float(lab.me().hp) >= hp and not bool(lab.me().get("dead", false)), "it hurts nobody seed %d" % seed_n)
		for i in 40:                         # bites at a thing that is not there to bite
			lab.step({"verb": Lab.V_ATTACK, "target": 2000, "move": 0})
		t.check(not lab.in_fight() and float(lab.me().hp) >= hp, "a bite at it starts no fight seed %d" % seed_n)
		t.check(_go(lab, over, 6.0, 900), "and the way back is open seed %d (at %s)" % [seed_n, _at(lab)])
		# the pack is not lost at the pass
		for c in lab.cur.pack:
			var e: Dictionary = lab.ent(int(c.id))
			t.check(not bool(e.get("dead", false)) and float(e.z) > post.y - 14.0, "companion %d is on this side seed %d" % [int(c.id), seed_n])
		# saves: before it the task is still open, after it it stays done
		var q: Dictionary = JSON.parse_string(JSON.stringify(lab.quest.to_dict()))
		var log_n: int = lab.log_done.size()
		t.eq(lab.restore_from(here), 0, "the save after it loads")
		lab.quest.from_dict(q)
		lab.steps(5)
		t.check(lab.finished() and lab.log_done.size() == log_n, "loaded after the giant: not seen again seed %d" % seed_n)
		past = -INF                          # with a hunter about: not even a fight carries the player past it
		for k in 5:
			lab.world.debug({"op": 1, "id": 0, "x": -6.0 + 3.0 * k, "z": post.y + 24.0})
			lab.world.debug({"op": 1, "id": 1, "x": -6.0 + 3.0 * k, "z": post.y + 34.0})
			lab.world.debug({"op": 2, "id": 0, "value": 100.0})
			for i in 120:
				lab.step({"verb": Lab.V_HEADING, "hx": 0, "hz": -32767})
				past = maxf(past, post.y - _at(lab).y)
		t.check(past < 2.0, "nor past it with Garfio behind, seed %d (%.1f m)" % [seed_n, past])
		t.eq(lab.restore_from(before), 0, "the save before it loads")
		lab.quest.reset()
		_to_the_giant(lab)
		lab.steps(5)
		t.check(not lab.finished() and _go(lab, over, 4.0, 900) and lab.finished(), "loaded before the giant: it is seen then seed %d" % seed_n)

## Soak 4: whoever stops short of the mark. All round the overlook the task is done exactly where the giant is in sight, and on the way in from the nest that is well before it.
func _near(t, seed_n: int, over: Vector2, post: Vector2) -> void:
	var data = preload("res://game/island/terrain_data.gd").new()
	data.setup(Cache.get_or_build(Cache.game_params(seed_n, "greybox")).entry, false)
	Places.ground = Callable(data, "ground")
	var state := func(p: Vector2) -> Dictionary: return {"active": -1, "entities": [{"x": p.x, "z": p.y}]}
	var blind := 0
	var unseen := 0
	for r in [0.0, 3.0, 6.0, 9.0, 11.0]:
		for k in 16:
			var p: Vector2 = over + Vector2.RIGHT.rotated(TAU * k / 16.0) * r
			var sees: bool = Valley.sees(data, p, 1.5, post, 4.0)
			var done: bool = Places.seen(state.call(p), "greybox")
			blind += int(done and not sees)
			unseen += int(sees and not done)
	t.eq([blind, unseen], [0, 0], "round the overlook: done with no giant in sight, in sight and not done, seed %d" % seed_n)
	for d in [5.1, 6.0, 8.0]:
		t.check(Places.seen(state.call(over - over.normalized() * d), "greybox"), "stopping %.1f m short of the mark is enough seed %d" % [d, seed_n])
	t.check(not Places.seen(state.call(over - over.normalized() * 20.0), "greybox"), "20 m short is not, seed %d" % seed_n)

## The walk from the nest: the rise hides the giant until the player tops it, and from the overlook all of it shows, feet included.
func _view(t, seed_n: int, over: Vector2, post: Vector2) -> void:
	var data = preload("res://game/island/terrain_data.gd").new()
	data.setup(Cache.get_or_build(Cache.game_params(seed_n, "greybox")).entry, false)
	var body := INF
	var head := INF
	for i in range(int(over.length()), 0, -1):       # from the overlook back to the nest, while it is still in sight
		var p := over * (float(i) / over.length())
		if head == INF and not Valley.sees(data, p, EYE_M, post, 8.9):
			head = p.distance_to(post)
		if body == INF and not Valley.sees(data, p, EYE_M, post, 4.0):
			body = p.distance_to(post)
	print("giant seed=%d comes into sight: head %.0f m, body %.0f m; overlook %.1f m" % [seed_n, head, body, over.distance_to(post)])
	t.check(absf(over.distance_to(post) - 40.0) < 1.0, "the overlook is 40 m from the giant (%.1f)" % over.distance_to(post))
	t.check(Valley.sees(data, over, 1.5, post, 0.2), "all of the giant shows from the overlook seed %d" % seed_n)
	t.check(body < 90.0, "the rise hides its body until 90 m or nearer (%.0f) seed %d" % [body, seed_n])
