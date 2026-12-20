extends RefCounted
## Plain geometry of the attack shapes, on the ground plane (x, z as Vector2). Used by the sim to hit and by the view to draw, so what you see is
## what hits. The game's numbers: reach is centre to the target's surface; arc is the full cone width (rad); CB_LATERAL_SLACK is added to every cone.

static func dir_of(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))

static func yaw_of(v: Vector2) -> float:
	return atan2(v.x, v.y)

static func angle_diff(a: float, b: float) -> float:
	return wrapf(b - a, -PI, PI)

## Is a body (centre p, radius pr) inside the cone / circle from `o` facing `yaw`? `back` aims the cone behind the blob.
static func in_cone(o: Vector2, yaw: float, reach: float, arc: float, p: Vector2, pr: float, slack: float, back: bool = false) -> bool:
	var d := p - o
	var dist := d.length()
	if dist - pr > reach:
		return false
	if arc >= TAU - 0.01:
		return true
	if dist < 0.001:
		return true
	var aim := yaw + (PI if back else 0.0)
	var da := absf(angle_diff(aim, atan2(d.x, d.y)))
	var half := arc * 0.5 + atan2(slack, maxf(dist, 0.3)) + asin(clampf(pr / dist, 0.0, 1.0))
	return da <= half

## The ground outline of a shape as a polyline (closed). kind: cone | back_cone | circle | dash | line
static func outline(kind: String, o: Vector2, yaw: float, reach: float, arc: float, body_r: float, grow: float = 1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	reach *= grow
	match kind:
		"circle":
			var rr := reach + body_r
			for i in 40:
				var a := TAU * float(i) / 40.0
				pts.append(o + Vector2(sin(a), cos(a)) * rr)
		"cone", "back_cone":
			var aim := yaw + (PI if kind == "back_cone" else 0.0)
			var n := 14
			pts.append(o)
			var half := arc * 0.5
			for i in n + 1:
				var a := aim - half + arc * float(i) / float(n)
				pts.append(o + Vector2(sin(a), cos(a)) * (reach + body_r))
		"dash", "line":
			var f := dir_of(yaw)
			var l := Vector2(f.y, -f.x) * body_r
			pts.append(o + l)
			pts.append(o + l + f * (reach + body_r))
			pts.append(o - l + f * (reach + body_r))
			pts.append(o - l)
	return pts

## Distance from a point to a segment a-b.
static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-9:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
