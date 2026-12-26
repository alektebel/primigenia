extends RefCounted
## A261: how far the creator's handles take a body, measured from the FIRST body of the line, so ten visits or two evolutions cannot walk past a limit.
## A reshaped body is the first body with ten controls moved (the survey's, docs/briefs/creator-shape-result.md section 4); every gesture of a body handle
## moves some of them, they stop inside the box, and the spine is built again from the first body. So what a hand can make is what the survey measured.
##   read(doc)                 the controls of a body, from its vertebrae (and its feet, for the legs' length); {} when it is not a reshaped first body
##   allowed(controls)         is it inside the box
##   end_drag, back_pull, ...  the gestures: controls -> controls, stopped at the box
##   write(doc, from, to)      the body with those controls; parts keep their spot of the skin and the knees follow the hips
## STARTING VALUES, checked by game/tests/creator_shape_sweep.gd (make -f tools/eval/creator-shape.mk) and creator_limits_test.gd.

## Metres from the first body, or times its thickness. head, tail: the end outwards along the body; mid: vertebrae added in the trunk; arch: the back up;
## fat: the whole body (the mean of its vertebrae); belly, neck: one vertebra on top of that; lift: the legs longer. What is not here does not move.
const BOX := {"head": [-.1, .1], "tail": [-.1, .4], "head_up": [-.05, .1], "tail_up": [-.1, .3], "mid": [0, 1], "arch": [0.0, .12], "fat": [.9, 1.5],
	"belly": [.95, 1.5], "neck": [.95, 1.3], "lift": [0.0, .2]}
const THICK := [.85, 1.6]                  # any vertebra, everything counted
## Controls add up: the weighted sum stays under `max`. The first two are the survey's; the rest come from 399 bodies made with the handles (creator_shape_sweep.gd set=hand,
## seeds 7 to 16), each named by what went wrong past it. Four more were dropped because each fault they stopped is also stopped by one of these.
const RULES := [{"w": {"lift": 1.0, "arch": 1.0, "head_up": .5}, "max": .2}, {"w": {"lift": 1.0, "arch": 1.0, "head": -1.0, "tail": -1.0}, "max": .2},
	{"w": {"lift": 1.0, "head": -1.25, "head_up": .5}, "max": .2},                              # a running U-turn leaves the body behind: long legs under a head pulled in and up
	{"w": {"lift": 1.0, "arch": 1.0, "tail": -1.0}, "max": .2},                                 # ... or over a short tail
	{"w": {"lift": 1.0, "arch": 1.0, "tail": -1.0, "fat": -1.0}, "max": -.75},                  # ... sooner on a thin body
	{"w": {"lift": 1.0, "tail_up": .5}, "max": .3},                                             # the legs cross in it: long legs and a high tail
	{"w": {"arch": 1.0, "head_up": 1.0}, "max": .15},                                           # a bite puts the hind shin into the ground: a back and a head both up
	{"w": {"tail": -1.0, "tail_up": -1.0}, "max": .12},                                         # ... or a short tail that hangs low
	{"w": {"arch": 1.0, "tail": -1.0, "tail_up": .5}, "max": .22},                              # ... the fore shin: a short tail held high, or behind a raised back
	{"w": {"lift": 1.0, "arch": 1.0, "head": -1.0}, "max": .25}]                                # the dig stops moving the body: a head pulled in over long legs and a raised back

## The owner's hand test: CPORE_SHAPE_LIMITS=off lets every handle go to its own end (BOX, THICK) whatever the others do. Read once a run; on without it.
static var combined := asked()
static func asked() -> bool:
	return OS.get_environment("CPORE_SHAPE_LIMITS") != "off"

const PULL_WIDTH := 1.45                   # vertebrae: how far a pull on the back reaches (model.gd PULL_WIDTH)
const STEP := .05                          # m: the most two neighbouring vertebrae differ in how far they were pulled up (the survey's own pull of .12 has .048)
const MIN_R := .03                         # m: the thinnest vertebra of the genome
const EPS := 3e-5                          # m: a body read back is this close to the one written
const FINE := 1e-5                         # controls are rounded to this, moved or read: Vector2 keeps six digits, and a body read and written a hundred times would creep past a limit
const REACH := 1e-5                        # m: an end is where its controls put it
const GAP := .056                          # m: the nearest two vertebrae come; the core refuses a body under .05
const SAME := 1e-4                         # m: a body is a reshaped first body when no vertebra is farther than this from the one built with its controls
## creature.gd NS, NC, NSP (this folder does not know the rig; creator_limits_test checks they are equal)
const RINGS := 72
const CAP := 6
const SPAN := 60

var first: Dictionary
var rig: RefCounted                        # a second model without limits: its bend_end and add_vertebra build the spine
var n0 := 0
var legs: Array = []                       # the first body's legs, in order
var _at: Array = []                        # while the spine is built: where each vertebra lies on the first body
var _growing := 0                          # ... and which end grows: 1 the head, -1 the tail

func _init(body: Dictionary, model: RefCounted) -> void:
	first = body.duplicate(true)
	rig = model
	rig.hips = _hips
	rig.chain_lo = .4                      # an end drag drops a vertebra at half the MEAN spacing: at .5 of the median the closing then pushed the end a few mm off the hand
	rig.max_nodes = 32                     # the genome's own cap: what stops an end here is the box, or the body could not be read back
	n0 = first.nodes.size()
	legs = first.parts.filter(func(p): return rig.parts_db.is_leg(p.type))

# ------------------------------------------------------------------ the box
static func allowed(s: Dictionary) -> bool:
	for v in _over(s):
		if v > EPS:
			return false
	return true

## How far past each limit, in the order of the limits (negative: inside). `s`: the controls, with `thick` (one factor a vertebra) or the survey's belly / neck / rump.
static func _over(s: Dictionary) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var none := {"fat": 1.0, "belly": 1.0, "neck": 1.0, "rump": 1.0}
	for k in BOX:
		var v := float(s.get(k, none.get(k, 0.0)))
		out.append(v - float(BOX[k][1]))
		out.append(float(BOX[k][0]) - v)
	for r in RULES if combined else []:
		var sum := 0.0
		for k in r.w:
			sum += float(r.w[k]) * float(s.get(k, none.get(k, 0.0)))
		out.append(sum - float(r.max))
	var fat := float(s.get("fat", 1.0))
	if s.has("thick"):
		var th: Array = s.thick
		for v in th:
			out.append(float(v) - float(THICK[1]))
			out.append(float(THICK[0]) - float(v))
		out.append(float(th[-2]) - float(BOX.neck[1]) * maxf(fat, 1.0))
	else:
		for k in ["belly", "neck", "rump"]:
			out.append(fat * float(s.get(k, 1.0)) - float(THICK[1]))
			out.append(float(THICK[0]) - fat * float(s.get(k, 1.0)))
		for k in s:                        # a control the box does not name is fixed
			if not BOX.has(k):
				out.append(absf(float(s[k]) - float(none.get(k, 1.0 if k in ["leg_w", "head_r"] else 0.0))))
	return out

## `to` may be as far out as `from` already was (an old body), never farther.
static func _ok(from: PackedFloat64Array, to: Dictionary) -> bool:
	var t := _over(to)
	for i in t.size():
		if t[i] > maxf(from[i], 0.0) + 1e-9:
			return false
	return true

## The farthest of `at.call(0..1)` that is allowed: the handle stops there.
static func _stop(from: Dictionary, at: Callable) -> Dictionary:
	var o := _over(from)
	var whole: Dictionary = at.call(1.0)
	if _ok(o, whole):
		return whole
	var lo := 0.0
	var hi := 1.0
	var best := from
	for i in 30:
		var m := (lo + hi) * .5
		var s: Dictionary = at.call(m)
		if _ok(o, s):
			lo = m
			best = s
		else:
			hi = m
	return best

## The same, and the joints of the spine must let the end get there: past that the body would not be the one its controls say.
func _reach(from: Dictionary, at: Callable) -> Dictionary:
	var to := _stop(from, at)
	var o := _over(from)
	var room := minf(GAP, spine(from).gap)
	var good := func(s: Dictionary) -> bool:
		var b := spine(s)
		return b.miss < REACH and b.gap >= room - 1e-6 and _ok(o, s) and _ok(o, _seen(s, b))
	if to == from or good.call(to):
		return to
	for i in range(15, -1, -1):            # not every stop is an end: a joint may be too tight half way and free again beyond, so from the far side
		var lo := i / 16.0
		if i > 0 and not good.call(at.call(lo)):
			continue
		var hi := lo + 1 / 16.0
		for turn in 8:
			var m := (lo + hi) * .5
			if good.call(at.call(m)): lo = m
			else: hi = m
		return at.call(lo) if lo > 0.0 else from
	return from

## `s` as it will be read from its body `b`: a vertebra that went away with a shorter end takes its own thickness along, and the whole body's mean with it.
func _seen(s: Dictionary, b: Dictionary) -> Dictionary:
	var back := {}
	var thick := {}
	for k in n0:
		if b.at.has(float(k)):
			back[k] = s.back[k]
			thick[k] = s.thick[k]
	return with(with(s, "back", range(n0).map(func(k): return _between(back, k))), "thick", range(n0).map(func(k): return _between(thick, k)))

## `s` with the control `k` at `v`, and what follows from it.
static func with(s: Dictionary, k: String, v) -> Dictionary:
	var o := s.duplicate()
	if v is Array:
		v = v.map(func(x): return snappedf(x, FINE))
	o[k] = snappedf(v, FINE) if v is float else v
	if k == "back":
		o["arch"] = float(v.max())
	elif k == "thick":
		var sum := 0.0
		for i in v.size() - 1:
			sum += float(v[i])
		o["fat"] = sum / (v.size() - 1)
	return o

func rest() -> Dictionary:
	var back := []
	var thick := []
	for i in n0:
		back.append(0.0)
		thick.append(1.0)
	return {"head": 0.0, "head_up": 0.0, "tail": 0.0, "tail_up": 0.0, "mid": 0, "lift": 0.0, "arch": 0.0, "back": back, "fat": 1.0, "thick": thick}

# ------------------------------------------------------------------ the gestures
## An end moved by `d` (z, y) metres since the press.
func end_drag(s: Dictionary, head: bool, d: Vector2) -> Dictionary:
	var ax := _axis(head)
	var out := d.x / (signf(ax.x) * maxf(absf(ax.x), .3))
	var up := d.y - ax.y * out
	var k := "head" if head else "tail"
	var a: float = s[k]
	var r := _reach(s, func(f: float): return with(s, k, a + out * f))
	var b: float = s[k + "_up"]
	return _reach(r, func(f: float): return with(r, k + "_up", b + up * f))

## The back pulled up by `dy` at the coordinate `c` (vertebrae of the first body). It rises around the hand and never at the two ends, which have their own handles.
func back_pull(s: Dictionary, c: float, dy: float) -> Dictionary:
	var old: Array = s.back
	var w := func(k: float) -> float: return exp(-.5 * pow((k - c) / PULL_WIDTH, 2))
	var here := _lerp_at(old, c)
	var i := clampi(int(c), 0, n0 - 2)
	var wc := lerpf(w.call(i), w.call(i + 1), c - i)
	var cap := minf(BOX.arch[1], STEP * minf(c, n0 - 1 - c))
	var a := clampf(dy, minf(-here, 0.0), maxf(cap - here, 0.0)) / wc
	if absf(a) < 1e-9:
		return s
	var pivot := clampi(roundi(c), 1, n0 - 2)
	return _reach(s, func(f: float) -> Dictionary:
		var b := []
		for k in n0:
			b.append(clampf(float(old[k]) + a * f * w.call(k), 0.0, minf(BOX.arch[1], STEP * mini(k, n0 - 1 - k))))
		for k in range(pivot + 1, n0 - 1):
			b[k] = clampf(b[k], b[k - 1] - STEP, b[k - 1] + STEP)
		for k in range(pivot - 1, 0, -1):
			b[k] = clampf(b[k], b[k + 1] - STEP, b[k + 1] + STEP)
		return with(s, "back", b))

## A vertebra `f` times as thick. One the creator added between two of the first body takes both along. The head keeps its size.
func thicken(s: Dictionary, c: float, f: float) -> Dictionary:
	var ks := [roundi(c)] if absf(c - roundf(c)) < .25 else [floori(c), ceili(c)]
	var old: Array = s.thick
	return _reach(s, func(x: float) -> Dictionary:
		var t := old.duplicate()
		for k in ks:
			if k < n0 - 1:
				t[k] = maxf(float(old[k]) * lerpf(1.0, f, x), minf(MIN_R / float(first.nodes[k].r), float(old[k])))
		return with(s, "thick", t))

func trunk(s: Dictionary, count: int) -> Dictionary:
	return _reach(s, func(f: float): return with(s, "mid", count) if f == 1.0 else s)

func leg_length(s: Dictionary, lift: float) -> Dictionary:
	var a: float = s.lift
	return _stop(s, func(f: float): return with(s, "lift", lerpf(a, lift, f)))

# ------------------------------------------------------------------ controls -> body
static func _yz(n: Dictionary) -> Vector2:
	return Vector2(n.z, n.y)

func _axis(head: bool) -> Vector2:
	var N: Array = first.nodes
	return (_yz(N[-1]) - _yz(N[-2])).normalized() if head else (_yz(N[0]) - _yz(N[1])).normalized()

static func _lerp_at(a: Array, u: float) -> float:
	var i := clampi(int(u), 0, a.size() - 2)
	return lerpf(float(a[i]), float(a[i + 1]), u - i)

## The place of the coordinate `c` in the list `at`.
static func _find(at: Array, c: float) -> float:
	for i in at.size() - 1:
		if c <= float(at[i + 1]):
			return i + clampf((c - float(at[i])) / (float(at[i + 1]) - float(at[i])), 0.0, 1.0)
	return at.size() - 1.0

## {nodes, at, miss, gap}: the spine; where each vertebra lies on the first body (its number there; between two for the ones that are new); how far its ends are from where the controls put them; the shortest distance between two vertebrae.
func spine(s: Dictionary) -> Dictionary:
	rig.doc = {"nodes": first.nodes.duplicate(true), "parts": []}
	_at = range(n0).map(func(i): return float(i))
	for i in int(s.mid):
		var j := n0 / 2 - 1
		_at.insert(j + 1, j + .5)
		rig.add_vertebra(j)
	var goals := [_yz(rig.doc.nodes[0]), _yz(rig.doc.nodes[-1])]
	for head in [false, true]:
		var k := "head" if head else "tail"
		if float(s[k]) == 0.0 and float(s[k + "_up"]) == 0.0:
			continue
		var N: Array = rig.doc.nodes
		var i := N.size() - 1 if head else 0
		var goal := _yz(N[i]) + _axis(head) * float(s[k]) + Vector2(0, float(s[k + "_up"]))
		goals[int(head)] = goal
		_growing = 1 if head else -1
		rig.bend_end(i, goal.y, goal.x)
		_regrow()
	var at := _at
	var out: Array = rig.doc.nodes
	var miss := maxf(_yz(out[0]).distance_to(goals[0]), _yz(out[-1]).distance_to(goals[1]))
	for i in out.size():
		out[i]["y"] = float(out[i].y) + float(s.lift) + _lerp_at(s.back, at[i])
		out[i]["r"] = maxf(float(out[i].r) * (_lerp_at(s.thick, minf(at[i], n0 - 2)) if i < out.size() - 1 else 1.0), MIN_R)
	var gap := INF
	for i in out.size() - 1:
		gap = minf(gap, _yz(out[i]).distance_to(_yz(out[i + 1])))
	return {"nodes": out, "at": at, "miss": miss, "gap": gap}

## After an end drag: `_at` for the vertebrae it kept and the ones it made.
func _regrow() -> void:
	if _growing == 0:
		return
	var head := _growing > 0
	_growing = 0
	var kept: int = rig.grown[0]
	var fresh: int = rig.grown[1]
	_at = _at.slice(0, kept) if head else _at.slice(_at.size() - kept)
	var tip := n0 - 1.0 if head else 0.0
	var from: float = _at[-1] if head else _at[0]
	for q in range(1, fresh + 2):
		var c := lerpf(from, tip, float(q) / (fresh + 1))
		if head: _at.append(c)
		else: _at.push_front(c)

## The rig bends the spine less where a leg hangs: at the same two vertebrae of the first body, however many there are now.
func _hips() -> Array:
	_regrow()
	return legs.map(func(p): return _at.find(float(roundi(float(p.t) * (n0 - 1)))))

static func u_of(t: float, n: int) -> float:
	return (t * (RINGS - 1) - CAP) / float(SPAN - 1) * (n - 1)

static func t_of(u: float, n: int) -> float:
	return clampf((u / float(n - 1) * (SPAN - 1) + CAP) / float(RINGS - 1), 0.0, 1.0)

## The body `doc`, whose controls are `from`, with the controls `to`.
func write(doc: Dictionary, from: Dictionary, to: Dictionary) -> void:
	var a := spine(from)
	var b := spine(to)
	for q in [a, b]:
		q["sum"] = _rings(q.nodes)
	doc["nodes"] = b.nodes
	var li := 0
	for p in doc.parts:
		var u := u_of(float(p.t), a.nodes.size())
		if u > 0.0 and u < a.nodes.size() - 1:       # beyond, the two rounded ends are the same rings at any length: a mouth or an eye keeps its t
			var v := _same_spot(u, a, b)
			if absf(v - u) > 1e-5 or a.nodes.size() != b.nodes.size():      # Vector2 has six or seven digits: less than that is no move
				p["t"] = t_of(v, b.nodes.size())
		if rig.parts_db.is_leg(p.type) and li < legs.size():
			_knee(p, legs[li], b, float(to.lift))
			li += 1

## The knee stays at its share of the hip's height; the foot goes down with the ground (the rig puts every sole on it).
func _knee(p: Dictionary, was: Dictionary, b: Dictionary, lift: float) -> void:
	var u := clampf(u_of(float(p.t), b.nodes.size()), 0.0, b.nodes.size() - 1)
	var c := _lerp_at(b.at, u)
	var y0 := _lerp_at(first.nodes.map(func(n): return n.y), c)
	var ca := cos(float(p.ang))
	var hip := maxf(y0 + ca * (.9 if ca < 0 else 1.06) * _lerp_at(first.nodes.map(func(n): return n.r), c), .1)
	var f := maxf((hip + _lerp_at(b.nodes.map(func(n): return n.y), u) - y0) / hip, .1)
	p["k"] = [was.k[0], float(was.k[1]) * f, float(was.k[2]) * f]
	p["f"] = [was.f[0], float(was.f[1]) - lift, was.f[2]]
	p["w"] = was.w

## Metres along the back at each of the rig's rings (creature.gd _sample_spine: its curve, thickness included), so a spot is a spot of the drawn skin.
static func _rings(N: Array) -> PackedFloat64Array:
	var pts := N.map(func(n): return Vector3(n.r, n.y, n.z))
	var out := PackedFloat64Array([0.0])
	var was := _yz(N[0])
	for i in range(1, SPAN):
		var p := CreatureGeo.catmull_point(pts, float(i) / (SPAN - 1), false, "catmullrom", .5)
		var q := Vector2(p.y, p.z)
		out.append(out[-1] + was.distance_to(q))
		was = q
	return out

static func _arc(sum: PackedFloat64Array, u: float, n: int) -> float:
	var f := clampf(u / (n - 1) * (SPAN - 1), 0.0, SPAN - 1.0)
	var i := mini(int(f), SPAN - 2)
	return lerpf(sum[i], sum[i + 1], f - i)

static func _at_arc(sum: PackedFloat64Array, d: float, n: int) -> float:
	for i in SPAN - 1:
		if d <= sum[i + 1]:
			return (i + maxf(d - sum[i], 0.0) / maxf(sum[i + 1] - sum[i], 1e-9)) / (SPAN - 1) * (n - 1)
	return n - 1.0

## Where the spot `u` of the spine `a` is on the spine `b`: as many metres from the nearest vertebra of the first body that both have. The last of the tail goes with its tip, the face with the head.
func _same_spot(u: float, a: Dictionary, b: Dictionary) -> float:
	var na: int = a.nodes.size()
	var nb: int = b.nodes.size()
	if u > na - 2:
		return nb - na + u
	var d := _arc(a.sum, u, na)
	if d < .5 * _yz(first.nodes[0]).distance_to(_yz(first.nodes[1])):
		return _at_arc(b.sum, d, nb)
	var best := INF
	var out := u
	for k in range(1, n0 - 1):
		var i: int = a.at.find(float(k))
		var j: int = b.at.find(float(k))
		if i < 0 or j < 0:
			continue
		var off := d - _arc(a.sum, i, na)
		if absf(off) < best - 1e-9:
			best = absf(off)
			out = _at_arc(b.sum, _arc(b.sum, j, nb) + off, nb)
	return out

# ------------------------------------------------------------------ body -> controls
func read(doc: Dictionary) -> Dictionary:
	var L: Array = doc.parts.filter(func(p): return rig.parts_db.is_leg(p.type))
	if L.size() != legs.size():
		return {}
	var lift := 0.0
	for i in L.size():
		var up := float(legs[i].f[1]) - float(L[i].f[1])
		if i > 0 and absf(up - lift) > SAME:
			return {}
		lift = up
	for mid in range(int(BOX.mid[0]), int(BOX.mid[1]) + 1):
		var s := _fit(doc.nodes, mid, lift)
		if not s.is_empty():
			return s
	return {}

func _fit(N: Array, mid: int, lift: float) -> Dictionary:
	var s := rest()
	s["mid"] = mid
	s["lift"] = lift
	var b := spine(s)
	for turn in 4:                         # the ends give their two controls at once; again, for the last digits
		var off := 0.0
		for head in [false, true]:
			var d := _yz(N[-1 if head else 0]) - _yz(b.nodes[-1 if head else 0])
			off = maxf(off, d.length())
			var ax := _axis(head)
			var k := "head" if head else "tail"
			var out := d.x / (signf(ax.x) * maxf(absf(ax.x), .3))
			s[k] = float(s[k]) + out
			s[k + "_up"] = float(s[k + "_up"]) + d.y - ax.y * out
		if off < 1e-6:
			break
		b = spine(s)
	for k in ["head", "head_up", "tail", "tail_up", "lift"]:
		s[k] = snappedf(s[k], FINE)
		for v in BOX[k]:                   # at its stop, not a hair past it
			if absf(s[k] - v) < EPS:
				s[k] = v
	b = spine(s)
	if b.nodes.size() != N.size():
		return {}
	# the vertebrae of the first body say how far the back was pulled there and how thick it is; one that went away with a shorter end lies between its neighbours
	var back := {0: 0.0, n0 - 1: 0.0}
	var thick := {n0 - 1: 1.0}
	for i in N.size():
		var c: float = b.at[i]
		if c == roundf(c) and i < N.size() - 1:
			back[int(c)] = 0.0 if i == 0 else float(N[i].y) - float(b.nodes[i].y)
			thick[int(c)] = float(N[i].r) / float(b.nodes[i].r)
	for k in n0:
		s.back[k] = snappedf(_between(back, k), FINE)
		s.thick[k] = snappedf(_between(thick, k), FINE)
	s = with(with(s, "back", s.back), "thick", s.thick)
	b = spine(s)
	for i in N.size():
		if _yz(N[i]).distance_to(_yz(b.nodes[i])) > SAME or absf(float(N[i].r) - float(b.nodes[i].r)) > SAME:
			return {}
	return s

static func _between(known: Dictionary, k: int) -> float:
	if known.has(k):
		return float(known[k])
	var a := k
	var b := k
	while not known.has(a): a -= 1
	while not known.has(b): b += 1
	return lerpf(known[a], known[b], float(k - a) / (b - a))
