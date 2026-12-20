extends RefCounted
## Foe brain "percher" (canopy mode, percher kit): stays in the tree, walks the branches to the point nearest you (jumping the gaps between branches), shoots
## when you are on the ground within percher.shoot_m, and DROPS on you (drop_attack) when it is right above you. If it is knocked to the ground it walks to the
## trunk and climbs back. Starting-value numbers: data/tunables/foes_modes.json.
const U := preload("res://lab/blobs/core/brain_util.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
var id := ""

var _pts: Array = []        # per branch: sample points (Vector2) at least 1.6 m from the trunk
var _edges: Dictionary = {} # "i>j" -> {pa, pb}
var _adj: Array = []

func title() -> String:
	return "percher: stays up the tree, shoots, drops on you"

func _build() -> void:
	if not _pts.is_empty():
		return
	for br in Arena.BRANCHES:
		var pts: Array = []
		var len: float = (br.b - br.a).length()
		var n := int(len / 0.5)
		for k in n + 1:
			var p: Vector2 = (br.a as Vector2).lerp(br.b, float(k) / float(maxi(n, 1)))
			if p.distance_to(Arena.TREE_POS) >= 1.7:
				pts.append(p)
		_pts.append(pts)
	_adj.resize(Arena.BRANCHES.size())
	for i in Arena.BRANCHES.size():
		_adj[i] = []
	for i in Arena.BRANCHES.size():
		for j in Arena.BRANCHES.size():
			if i == j:
				continue
			var hi: float = float(Arena.BRANCHES[i].h)
			var hj: float = float(Arena.BRANCHES[j].h)
			if hj - hi > 1.25:
				continue
			var best := 1e9
			var pa := Vector2.ZERO
			var pb := Vector2.ZERO
			for a in _pts[i]:
				for b in _pts[j]:
					var d: float = a.distance_to(b) - float(Arena.BRANCHES[i].w) * 0.5 - float(Arena.BRANCHES[j].w) * 0.5
					if d < best:
						best = d
						pa = a
						pb = b
			if best <= 2.6:
				_adj[i].append(j)
				_edges["%d>%d" % [i, j]] = {"pa": pa, "pb": pb}

## Next branch on the way from `from` to `goal` (breadth first), or -1.
func _next(from: int, goal: int) -> int:
	if from == goal:
		return -1
	var prev := {from: -2}
	var q: Array = [from]
	while not q.is_empty():
		var c: int = q.pop_front()
		for n in _adj[c]:
			if not prev.has(n):
				prev[n] = c
				if n == goal:
					var cur: int = n
					while int(prev[cur]) != from:
						cur = int(prev[cur])
					return cur
				q.append(n)
	return -1

func ctrl(sim, b, _dt: float) -> Dictionary:
	_build()
	var out := {"move": Vector2.ZERO, "gait": 1, "fire": -1, "jump": false, "up": false}
	var tgt = sim.nearest_enemy(b)
	if tgt == null:
		return out
	var t = sim.tuning
	var d: Vector2 = tgt.pos - b.pos
	if b.z <= 0.0 and not bool(b.ms.get("trunk_up", false)):    # on the ground: back to the trunk and up
		var tr: Vector2 = Arena.TREE_POS - b.pos
		out.move = U.steer_around_rocks(b.pos, tr.normalized())
		out.up = tr.length() < Arena.TREE_R + b.r + 1.3
		return out
	if bool(b.ms.get("air", false)) or bool(b.ms.get("trunk_up", false)):
		var tgt_pt: Vector2 = b.brain_mem.get("land_at", tgt.pos)
		out.move = (tgt_pt - b.pos).normalized()
		return out
	var on := int(b.ms.get("on", -1))
	if on < 0:
		return out
	# goal: the branch point nearest the target (horizontally)
	var goal := -1
	var goal_pt := Vector2.ZERO
	var best := 1e9
	for i in _pts.size():
		for p in _pts[i]:
			var dd: float = (p as Vector2).distance_to(tgt.pos)
			if dd < best:
				best = dd
				goal = i
				goal_pt = p
	var gap_h: float = d.length()
	# shoot when it is in range and not about to drop
	var spit: int = b.kit.find("spit")
	var volley: int = b.kit.find("quill_volley")
	var drop: int = b.kit.find("drop_attack")
	var facing_ok: bool = absf(Shapes.angle_diff(b.yaw, Shapes.yaw_of(d))) < 0.2
	out.face = Shapes.yaw_of(d)
	if drop >= 0 and gap_h < t.get_f("percher.drop_m") and sim.can_start(b, "drop_attack") == "" and b.move == "":
		out.fire = drop
		return out
	if gap_h < t.get_f("percher.shoot_m") and b.move == "" and facing_ok and sim.rng.randf() < 0.05:
		var pick: int = volley if (volley >= 0 and gap_h > 3.0 and sim.rng.randf() < 0.4 and sim.can_start(b, "quill_volley") == "") else spit
		if pick >= 0 and sim.can_start(b, b.kit[pick]) == "":
			out.fire = pick
	# move along the route to the goal point; keep a little away from the point when it is right above you (so the drop circle still reaches)
	if on == goal:
		var to_pt: Vector2 = goal_pt - b.pos
		if to_pt.length() > 0.5:
			out.move = to_pt.normalized()
			out.face = null
		return out
	var nxt := _next(on, goal)
	if nxt < 0:
		return out
	var e: Dictionary = _edges["%d>%d" % [on, nxt]]
	var pa: Vector2 = e.pa
	var pb: Vector2 = e.pb
	var to_a: Vector2 = pa - b.pos
	out.face = null
	if to_a.length() > 0.45:
		out.move = to_a.normalized()
	else:
		out.move = (pb - b.pos).normalized()
		out.jump = true
		b.brain_mem["land_at"] = pb
	return out
