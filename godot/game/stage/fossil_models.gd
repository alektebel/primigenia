extends RefCounted
## Fossil dimensions are metres, sized for FOS-1's 4–8 m viewing distance.
## Each cached mesh has a stone surface and a bone surface with baked vertex colour.
enum Form { SHELL, RIBS, SPINE, SKULL, CLAW }
static var _meshes := {}
static var _materials := {}
var surface := SurfaceTool.new()
var pigment := Color.WHITE
## The island's sun (4.4) and ambient (1.5) are tuned for the shader-lit world; a StandardMaterial3D at texture-like
## albedo clips to white there. Gains bring vertex albedo to the rock range of the island props (about 0.18 to 0.30 linear).
var gain := 0.5

static func form_for(find: Dictionary) -> Form:
	if find.get("clue") == "spined_fossil":
		return Form.SPINE
	if find.get("clue") == "quill_wounds":
		return Form.RIBS
	if int(find.kind) == 3:
		return Form.SHELL
	# Old carcasses occupy every other id. Alternate jaw and manus among them.
	return Form.SKULL if posmod(int(find.id), 4) >= 2 else Form.CLAW

static func mesh_for(find: Dictionary) -> ArrayMesh:
	var form := form_for(find)
	if not _meshes.has(form):
		_meshes[form] = new()._build(form)
	return _meshes[form]

func _begin(kind: String) -> void:
	if not _materials.has(kind):
		var mat := StandardMaterial3D.new()
		mat.resource_name = kind
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.97
		mat.metallic_specular = 0.15
		_materials[kind] = mat
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_materials[kind])

func _finish(mesh: ArrayMesh, surface_name: String) -> void:
	surface.index()
	surface.generate_normals()
	surface.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count() - 1, surface_name)

func _vertex(p: Vector3) -> void:
	# Silt in the buried surfaces, patchy mineral staining on the exposed ridges.
	var stain := 0.08 * sin(p.x * 17 + p.z * 9) + 0.045 * cos(p.y * 19 - p.z * 28)
	surface.set_color(Color(pigment.r * gain, pigment.g * gain, pigment.b * gain).darkened(clampf(0.19 - p.y * 0.48 + stain, 0.0, 0.36)))
	surface.add_vertex(p)

func _triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	_vertex(a)
	_vertex(b)
	_vertex(c)

# Joined elliptical cross sections. Radii can swell at joints, flatten into a
# blade, or taper to a chipped tip. Plane normal stays fixed along curved paths.
func _sweep(path: Array, widths: Array, depths: Array, guide: Vector3, sides := 7, aperture_depth := 0.0) -> void:
	var previous := PackedVector3Array()
	for i in path.size():
		var tangent: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		var v := (guide - tangent * guide.dot(tangent)).normalized()
		var u := v.cross(tangent)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			ring.append(path[i] + u * cos(a) * widths[i] + v * sin(a) * depths[i])
		for j in sides:
			var k := (j + 1) % sides
			if i > 0:
				_triangle(previous[j], ring[j], previous[k])
				_triangle(previous[k], ring[j], ring[k])
			if i == 0:
				_triangle(path[i], ring[j], ring[k])
			elif i == path.size() - 1:
				if aperture_depth > 0.0:
					# Recess the open mouth of the last shell chamber.
					var rim_colour := pigment
					pigment = Color("7c6b55")
					_vertex(path[i] - tangent * aperture_depth)
					pigment = rim_colour
					_vertex(ring[k])
					_vertex(ring[j])
				else:
					_triangle(path[i], ring[k], ring[j])
		previous = ring

func _stone(form: Form) -> void:
	# Fractured bedding plane with a chipped edge and a lighter upper stratum.
	var rim := [Vector2(-0.88, -0.23), Vector2(-0.64, -0.45), Vector2(-0.13, -0.48),
		Vector2(0.41, -0.42), Vector2(0.77, -0.28), Vector2(0.84, 0.06),
		Vector2(0.56, 0.37), Vector2(0.12, 0.48), Vector2(-0.41, 0.41), Vector2(-0.76, 0.29)]
	var last := PackedVector3Array()
	for layer in 4:
		var ring := PackedVector3Array()
		for j in rim.size():
			var p: Vector2 = rim[j] * [0.93, 1.0, 0.97, 0.81][layer]
			if form == Form.SHELL:
				p *= Vector2(0.87, 1.28)
			var y: float = [-0.19, -0.035, 0.012, 0.075][layer] + 0.027 * sin(j * 3.1 + layer) + p.y * 0.06
			if form != Form.SHELL:
				# Broken, mostly buried matrix. Expose a different edge of each find.
				p.y *= 0.88 + 0.18 * cos(j * 2.2 + form)
				y -= 0.045 + 0.044 * sin(j + form)
			ring.append(Vector3(p.x, y, p.y))
		pigment = [Color("6a645a"), Color("726c61"), Color("9c9482"), Color("857e6e")][layer]
		for j in rim.size():
			var k := (j + 1) % rim.size()
			if layer > 0:
				_triangle(last[j], last[k], ring[j])
				_triangle(last[k], ring[k], ring[j])
			if layer == 3:
				_triangle(Vector3(0, 0.095, 0), ring[j], ring[k])
			elif layer == 0:
				_triangle(Vector3(0, -0.19, 0), ring[k], ring[j])
		last = ring

func _shell() -> void:
	var path := []
	var widths := []
	var depths := []
	for i in 89:
		var f := i / 88.0
		var a := 10.65 * f
		var radius := 0.041 * exp(2.38 * f)
		var rib := 1.0 + 0.15 * cos(0.5 * PI * i)
		path.append(Vector3(radius * cos(a), 0.125 + 0.042 * f, radius * sin(a)))
		widths.append(radius * 0.55 * rib)
		depths.append((0.031 + radius * 0.29) * rib)
	_sweep(path, widths, depths, Vector3.UP, 7, 0.10)

func _ribs() -> void:
	_sweep([Vector3(-0.70, 0.14, 0), Vector3(-0.38, 0.37, 0), Vector3(0.21, 0.40, 0.03), Vector3(0.69, 0.21, 0.03)],
		[0.06, 0.084, 0.078, 0.053], [0.06, 0.09, 0.08, 0.05], Vector3.UP)
	for i in 6:
		var x := -0.5 + 0.19 * i
		var arch := sin(PI * (i + 0.6) / 6.7)
		var h := 0.24 + 0.15 * arch
		for side: float in [-1.0, 1.0]:
			var w := side * (0.25 + 0.24 * arch)
			_sweep([Vector3(x, h, 0.018), Vector3(x + 0.022, h + 0.018, w * 0.44),
				Vector3(x + 0.065, h * 0.70, w * 0.87), Vector3(x + 0.13, 0.08, w), Vector3(x + 0.15, -0.035, w * 0.92)],
				[0.054, 0.044, 0.038, 0.03, 0.018], [0.067, 0.049, 0.038, 0.028, 0.013], Vector3.RIGHT, 6)

func _spine() -> void:
	for i in 8:
		var x := -0.72 + 0.195 * i
		var z := 0.12 * sin(i * 0.64)
		var h := 0.115 + 0.045 * sin(i * 0.46)
		var c := Vector3(x, h, z)
		_sweep([c + Vector3(-0.095, 0, 0), c, c + Vector3(0.095, 0, 0)],
			[0.12, 0.081, 0.118], [0.102, 0.073, 0.10], Vector3.UP)
		for s: float in [-1.0, 1.0]:
			_sweep([c, c + Vector3(-0.025, 0.052, s * 0.12), c + Vector3(0.035, 0.007, s * 0.24)],
				[0.054, 0.043, 0.018], [0.057, 0.04, 0.017], Vector3.RIGHT, 5)
		var tip: float = [0.13, 0.20, 0.54, 0.70, 0.59, 0.19, 0.14, 0.09][i]
		_sweep([c, c + Vector3(-0.012, tip * 0.48, 0.02), c + Vector3(0.095, tip, 0.03)],
			[0.10, 0.064, 0.009], [0.065, 0.041, 0.007], Vector3.BACK, 6)

func _skull() -> void:
	# Vault and tapered nasal bridge span two open orbits above the cheek bars.
	_sweep([Vector3(-0.61, 0.26, 0), Vector3(-0.44, 0.34, 0), Vector3(-0.24, 0.39, 0),
		Vector3(0.015, 0.36, 0), Vector3(0.26, 0.29, 0), Vector3(0.66, 0.20, 0)],
		[0.15, 0.32, 0.29, 0.17, 0.16, 0.09], [0.15, 0.21, 0.16, 0.065, 0.077, 0.055], Vector3.UP, 10)
	for s: float in [-1.0, 1.0]:
		# Orbital rim flares beyond the crown so the socket reads from above.
		_sweep([Vector3(-0.35, 0.42, s * 0.22), Vector3(-0.23, 0.44, s * 0.31),
			Vector3(-0.14, 0.41, s * 0.33), Vector3(-0.10, 0.33, s * 0.29)],
			[0.065, 0.046, 0.036, 0.018], [0.061, 0.044, 0.037, 0.016], Vector3.BACK, 6)
		_sweep([Vector3(-0.47, 0.30, s * 0.21), Vector3(-0.30, 0.21, s * 0.32), Vector3(-0.07, 0.19, s * 0.31),
			Vector3(0.11, 0.25, s * 0.20), Vector3(0.22, 0.29, s * 0.12)],
			[0.076, 0.063, 0.045, 0.055, 0.058], [0.10, 0.060, 0.043, 0.058, 0.064], Vector3.UP)
		_sweep([Vector3(-0.44, 0.21, s * 0.22), Vector3(-0.36, 0.10, s * 0.26),
			Vector3(-0.05, 0.075, s * 0.245), Vector3(0.33, 0.09, s * 0.13), Vector3(0.62, 0.11, s * 0.048)],
			[0.064, 0.077, 0.051, 0.041, 0.034], [0.08, 0.09, 0.052, 0.036, 0.03], Vector3.UP)
		for i in 5:
			var x := 0.19 + i * 0.093
			var tooth := Vector3(x, 0.255 - i * 0.015, s * (0.138 - i * 0.014))
			_sweep([tooth, tooth + Vector3(-0.023, -0.079, 0)], [0.033, 0.006], [0.027, 0.005], Vector3.BACK, 5)

func _claw() -> void:
	# Paired forearm shafts, then a splayed three-digit manus with recurved unguals.
	for s: float in [-1.0, 1.0]:
		_sweep([Vector3(-0.82, 0.025, s * 0.10), Vector3(-0.68, 0.12, s * 0.13),
			Vector3(-0.33, 0.17, s * 0.085), Vector3(-0.08, 0.14, s * 0.09)],
			[0.084, 0.09, 0.054, 0.089], [0.076, 0.094, 0.054, 0.085], Vector3.UP)
	for digit in 3:
		var s := digit - 1
		var base := Vector3(-0.09, 0.15, s * 0.091)
		var joint := Vector3(0.22, 0.15, s * 0.23)
		var knuckle := Vector3(0.43 - 0.045 * absf(s), 0.185, s * 0.34)
		_sweep([base, base.lerp(joint, 0.52), joint], [0.075, 0.05, 0.073], [0.073, 0.047, 0.070], Vector3.UP)
		_sweep([joint, joint.lerp(knuckle, 0.5), knuckle], [0.068, 0.048, 0.081], [0.058, 0.045, 0.076], Vector3.UP)
		pigment = Color("bcaa87")
		_sweep([knuckle, knuckle + Vector3(0.10, 0.038, s * 0.046), knuckle + Vector3(0.22, -0.016, s * 0.078),
			knuckle + Vector3(0.29, -0.14, s * 0.068)], [0.083, 0.071, 0.044, 0.008], [0.088, 0.082, 0.051, 0.008], Vector3.BACK)
		pigment = Color("d4c3a0")

func _build(form: Form) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name = Form.keys()[form].to_lower()
	gain = 0.5
	_begin("Stone")
	_stone(form)
	_finish(mesh, "Stone")
	_begin("Bone")
	gain = 0.55
	pigment = Color("d4c3a0")
	match form:
		Form.SHELL: _shell()
		Form.RIBS: _ribs()
		Form.SPINE: _spine()
		Form.SKULL: _skull()
		Form.CLAW: _claw()
	_finish(mesh, "Bone")
	return mesh
