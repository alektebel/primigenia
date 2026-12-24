extends Node3D
## The eggs of the lineage in the player's nest (owner 2026-12-23: inside the bowl, not beside it): one per life left, each in its own hollow. An egg that goes
## leaves its hollow open. Visual only, the count is C's (state.parts.eggs).
##
## Nobody walks through them: the clutch lies off the middle, where the C world hatches the player, and an egg rolls aside from a body that comes over it and
## back into its hollow afterwards. The C world knows nothing of it, so no path, theft or respawn changes.
const Egg := preload("res://game/island/egg.gd")
const ROUND := 0.19           # m: half the room a lying egg takes on the ground (egg.gd: 0.46 long, 0.33 wide)
const BACK := 5.0             # 1/s: how fast an egg rolls back once the body is gone. STARTING VALUE, judged on the stills

var eggs := []
var present := []             # per hollow: an egg lies in it
var rest := []                # Transform3D per hollow, in the nest's space
var _off := []                # Vector2: how far each has rolled
var _bowl := 1.0              # m: no egg leaves the bowl

func build(spots: Array, bowl: float, count: int) -> void:
	rest = spots
	_bowl = bowl
	for s: Transform3D in spots:
		var e := Egg.make()
		e.transform = s
		add_child(e)
		eggs.append(e)
		present.append(false)
		_off.append(Vector2.ZERO)
	set_count(count)

## `near` (nest space): who took or left the egg; the nearest one goes, or the nearest hollow fills.
func set_count(n: int, near = null) -> void:
	n = clampi(n, 0, eggs.size())
	while present.count(true) != n:
		var lose: bool = present.count(true) > n
		var best := -1
		for i in eggs.size():
			if present[i] == lose and (best < 0 or near != null and _at(i).distance_to(near) < _at(best).distance_to(near)):
				best = i
		if lose and near == null:
			best = present.rfind(true)
		present[best] = not lose
		_off[best] = Vector2.ZERO
		eggs[best].visible = not lose
		eggs[best].transform = rest[best]
	for i in eggs.size():
		eggs[i].visible = present[i]

func _at(i: int) -> Vector2:
	return Vector2(rest[i].origin.x, rest[i].origin.z)

## `bodies`: [[tail Vector2, head Vector2, half width], ...] in the nest's space.
func make_way(bodies: Array, dt: float) -> void:
	for i in eggs.size():
		if not present[i]:
			continue
		var home := _at(i)
		var want := home
		for turn in 3:                   # off the other eggs, inside the bowl, and last out of every body: that one always holds
			for j in i:
				if present[j] and not bodies.is_empty():
					want = _clear(want, _at(j) + _off[j], _at(j) + _off[j], ROUND * 1.9)
			want = want.limit_length(_bowl)
			for b in bodies:
				want = _clear(want, b[0], b[1], float(b[2]) + ROUND)
		var to := want - home
		var k := 1.0 if to.length() > _off[i].length() else 1.0 - exp(-BACK * dt)      # aside at once, back at leisure
		var now: Vector2 = _off[i].lerp(to, k)
		for b in bodies:                 # on its way back something stands there
			if _clear(home + now, b[0], b[1], float(b[2]) + ROUND * 0.9) != home + now:
				now = to
		if now.is_equal_approx(_off[i]):
			continue
		_off[i] = now if now.length() > 0.002 else Vector2.ZERO
		var t: Transform3D = rest[i]
		var way := Vector3(_off[i].x, 0, _off[i].y)
		if way.length() > 0.0:
			t.basis = Basis(Vector3.UP.cross(way).normalized(), way.length() / ROUND * 0.6) * t.basis
		t.origin += way
		eggs[i].transform = t

static func _clear(p: Vector2, a: Vector2, b: Vector2, r: float) -> Vector2:
	var q := Geometry2D.get_closest_point_to_segment(p, a, b)
	var d := p - q
	if d.length() >= r:
		return p
	return q + (d.normalized() if d.length() > 0.001 else (b - a).orthogonal().normalized() if a != b else Vector2.UP) * r
