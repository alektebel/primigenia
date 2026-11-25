extends SceneTree
## section.gd <out.jpg> <body> [leg index] : two views of the thigh root, buried part red, outside part cream.
const Creatures := preload("res://creature/tools/realism_creatures.gd")
const CELL := Vector2i(480, 480)
const CLIP := "shader_type spatial;\nrender_mode cull_disabled, unshaded;\nuniform float zc = 0.0;\nuniform float clip_on = 1.0;\nuniform vec3 col = vec3(.6);\nuniform vec3 back = vec3(.45,.4,.35);\nuniform float alpha = 1.0;\nvarying vec3 wp;\nvarying vec3 wn;\nvoid vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL,0.0)).xyz); }\nvoid fragment(){ if (clip_on > .5 && wp.z > zc) discard; float l = .55 + .45*clamp(dot(wn, normalize(vec3(-.4,.7,.6))),0.,1.); ALBEDO = FRONT_FACING ? col * l : back; ALPHA = alpha; }\n"
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var gj = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/b_runner.json")) if a[1] == "b_runner" else Creatures.genome(a[1])
	var stage := CreaturePreview.new(self, CELL)
	var c := Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(JSON.stringify(gj))
	var l = null
	for m in c.legs:
		if m.side > 0 and (l == null or m.hip_local().z > l.hip_local().z):
			l = m
	var ring := CreatureFit.body_ring_positions(c)
	for m in c.legs:
		m.solve_local(m.hip_local() + m.rest_foot - Vector3(0, m.width * .6, 0), 0.0, 0.0, Basis())
	var hipw: Vector3 = l.hip_marker.global_position
	var sh := Shader.new()
	sh.code = CLIP
	var mk := func(col: Color, back: Color, clip: float, alpha: float) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("zc", hipw.z)
		m.set_shader_parameter("clip_on", clip)
		m.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
		m.set_shader_parameter("back", Vector3(back.r, back.g, back.b))
		m.set_shader_parameter("alpha", alpha)
		return m
	for ch in c.get_children():
		if ch != c.skeleton and ch is Node3D:
			ch.visible = false
	c.skeleton.get_parent().visible = true
	for e in c.parts:
		(e["node"] as Node3D).visible = false
	var body: MeshInstance3D = c.body_mesh
	var bodies := {}
	# root of the thigh: triangles split by the sdf of their centroid
	var nb := 0
	var nt := 0
	var vb := 0
	var vt := 0
	var tris_in: Array = []
	var tris_out: Array = []
	var ms := []
	CreatureFit._meshes(l.upper, ms)
	var buried_mats := []
	for mi in ms:
		var geo: CreatureGeo = mi.get_meta("geo")
		var vs := CreatureFit._verts(c, mi)
		var xf: Transform3D = mi.global_transform
		var sd := PackedFloat32Array()
		for i in vs.size():
			sd.append(CreatureFit.body_sdf(c, ring, vs[i]))
			vt += 1
			if sd[i] < 0.0:
				vb += 1
		var arrs := [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		var arro := [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		for t in range(0, geo.idx.size(), 3):
			var cs := (sd[geo.idx[t]] + sd[geo.idx[t + 1]] + sd[geo.idx[t + 2]]) / 3.0
			var dst = arrs if cs < 0.0 else arro
			nt += 1
			if cs < 0.0:
				nb += 1
			for k in 3:
				var vi: int = geo.idx[t + k]
				dst[0].append(xf * geo.pos[vi])
				dst[1].append((xf.basis * geo.nrm[vi]).normalized() if geo.nrm.size() > vi else Vector3.UP)
				dst[2].append(dst[0].size() - 1)
		for pair in [[arrs, Color(.9, .12, .1), Color(.9, .12, .1)], [arro, Color(.93, .88, .7), Color(.93, .88, .7)]]:
			if pair[0][0].size() == 0:
				continue
			var am := ArrayMesh.new()
			var ar := []
			ar.resize(Mesh.ARRAY_MAX)
			ar[Mesh.ARRAY_VERTEX] = pair[0][0]
			ar[Mesh.ARRAY_NORMAL] = pair[0][1]
			ar[Mesh.ARRAY_INDEX] = pair[0][2]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
			var inst := MeshInstance3D.new()
			inst.mesh = am
			inst.material_override = mk.call(pair[1], pair[2], 1.0, 1.0)
			inst.set_meta("pair", pair)
			stage.world_root.add_child(inst)
			buried_mats.append(inst)
	print("%s leg root: %d of %d upper-limb vertices inside the body skin; %d of %d triangles" % [a[1], vb, vt, nb, nt])
	var bm: ShaderMaterial = mk.call(Color(.55, .55, .58), Color(.4, .42, .46), 1.0, .4)
	body.material_override = bm
	var cells := []
	# view 1: cross-section at the hip plane, orthographic from +z
	stage.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.camera.size = l.upper_length * 3.2
	stage.camera.look_at_from_position(hipw + Vector3(0, 0, 6), hipw + Vector3(-l.upper_length * .6, -l.upper_length * .15, 0))
	cells.append(await stage.capture(self, 4))
	# view 2: the whole thing from the flank, body transparent, no cut
	stage.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	bm.set_shader_parameter("clip_on", 0.0)
	bm.set_shader_parameter("alpha", .28)
	for inst in buried_mats:
		(inst.material_override as ShaderMaterial).set_shader_parameter("clip_on", 0.0)
	stage.camera.fov = 40
	stage.camera.look_at_from_position(hipw + Vector3(l.upper_length * 2.2, l.upper_length * .2, l.upper_length * .9), hipw + Vector3(0, -l.upper_length * .35, 0))
	cells.append(await stage.capture(self, 4))
	var sheet := Image.create(CELL.x * 2, CELL.y, false, Image.FORMAT_RGB8)
	for i in 2:
		var im: Image = cells[i]
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
	sheet.save_jpg(a[0], .8)
	print("saved ", a[0])
	quit()
