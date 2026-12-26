extends "res://game/island/flora_mesh.gd"
## Every nest of the valley as one mesh with one material (nest.gdshader): the player's, the grazers', the raiders' mound, Zanco's stamping ground, Garfio's lair.
## Visual only: places, radii and HP belong to the C core. Design and the options that were compared: docs/briefs/nests.md.
##
## The owner can switch a design here (one word each):
const HOME := "puesta"       # "puesta" the eggs in the bowl itself (owner 2026-12-23) | "cunas" woven bowl with one cradle per egg beside it | "hoyo" a bare scrape with a ring of straw
const HERD := "cama"         # "cama" trampled reed bed, open to the front | "corona" woven crown without reeds | "huecos" four pressed beds
const MOUND := "muralla"     # "muralla" ring wall with a gate and a pit | "torres" three earth towers | "maleza" a stack of poles and spines
const EXTRA_HOMES := true    # Zanco's stamping ground and Garfio's lair (nothing was drawn there before)
const NEST_SHADER := preload("res://game/shaders/nest.gdshader")
const GROUND_SHADER := preload("res://game/shaders/nest_ground.gdshader")
const ATLAS := preload("res://game/textures/photo/rock_albedo.jpg")
const Egg := preload("res://game/island/egg.gd")
const BONE := -6
const EARTH := -5
const SCRAPE := -4
const DOWN := -3
const EGG_MAX := 3            # C starts a lineage with 3 eggs and never gives more (stage_parts.c)

class Flat extends RefCounted:
	func visual_ground(_x: float, _z: float) -> float:
		return 0.0

var d = Flat.new()
var at := Vector2.ZERO
var base := 0.0
var q := 1.0                  # share of the strands drawn: 1 near, less on the light tier and far away (the strands get wider to fill the same space)
var damage := 0.0
var noise := FastNoiseLite.new()

func setup(data, where: Vector2, quality: float, shape_seed: int) -> void:
	d = data if data != null and data.has_method("visual_ground") else Flat.new()
	at = where
	q = quality
	base = d.visual_ground(at.x, at.y)
	noise.seed = shape_seed
	noise.frequency = 1.0
	begin(shape_seed)

func gy(x: float, z: float) -> float:
	return d.visual_ground(at.x + x, at.y + z) - base

func n_of(k: int) -> int:
	return maxi(1, roundi(k * q))

func fat() -> float:
	return pow(1.0 / q, 0.62)

## A colour as it should look on screen: the sun and the tone curve of the valley push yellows and browns hard, so they go in greyer than they come out.
static func lin(hex: String) -> Color:
	var c := Color(hex)
	return Color.from_hsv(c.h, c.s * 0.62, c.v * 0.9).srgb_to_linear()

func done() -> ArrayMesh:
	var mesh := finish(NEST_SHADER)
	var mat: ShaderMaterial = mesh.surface_get_material(0)
	mat.set_shader_parameter("atlas", ATLAS)
	mat.set_shader_parameter("damage", damage)
	return mesh

# ---- pieces --------------------------------------------------------------------------------------------------------------------------------------------------

## One triangle with the front face on the side its first normal points to.
func tri(p: Array, nr: Array, uv: Array, colours: Array, style: int, w := 0.0) -> void:
	var order := [0, 1, 2]
	if ((p[2] - p[0]) as Vector3).cross(p[1] - p[0]).dot(nr[0] + nr[1] + nr[2]) < 0.0:
		order = [0, 2, 1]
	for i: int in order:
		st.set_color(colours[i])
		st.set_normal(nr[i])
		st.set_uv(uv[i])
		st.set_uv2(Vector2(style, w))
		st.add_vertex(p[i])

func quad(a: Vector3, b: Vector3, c: Vector3, e: Vector3, nr: Array, uv: Array, colours: Array, style: int, w := 0.0) -> void:   # a b on one side, c e on the other (a-c, b-e)
	tri([a, b, e], [nr[0], nr[1], nr[3]], [uv[0], uv[1], uv[3]], [colours[0], colours[1], colours[3]], style, w)
	tri([a, e, c], [nr[0], nr[3], nr[2]], [uv[0], uv[3], uv[2]], [colours[0], colours[3], colours[2]], style, w)

## A strand of straw along `pts`: a ridge with two sides, so it has a lit and a shaded side; `flat` is a pressed ribbon at half the triangles.
func strand(pts: PackedVector3Array, ups: PackedVector3Array, w: float, colour: Color, flat := false, tail := 0.3) -> void:
	var last := []
	var m := pts.size() - 1
	var run := 0.0
	for i in m + 1:
		var t := (pts[mini(i + 1, m)] - pts[maxi(i - 1, 0)]).normalized()
		var up := ups[i]
		var side := t.cross(up).normalized()
		var f := float(i) / m
		var ww := w * lerpf(1.0, tail, maxf(0.0, f * 1.6 - 0.6)) * (0.7 if i == 0 else 1.0)
		var c := colour.darkened(0.1 * absf(sin(run * 9.0)))
		var row := [pts[i] - side * ww, pts[i] + up * ww * 0.9, pts[i] + side * ww, (up * 0.45 - side).normalized(), up, (up * 0.45 + side).normalized(), run, c]
		if i > 0:
			var cc := [last[7], row[7], last[7], row[7]]
			if flat:
				quad(last[0], row[0], last[2], row[2], [last[3].lerp(last[4], 0.6), row[3].lerp(row[4], 0.6), last[5].lerp(last[4], 0.6), row[5].lerp(row[4], 0.6)],
					[Vector2(0, last[6]), Vector2(0, run), Vector2(1, last[6]), Vector2(1, run)], cc, 0)
			else:
				quad(last[0], row[0], last[1], row[1], [last[3], row[3], last[4], row[4]], [Vector2(0, last[6]), Vector2(0, run), Vector2(0.5, last[6]), Vector2(0.5, run)], cc, 0)
				quad(last[1], row[1], last[2], row[2], [last[4], row[4], last[5], row[5]], [Vector2(0.5, last[6]), Vector2(0.5, run), Vector2(1, last[6]), Vector2(1, run)], cc, 0)
		last = row
		if i < m:
			run += pts[i].distance_to(pts[i + 1])

## A round limb along `pts` with a radius and a colour per point.
func limb(pts: Array, radii: Array, colours: Array, sides: int, style: int) -> void:
	if q < 0.3:
		sides = 3                    # the far mesh
	var prev := []
	var right := Vector3.ZERO
	var run := 0.0
	for i in pts.size():
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		right = (Vector3.RIGHT if absf(t.x) < 0.8 else Vector3.FORWARD) if i == 0 else right
		right = (right - t * right.dot(t)).normalized()
		var row := []
		for j in sides + 1:
			var o := right.rotated(t, TAU * j / sides)
			row.append([pts[i] + o * radii[i], o])
		if i > 0:
			var c0: Color = colours[i - 1]
			for j in sides:
				quad(prev[j][0], row[j][0], prev[j + 1][0], row[j + 1][0], [prev[j][1], row[j][1], prev[j + 1][1], row[j + 1][1]],
					[Vector2(float(j) / sides, run), Vector2(float(j) / sides, run + 1.0), Vector2(float(j + 1) / sides, run), Vector2(float(j + 1) / sides, run + 1.0)], [c0, c0, c0, c0], style)
		prev = row
		run += 1.0

## A lump with smooth shading: a clod, a stone, a fruit, the knob of a bone. `rough` pushes its skin in and out.
func ball(c: Vector3, r: Vector3, colour: Color, style: int, rough := 0.0, sides := 7, rows := 4) -> void:
	if q < 0.3:
		sides = mini(sides, 5)
		rows = 3
	var pts := []
	var off := rng.randf() * 100.0
	for i in rows + 1:
		var phi := PI * i / rows
		var ring := []
		for j in sides + 1:
			var a := TAU * (j % sides) / sides
			var o := Vector3(cos(a) * sin(phi), cos(phi), sin(a) * sin(phi))
			var k := 1.0 + rough * noise.get_noise_3dv(o * 1.3 + Vector3.ONE * off) * 2.0
			ring.append([c + o * r * k, (o / r).normalized()])
		pts.append(ring)
	for i in rows:
		var cc := colour.darkened(0.35 * float(i) / rows)
		var ce := colour.darkened(0.35 * float(i + 1) / rows)
		for j in sides:
			var a: Array = pts[i][j]
			var b: Array = pts[i + 1][j]
			var e: Array = pts[i][j + 1]
			var f: Array = pts[i + 1][j + 1]
			var uv := [Vector2(float(j) / sides, float(i) / rows), Vector2(float(j) / sides, float(i + 1) / rows), Vector2(float(j + 1) / sides, float(i) / rows), Vector2(float(j + 1) / sides, float(i + 1) / rows)]
			quad(a[0], b[0], e[0], f[0], [a[1], b[1], e[1], f[1]], uv, [cc, ce, cc, ce], style, 0.5)

## A closed surface over rings of points (centre first), smooth normals, a colour per point.
func skin(rings: Array, colours: Array, style: int, w := 0.0, inner_style := 99) -> void:
	var m: int = rings[0].size()
	var nr := []
	for i in rings.size():
		var row := PackedVector3Array()
		for j in m:
			var dr: Vector3 = rings[mini(i + 1, rings.size() - 1)][j] - rings[maxi(i - 1, 0)][j]
			var da: Vector3 = rings[maxi(i, 1)][(j + 1) % m] - rings[maxi(i, 1)][(j + m - 1) % m]
			var n := dr.cross(da)
			row.append((n if n.y > 0.0 else -n).normalized())
		nr.append(row)
	for i in range(1, rings.size()):
		for j in m:
			var k := (j + 1) % m
			var a: Vector3 = rings[i - 1][j]
			var b: Vector3 = rings[i][j]
			var c: Vector3 = rings[i - 1][k]
			var e: Vector3 = rings[i][k]
			var uv := [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(e.x, e.z)]
			var s := inner_style if i == 1 and inner_style != 99 else style
			var cc := [colours[i - 1][j], colours[i][j], colours[i - 1][k], colours[i][k]]
			if i == 1:
				tri([a, b, e], [nr[0][j], nr[1][j], nr[1][k]], [uv[0], uv[1], uv[3]], [cc[0], cc[1], cc[3]], s, w)
			else:
				quad(a, b, c, e, [nr[i - 1][j], nr[i][j], nr[i - 1][k], nr[i][k]], uv, cc, s, w)

const STRAW := ["c9a86c", "b8955a", "a48a58", "d8c08c", "8d7a4e", "9c7a48"]
const REED := ["a3965e", "8a8f52", "b3a26a", "74804a", "93874f", "6d7c46", "a89b66"]
func tone(set_: Array, depth: float) -> Color:     # depth 0 on top .. 1 at the bottom of the pile, where little light gets
	var c := lin(set_[rng.randi() % set_.size()])
	return c * lerpf(1.0, 0.32, depth) * rng.randf_range(0.85, 1.08)

## Worn earth under and round a nest, in its own blended surface.
static func ground_mesh(data, where: Vector2, r_in: float, r_out: float, colour: Color, worn := 1.0, squash := 1.0, ragged := false) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g0: float = data.visual_ground(where.x, where.y)
	var c := lin(colour.to_html(false))
	var rows := []                 # close rings: the turf is a mesh of 0.9 m triangles and comes through a coarser cover on a slope
	var alpha := []
	const RINGS := 14
	for i in RINGS + 1:
		var r := r_out * i / RINGS
		rows.append(r)
		alpha.append(worn * pow(1.0 - smoothstep(r_in * 0.9, r_out, r), 1.3))
	const M := 44
	for i in rows.size():
		for j in M:
			var a := TAU * j / M
			var wide := edge(a) if ragged else 1.0
			var x: float = cos(a) * rows[i] * wide
			var z: float = sin(a) * rows[i] * squash * wide
			s.set_color(Color(c.r, c.g, c.b, alpha[i]))
			var h := 0.4
			s.set_normal(Vector3(data.visual_ground(where.x + x - h, where.y + z) - data.visual_ground(where.x + x + h, where.y + z), 2.0 * h,
				data.visual_ground(where.x + x, where.y + z - h) - data.visual_ground(where.x + x, where.y + z + h)).normalized())
			s.add_vertex(Vector3(x, data.visual_ground(where.x + x, where.y + z) - g0 + 0.045, z))
	for i in rows.size() - 1:
		for j in M:
			var k := (j + 1) % M
			for v in [i * M + j, (i + 1) * M + k, i * M + k, i * M + j, (i + 1) * M + j, (i + 1) * M + k]:
				s.add_index(v)
	var mesh := s.commit()
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("atlas", ATLAS)
	mat.render_priority = -1
	mesh.surface_set_material(0, mat)
	return mesh

# ---- the player's nest ---------------------------------------------------------------------------------------------------------------------------------------

const CREST := 1.68          # crest radius and bank of the unit nest: hatch_anim.gd _surface lays shell on the same cross-section
const OVAL := 0.82

## Where the clutch lies in the bowl: north and a little west of the middle, off the first scout's way in, off the straight way to the herd, and on the far side
## for the camera, whose slope of straw shows the eggs. The bank is pressed in there. STARTING VALUES, judged on the stills.
const CLUTCH_A := -2.0
const CLUTCH_R := 0.98       # of the unit nest, metres
const CLUTCH_GAP := 0.37     # m from egg to egg, side by side along the bank so that none hides another from the camera; they are 0.33 m wide
static func clutch_at(k: float) -> Vector2:
	return Vector2(cos(CLUTCH_A), sin(CLUTCH_A) * OVAL) * maxf(CLUTCH_R * k, 0.72)
static func hollow_at(i: int, k: float) -> Vector2:
	var out := Vector2.from_angle(CLUTCH_A)
	return clutch_at(k) + out.orthogonal() * CLUTCH_GAP * (i - 1) + out * (0.07 if i == 1 else -0.03)

var pressed := false         # the eggs lie in the bowl: the bank makes room for them
func bank(angle: float, radius: float, k: float) -> Vector3:
	var ripple := 0.04 * sin(5.0 * angle) + 0.022 * cos(9.0 * angle)
	var p := Vector3(cos(angle), 0, sin(angle) * OVAL) * radius
	var t := clampf(1.0 - absf(radius / k - CREST - ripple) / 0.72, 0.0, 1.0)
	var room := smoothstep(0.42, 0.72, Vector2(p.x, p.z).distance_to(clutch_at(k))) if pressed else 1.0
	p.y = gy(p.x, p.z) + 0.025 * k + smoothstep(0.0, 1.0, t) * 0.45 * k * lerpf(0.12, 1.0, room)
	return p

func bank_up(angle: float, radius: float, k: float) -> Vector3:
	var out := Vector3(cos(angle), 0, sin(angle))
	return (Vector3.UP + out * clampf((radius / k - CREST) / 0.5, -1.0, 1.0) * 0.7).normalized()

## The bowl: an earth bank, and long straws laid round it in the direction the bird-like builder turned, a fifth of them crossing over the others.
func home(k: float, style := HOME) -> ArrayMesh:
	var bare := style == "hoyo"
	pressed = style == "puesta"
	var rings := [PackedVector3Array()]
	var cols := [[]]
	for j in 48:
		rings[0].append(Vector3.UP * 0.025 * k)
		cols[0].append(lin("5b4632"))
	for r: float in [0.94, 1.24, 1.51, 1.70, 1.92, 2.15, 2.42]:
		var ring := PackedVector3Array()
		var cr := []
		for j in 48:
			var p := bank(TAU * j / 48, r * k, k)
			if r > 2.3:
				p.y -= 0.05 * k + 0.02
			ring.append(p)
			cr.append(lin("5b4632" if r < 1.2 else ("4a3827" if not bare else "77603f")))
		rings.append(ring)
		cols.append(cr)
	skin(rings, cols, EARTH, 0.0, SCRAPE)
	for n in n_of(150 if bare else 430):
		var cross := rng.randf() < 0.2
		var depth := rng.randf()
		var rr := clampf((CREST + 0.05 if not bare else 2.05) + rng.randfn(0.0, 0.36 if not bare else 0.14), 1.0, 2.36)
		if cross:
			depth *= 0.35
		var fall := clampf(1.6 - absf(rr - CREST) * 1.5, 0.15, 1.0)
		var layer := (0.015 + 0.1 * (1.0 - depth) * fall) * k
		var th := rng.randf() * TAU
		var arc := rng.randf_range(0.6, 1.7) / rr * (0.55 if cross else 1.0)
		var lean := rng.randf_range(0.35, 0.75) * (1.0 if rng.randf() < 0.5 else -1.0) if cross else rng.randfn(0.0, 0.09)
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for i in 5:
			var f := i / 4.0
			var r2 := clampf(rr + lean * (f - 0.5), 0.92, 2.5) * k
			var a := th + arc * f
			pts.append(bank(a, r2, k) + Vector3.UP * (layer + (0.03 * k * sin(PI * f) if cross else 0.0)))
			ups.append(bank_up(a, r2, k))
		strand(pts, ups, rng.randf_range(0.016, 0.03) * sqrt(k) * fat(), tone(STRAW, depth))
	for n in n_of(26):               # twigs under and through the straw
		var th := rng.randf() * TAU
		var rr := rng.randf_range(1.6, 2.3)
		var turn := rng.randf_range(0.3, 0.55) * (1.0 if n % 2 == 0 else -1.0)
		var a := bank(th, rr * k, k) + Vector3.UP * 0.05 * k
		var b := bank(th + turn * 0.5, (rr + 0.05) * k, k) + Vector3.UP * 0.10 * k
		var c := bank(th + turn, (rr + rng.randf_range(0.1, 0.5)) * k, k) + Vector3.UP * rng.randf_range(0.04, 0.2) * k
		var w := rng.randf_range(0.026, 0.045) * sqrt(k)
		var wood := lin("6a4f38").lerp(lin("8b7050"), rng.randf())
		limb([a, b, c], [w, w * 0.85, w * 0.35], [wood, wood, wood], 5, 0)
	for n in n_of(90):               # loose ends that leave the rim
		var th := rng.randf() * TAU
		var rr := rng.randf_range(1.9, 2.35)
		var a := bank(th, rr * k, k) + Vector3.UP * 0.03 * k
		var out := Vector3(cos(th + rng.randfn(0.0, 0.6)), 0, sin(th + rng.randfn(0.0, 0.6)))
		var e := a + out * rng.randf_range(0.2, 0.5) * k
		e.y = maxf(gy(e.x, e.z) + 0.015, a.y + rng.randf_range(-0.12, 0.1) * k)
		strand([a, e], [Vector3.UP, Vector3.UP], 0.014 * sqrt(k) * fat(), tone(STRAW, 0.15))
	for n in n_of(46):               # down in the scrape
		var th := rng.randf() * TAU
		var r := rng.randf_range(0.2, 1.45) if n % 3 == 0 else rng.randf_range(0.85, 1.4)
		var a := bank(th, r * k, k) + Vector3.UP * 0.04 * k
		var b := bank(th + rng.randf_range(0.11, 0.3), (r + 0.05) * k, k) + Vector3.UP * 0.07 * k
		blade(a, b, rng.randf_range(0.035, 0.065) * fat(), 0.024, DOWN, lin("a2967c"))
	for n in 9:                      # old shell, trodden in
		var th := rng.randf() * TAU
		var p := bank(th, rng.randf_range(0.5, 1.15) * k, k) + Vector3.UP * 0.03 * k
		var s := rng.randf_range(0.03, 0.06)
		var t := Vector3(cos(th * 3.0), 0.25, sin(th * 3.0)) * s
		var u := Vector3(-sin(th * 3.0), 0.15, cos(th * 3.0)) * s
		var pale := lin("b9ad92")
		tri([p - t, p + u, p + t], [Vector3.UP, Vector3.UP, Vector3.UP], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE], [pale, pale, pale], BONE)
	for n in n_of(210):              # straw dropped round the nest, thinner and thinner outwards: it ties the bowl to the worn ground
		var th := rng.randf() * TAU
		var r := 2.3 * k + 1.5 * pow(rng.randf(), 2.2) * edge(th)
		var yaw := rng.randf() * TAU
		var a := Vector3(cos(th) * r, 0, sin(th) * r * 0.9)
		var e := a + Vector3(cos(yaw), 0, sin(yaw)) * rng.randf_range(0.1, 0.24)
		a.y = gy(a.x, a.z) + 0.055
		e.y = gy(e.x, e.z) + 0.06
		strand([a, e], [Vector3.UP, Vector3.UP], 0.009 * fat(), tone(STRAW, 0.25), true)
	if style == "cunas":
		for i in EGG_MAX:
			cradle(cradle_at(i, k))
	elif style == "puesta":
		for i in EGG_MAX:            # one hollow per egg: the open one says that an egg is gone
			var c := hollow_at(i, k)
			cradle(c, bank(atan2(c.y / OVAL, c.x), Vector2(c.x, c.y / OVAL).length(), k).y - gy(c.x, c.y), 0.17, 0.055)
	return done()

## How far the worn ground reaches at a bearing, about 1: no circle. grass.gdshader has the same line (nest_edge).
static func edge(a: float) -> float:
	return 1.0 + 0.17 * sin(2.0 * a + 0.7) + 0.12 * sin(5.0 * a + 2.1) + 0.07 * sin(9.0 * a)

## The middle of cradle `i`, on the ground beside the bank. The three lie on the +x side, off the family's places (-4,2), (4,2), (0,7).
static func cradle_at(i: int, k: float) -> Vector2:
	var a := (i - 1) * minf(1.05, 0.62 / maxf(0.3, 2.1 * k)) - 1.25
	var r := maxf(2.2 * k + 0.2, 0.95)
	return Vector2(cos(a), sin(a) * 0.95) * r

func cradle(c: Vector2, up := 0.0, wide := 0.25, thick := 0.085) -> void:
	var foot := Vector3(c.x, gy(c.x, c.y) + up, c.y)
	for j in 10:                     # a dark pressed bottom
		var a := TAU * j / 10
		var b := TAU * (j + 1) / 10
		var col := lin("4d3b28")
		var pa := foot + Vector3(cos(a) * wide, 0.05, sin(a) * wide)
		var pb := foot + Vector3(cos(b) * wide, 0.05, sin(b) * wide)
		tri([foot + Vector3.UP * 0.035, pa, pb], [Vector3.UP, Vector3.UP, Vector3.UP], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE], [col, col, col], 0)
	for n in n_of(38):
		var phi := rng.randf_range(-0.5, PI + 0.4)
		var th := rng.randf() * TAU
		var arc := rng.randf_range(1.0, 2.3)
		var twist := rng.randfn(0.0, 0.45)
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for i in 5:
			var f := i / 4.0
			var a := th + arc * f
			var p := phi + twist * f
			var out := Vector3(cos(a), 0, sin(a))
			var r := wide + cos(p) * thick
			var y := thick * 0.88 + sin(p) * thick
			pts.append(Vector3(foot.x + out.x * r, gy(foot.x + out.x * r, foot.z + out.z * r) + up + maxf(y, 0.01), foot.z + out.z * r))
			ups.append((out * cos(p) + Vector3.UP * maxf(sin(p), 0.1)).normalized())
		strand(pts, ups, rng.randf_range(0.012, 0.019) * fat(), tone(STRAW, clampf(0.75 - sin(phi) * 0.75, 0.0, 1.0)))

## Where the eggs lie in the player's nest, in the nest's own space.
static func egg_spots(data, where: Vector2, k: float, style := HOME) -> Array:
	var out := []
	var g0: float = data.visual_ground(where.x, where.y)
	for i in EGG_MAX:
		var c := cradle_at(i, k)
		if style != "cunas":
			c = hollow_at(i, k)
		var foot := Vector3(c.x, data.visual_ground(where.x + c.x, where.y + c.y) - g0 + (0.045 if style == "cunas" else 0.05 + 0.05 * k), c.y)
		out.append(Egg.lying(foot, atan2(c.x, c.y) + [0.5, -0.3, 0.9][i % 3], [0.5, 0.36, 0.62][i % 3]))
	return out

# ---- the grazers' nest ---------------------------------------------------------------------------------------------------------------------------------------

const BED_R := 2.35
const GATE := 0.62           # half width of the gap in the rim, radians

## A standing reed with its leaf and brown head. Shared with the reeds the player picks.
func reed(foot: Vector3, height: float, lean: Vector3, thick := 1.0) -> void:
	var stem := lin("6f7a3e").lerp(lin("a39a58"), rng.randf())
	var tip := foot + lean + Vector3.UP * height
	var mid := foot + lean * 0.35 + Vector3.UP * height * 0.55
	var head := mid.lerp(tip, 0.62)
	var top := mid.lerp(tip, 0.93)
	var w := 0.017 * thick * fat()
	var brown := lin("5e4630")
	limb([foot, mid, head], [w * 1.3, w, w * 0.7], [stem.darkened(0.25), stem, stem], 4, 0)
	limb([head, head.lerp(top, 0.12), head.lerp(top, 0.85), top, tip], [w * 0.9, w * 2.5, w * 2.3, w * 0.8, 0.002], [brown, brown, brown.lightened(0.05), stem, stem], 6, 0)
	for s in 2:
		var ax := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var from := foot.lerp(mid, 0.1 + 0.3 * s)
		var to := from + ax * height * rng.randf_range(0.16, 0.3) + Vector3.UP * height * rng.randf_range(0.3, 0.5)
		blade(from, to, 0.026 * thick * fat(), height * 0.09, 1, stem.darkened(rng.randf_range(0.0, 0.25)))

func herd(gate: float, style := HERD) -> ArrayMesh:
	var bed := lin("5c5636")
	var beds := [[Vector2.ZERO, BED_R]]
	if style == "huecos":
		beds = [[Vector2.ZERO, 1.15]]
		for i in 3:
			beds.append([Vector2(sin(i * TAU / 3.0), cos(i * TAU / 3.0)) * 2.75, 0.95])
	for b in beds:
		_bed(b[0], b[1], bed, gate, style)
	if style == "cama":
		_reed_screen(gate)
	else:
		var foot := Vector3(-sin(gate) * 2.9, 0, -cos(gate) * 2.9)
		foot.y = gy(foot.x, foot.z) - 0.03
		reed(foot, 2.5 - foot.y, Vector3.ZERO)
	for s in 2:                      # dried fruit cached in the edge of the bed (lore: Rondo caches fruit in shallow depressions)
		var a := gate + PI + (0.75 if s == 0 else -1.0)
		var c := Vector3(sin(a), 0, cos(a)) * 1.72
		for i in 8:
			var o := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
			var r := rng.randf_range(0.05, 0.075)
			var p := c + o
			p.y = gy(p.x, p.z) + 0.09 + r * 0.6 + (0.07 if i > 5 else 0.0)
			ball(p, Vector3(r, r * 0.9, r), lin("9a5f34").lerp(lin("6e4030"), rng.randf()), 0, 0.12, 6, 4)
	return done()

func _bed(c: Vector2, size: float, bed: Color, gate: float, style: String) -> void:
	var rings := []
	var cols := []
	for r: float in [0.0, 0.3, 0.6, 0.85, 0.97, 1.04]:
		var ring := PackedVector3Array()
		var cr := []
		for j in 40:
			var a := TAU * j / 40
			var p := Vector3(c.x + sin(a) * r * size, 0, c.y + cos(a) * r * size)
			p.y = gy(p.x, p.z) + (0.05 if r < 1.0 else -0.04)
			ring.append(p)
			cr.append(bed)
		rings.append(ring)
		cols.append(cr)
	skin(rings, cols, 0)
	var share := size * size / (BED_R * BED_R)
	for n in n_of(int(760 * share)):       # reeds trodden flat, all turned the way the herd turns before it lies down
		var r0 := sqrt(rng.randf()) * size * 0.98
		var th := rng.randf() * TAU
		var arc := minf(rng.randf_range(0.7, 1.5) / maxf(r0, 0.35), 2.4)
		var stray := rng.randf() < 0.3                 # near a third lie across the turn, where a body rolled over them
		var drift := rng.randf_range(-1.1, 1.1) if stray else rng.randf_range(-0.3, 0.5)
		if stray:
			arc *= rng.randf_range(-0.5, 0.6)
		var depth := rng.randf()
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for i in 5:
			var f := i / 4.0
			var r := clampf(r0 + drift * f, 0.02, size * 1.04)
			var p := Vector3(c.x + sin(th + arc * f) * r, 0, c.y + cos(th + arc * f) * r)
			p.y = gy(p.x, p.z) + 0.06 + 0.05 * (1.0 - depth)
			pts.append(p)
			ups.append((Vector3.UP + Vector3(rng.randfn(0.0, 0.14), 0, rng.randfn(0.0, 0.14))).normalized())
		strand(pts, ups, rng.randf_range(0.02, 0.06) * fat(), tone(REED, depth * 0.62), true, 0.2)
	var high := 0.17 if style == "cama" else (0.27 if style == "corona" else 0.1)
	var thick := high * 0.95
	for n in n_of(int(230 * share + 20)):       # the rim: bundles bent round the bed
		var phi := rng.randf_range(-0.3, PI + 0.3)
		var th := rng.randf_range(GATE, TAU - GATE) + gate
		var arc := rng.randf_range(0.7, 1.7) * 1.2 / size
		var twist := rng.randfn(0.0, 0.5)
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for i in 6:
			var f := i / 5.0
			var a := th + arc * f
			var off := absf(angle_difference(a, gate))
			var low := smoothstep(GATE * 0.75, GATE * 1.6, off) if style != "huecos" else 1.0       # the rim sinks to nothing at the gap
			var p2 := phi + twist * f
			var r := size + cos(p2) * thick * lerpf(1.3, 1.0, low)
			var out := Vector3(sin(a), 0, cos(a))
			var p := Vector3(c.x + out.x * r, 0, c.y + out.z * r)
			p.y = gy(p.x, p.z) + 0.05 + (high + sin(p2) * thick) * low
			pts.append(p)
			ups.append((out * cos(p2) + Vector3.UP * maxf(sin(p2), 0.12)).normalized())
		strand(pts, ups, rng.randf_range(0.02, 0.034) * fat(), tone(REED, clampf(0.7 - sin(phi) * 0.7, 0.0, 1.0)))
	if style == "huecos":
		return
	for n in n_of(24):               # bindings over the rim: what makes it woven and not a heap
		var a := gate + lerpf(GATE * 1.3, TAU - GATE * 1.3, (n + rng.randf() * 0.5) / n_of(24))
		var out := Vector3(sin(a), 0, cos(a))
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for i in 6:
			var p2 := lerpf(-0.35, PI + 0.35, i / 5.0)
			var o := out.rotated(Vector3.UP, 0.09 * (i / 5.0 - 0.5))
			var p := o * (size + cos(p2) * thick * 1.18)
			p.y = gy(p.x, p.z) + 0.05 + high + sin(p2) * thick * 1.18
			p.y = maxf(p.y, gy(p.x, p.z) + 0.03)
			pts.append(p)
			ups.append((o * cos(p2) + Vector3.UP * sin(p2)).normalized())
		strand(pts, ups, 0.03, tone(REED, 0.35), false, 0.9)

## Standing reeds behind the bed only: whoever comes from the front sees the animals against them, never through them.
func _reed_screen(gate: float) -> void:
	for c in 11:
		var a := gate + PI + (c - 5) * 0.235 + rng.randf_range(-0.05, 0.05)
		var tall := 1.0 - 0.45 * absf(c - 5) / 5.0
		for n in maxi(3, n_of(7)):
			var r := rng.randf_range(3.55, 4.25)
			var a2 := a + rng.randf_range(-0.09, 0.09)
			var foot := Vector3(sin(a2) * r, 0, cos(a2) * r)
			foot.y = gy(foot.x, foot.z) - 0.03
			var h := (2.5 - foot.y) if c == 5 and n == 0 else rng.randf_range(1.2, 2.2) * tall
			var out := Vector3(sin(a2), 0, cos(a2))
			var lean := Vector3.ZERO if c == 5 and n == 0 else out * rng.randf_range(0.0, 0.35) + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
			reed(foot, minf(h, 2.45 - foot.y) if n > 0 or c != 5 else h, lean)

func picked_reeds() -> ArrayMesh:
	for j in 7:
		var a := j * 2.4
		var foot := Vector3(cos(a), 0, sin(a)) * 0.07 * sqrt(j)
		reed(foot, 1.35 + 0.1 * (j % 4), Vector3(cos(a), 0, sin(a)) * (0.05 + 0.05 * j), 1.5)
	return done()

# ---- the raiders' mound --------------------------------------------------------------------------------------------------------------------------------------

const STAGES := 5            # 0 whole, 1..3 hurt, 4 the remains
const CREST_R := 1.3
## What falls, in order: [angle from the gate, half width, the stage it falls at].
const FALLS := [[1.45, 0.42, 1], [-2.0, 0.5, 2], [-1.2, 0.3, 2], [2.35, 0.55, 3], [-2.75, 0.4, 3]]

static func stage_for(fill: float) -> int:
	return 0 if fill > 0.75 else (1 if fill > 0.5 else (2 if fill > 0.25 else 3))

func fallen(rel: float, stage: int) -> float:
	if stage >= 4:
		return 1.0
	var f := 0.0
	for s in FALLS:
		if stage >= int(s[2]):
			f = maxf(f, 1.0 - smoothstep(float(s[1]) * 0.7, float(s[1]) * 1.15, absf(angle_difference(rel, float(s[0])))))
	return f

func wall_height(rel: float, stage: int) -> float:
	var h := 1.12 + 0.24 * noise.get_noise_1d(rel * 1.6 + 7.0) * 2.0 + 0.22 * absf(rel) / PI      # higher at the back
	h = lerpf(h, 0.24 + 0.1 * noise.get_noise_1d(rel * 4.0), fallen(rel, stage))
	if stage >= 4:
		h = 0.2 + 0.09 * noise.get_noise_1d(rel * 3.0) * 2.0
	return lerpf(0.08, h, smoothstep(0.3, 0.62, absf(rel)))        # the gate

func wall_point(rel: float, r: float, gate: float, stage: int) -> Vector3:
	var h := wall_height(rel, stage)
	var f := fallen(rel, stage)
	var up := smoothstep(0.78, 1.12, r) * (1.0 - pow(smoothstep(CREST_R + 0.05, lerpf(2.15, 2.5, f), r), 0.8))
	var a := rel + gate
	var bump := noise.get_noise_3d(sin(a) * r * 2.3, up * h * 2.0, cos(a) * r * 2.3)
	var rr := r + bump * 0.2 * up
	var p := Vector3(sin(a) * rr, 0, cos(a) * rr)
	p.y = gy(p.x, p.z) + 0.05 + up * h + bump * 0.16 * smoothstep(0.0, 0.3, up)
	return p

const SPINE_DARK := "2b231f"
const SPINE_PALE := "c4b99e"
func spine(foot: Vector3, dir: Vector3, length_m: float, r: float, bow := 0.12) -> void:
	var pts := []
	var radii := []
	var cols := []
	var side := dir.cross(Vector3.UP).normalized()
	var over := side.cross(dir).normalized() if side.length_squared() > 0.1 else Vector3.ZERO
	const M := 7
	for i in M + 1:
		var f := float(i) / M
		pts.append(foot + dir * length_m * f + over * bow * length_m * sin(f * PI) * 0.5)
		radii.append(maxf(0.004, r * pow(1.0 - f, 0.75)))
		cols.append(lin(SPINE_PALE if i in [1, 3, 5] else SPINE_DARK))
	limb(pts, radii, cols, 6, BONE)

func bone(a: Vector3, b: Vector3, r: float) -> void:
	var c := lin("b3a688").darkened(rng.randf_range(0.0, 0.22))
	limb([a, a.lerp(b, 0.2), a.lerp(b, 0.5), a.lerp(b, 0.8), b], [r * 1.25, r * 0.85, r * 0.7, r * 0.85, r * 1.25], [c, c, c, c, c], 6, BONE)
	var side := (b - a).cross(Vector3.UP).normalized() * r * 0.8
	for e in [a, b]:
		for s: float in [-1.0, 1.0]:
			ball(e + side * s, Vector3.ONE * r * 1.25, c, BONE, 0.0, 6, 4)

func rib(foot: Vector3, top: Vector3, knee: Vector3, r: float) -> void:
	var pts := []
	var radii := []
	var cols := []
	for i in 9:
		var f := i / 8.0
		pts.append(foot.lerp(knee, f).lerp(knee.lerp(top, f), f))
		radii.append(r * (1.0 - 0.75 * f * f))
		cols.append(lin("bcae90").darkened(0.35 * (1.0 - minf(1.0, f * 3.0))))
	limb(pts, radii, cols, 7, BONE)

## A grazer's skull: brow, muzzle, dark eyes, cheek bones.
func skull(p: Vector3, yaw: float, s: float) -> void:
	var c := lin("c0b395")
	var f := Vector3(sin(yaw), -0.18, cos(yaw)).normalized()
	var side := f.cross(Vector3.UP).normalized()
	ball(p, Vector3(0.17, 0.14, 0.17) * s, c, BONE, 0.08, 9, 6)
	limb([p + f * 0.08 * s, p + f * 0.24 * s, p + f * 0.38 * s, p + f * 0.42 * s], [0.12 * s, 0.085 * s, 0.07 * s, 0.03 * s], [c, c, c, c], 8, BONE)
	for k: float in [-1.0, 1.0]:
		ball(p + f * 0.13 * s + side * k * 0.105 * s + Vector3.UP * 0.035 * s, Vector3.ONE * 0.045 * s, lin("17110d"), 0, 0.0, 7, 5)
		ball(p + f * 0.42 * s + side * k * 0.025 * s + Vector3.UP * 0.03 * s, Vector3.ONE * 0.017 * s, lin("17110d"), 0, 0.0, 5, 3)

func mound(gate: float, stage := 0, style := MOUND) -> ArrayMesh:
	damage = [0.0, 0.35, 0.7, 1.0, 0.0][stage]
	if style != "muralla":
		return _mound_other(gate, stage, style)
	var m := 60 if q > 0.5 else 32
	var rings := []
	var cols := []
	var low := lin("6b503b")
	var high := lin("937556")
	var pit := lin("55402f")
	for r: float in [0.0, 0.4, 0.74, 0.86, 0.96, 1.06, 1.16, CREST_R, 1.42, 1.54, 1.68, 1.84, 2.05, 2.25, 2.45]:
		var ring := PackedVector3Array()
		var cr := []
		for j in m:
			var rel := TAU * j / m
			var p := wall_point(angle_difference(0.0, rel), r, gate, stage)
			if r > 2.2:
				p.y = minf(p.y, gy(p.x, p.z) + (0.02 if r < 2.4 else -0.08))
			ring.append(p)
			var h := clampf((p.y - gy(p.x, p.z)) / 1.3, 0.0, 1.0)
			var c := low.lerp(high, pow(h, 0.7))
			if r < 1.1:
				c = pit.lerp(c, smoothstep(0.85, 1.12, r) * 0.8 if stage < 4 else 0.7)
			c = c.lerp(pit, 0.35 * fallen(angle_difference(0.0, rel), stage) if stage < 4 else 0.15)      # a fresh break is damp and dark
			cr.append(c)
		rings.append(ring)
		cols.append(cr)
	skin(rings, cols, EARTH, 1.0)
	for n in 44:                     # clods and basalt grit pressed into the wall; where it fell they lie at its foot
		var rel := rng.randf_range(-PI, PI)
		var r := rng.randf_range(1.42, 2.0)
		var s := rng.randf_range(0.07, 0.2)
		var spill := rng.randf_range(1.95, 2.95)
		var stone := rng.randf() < 0.35
		if n >= n_of(44):
			continue
		var f := fallen(rel, stage)
		var p := wall_point(rel, r, gate, stage)
		if f > 0.5:
			p = Vector3(sin(rel + gate) * spill, 0, cos(rel + gate) * spill)
			p.y = gy(p.x, p.z) + s * 0.35
		ball(p, Vector3(s * 1.2, s * 0.85, s), lin("6a6560") if stone else lin("7d5d3f").lerp(low, rng.randf() * 0.6), EARTH, 0.35, 7, 5)
	for n in 40:                     # branches laid round the wall like wattle
		var rel := rng.randf_range(0.7, TAU - 1.7)
		var arc := rng.randf_range(0.5, 1.0)
		var r := rng.randf_range(1.48, 1.8)
		var w := rng.randf_range(0.028, 0.05)
		var stick := rng.randf_range(0.05, 0.3)
		if n >= n_of(40) or fallen(rel, stage) > 0.3 or fallen(rel + arc, stage) > 0.3 or fallen(rel + arc * 0.5, stage) > 0.3:
			continue
		var pts := []
		for i in 6:
			var f := i / 5.0
			var p := wall_point(rel + arc * f, r, gate, stage)
			var out := Vector3(p.x, 0, p.z).normalized()
			pts.append(p + out * (0.03 + (stick if i == 5 else 0.0)) + Vector3.UP * 0.03)
		var wood := lin("6f563f").lerp(lin("957a5a"), rng.randf())
		limb(pts, [w, w, w * 0.95, w * 0.85, w * 0.7, w * 0.4], [wood, wood, wood, wood, wood, wood], 5, 0)
	for n in 15:                     # the raiders' own shed spines, planted along the crest
		var rel := lerpf(0.72, TAU - 0.72, (n + 0.5) / 15.0) + rng.randf_range(-0.07, 0.07)
		var top := n == 7
		_planted(rel, CREST_R + rng.randf_range(-0.06, 0.1), rng.randf_range(0.25, 0.75), rng.randf_range(0.8, 1.25), rng.randf_range(0.075, 0.105), gate, stage, top)
	for n in 16:                     # and a lower row, pointing out
		var rel := lerpf(0.85, TAU - 0.85, (n + 0.5) / 16.0) + rng.randf_range(-0.09, 0.09)
		_planted(rel, 1.62, rng.randf_range(1.0, 1.25), rng.randf_range(0.4, 0.65), rng.randf_range(0.045, 0.06), gate, stage, false)
	for s: float in [-1.0, 1.0]:            # the gate: two great ribs that nearly meet
		var rel: float = 0.6 * s
		var a := rel + gate
		var foot := Vector3(sin(a), 0, cos(a)) * 1.62
		foot.y = gy(foot.x, foot.z) - 0.05
		var out := Vector3(sin(gate), 0, cos(gate))
		var side := Vector3(cos(gate), 0, -sin(gate)) * s
		if stage >= 4 or stage >= 3 and s > 0.0:
			var lay := foot + out * 0.8 + side * 0.5
			lay.y = gy(lay.x, lay.z) + 0.07
			var end := lay + side * 0.9 + out * 0.7
			end.y = gy(end.x, end.z) + 0.06
			rib(lay, end, lay.lerp(end, 0.5) + out * 0.5 + Vector3.UP * 0.05, 0.085)
		else:
			rib(foot, out * 1.62 + side * 0.13 + Vector3.UP * (1.72 + foot.y), foot + side * 0.35 + Vector3.UP * 1.55, 0.1)
	for n in 7:                      # gnawed long bones round the gate and in the pit
		var rel := rng.randf_range(-0.55, 0.55) * (1.6 if n > 3 else 1.0)
		var r := rng.randf_range(1.9, 2.7) if n > 1 else 0.55
		if n < 2:
			rel = -absf(rel) - 0.5       # in the pit they lie away from the stolen egg (held_egg)
		var yaw := rng.randf() * TAU
		var l := rng.randf_range(0.3, 0.55)
		var p := Vector3(sin(rel + gate) * r, 0, cos(rel + gate) * r)
		p.y = gy(p.x, p.z) + 0.09
		var e := p + Vector3(sin(yaw), 0, cos(yaw)) * l
		e.y = gy(e.x, e.z) + 0.09
		bone(p, e, 0.036)
	var sa := gate + 0.86
	var sp := Vector3(sin(sa), 0, cos(sa)) * 2.12
	sp.y = gy(sp.x, sp.z) + 0.15
	skull(sp, gate + 0.35, 1.15)
	var bed := held_egg(gate).origin     # straw under the stolen egg: among bones it passed for a skull
	cradle(Vector2(bed.x, bed.z), 0.07, 0.23)
	return done()

## A spine stuck in the wall at `rel`, or lying at its foot where the wall has fallen.
func _planted(rel: float, r: float, lean: float, length_m: float, thick: float, gate: float, stage: int, top: bool) -> void:
	rel = wrapf(rel, -PI, PI)
	var yaw := rng.randf_range(-0.6, 0.6)
	var far := rng.randf_range(0.0, 0.5)
	var a := rel + gate
	var out := Vector3(sin(a), 0, cos(a))
	if fallen(rel, stage) > 0.45:
		var p := out * (1.75 + far)
		var dir := out.rotated(Vector3.UP, yaw * 1.8)
		var e := p + dir * length_m
		p.y = gy(p.x, p.z) + (0.1 if r > 1.55 else 0.22) * (0.8 if stage >= 4 else 1.0)
		e.y = gy(e.x, e.z) + 0.04
		spine(p, (e - p).normalized(), length_m, thick, 0.02)
		return
	var foot := wall_point(rel, r, gate, stage)
	foot -= Vector3.UP * 0.14
	var dir := (Vector3.UP * cos(lean) + out.rotated(Vector3.UP, yaw * 0.4) * sin(lean)).normalized()
	if stage > 0:                    # the ones that still stand have been shaken loose
		dir = (dir + out.rotated(Vector3.UP, yaw * 3.0) * 0.16 * stage).normalized()
	if top and stage < 4:
		dir = (Vector3.UP + out * 0.18).normalized()
		length_m = (2.5 - foot.y) / dir.y      # A158: the mound is 2.5 m to its highest tip
		spine(foot, dir, length_m, 0.12, 0.0)
		return
	length_m = minf(length_m, (2.36 - foot.y) / maxf(dir.y, 0.1))
	spine(foot, dir, length_m, thick)

## The two designs that were not picked: they stand, lose height with each stage, and end as the same kind of remains.
func _mound_other(gate: float, stage: int, style: String) -> ArrayMesh:
	var keep: float = [1.0, 0.86, 0.68, 0.45, 0.1][stage]
	var low := lin("6b503b")
	var high := lin("937556")
	var out := Vector3(sin(gate), 0, cos(gate))
	var side := Vector3(cos(gate), 0, -sin(gate))
	var rows := [[Vector3.ZERO, 2.3, 0.45]]
	if style == "torres":
		rows.append_array([[-out * 0.35, 0.95, 2.5], [out * 0.35 + side * 0.95, 0.72, 1.7], [out * 0.45 - side * 0.9, 0.62, 1.25]])
	for t in rows:
		var rings := []
		var cols := []
		for i in 13:
			var f := i / 12.0
			var ring := PackedVector3Array()
			var cr := []
			for j in 22:
				var a := TAU * j / 22
				var o := Vector3(sin(a), 0, cos(a))
				var h: float = t[2] * keep * pow(1.0 - f, 0.62 if t[2] > 1.0 else 0.8)
				var bump := noise.get_noise_3dv((t[0] + o * f * 2.0 + Vector3.UP * h) * 1.7)
				var p: Vector3 = t[0] + o * f * t[1] * (1.0 + bump * 0.5)
				p.y = gy(p.x, p.z) + maxf(-0.03, h + (bump * 0.16 if i > 0 and i < 12 else 0.0))
				if i == 0:
					p.y = gy(p.x, p.z) + t[2] * keep
				ring.append(p)
				cr.append(low.lerp(high, clampf(h / 1.6, 0.0, 1.0)))
			rings.append(ring)
			cols.append(cr)
		skin(rings, cols, EARTH, 1.0)
		if t[2] > 1.0 and stage < 4:
			var mouth: Vector3 = t[0] + out * t[1] * 0.42
			mouth.y = gy(mouth.x, mouth.z) + t[2] * keep * 0.42
			ball(mouth, Vector3(0.2, 0.26, 0.2), lin("120c08"), 0, 0.1, 9, 6)
	if style == "maleza":
		for n in 34:
			var rel := lerpf(0.55, TAU - 0.55, (n + 0.5) / 34.0) + rng.randf_range(-0.08, 0.08)
			var o := Vector3(sin(rel + gate), 0, cos(rel + gate))
			var foot := o * rng.randf_range(1.5, 1.95)
			var tall := 2.5 if n == 17 else rng.randf_range(1.5, 2.35)
			var down := float(n * 7 % 34) / 34.0 > keep + 0.02 or stage >= 4
			var tip := -o * rng.randf_range(0.0, 0.35) + Vector3.UP * tall
			foot.y = gy(foot.x, foot.z) - 0.05
			if down:
				foot = o * 2.0
				foot.y = gy(foot.x, foot.z) + 0.1
				tip = foot + o.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * 1.4
				tip.y = gy(tip.x, tip.z) + 0.08
			if n % 3 == 0:
				spine(foot, (tip - foot).normalized(), foot.distance_to(tip), 0.09, 0.0)
			else:
				var wood := lin("6f563f").lerp(lin("957a5a"), rng.randf())
				limb([foot, foot.lerp(tip, 0.5) + o * 0.05, tip], [0.06, 0.05, 0.02], [wood, wood, wood], 5, 0)
	return done()

## Where a stolen egg lies in the mound, in the mound's own space: in the mouth of the pit, where the gate shows it.
func held_egg(gate: float) -> Transform3D:
	var p := Vector3(sin(gate + 0.25), 0, cos(gate + 0.25)) * 0.9
	p.y = gy(p.x, p.z) + 0.13
	return Egg.lying(p, gate + 1.2, 0.36)     # nearly upright in its straw, as in the player's own nest: that is how an egg is known there

# ---- homes that had nothing ----------------------------------------------------------------------------------------------------------------------------------

## Zanco dances with its feet (lore zanco.c2): beaten earth in rings, the stones it kicks out lying round it, a pale salt stone to lick.
func stamping_ground() -> ArrayMesh:
	for n in n_of(46):
		var a := TAU * n / n_of(46) + rng.randf_range(-0.06, 0.06)
		var r := 2.35 + rng.randfn(0.0, 0.14)
		var s := rng.randf_range(0.05, 0.15)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		p.y = gy(p.x, p.z) + s * 0.3
		ball(p, Vector3(s * 1.25, s * 0.75, s), lin("8a8276").lerp(lin("5e5750"), rng.randf()), EARTH, 0.35, 7, 4)
	var salt := Vector3(1.25, 0, -1.1)
	salt.y = gy(salt.x, salt.z) + 0.12
	ball(salt, Vector3(0.36, 0.3, 0.3), lin("bdb6aa"), BONE, 0.35, 10, 7)
	ball(salt + Vector3(0.33, -0.05, 0.14), Vector3(0.17, 0.15, 0.16), lin("b1a99c"), BONE, 0.35, 8, 5)
	for n in 22:                     # two-toed prints, deep and dark
		var a := n * 2.4
		var r := 0.5 + 1.6 * sqrt(float(n) / 22.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		var yaw := a + PI * 0.5
		for s: float in [-1.0, 1.0]:
			var o := Vector3(sin(yaw), 0, cos(yaw))
			var c := p + o.cross(Vector3.UP) * 0.045 * s
			var a0 := c - o * 0.09
			var b0 := c + o * 0.11 + o.cross(Vector3.UP) * 0.02 * s
			a0.y = gy(a0.x, a0.z) + 0.045
			b0.y = gy(b0.x, b0.z) + 0.045
			strand([a0, a0.lerp(b0, 0.6), b0], [Vector3.UP, Vector3.UP, Vector3.UP], 0.035, lin("33271c"), true, 0.5)
	return done()

## Garfio breaks bones where it sleeps: a bed of torn grass, and what is left of its meals pushed to the edge.
func lair() -> ArrayMesh:
	_bed(Vector2.ZERO, 1.35, lin("3c3322"), 0.0, "huecos")
	for n in n_of(13):
		var a := rng.randf_range(0.7, TAU - 0.7)
		var r := rng.randf_range(1.55, 2.3)
		var yaw := rng.randf() * TAU
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		p.y = gy(p.x, p.z) + 0.07
		var e := p + Vector3(sin(yaw), 0, cos(yaw)) * rng.randf_range(0.25, 0.7)
		e.y = gy(e.x, e.z) + 0.08
		bone(p, e, rng.randf_range(0.03, 0.05))
	for n in 6:                      # a rib cage still standing in its line
		var x := -0.55 + n * 0.22
		for s: float in [-1.0, 1.0]:
			var foot := Vector3(x, 0, -1.9 + s * 0.36)
			foot.y = gy(foot.x, foot.z) - 0.04
			var hgt := 0.62 - 0.05 * absf(n - 2.0)
			rib(foot, Vector3(x + 0.05, foot.y + hgt, -1.9 + s * 0.05), foot + Vector3(0, hgt * 0.95, s * 0.2), 0.036)
	bone(Vector3(-0.75, gy(-0.75, -1.9) + 0.56, -1.9), Vector3(0.75, gy(0.75, -1.9) + 0.5, -1.9), 0.045)
	var sp := Vector3(1.3, 0, -1.55)
	sp.y = gy(sp.x, sp.z) + 0.14
	skull(sp, 0.9, 1.1)
	return done()
