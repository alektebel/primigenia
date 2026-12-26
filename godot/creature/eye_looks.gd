extends RefCounted
## Visual starting values, checked by tools/eval/looks/eyes.json. No genome writes.
const Fit := preload("res://creature/part_proportions.gd")
const Mouth := preload("res://creature/mouth_looks.gd")
const BY_NAME := {
	"Rondo": "bar", "Zanco": "bar", "Espinodo": "slit", "Garfio": "slit",
	"Acechalunas": "slit", "Babosa": "w", "Merodeador": "slit", "Hatchling": "round",
	"Starter A: Grazer-hunter": "bar", "Starter B: Lean runner": "round",
	"Starter C: Armoured sprawler": "w", "Starter D: Knuckle-walker": "round",
	"Starter E: First loop": "round",
}
## Eyes a species is born with (owner 2026-12-23: "put eyes on our creature btw"). The genome still has no eye part (A244: the first body is a mouth and legs, every
## other part is the player's to add), so the sim, the budget and the editor's part list do not know them. Any eye part the player adds takes their place.
## It is only a fallback: the numbers are those of the real part the integration branch puts in the starter's genome (eb7f03cb), and with that part there this pair is not drawn.
const NATIVE := {"Starter E: First loop": {"type": "ojo", "t": .95, "ang": 1.0, "size": .208, "level": 1, "tier": 0}}
const EYE_TYPES := ["ojo", "tallo", "eye_triad", "eye_stalk"]

static func native_of(genome: Dictionary) -> Array:
	var pair = NATIVE.get(preload("res://creature/craneo.gd").species(genome))
	if pair == null or genome["parts"].any(func(p): return p["type"] in EYE_TYPES):
		return []
	return [pair]

const KINDS := ["round", "slit", "bar", "w"]
const IRIS := .84
const SINK := .26
## Rest aperture in globe radii: upper lid margin just at the top of the iris (IRIS = .84), lower margin at the bottom of it. The lids then cover
## 16 % of the globe's height, the owner's/coordinator's 10-25 % for round-eyed creatures (2026-12-21). Starting values, see tools/eval/looks/eyes.json.
const REST_TOP := .84
const REST_BOTTOM := .84
## Extra opening of the margins in the alert pose (listen, observe), in radii.
const ALERT_OPEN := .10

## The face of a species seen this near (cinematics critic, 2026-12-23): sink = globe radii it sits deeper than SINK, top / bottom = its lids at rest (they cut the iris: that is what
## gives an expression, and leaves `alert` something to open), alert = how much the lids can draw back, light = its iris lighter, rim = the skin round it darker, so it reads among
## the spots. It goes with the species, for whatever eye part the genome has. STARTING VALUES judged on the head stills (game/tests/cine_head.gd).
const STYLE := {"Starter E: First loop": {"sink": .24, "top": .56, "bottom": .74, "alert": .30, "light": .42, "rim": .5},
	# slant: how much lower the lid is at the nose. Lower there is a frown; a hippo's and a cow's eye droops at the outer corner, and the big gentle one was read as angry (owner 2026-12-24).
	"Rondo": {"top": .66, "bottom": .84, "slant": -.30, "alert": .24, "light": .25, "rim": .25}}

static func style(bio: Dictionary) -> Dictionary:
	return STYLE.get(preload("res://creature/craneo.gd").species(bio), {})

static func frame(c, p: Dictionary, index: int, side: int, mount: Transform3D) -> Dictionary:
	var xf := mount
	# The welded cap slopes more steeply than the ring behind it.
	var lift := -.09 if c._weld_half > 0 and p.t >= c.HEAD_T else 0.0
	# Limit the yaw correction on arbitrary editor mounts. A rear-facing
	# or dorsal eye must still look out through the skin it was dropped on.
	var target := Vector3(.79 * side, .07, .84).normalized()
	if xf.basis.z.dot(target) < .15:
		target = xf.basis.z
	var axis := xf.basis.z.slerp(target, .64 if p.type == "ojo" else .91)
	var right := Vector3.UP.cross(axis).normalized()
	var view := Basis.IDENTITY
	if right.length_squared() > .001:
		view = xf.basis.inverse() * Basis(right, axis.cross(right), axis)
	return {"view": view, "side": side, "mount": xf, "offset": mount.affine_inverse() * xf,
		"surface": c._body_geo, "weld": c._weld_part >= 0, "lift": lift}


## Build in a gaze frame. The root stays at the editor hit minus its normal inset.
static func build(ex, p: Dictionary, radius: float, ctx: Dictionary) -> Node3D:
	var root := Node3D.new()
	var eye: Node3D = ex.maker._group(root, "eye")
	var stalk: bool = p.type != "ojo"
	var size := float(p.size)
	var r := Fit.stalk_eye_radius(radius, size) if stalk else Fit.eye_radius(radius, size, ex.look_of("ojo", "scale"))
	var view: Basis = ctx.get("view", Basis.IDENTITY)
	eye.basis = view
	eye.position = Vector3.BACK * (.015 + (float(ctx.get("lift", 0)) + (ex.look_of("ojo", "lift", 0.0) if not stalk else 0.0) - SINK - float(style(ex.mats.bio).get("sink", 0.0))) * r)
	if stalk:
		# Where the old parts put the tip, in the part frame: tallo (y = .35 L at z = L); the old eye_stalk glb (measured on Babosa, at its own
		# fit scale): y = -.47 z with the tip 2.5 head radii out.
		var old_glb: bool = p.type == "eye_stalk"
		var length := float(p.get("len", radius * (2.5 if old_glb else 2.9)))
		eye.position = Vector3(0, length * (-.47 if old_glb else .35), length)
		# The fit pass (part_proportions.fit) measures drawn extents. The cup and lids make them bigger than the old bare ball, which shrank the
		# whole eye (Zanco .78, Babosa .4 of the old size). Report the extents of the knob and the stalk as the old part measured them (cup width 2.3 r).
		root.set_meta("fit_extents", Vector3(2.3 * r, 2.3 * r, length + 1.13 * r))
	var bio: Dictionary = ex.mats.bio
	var kind := str(p.get("pupil", "auto"))
	if kind == "auto":
		kind = BY_NAME.get(bio.get("name", ""), bio.get("pupil", "round"))
	var gaze: Node3D = ex.maker._group(eye, "Gaze")
	var globe := CreatureGeo.sphere(r, 16 if ex.low else 32, 9 if ex.low else 17).rotate_x(PI / 2)
	for i in globe.pos.size():
		var v := globe.pos[i] / r
		# A shallow convex cornea. Disc UVs are authored before draw merging.
		globe.uv.append(Vector2(v.x, v.y) / IRIS if v.z >= 0 else Vector2(v.x, v.y).normalized() * 1.25)
		globe.pos[i].z += r * .075 * smoothstep(.52, 1.0, v.z)
	# Analytic normals keep the duplicated pole and longitude seam smooth.
	for i in globe.pos.size():
		var normal := globe.nrm[i]
		var t := clampf((normal.z - .52) / .48, 0, 1)
		normal.x *= 1.0 + .9375 * t * (1 - t)
		normal.y *= 1.0 + .9375 * t * (1 - t)
		globe.nrm[i] = normal.normalized()
	var iris: ShaderMaterial = ex.mats.iris_for(kind)
	var look := style(bio)
	if look.has("light") and not iris.has_meta("light"):
		iris.set_meta("light", true)
		for q in ["col_in", "col_out"]:
			iris.set_shader_parameter(q, (iris.get_shader_parameter(q) as Color).lerp(Color(.93, .66, .26), float(look.light)))
	var ball: MeshInstance3D = ex.piece(gaze, "Globe", globe, iris)
	ball.set_meta("eye_radius", r)
	var n := 16 if ex.low else 36
	var cheek := 1.0
	if ctx.get("weld", false):
		var mouth := preload("res://creature/fauces.gd").look_override
		cheek = Mouth.params(mouth if mouth != "" else str(bio.get("mouth", "starter"))).cheek
	var samples := {}
	ctx = ctx.merged({"top": look.get("top", REST_TOP), "bottom": look.get("bottom", REST_BOTTOM), "slant": look.get("slant", .085)})
	var rim := orbit(n, r, stalk, cheek, ctx, eye.transform, samples)
	var lid: MeshInstance3D = ex.piece(eye, "Lids", rim, "skin")
	lid.set_meta("smooth_skin", true)
	if not samples.is_empty():
		lid.set_meta("orbit_samples", samples)
	lid.set_meta("lid_segments", n)
	lid.set_meta("lid_radius", r)
	lid.set_meta("lid_look", Vector2(float(look.get("alert", ALERT_OPEN)), float(look.get("rim", 0.0))))
	root.set_meta("lid", lid)
	if NATIVE.has(preload("res://creature/craneo.gd").species(bio)):
		root.set_meta("gaze", gaze)   # this one looks about (action_rig.gd); on the rest the globe stays merged with its pair
	if stalk:
		var steps := 5 if ex.low else 9
		var sides := 8 if ex.low else 14
		var stem := CreatureGeo.alloc_tube(steps, sides)
		var points := []
		var widths := []
		for i in steps:
			var u := float(i) / (steps - 1)
			points.append(eye.position * u - Vector3.UP * eye.position.y * u * (1 - u) - Vector3.BACK * r * .55 * (1 - u))
			widths.append(r * (.64 - .34 * u + .18 * pow(u, 6)))
		stem.fill_tube(points, widths, sides, Vector3.RIGHT, false)
		rim.append(stem.apply_transform(eye.transform.affine_inverse()))
	eye.transform = ctx.get("offset", Transform3D.IDENTITY) * eye.transform
	return root

## Profile from the return under the free margin through the rolled lip and
## supraciliary arch to the cheek. The rear of a tentacle cup closes around the stem.
static func orbit(n: int, r: float, stalk: bool, cheek: float, ctx: Dictionary, local: Transform3D, samples: Dictionary) -> CreatureGeo:
	var geo := CreatureGeo.alloc_tube(10, n)
	var side := float(ctx.get("side", 1))
	var body: CreatureGeo = ctx.get("surface")
	var xf: Transform3D = ctx.get("mount", Transform3D.IDENTITY) * local
	var inv := xf.affine_inverse()
	var surface: TriangleMesh = ctx.get("triangles")
	var dir := local.basis.inverse() * Vector3.BACK
	for j in n:
		var a := TAU * j / n
		var x := cos(a)
		var y := sin(a)
		var top := maxf(y, 0)
		var bottom := maxf(-y, 0)
		var nasal := -x * side
		var tear := pow(maxf(nasal, 0), 10)
		var edge := Vector2(.88 * x - .06 * tear * side, (float(ctx.top) * top - float(ctx.bottom) * bottom) * (1 - .26 * x * x) - float(ctx.get("slant", .085)) * nasal)
		var z := sqrt(maxf(.01, 1 - edge.length_squared()))
		var lip := Vector3(edge.x, edge.y, z + .075 * smoothstep(.52, 1, z))
		var arch := Vector3(1.09 * x, .94 * y - float(ctx.get("slant", .085)) * .765 * nasal, .38 + .39 * top + .10 * bottom * cheek)
		var outside := Vector3(2.06 * x, y * (1.66 + .23 * top + .12 * cheek * bottom), -.28)
		if not stalk:
			outside -= dir * outside.dot(dir)
			outside -= dir * .48
		var roll := lip + Vector3(x * .04, y * .055, .048)
		var fold := roll.lerp(arch, .53)
		fold.z += .065
		var row := [lip * .94, lip, roll, fold, arch, arch.lerp(outside, .25), arch.lerp(outside, .56), arch.lerp(outside, .79), arch.lerp(outside, .93), outside]
		if stalk:
			for k in range(5, 10):
				var t := (k - 4) * .31
				row[k] = Vector3(1.14 * x * cos(t), 1.14 * y * cos(t), .34 - 1.49 * sin(t))
		else:
			row[5].z += .07 * top
			row[6].z -= .07
		for k in 10:
			geo.pos[k * n + j] = row[k] * r
	# Sample the welded triangles in the normal direction. The final rows
	# inherit their exact UVs, countershading and normals. Fall back to the
	# tangent skirt where a ray runs off the edge of a narrow head.
	if surface and not stalk:
		var axis := xf.basis * dir
		for i in range(5 * n, 10 * n):
			var point := xf * geo.pos[i]
			var hit := surface.intersect_segment(point + axis * r * 2.5, point - axis * r * 4)
			if hit.is_empty():
				continue
			var k := int(hit.face_index) * 3
			var a := body.idx[k]
			var b := body.idx[k + 1]
			var c := body.idx[k + 2]
			var w := Geometry3D.get_triangle_barycentric_coords(hit.position, body.pos[a], body.pos[b], body.pos[c])
			var normal := (body.nrm[a] * w.x + body.nrm[b] * w.y + body.nrm[c] * w.z).normalized()
			if normal.dot(axis) < .15:
				continue
			var weight := smoothstep(4, 8, i / n)
			var height: float = [.29, .13, .045, -.025, -.13][i / n - 5]
			geo.pos[i] = geo.pos[i].lerp(inv * hit.position + dir * r * height, weight)
			samples[i] = {"normal": inv.basis * normal, "weight": weight,
				"uv": body.uv[a] * w.x + body.uv[b] * w.y + body.uv[c] * w.z,
				"uv2": body.uv2[a] * w.x + body.uv2[b] * w.y + body.uv2[c] * w.z,
				"dd": body.skin[a * 4 + 3] * w.x + body.skin[b * 4 + 3] * w.y + body.skin[c * 4 + 3] * w.z}
	geo.compute_vertex_normals()
	for i in samples:
		geo.nrm[i] = geo.nrm[i].lerp(samples[i].normal, samples[i].weight).normalized()
	return geo

## Two normalized shapes share one skin draw. Both margins converge on the
## same slightly curved seam. The globe stays covered through the blink.
static func lid_mesh(geo: CreatureGeo, n: int, radius: float, look := Vector2(ALERT_OPEN, 0.0)) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes := []
	var colors := PackedColorArray()
	colors.resize(geo.pos.size())
	for i in geo.pos.size():
		var value: float = [.23, .29, .51, .91][i / n] if i < 4 * n else 1.0 - look.y * [1.0, .85, .5, .15, 0.0, 0.0][mini(i / n - 4, 5)]
		# Only the skirt follows the body's vertex displacement.
		colors[i] = Color(value, value, value, smoothstep(4, 8, i / n) if i < 10 * n else 0.0)
	for closed in [true, false]:
		mesh.add_blend_shape("Blink" if closed else "Alert")
		var pose := geo.clone()
		for j in n:
			var y := sin(TAU * j / n)
			var seam := (geo.pos[n + j].y + geo.pos[n + (n - j) % n].y) * .5
			for k in 4:
				var i := k * n + j
				var v := geo.pos[i]
				var delta := (seam - v.y - .04 * radius * y * y) if closed else look.x * radius * y
				v.y += delta * (.56 if k == 3 else 1.0)
				v.z = sqrt(maxf(0, geo.pos[i].length_squared() - v.x * v.x - v.y * v.y))
				if closed:
					var twin := geo.pos[k * n + (n - j) % n]
					var reach := maxf(geo.pos[i].length_squared(), twin.length_squared())
					v.z = sqrt(maxf(0, reach - v.x * v.x - v.y * v.y)) + radius * .044 * y * y
				pose.pos[i] = v
		pose.compute_vertex_normals()
		for i in range(5 * n, geo.pos.size()):
			pose.nrm[i] = geo.nrm[i]
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = pose.pos
		shape[Mesh.ARRAY_NORMAL] = pose.nrm
		shapes.append(shape)
	var arrays := geo.to_arrays()
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, CreatureGeo.SURFACE_FLAGS)
	return mesh
