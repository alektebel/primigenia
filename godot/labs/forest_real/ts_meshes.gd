class_name TSMeshes
extends RefCounted
## Unit-height seeded trees. UV2.y: bark=1, leaf card=0, solid clump=-1.
## Art starting values, judged by WL-T1; no gameplay data.
static func limb(b: FRMeshes.MB, start: Vector3, end: Vector3, radius: float, sides: int) -> void:
	var axis := (end - start).normalized()
	var u := axis.cross(Vector3.FORWARD).normalized()
	var v := axis.cross(u).normalized()
	for k in sides:
		var a := TAU * k / sides
		var aa := TAU * (k + 1) / sides
		var d := u * cos(a) + v * sin(a)
		var e := u * cos(aa) + v * sin(aa)
		var i := b.vert(start + d * radius, d, Color(0.7, 1, 0), Vector2(float(k) / sides, 0))
		var j := b.vert(start + e * radius, e, Color(0.7, 1, 0), Vector2(float(k + 1) / sides, 0))
		var l := b.vert(end + e * radius * 0.35, e, Color(0.7, 1, 0), Vector2(float(k + 1) / sides, end.y * 12))
		var m := b.vert(end + d * radius * 0.35, d, Color(0.7, 1, 0), Vector2(float(k) / sides, end.y * 12))
		b.quad(i, j, l, m)

## Round 1 rework (reference match): crowns are flat value masses. Smooth solid clump cores carry all the
## colour; the only detail is small pointed leaf-tip cards that stand OUT of the surface, so they show at the
## outline and merge with the core inside (same soft normal, same bands). Pines are radiating needle fans.
static func _card(b: FRMeshes.MB, base: Vector3, axis: Vector3, side: Vector3, length: float, half: float, nrm: Vector3, kind: float) -> void:
	var start := b.v.size()
	b.vert(base - side * half, nrm, Color(0.85, kind, 0), Vector2(0, 1))
	b.vert(base + side * half, nrm, Color(0.85, kind, 0), Vector2(1, 1))
	b.vert(base + axis * length + side * half, nrm, Color(0.85, kind, 0), Vector2(1, 0))
	b.vert(base + axis * length - side * half, nrm, Color(0.85, kind, 0), Vector2(0, 0))
	b.quad(start, start + 1, start + 2, start + 3)

static func _soft(pos: Vector3, local: Vector3, whole: Vector3, amount: float = 0.75) -> Vector3:
	return local.lerp((pos - whole).normalized(), amount).normalized()

static func _core(b: FRMeshes.MB, c: Vector3, radius: Vector3, sub: int, whole: Vector3, amount: float = 0.75) -> void:
	FRMeshes._icosphere(sub)
	var base := b.v.size()
	for d in FRMeshes._ico_v:
		var p: Vector3 = c + d * radius
		b.vert(p, _soft(p, d, whole, amount), Color(0.8, -1, 0), Vector2.ZERO)
	for i in range(0, FRMeshes._ico_i.size(), 3):
		b.tri(base + FRMeshes._ico_i[i], base + FRMeshes._ico_i[i + 1], base + FRMeshes._ico_i[i + 2])

static func tree(seed_: int, detail: int, pine: bool, bush: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := FRMeshes.MB.new()
	if detail == 0:
		for k in 3:
			var a := k * PI / 3.0
			var side := Vector3(cos(a),0,sin(a)) * (0.30 if pine else 0.43)
			var start := b.v.size()
			for q in [Vector2(-1,0),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
				var p: Vector3 = side * q.x + Vector3(0,q.y,0)
				b.vert(p,(p-Vector3(0,0.65,0)).normalized(),Color(0.8,-2,0),Vector2(q.x*0.5+0.5,1-q.y))
			b.quad(start,start+1,start+2,start+3)
		return b.mesh()
	if not bush:
		limb(b, Vector3.ZERO, Vector3(0, 0.96 if pine else 0.65, 0), 0.019 if pine else 0.016, 6 if detail > 0 else 4)
	if pine:
		_pine(b, rng, detail)
	else:
		_broad(b, rng, detail, bush)
	return b.mesh()

static func _pine(b: FRMeshes.MB, rng: RandomNumberGenerator, detail: int) -> void:
	var whole := Vector3(0, 0.66, 0)
	var tiers := 9 if detail == 2 else 5
	for k in tiers:
		var t := float(k) / (tiers - 1)
		var y := 0.40 + t * 0.55
		var reach := lerpf(0.185, 0.045, pow(t, 0.9))
		var rot := rng.randf() * TAU
		var c := Vector3(0, y, 0)
		_core(b, c, Vector3(reach * 0.34, 0.04, reach * 0.34), 1 if detail == 2 else 0, whole, 0.6)
		var n := (7 if detail == 2 else 3) if k < tiers - 1 else 3
		for j in n:
			var a := rot + TAU * j / n + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x)
			var half := reach * rng.randf_range(0.85, 1.05)
			# drooping fan, 45 degrees, and (every other one) an upright fan seen from the side
			var axis := (out * 0.72 - Vector3.UP * 0.62).normalized()
			var centre := c + out * reach * 0.45
			_card(b, centre - axis * half, axis, side, half * 2.0, half, _soft(centre, (out * 0.5 + Vector3.UP * 0.85).normalized(), whole, 0.45), 0.0)
			if j % 2 == 0 and (detail == 2 or j == 0):
				var a2 := a + 0.8
				var out2 := Vector3(cos(a2), 0, sin(a2))
				var centre2 := c + out2 * reach * 0.4 + Vector3.UP * 0.01
				_card(b, centre2 - out2 * half * 0.8, out2, Vector3.UP, half * 1.6, half * 0.9, _soft(centre2, (out2 * 0.6 + Vector3.UP * 0.5).normalized(), whole, 0.45), 0.0)

static func _broad(b: FRMeshes.MB, rng: RandomNumberGenerator, detail: int, bush: bool) -> void:
	var whole := Vector3(0, 0.70, 0)
	var count := 5 if bush else 7
	var clumps: Array = []
	for k in count:
		var angle := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var c := Vector3(cos(angle) * 0.27, 0.58 + rng.randf() * 0.24, sin(angle) * 0.27)
		var radius := Vector3(0.17, 0.15, 0.17)
		if k == count - 1 and not bush:
			c = Vector3(0, 0.88, 0)
			radius = Vector3(0.15, 0.13, 0.15)
		if bush:
			c *= Vector3(1.5, 0.55, 1.5)
			radius *= Vector3(1.2, 0.8, 1.2)
		clumps.append([c, radius])
		if k < 4 and not bush:
			limb(b, Vector3(0, c.y * 0.58, 0), c, 0.014, 4)
		_core(b, c, radius * 0.9, 1 if detail == 2 else 0, whole, 0.4)
	var tips := (50 if detail == 2 else 14)
	if bush: tips = 24 if detail == 2 else 10
	for cl in clumps:
		var c: Vector3 = cl[0]
		var radius: Vector3 = cl[1]
		var off := rng.randf() * TAU
		for j in tips:
			var yy := 1.0 - 2.0 * (j + 0.5) / tips
			var a := j * 2.39996 + off
			var d := Vector3(cos(a) * sqrt(1 - yy * yy), yy, sin(a) * sqrt(1 - yy * yy))
			var base := c + d * radius * 0.82
			var axis := (d + Vector3(0, 0.12, 0)).normalized()
			var tangent := d.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
			var length := 0.056 * rng.randf_range(0.8, 1.3)
			if bush: length *= 0.75
			var nrm := _soft(base, d, whole, 0.4)
			_card(b, base, axis, tangent, length, length * 0.95, nrm, 0.0)

## Broadleaf tip card: three pointed leaves fanned from the base, a brush tip. Alpha only; the colour is flat.
static func texture(pine: bool) -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2((x + 0.5) / 128.0, (y + 0.5) / 128.0)
			var inside := false
			if pine:
				# needle star: lines radiating from the centre, bending down, plus a solid hub
				var q := p - Vector2(0.5, 0.5)
				var r := q.length()
				var ang := atan2(q.y, q.x)
				if r < 0.09: inside = true
				var nn := 17.0
				var idx := roundf(ang / TAU * nn)
				var a2 := idx * TAU / nn
				var len := 0.34 + 0.13 * fposmod(sin(idx * 12.9898) * 43758.5, 1.0)
				# bend: needles sag toward +y (down on the card)
				var bent := q - Vector2(0, 0.30 * r * r)
				var ra := bent.length()
				var ang2 := atan2(bent.y, bent.x)
				var idx2 := roundf(ang2 / TAU * nn)
				var d2 := absf(wrapf(ang2 - idx2 * TAU / nn, -PI, PI)) * ra
				var w := 0.026 * (1.0 - ra / len) + 0.004
				if ra < len and d2 < w: inside = true
			else:
				for k in 3:
					var a := (k - 1) * 0.75
					var dir := Vector2(sin(a), -cos(a))
					var base := Vector2(0.5, 0.97)
					var qv := p - base
					var along := qv.dot(dir)
					var across := absf(qv.dot(Vector2(-dir.y, dir.x)))
					var len := 0.95 if k == 1 else 0.78
					var t := along / len
					if t > 0.0 and t < 1.0 and across < 0.19 * sin(PI * pow(t, 0.6)): inside = true
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if inside else 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func far_texture(pine: bool) -> ImageTexture:
	var img := Image.create(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2((x+0.5)/128.0,(y+0.5)/128.0)
			var inside := false
			for k in 8:
				var t := k/7.0
				var center := Vector2(0.5 + sin(k*2.4)*0.13,0.12+t*0.43)
				var radius := Vector2(0.25,0.17)
				if pine:
					center = Vector2(0.5+sin(k*2.4)*0.05,0.10+t*0.48)
					radius = Vector2(0.12+t*0.28,0.105)
				if ((p-center)/radius).length() < 1.0: inside = true
			var trunk := absf(p.x-0.5) < 0.038 and p.y > 0.43
			img.set_pixel(x,y,Color(0 if trunk and not inside else 1,1,1,1 if inside or trunk else 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
