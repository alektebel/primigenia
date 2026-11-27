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

static func tree(seed_: int, detail: int, pine: bool, bush: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := FRMeshes.MB.new()
	if detail == 0:
		for k in 3:
			var a := k * PI / 3.0
			var side := Vector3(cos(a),0,sin(a)) * (0.28 if pine else 0.43)
			var start := b.v.size()
			for q in [Vector2(-1,0),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
				var p: Vector3 = side * q.x + Vector3(0,q.y,0)
				b.vert(p,(p-Vector3(0,0.65,0)).normalized(),Color(0.8,-2,0),Vector2(q.x*0.5+0.5,1-q.y))
			b.quad(start,start+1,start+2,start+3)
		return b.mesh()
	limb(b, Vector3.ZERO, Vector3(0, 0.96 if pine else 0.65, 0), 0.022, 6 if detail > 0 else 4)
	var whole := Vector3(0, 0.70, 0)
	var count := (8 if detail == 2 else 6) if pine else 7
	if bush: count = 5
	for k in count:
		var angle := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var t := float(k) / (count - 1)
		var c: Vector3
		var radius: Vector3
		if pine:
			var reach := lerpf(0.16, 0.055, t)
			c = Vector3(cos(angle) * reach * 0.45, 0.44 + t * 0.5, sin(angle) * reach * 0.45)
			radius = Vector3(reach, 0.10, reach)
		else:
			c = Vector3(cos(angle) * 0.18, 0.61 + rng.randf() * 0.20, sin(angle) * 0.18)
			radius = Vector3(0.20, 0.19, 0.20)
		if bush:
			c *= Vector3(1.5, 0.55, 1.5)
			radius *= Vector3(1.2, 0.8, 1.2)
		if k < 4 and not bush and (detail == 2 or not pine):
			limb(b, Vector3(0, c.y * 0.58, 0), c, 0.010 if pine else 0.014, 4)
		# Smooth solid cores keep the scalloped silhouette coherent at distance.
		FRMeshes._icosphere(1 if detail == 2 else 0)
		var base := b.v.size()
		for d in FRMeshes._ico_v:
			var p := c + d * radius * 0.88
			var normal := d.lerp((p - whole).normalized(), 0.75).normalized()
			b.vert(p, normal, Color(0.8, -1, 0), Vector2.ZERO)
		for i in range(0, FRMeshes._ico_i.size(), 3):
			b.tri(base + FRMeshes._ico_i[i], base + FRMeshes._ico_i[i + 1], base + FRMeshes._ico_i[i + 2])
		if detail == 0: continue
		# Cards tiled over each ellipsoid, with transferred blob/crown normals.
		var cards := (16 if pine else 24) if detail == 2 else (2 if pine else 8)
		for j in cards:
			var yy := 1.0 - 2.0 * (j + 0.5) / cards
			var a := j * 2.39996 + angle
			var d := Vector3(cos(a) * sqrt(1 - yy * yy), yy, sin(a) * sqrt(1 - yy * yy))
			var p := c + d * radius
			var u := d.cross(Vector3.UP).normalized()
			var v := d.cross(u).normalized()
			var size := (0.070 if pine else 0.085) * rng.randf_range(0.85, 1.15)
			var start := b.v.size()
			for q in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
				var pos: Vector3 = p + (u * q.x + v * q.y) * size
				var nn: Vector3 = (pos - c).normalized().lerp((pos - whole).normalized(), 0.75).normalized()
				b.vert(pos, nn, Color(0.85, 0, 0), q * 0.5 + Vector2.ONE * 0.5)
			b.quad(start, start + 1, start + 2, start + 3)
	return b.mesh()

static func texture(pine: bool) -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2(x + 0.5, y + 0.5) / 64.0 - Vector2.ONE
			var a := atan2(p.y, p.x)
			var edge := 0.78 + 0.13 * sin(a * (19.0 if pine else 9.0))
			var inside := p.length() < edge
			if pine:
				inside = inside and (absf(sin(a * 19.0 + p.length() * 2.0)) < 0.60 or p.length() < 0.22)
			var shade := 0.88 + 0.12 * sin(p.x * 12 + p.y * 9)
			img.set_pixel(x, y, Color(shade, shade, shade, 1.0 if inside else 0.0))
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
