extends "res://game/tests/goals_test.gd"
# Soak 4: no place in the valley may hold the player, and nobody walks out of it. The real island and its real C world, no frames in between. The body EXPLORES: from the
# nest it is walked by held headings (what W A S D sends), walking, sprinting and jumping, from every new 3 m cell it reaches, until there is nothing new. That gives the
# map of every place a player can get to and the steps between them. A place is a TRAP when no chain of steps leads from it back to the nest; each suspect
# is then walked by hand. Fine starts along all the water are added, with a click on home (GO) from each.
#   ... --script res://game/tests/trap_sweep.gd -- seed=1 [box=x0,z0,x1,z1] [cell=3] [map=<png>]
const V_HEADING := 3
const V_GO := 2
const WALK := 12                     # ticks of one step: 6 to 10 m, so it runs into what is there
const EXIT_Z := -190.0               # the giant stands at z -174; the crags end the valley everywhere else
const NEST_M := 6.0
const FLOOR_M := 150.0               # the valley floor; beyond it are the crags' feet, too steep for the route planner (the keys walk there)
var cell_m := 3.0
var box := Rect2(-400, -400, 800, 800)
var map_path := ""
var w = null
var steps := 0
var nodes: Array[Vector2] = []
var index := {}                      # cell -> node
var back: Array = []                 # node -> nodes that lead to it
var queue: Array[int] = []

func _p() -> Vector2:
	var s: Dictionary = w.state()
	return Vector2(float(s.entities[0].x), float(s.entities[0].z))

func _head(dir: Vector2, n: int, sprint := 0) -> void:
	var o := {"verb": V_HEADING, "hx": int(round(dir.x * 32767.0)), "hz": int(round(dir.y * 32767.0)), "sprint": sprint}
	for i in n:
		w.step(o)
	steps += n

func _put(p: Vector2) -> bool:
	w.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
	for r: float in [0.0, 0.1, 0.3, 0.6]:             # a body may stand touching a trunk, where the debug teleport refuses: put it down a hand away
		for k in (1 if r == 0.0 else 8):
			var q: Vector2 = p + Vector2.RIGHT.rotated(TAU * k / 8.0) * r
			if w.debug({"op": 1, "id": 0, "x": q.x, "z": q.y}) == 0:
				return true
	return false

func _node(p: Vector2) -> int:
	var c := Vector2i((p / cell_m).round())
	if index.has(c):
		return index[c]
	index[c] = nodes.size()
	nodes.append(p)
	back.append([])
	queue.append(nodes.size() - 1)
	return nodes.size() - 1

func _explore() -> void:
	while not queue.is_empty():
		var a: int = queue.pop_front()
		var p := nodes[a]
		for k in 16:
			if not _put(p):
				break                            # it stands against a trunk or in deep water: the steps that led here still count
			var dir := Vector2.RIGHT.rotated(TAU * k / 8.0 + (PI / 8.0 if k >= 8 else 0.0))
			if k >= 8:
				_head(dir, 4, 1)
				w.jump()
			_head(dir, WALK, int(k >= 8))
			var q := _p()
			if not box.has_point(q):
				continue
			var b := _node(q)
			if b != a and not back[b].has(a):
				back[b].append(a)

## The nodes from which some chain of steps reaches the nest.
func _home_set() -> Dictionary:
	var ok := {}
	var todo: Array[int] = []
	for i in nodes.size():
		if nodes[i].length() < NEST_M:
			ok[i] = true
			todo.append(i)
	while not todo.is_empty():
		for a in back[todo.pop_back()]:
			if not ok.has(a):
				ok[a] = true
				todo.append(a)
	return ok

func _walked_near(q: Vector2, walked: int) -> bool:
	var c := Vector2i((q / cell_m).round())
	for dx in [0, -1, 1]:
		for dz in [0, -1, 1]:
			var i: int = index.get(c + Vector2i(dx, dz), -1)
			if i >= 0 and i < walked:
				return true
	return false

## The map is made of 3 m cells, so "no way back" is only a suspicion: walk it. Held keys in changing directions, a jump now and then, without putting the body down again,
## until it stands on a place with a way back (within 1 m of where the map tried it). Returns the ticks it took, or -1.
func _walks_out(p: Vector2, ok: Dictionary) -> int:
	_put(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n + int(p.x * 100.0) * 7919 + int(p.y * 100.0)
	for k in 200:
		var home := (-_p()).normalized() if k % 2 == 0 else Vector2.RIGHT
		_head(home.rotated(rng.randf_range(-1.2, 1.2) if k % 2 == 0 else rng.randf() * TAU), 12, k % 3)
		if k % 3 == 1:
			w.jump()
		var q := _p()
		var i: int = index.get(Vector2i((q / cell_m).round()), -1)
		if i >= 0 and ok.has(i) and nodes[i].distance_to(q) < 1.0:
			return k * 12
	return -1

func _click_home(p: Vector2) -> float:
	_put(p)
	w.step({"verb": V_GO, "x": 0.0, "z": 5.0})
	for i in 60:
		w.step({"verb": 0})
	steps += 61
	return _p().distance_to(p)

func _play() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"cell": cell_m = float(v)
			"map": map_path = v
			"box":
				var c := v.split_floats(",")
				box = Rect2(c[0], c[1], c[2] - c[0], c[3] - c[1])
	game.stage.paused = true
	w = game.stage.world
	w.debug({"op": 6, "a": 1 | 2 | 4})          # god, AI off, never tired: only the ground is under test
	var t0 := Time.get_ticks_msec()
	_node(_p())
	_explore()
	var walked := nodes.size()
	var wet := {}                                # every 1.5 m along all the water: put down there, then walked at it from 8 sides
	for i in walked:
		for dx in range(-4, 5):
			for dz in range(-4, 5):
				var p: Vector2 = (nodes[i] / 1.5).round() * 1.5 + Vector2(dx, dz) * 1.5
				if game.data.is_pond_at(p.x, p.y):
					for k in 8:
						wet[p + Vector2.RIGHT.rotated(TAU * k / 8.0) * 3.0] = p
	var held := {}
	for p in wet:
		if not _put(p):
			continue
		_head((wet[p] - p).normalized(), 25)
		var q := _p()
		if not _walked_near(q, walked):
			continue                             # a puddle up on the crags: nobody gets there
		var c := Vector2i((q / 0.5).round())
		if not held.has(c):
			held[c] = q
			_node(q)
	_explore()
	var ok := _home_set()
	var lost: Array[Vector2] = []
	for i in nodes.size():
		if not ok.has(i):
			lost.append(nodes[i])
	var traps := 0
	var slowest := 0
	for p in lost:
		var t := _walks_out(p, ok)
		slowest = maxi(slowest, t)
		if t < 0:
			traps += 1
			print("  TRAP at %s ground %.1f" % [p, game.data.ground(p.x, p.y)])
	var clicks := 0
	var high_clicks := 0
	for c in held:
		var t := _walks_out(held[c], ok)
		slowest = maxi(slowest, t)
		if t < 0:
			traps += 1
			print("  TRAP by water at %s ground %.1f" % [held[c], game.data.ground(held[c].x, held[c].y)])
		if _click_home(held[c]) < 3.0:
			if Vector2(held[c]).length() < FLOOR_M:
				clicks += 1
				print("  CLICK refused by water at %s" % held[c])
			else:
				high_clicks += 1
	var dead_clicks := 0
	for i in nodes.size():
		if nodes[i].length() > 12.0 and _click_home(nodes[i]) < 1.0:
			dead_clicks += 1
			if dead_clicks <= 25:
				print("  CLICK on home refused at %s ground %.1f" % [nodes[i], game.data.ground(nodes[i].x, nodes[i].y)])
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p in nodes:
		lo = lo.min(p)
		hi = hi.max(p)
	print("SWEEP seed=%d places=%d by_water=%d suspects=%d suspects_walk_out_in=%d traps=%d water_clicks=%d (%d on the crags) dead_clicks=%d x %.0f..%.0f z %.0f..%.0f ticks=%d %d s" % [seed_n, nodes.size(), held.size(), lost.size(), slowest, traps, clicks, high_clicks, dead_clicks, lo.x, hi.x, lo.y, hi.y, steps, (Time.get_ticks_msec() - t0) / 1000])
	if map_path != "":
		var im := Image.create(400, 400, false, Image.FORMAT_RGB8)
		for y in 400:
			for x in 400:
				var p := Vector2(x - 200, y - 200) * 2.0
				var h := clampf((game.data.ground(p.x, p.y) - 20.0) / 160.0, 0.0, 1.0)
				im.set_pixel(x, y, Color(0.2, 0.4, 0.9) if game.data.is_pond_at(p.x, p.y) else Color(h, h, h))
		for i in nodes.size():
			var q := Vector2i((nodes[i] / 2.0).round()) + Vector2i(200, 200)
			if q.x >= 0 and q.y >= 0 and q.x < 400 and q.y < 400:
				im.set_pixelv(q, Color(0.2, 0.9, 0.3) if ok.has(i) else Color(1, 0.1, 0.1))
		im.resize(1200, 1200, Image.INTERPOLATE_NEAREST)
		im.save_png(map_path)
	check(walked > 500, "the valley was explored (%d places)" % walked)
	check(traps == 0, "no place holds the player against the keys (%d)" % traps)
	check(lo.y > EXIT_Z, "nobody walks or jumps out of the valley past the giant (furthest north %.0f)" % lo.y)
	check(clicks == 0, "a click walks out of the water's edge (%d refused)" % clicks)

func _report() -> void:
	pass
