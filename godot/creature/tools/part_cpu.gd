extends RefCounted
## Headless inspection only. Rasterise rest meshes with approximate lighting when no display is available.
var W := 480
var H := 360
var image := Image.create_empty(W, H, false, Image.FORMAT_RGB8)
var depth := PackedFloat32Array()
var tile: Image
var palette: Dictionary

func render(animal: Creature, camera: Camera3D, width := 480, height := 360) -> Image:
	W = width
	H = height
	image = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	image.fill(Color("374652"))
	depth.resize(W * H)
	depth.fill(0)
	palette = animal.genome.skin
	tile = CreatureTuring.image(animal.bio.seed, palette.pat)
	var focal := H * .5 / tan(deg_to_rad(camera.fov) * .5)
	for mi in animal.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.material_override == animal.materials.cornea:
			continue
		var xf: Transform3D = camera.global_transform.affine_inverse() * mi.global_transform
		var box: AABB = xf * mi.mesh.get_aabb()
		if box.position.z >= 0 or box.end.x < box.position.z * W * .5 / focal or box.position.x > -box.position.z * W * .5 / focal or box.end.y < box.position.z * H * .5 / focal or box.position.y > -box.position.z * H * .5 / focal:
			continue
		var a: Array = mi.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var sk: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var colors := PackedColorArray()
		var mat: Material = mi.material_override
		var shader: String = mat.shader.resource_path.get_file() if mat is ShaderMaterial else ""
		var iris := shader == "eye_iris.gdshader"
		var sun := camera.global_basis.inverse() * Vector3(.5, .8, .65).normalized()
		for i in points.size():
			var p := xf * points[i]
			var z := -1.0 / p.z if p.z < -.001 else -1.0
			points[i] = Vector3(W * .5 + p.x * focal * z, H * .5 - p.y * focal * z, z)
			var n := (xf.basis * normals[i]).normalized()
			var col := Color.WHITE
			if mat is StandardMaterial3D:
				col = mat.albedo_color
			elif iris:
				col = mat.get_shader_parameter("col_in")
			elif shader == "keratin.gdshader":
				col = mat.get_shader_parameter("root_col")
				col = col.lerp(mat.get_shader_parameter("tip_col"), smoothstep(.12, .98, uv[i].x))
			else:
				var dd := sk[i * 4 + 3]
				col = Color(palette.cA).lerp(Color(palette.cC), .67 * (1 - smoothstep(-.6, .3, dd)))
				if not uv.is_empty():
					var st := uv[i] * 48.0 / float(mat.get_shader_parameter("tur_tile"))
					var k := tile.get_pixel(posmod(int(st.y), 48), posmod(int(st.x), 48)).r
					col = col.lerp(Color(palette.cB), smoothstep(.52, .66, k) * smoothstep(-.4, .3, dd))
			if a[Mesh.ARRAY_COLOR] != null:
				col *= a[Mesh.ARRAY_COLOR][i]
			colors.append(col * (.55 + .52 * maxf(0, n.dot(sun)) + .29 * maxf(0, n.dot(Vector3(-.8, .4, -.5)))))
		var kind := int(mat.get_shader_parameter("pupil_kind")) if iris else -1
		for j in range(0, ids.size(), 3):
			var ia := ids[j]
			var ib := ids[j + 1]
			var ic := ids[j + 2]
			var a0 := points[ia]
			var b := points[ib]
			var c := points[ic]
			if minf(a0.z, minf(b.z, c.z)) <= 0:
				continue
			var ab := Vector2(b.x - a0.x, b.y - a0.y)
			var ac := Vector2(c.x - a0.x, c.y - a0.y)
			var det := ab.cross(ac)
			if det <= .001:
				continue
			var left := maxi(0, ceili(min(a0.x, b.x, c.x)))
			var right := mini(W - 1, floori(max(a0.x, b.x, c.x)))
			for y in range(maxi(0, ceili(min(a0.y, b.y, c.y))), mini(H, 1 + floori(max(a0.y, b.y, c.y)))):
				for x in range(left, right + 1):
					var d := Vector2(x - a0.x, y - a0.y)
					var v := d.cross(ac) / det
					var w := ab.cross(d) / det
					var u := 1 - v - w
					if minf(u, minf(v, w)) < 0:
						continue
					var z := u * a0.z + v * b.z + w * c.z
					if z <= depth[y * W + x]:
						continue
					depth[y * W + x] = z
					var col := colors[ia] * u + colors[ib] * v + colors[ic] * w
					if iris:
						var t := uv[ia] * u + uv[ib] * v + uv[ic] * w
						var axes: Vector2 = mat.get_shader_parameter("pupil_axes")
						if kind == 3:
							t.y -= .13*cos(t.x*8.7)
						col *= (1 - .8 * smoothstep(.72, 1, t.length())) * (.92 + .08 * sin(t.angle() * 57))
						if (t / axes).length() < 1:
							col = Color("101016")
					image.set_pixel(x, y, col)
	return image
