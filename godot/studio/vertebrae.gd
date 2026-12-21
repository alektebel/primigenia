extends RefCounted
## Editor-only coordinates. A fractional address i+u lives between controls i and i+1.
## ED-2 starting values, in genome units. Never serialized.
const STEPS := 10
## SPINE-V: one fixed spacing between vertebra centres, in genome units, whatever the thickness
## (owner 2026-12-21: scrolling changes body thickness, never the size of a vertebra). Starting value:
## the starter's spine is about 1.4 units long, so .08 gives the starters 12 to 18 vertebrae; the long Merodeador (6.2) gets about 77.
const PITCH := .08
const FILL := .88
const BLEND_LINKS := 6

var points := PackedVector3Array()
var addresses := PackedFloat32Array()
var lengths := PackedFloat32Array()
var curve := PackedVector3Array()

static func pitch(_radius := 0.0) -> float:
	return PITCH

static func position(n: Dictionary) -> Vector3:
	return Vector3(0, n.y, n.z)

## Hermite with harmonic longitudinal slopes. Strictly increasing z controls
## produce a strictly increasing curve, including at unequal segment lengths.
static func tangent(nodes: Array, i: int) -> Vector3:
	if i == 0:
		return position(nodes[1]) - position(nodes[0])
	if i == nodes.size() - 1:
		return position(nodes[i]) - position(nodes[i - 1])
	var a := position(nodes[i]) - position(nodes[i - 1])
	var b := position(nodes[i + 1]) - position(nodes[i])
	return (a * b.z + b * a.z) / (a.z + b.z) if a.z * b.z > 0 else Vector3.ZERO

static func sample(nodes: Array, address: float) -> Vector3:
	var i := mini(int(address), nodes.size() - 2)
	var u := address - i
	return position(nodes[i]).lerp(position(nodes[i + 1]), u * u * (3 - 2 * u)) + u * (1 - u) * (
		(1 - u) * tangent(nodes, i) - u * tangent(nodes, i + 1))

static func path(nodes: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in nodes.size() - 1:
		var a := position(nodes[i])
		var b := position(nodes[i + 1])
		var ta := tangent(nodes, i)
		var tb := tangent(nodes, i + 1)
		for j in STEPS:
			var u := float(j) / STEPS
			result.append(a.lerp(b, u * u * (3 - 2 * u)) + u * (1 - u) * ((1 - u) * ta - u * tb))
	result.append(position(nodes[-1]))
	return result

func rebuild(nodes: Array, tail := false) -> void:
	curve = path(nodes)
	points.clear()
	addresses.clear()
	lengths.clear()
	# Each inextensible link contributes a fixed number of pitches even
	# while bending. Spread that amount over its actual smooth arc length.
	var metric := PackedFloat64Array([0.0])
	for segment in nodes.size() - 1:
		var i := nodes.size() - 2 - segment if tail else segment
		var units := 0.0
		var arc := 0.0
		var start := metric[-1]
		for j in STEPS:
			var u := (j + .5) / STEPS
			var r := lerpf(nodes[i].r, nodes[i + 1].r, 1 - u if tail else u)
			var k := (i + 1) * STEPS - j if tail else i * STEPS + j
			var density := 1.0 / pitch(r)
			units += density
			arc += curve[k].distance_to(curve[k - 1 if tail else k + 1]) * density
			metric.append(arc)
		var chord := curve[i * STEPS].distance_to(curve[(i + 1) * STEPS])
		var scale := chord * units / (STEPS * arc)
		for j in range(1, STEPS + 1):
			metric[segment * STEPS + j] = start + metric[segment * STEPS + j] * scale
	var count := maxi(1, roundi(metric[-1]))
	var k := 1
	for j in count + 1:
		# Only the final few links share the fractional remainder.
		var blend := mini(count, BLEND_LINKS)
		var d := j + (metric[-1] - count) * maxf(0, 1.0 - float(count - j) / blend)
		while k < metric.size() - 1 and metric[k] < d:
			k += 1
		var u := inverse_lerp(metric[k - 1], metric[k], d)
		var f := (curve.size() - k - u if tail else k - 1 + u) / STEPS
		f = clampf(f, 0, nodes.size() - 1)
		addresses.append(f)
		var left := curve.size() - k if tail else k - 1
		points.append(curve[left].lerp(curve[left - 1 if tail else left + 1], u))
	if tail:
		points.reverse()
		addresses.reverse()
	for i in points.size():
		var a := points[i].distance_to(points[i - 1]) if i > 0 else INF
		var b := points[i].distance_to(points[i + 1]) if i + 1 < points.size() else INF
		lengths.append(minf(a, b) * FILL)

## Shared unit spool, local +Z along the column and +Y dorsal. The end
## bevels, narrower middle and low triangular process share one surface.
static func spool() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 10
	var last := PackedVector3Array()
	for profile in [Vector2(-.5, 0), Vector2(-.5, .94), Vector2(-.36, 1), Vector2(0, .74), Vector2(.36, 1), Vector2(.5, .94), Vector2(.5, 0)]:
		var ring := PackedVector3Array()
		for j in SIDES:
			var a := TAU * j / SIDES
			ring.append(Vector3(cos(a) * profile.y, sin(a) * profile.y, profile.x))
		if not last.is_empty():
			for j in SIDES:
				var k := (j + 1) % SIDES
				for p in [last[j], ring[j], last[k], last[k], ring[j], ring[k]]:
					st.add_vertex(p)
		last = ring
	var base := [Vector3(-.32,.56,-.27), Vector3(.32,.56,-.27), Vector3(.32,.56,.27), Vector3(-.32,.56,.27)]
	for j in 4:
		st.add_vertex(base[j])
		st.add_vertex(base[(j + 1) % 4])
		st.add_vertex(Vector3(0, 1.7, -.15))
	st.generate_normals()
	st.index()
	return st.commit()

func closest(address: float) -> int:
	var i := addresses.bsearch(address)
	if i == 0 or i < addresses.size() and addresses[i] - address < address - addresses[i - 1]:
		return i
	return i - 1

func transform_at(i: int, width: float) -> Transform3D:
	var prev := points[maxi(0, i - 1)]
	var next := points[mini(i + 1, points.size() - 1)]
	var t := (next - prev).normalized()
	var up := t.cross(Vector3.RIGHT)
	var taper := lerpf(.58, 1, minf(1, mini(i, points.size() - 1 - i) / 4.0))
	var h := lengths[i]
	var r := h * width * taper
	# Keep both rims and the dorsal tip on this side of each perpendicular
	# bisector. On a tight bend the inner edges would otherwise interpenetrate.
	for neighbor: Vector3 in [prev, next]:
		var d := neighbor - points[i]
		if d.is_zero_approx():
			continue
		var axis := d.normalized()
		var span := absf(t.dot(axis)) * h
		var room := .49 * d.length()
		var slope := absf(up.dot(axis))
		if slope > .0001:
			r = minf(r, (room - .5 * span) / slope)
			r = minf(r, (room - .15 * span) / (1.7 * slope))
	return Transform3D(Basis(Vector3.RIGHT * r, up * r, t * h), points[i])
