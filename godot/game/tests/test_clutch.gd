extends RefCounted
# Pass 4: the eggs lie in the bowl (owner 2026-12-23). One per life; the one that goes is the nearest to who takes it and leaves its hollow open; nobody stands in an egg.
const Props := preload("res://game/island/island_props.gd")
const NestArt := preload("res://game/island/nest_art.gd")
const Clutch := preload("res://game/island/clutch.gd")
const HALF_W := 0.165        # m: half the width of an egg (egg.gd HEIGHT x WIDTH)

class Flat extends RefCounted:
	func visual_ground(_x: float, _z: float) -> float:
		return 0.0

static func _flat(e: Node3D) -> Vector2:
	return Vector2(e.position.x, e.position.z)

func run(t) -> void:
	t.eq(NestArt.HOME, "puesta", "the eggs lie in the bowl, not beside it")
	for r_cm in [42.0, 51.2, 120.0, 300.0]:
		var k: float = Props.nest_scale_for(r_cm)
		var props := Props.new()
		props.nest_scale = k
		props.build_nest(Flat.new(), Vector2(10, 20), 1)
		var c = props.clutch
		t.eq(c.eggs.map(func(e): return e.visible), [true, true, true], "three lives, three eggs (%d cm)" % r_cm)
		var inside := true
		var apart := true
		for i in 3:
			var p := _flat(c.eggs[i])
			inside = inside and Vector2(p.x, p.y / NestArt.OVAL).length() < NestArt.CREST * k
			for j in i:
				apart = apart and p.distance_to(_flat(c.eggs[j])) > HALF_W * 2.0
		t.check(inside, "every egg is inside the crest of the bowl (%d cm)" % r_cm)
		t.check(apart, "and none in another")
		# the scout stands 3 m north-east (stage_nest.c takes the egg there): the nearest egg goes, that hollow stays open, and it comes back to it
		props.set_eggs(2, Vector2(10, 20) + Vector2(1.65, -2.5))
		var gone: int = c.present.find(false)
		var best := 0
		for i in 3:
			if c._at(i).distance_to(Vector2(1.65, -2.5)) < c._at(best).distance_to(Vector2(1.65, -2.5)):
				best = i
		t.eq([gone, c.eggs[gone].visible, c.present.count(true)], [best, false, 2], "the egg nearest to the scout goes at once and leaves its hollow")
		props.set_eggs(3)
		t.eq(c.present, [true, true, true], "won back, it lies in its hollow again")
		# a body as big as a hatchling that hatches in the middle, whichever way it looks, and one that walks right over them
		if r_cm < 100.0:
			var overlap := 0
			for a in 16:
				var f := Vector2.from_angle(TAU * a / 16.0)
				for step in 9:
					var at: Vector2 = Vector2(10, 20) + (Vector2.ZERO if step == 0 else c._at(1) + f * (step - 4) * 0.3)
					props.make_way([{"x": at.x, "z": at.y, "fx": f.x, "fz": f.y, "radius_cm": r_cm}], 0.016)
					var tail: Vector2 = at - Vector2(10, 20) - f * r_cm * 0.0085
					var head: Vector2 = at - Vector2(10, 20) + f * r_cm * 0.0085
					for e in c.eggs:
						var q := Geometry2D.get_closest_point_to_segment(_flat(e), tail, head)
						if q.distance_to(_flat(e)) < HALF_W:
							overlap += 1
			t.eq(overlap, 0, "no body stands in an egg, hatching or walking over them (%d cm)" % r_cm)
			for i in 200:
				props.make_way([], 0.033)
			t.check(c.eggs.map(_flat).hash() == range(3).map(c._at).hash(), "and they roll back into their hollows")
		props.set_eggs(1)
		t.eq(c.present.count(true), 1, "one life left, one egg")
		props.free()
