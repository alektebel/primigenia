extends Node3D
## The 3D look of the lab: grey-box ground, rocks, pond, the four empty anchors, blobs (capsule + nose cone), attack shapes drawn on the ground,
## projectiles. Blobs: red foe, blue you, green friend. A wind-up swells the blob and draws the shape in outline with a fill that grows to it; the
## active frames fill the shape; recovery greys the blob. No particles, no rig. It only reads the sim.

const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")

const BODY_H := 1.9
const TARGET_R := 0.6            # the radius an outline assumes for the body it must touch (the medium blob)
const LIFT := 0.07
const WINDUP_COLOR := Color(1.0, 0.82, 0.15, 0.95)
const FOE_FILL := Color(1.0, 0.25, 0.15, 0.55)
const OWN_FILL := Color(0.25, 0.65, 1.0, 0.55)
const SHIELD_FILL := Color(0.3, 0.9, 0.9, 0.4)
const RECOVERY_COLOR := Color(0.7, 0.7, 0.7, 0.35)

var sim
var nodes := {}                  # blob id -> {root, body, nose, mat, shadow}
var proj_nodes: Array = []
var shapes_mi: MeshInstance3D
var shapes_mesh := ImmediateMesh.new()
var anchors := {}
var fx = null                    # view/impact_fx.gd (the impact pass), set by the lab; null in the tests
var layout_root: Node3D          # the ground and the rocks: rebuilt when a scenario changes the layout (Arena.rev)
var layout_rev := -1

func build(s) -> void:
	sim = s
	_environment()
	_build_layout()
	_pond()
	_anchors()
	shapes_mi = MeshInstance3D.new()
	shapes_mi.name = "Shapes"
	shapes_mi.mesh = shapes_mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true            # the shapes show through the blobs and rocks: the low chase camera would hide the ground in front of you
	m.render_priority = 5
	shapes_mi.material_override = m
	shapes_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shapes_mi)

func _build_layout() -> void:
	if layout_root != null:
		layout_root.queue_free()
	layout_root = Node3D.new()
	layout_root.name = "Layout"
	add_child(layout_root)
	layout_rev = Arena.rev
	_ground()
	_rocks()

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.72, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = false          # software GL: no shadows; each blob has a disc under it
	add_child(sun)

func _ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(Arena.HALF * 2.0)
	var nz := int(Arena.layout_half_z * 2.0)
	for i in n:
		for j in nz:
			var x0 := -Arena.HALF + float(i)
			var z0 := -Arena.layout_half_z + float(j)
			var col := _ground_color(x0 + 0.5, z0 + 0.5, i, j)
			var p00 := Vector3(x0, Arena.ground_y(x0, z0), z0)
			var p10 := Vector3(x0 + 1, Arena.ground_y(x0 + 1, z0), z0)
			var p01 := Vector3(x0, Arena.ground_y(x0, z0 + 1), z0 + 1)
			var p11 := Vector3(x0 + 1, Arena.ground_y(x0 + 1, z0 + 1), z0 + 1)
			for tri in [[p00, p10, p01], [p10, p11, p01]]:
				for p in tri:
					st.set_color(col)
					st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	layout_root.add_child(mi)

func _ground_color(x: float, z: float, i: int, j: int) -> Color:
	var odd := ((i / 2) + (j / 2)) % 2 == 1
	var c := Color(0.42, 0.47, 0.40) if odd else Color(0.46, 0.51, 0.44)
	if x > Arena.SLOPE_X0:
		c = c.lerp(Color(0.60, 0.50, 0.38), 0.55)          # the slope reads brown
	return c

func _pond() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = float(Arena.POND[2])
	cyl.bottom_radius = float(Arena.POND[2])
	cyl.height = 0.04
	cyl.radial_segments = 40
	var mi := MeshInstance3D.new()
	mi.name = "Pond"
	mi.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.45, 0.8, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.2
	mi.material_override = m
	mi.position = Vector3(float(Arena.POND[0]), 0.03, float(Arena.POND[1]))
	add_child(mi)

func _rocks() -> void:
	for r in Arena.rock_rows():
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(r[2]) * 0.75
		cyl.bottom_radius = float(r[2])
		cyl.height = 2.4
		cyl.radial_segments = 10
		var mi := MeshInstance3D.new()
		mi.name = "Rock"
		mi.mesh = cyl
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.5, 0.5, 0.52)
		m.roughness = 1.0
		mi.material_override = m
		mi.position = Vector3(float(r[0]), 1.2, float(r[1]))
		layout_root.add_child(mi)

func _anchors() -> void:
	var root := Node3D.new()
	root.name = "Anchors"
	add_child(root)
	for k in Arena.ANCHORS:
		var n := Node3D.new()
		n.name = k
		n.position = Arena.ANCHORS[k]
		root.add_child(n)
		anchors[k] = n
	_tree(anchors["Canopy"])
	_soft_patch(anchors["DigGround"])
	_cliff(anchors["Cliff"])
	_air_marker(anchors["Air"])

func _mat(col: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

func _box(parent: Node3D, name: String, size: Vector3, pos: Vector3, col: Color, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col)
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi

## The Canopy anchor: a trunk and the branches of Arena.BRANCHES (a branch's colour shows its width: wide = pale, narrow = dark red)
func _tree(anchor: Node3D) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = Arena.TREE_R * 0.8
	cyl.bottom_radius = Arena.TREE_R
	cyl.height = Arena.TREE_H
	cyl.radial_segments = 14
	var trunk := MeshInstance3D.new()
	trunk.name = "Trunk"
	trunk.mesh = cyl
	trunk.material_override = _mat(Color(0.38, 0.26, 0.16))
	trunk.position = Vector3(0, Arena.TREE_H * 0.5, 0)
	anchor.add_child(trunk)
	var i := 0
	for br in Arena.BRANCHES:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var mid := (a + b) * 0.5 - Arena.TREE_POS
		var d := b - a
		var w := float(br.w)
		var narrow := clampf((1.8 - w) / 1.3, 0.0, 1.0)
		var col := Color(0.62, 0.50, 0.34).lerp(Color(0.55, 0.22, 0.14), narrow)
		_box(anchor, "Branch%d" % i, Vector3(w, 0.22, d.length()), Vector3(mid.x, float(br.h) - 0.11, mid.y), col, atan2(d.x, d.y))
		i += 1

## The DigGround anchor: a brown disc of soft ground that follows the slope.
func _soft_patch(anchor: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2(float(Arena.SOFT[0]), float(Arena.SOFT[1]))
	var r := float(Arena.SOFT[2])
	var n := 36
	var rings := 8
	for ri in rings:
		for k in n:
			var a0 := TAU * float(k) / float(n)
			var a1 := TAU * float(k + 1) / float(n)
			var r0 := r * float(ri) / float(rings)
			var r1 := r * float(ri + 1) / float(rings)
			var quad: Array = []
			for pr in [[r0, a0], [r1, a0], [r1, a1], [r0, a1]]:
				var p := c + Vector2(sin(pr[1]), cos(pr[1])) * float(pr[0])
				quad.append(Vector3(p.x - c.x, Arena.ground_y(p.x, p.y) + 0.035, p.y - c.y))
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for q in tri:
					st.set_color(Color(0.45, 0.30, 0.18) if (ri + k) % 2 == 0 else Color(0.50, 0.34, 0.21))
					st.add_vertex(quad[q])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "SoftGround"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	anchor.add_child(mi)

## The Cliff anchor: a wall along x at Arena.WALL_Z.
func _cliff(anchor: Node3D) -> void:
	var cx := (Arena.WALL_X0 + Arena.WALL_X1) * 0.5
	var wall := _box(anchor, "Wall", Vector3(Arena.WALL_X1 - Arena.WALL_X0, Arena.WALL_H, 0.5), Vector3(cx - anchor.position.x, Arena.WALL_H * 0.5, Arena.WALL_Z + 0.25 - anchor.position.z), Color(0.50, 0.47, 0.44))
	wall.name = "Wall"
	for k in 7:                                                  # a stripe every metre of height... every 1.2 m, to read height on the wall
		_box(anchor, "WallMark%d" % k, Vector3(Arena.WALL_X1 - Arena.WALL_X0, 0.06, 0.04), Vector3(cx - anchor.position.x, 1.2 * float(k + 1), Arena.WALL_Z - 0.01 - anchor.position.z), Color(0.30, 0.28, 0.27))

func _air_marker(anchor: Node3D) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.05
	cyl.height = anchor.position.y
	var mi := MeshInstance3D.new()
	mi.name = "AirPole"
	mi.mesh = cyl
	mi.material_override = _mat(Color(0.9, 0.9, 0.95, 1.0))
	mi.position = Vector3(0, -anchor.position.y * 0.5, 0)
	anchor.add_child(mi)

# ---- per frame -----------------------------------------------------------------------------------------------------

func _make_blob(b) -> Dictionary:
	var root := Node3D.new()
	root.name = "Blob%d" % b.id
	add_child(root)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = b.r
	cap.height = maxf(BODY_H * b.r / 0.6, b.r * 2.2)
	body.mesh = cap
	body.position.y = cap.height * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = b.color()
	mat.roughness = 0.8
	mat.emission_enabled = true
	mat.emission = Color(0, 0, 0)
	body.material_override = mat
	root.add_child(body)
	var nose := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = b.r * 0.38
	cone.height = b.r * 0.9
	nose.mesh = cone
	nose.rotation_degrees.x = 90.0
	nose.position = Vector3(0, cap.height * 0.62, b.r + cone.height * 0.35)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(0.98, 0.95, 0.85)
	nose.material_override = nmat
	root.add_child(nose)
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = b.r * 1.15
	disc.bottom_radius = b.r * 1.15
	disc.height = 0.02
	shadow.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0, 0, 0, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = smat
	shadow.position.y = 0.05
	root.add_child(shadow)
	var hline := MeshInstance3D.new()                          # a thin line from the blob down to its shadow
	var lc := CylinderMesh.new()
	lc.top_radius = 0.025
	lc.bottom_radius = 0.025
	lc.height = 1.0
	hline.mesh = lc
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(0.1, 0.1, 0.1, 0.9)
	hline.material_override = lmat
	hline.visible = false
	root.add_child(hline)
	var mound := MeshInstance3D.new()                          # what a dug-in blob looks like from above ground
	var sph := SphereMesh.new()
	sph.radius = b.r
	sph.height = b.r * 2.0
	mound.mesh = sph
	mound.material_override = _mat(Color(0.35, 0.24, 0.14))
	mound.visible = false
	root.add_child(mound)
	return {"root": root, "body": body, "nose": nose, "mat": mat, "h": cap.height, "shadow": shadow, "smat": smat, "line": hline, "mound": mound}

func sync() -> void:
	if layout_rev != Arena.rev:
		_build_layout()
	var live := {}
	for b in sim.blobs:
		live[b.id] = true
		if not nodes.has(b.id):
			nodes[b.id] = _make_blob(b)
		_sync_blob(b, nodes[b.id])
	for id in nodes.keys():
		if not live.has(id):
			nodes[id].root.queue_free()
			nodes.erase(id)
	_sync_projectiles()
	_sync_shapes()

func _sync_blob(b, n: Dictionary) -> void:
	var root: Node3D = n.root
	var gy := Arena.ground_y(b.draw_pos.x, b.draw_pos.y)
	root.position = Vector3(b.draw_pos.x, gy + b.z, b.draw_pos.y)
	root.rotation = Vector3(0.0, b.draw_yaw, -b.bank if b.alive else 0.0)
	# the shadow stays on the ground (smaller and fainter the higher the blob is) and a thin line joins it to the blob
	var sh: MeshInstance3D = n.shadow
	sh.global_position = Vector3(b.draw_pos.x, gy + 0.05, b.draw_pos.y)
	sh.global_rotation = Vector3.ZERO
	var hk := clampf(1.0 - b.z * 0.07, 0.4, 1.0)
	sh.scale = Vector3(hk, 1.0, hk)
	(n.smat as StandardMaterial3D).albedo_color = Color(0, 0, 0, 0.35 * hk)
	var ln: MeshInstance3D = n.line
	ln.visible = b.alive and b.z > 0.3
	if ln.visible:
		ln.global_position = Vector3(b.draw_pos.x, gy + b.z * 0.5, b.draw_pos.y)
		ln.global_rotation = Vector3.ZERO
		ln.scale = Vector3(1.0, b.z, 1.0)
	# underground / under water: the body is hidden; a foe shows a mound (if dig.foe_mound), you a dashed outline (drawn with the shapes)
	var mound: MeshInstance3D = n.mound
	root.visible = not bool(b.rs.get("gone", false))                 # a raider that left with an egg
	var hide_body: bool = b.under and b.alive
	mound.visible = false
	if hide_body and not Arena.in_water(b.draw_pos) and (b.team == "foe" and sim.tuning.get_i("dig.foe_mound") == 1 or b.move == "ambush"):
		mound.visible = true
		var grow := 1.0
		if b.move == "ambush" and b.phase == Blob.PH_WINDUP:
			grow = 0.5 + 1.1 * clampf(b.t / maxf(b.mv.windup_s, 0.01), 0.0, 1.0)
		mound.global_position = Vector3(b.draw_pos.x, gy - b.r * 0.35 * (2.0 - grow), b.draw_pos.y)
		mound.global_rotation = Vector3.ZERO
		mound.scale = Vector3(1.3 * grow, 0.45 * grow, 1.3 * grow)
	var body: MeshInstance3D = n.body
	var mat: StandardMaterial3D = n.mat
	var col: Color = b.color()
	var scale := 1.0
	var emit := Color(0, 0, 0)
	if not b.alive:
		col = Color(0.25, 0.25, 0.27)
		body.rotation_degrees = Vector3(0, 0, 90)
		body.position = Vector3(0, b.r, 0)
	else:
		body.rotation_degrees = Vector3.ZERO
		body.position = Vector3(0, n.h * 0.5, 0)
		if b.down > 0.0:
			body.rotation_degrees = Vector3(0, 0, 90)
			body.position = Vector3(0, b.r, 0)
		if b.move != "":
			var m: Dictionary = b.mv
			match b.phase:
				Blob.PH_WINDUP:
					var p := clampf(b.t / maxf(m.windup_s, 0.01), 0.0, 1.0)
					scale = 1.0 + 0.35 * p
					emit = Color(0.35, 0.28, 0.0) * p
					if m.kind in ["guard"]:
						scale = 1.0 - 0.1 * p
				Blob.PH_ACTIVE:
					emit = Color(0.4, 0.4, 0.36)
					scale = 1.12
				Blob.PH_RECOVERY:
					col = col.lerp(Color(0.55, 0.55, 0.55), 0.7)
		if b.stun > 0.0 or b.stagger > 0.0:
			col = col.lerp(Color(0.6, 0.5, 0.7), 0.6)
			body.position.x = sin(sim.time * 60.0) * 0.05
		if b.flash > 0.0:
			emit = Color(1, 1, 1)
		if b.burn > 0.0:
			emit = emit + Color(0.5, 0.2, 0.0)
		if b.invuln > 0.0:
			col = col.lerp(Color(1, 1, 1), 0.5)
	if b.alive:
		for r in sim.rules_on():                                    # a rule may swell, shake or glow a blob (the throw-off telegraph, an open foe ...)
			var o: Dictionary = r.body(sim, b)
			scale *= float(o.get("scale", 1.0))
			if o.has("emit"):
				emit = emit + (o.emit as Color)
			if o.has("shake"):
				body.position.x += sin(sim.time * 70.0) * float(o.shake)
				body.position.z += cos(sim.time * 53.0) * float(o.shake) * 0.6
	mat.albedo_color = col
	mat.emission = emit
	body.scale = Vector3(scale, scale, scale)
	if fx != null:
		fx.apply_body(b, body, n)                                   # impact pass: squash, stretch, the wind-up pull-back
	if b.rs.has("tv") and b.alive:                                  # a part of a big foe (the titan): a flat, raised or hidden grey-box
		var tv: Dictionary = b.rs.tv
		mat.albedo_color = Color(tv.col.r, tv.col.g, tv.col.b, 0.55 if b.rs.has("titan") else 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		body.scale.y = float(tv.h)
		body.position.y = float(tv.raise) + float(n.h) * 0.5 * float(tv.h)
		hide_body = hide_body or bool(tv.hide)
		n.nose.position.y = float(tv.raise) + float(n.h) * 0.62 * float(tv.h)
	n.nose.visible = b.alive and b.down <= 0.0 and not hide_body
	body.visible = not hide_body
	sh.visible = not hide_body

func _sync_projectiles() -> void:
	while proj_nodes.size() < sim.projs.size():
		var mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.22
		sph.height = 0.44
		mi.mesh = sph
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		add_child(mi)
		proj_nodes.append(mi)
	for i in proj_nodes.size():
		var mi: MeshInstance3D = proj_nodes[i]
		if i < sim.projs.size():
			var p: Dictionary = sim.projs[i]
			var owner = sim.blob_by_id(p.owner)
			mi.visible = true
			mi.position = Vector3(p.pos.x, Arena.ground_y(p.pos.x, p.pos.y) + float(p.get("y", 0.8)), p.pos.y)
			(mi.material_override as StandardMaterial3D).albedo_color = FOE_FILL.lightened(0.4) if owner != null and owner.team == "foe" else OWN_FILL.lightened(0.3)
		else:
			mi.visible = false

# ---- the shapes on the ground ------------------------------------------------------------------------------------------

func _y(p: Vector2) -> float:
	return Arena.ground_y(p.x, p.y) + LIFT

func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color, dy := 0.0) -> void:
	for p in [a, b, c]:
		shapes_mesh.surface_set_color(col)
		shapes_mesh.surface_add_vertex(Vector3(p.x, _y(p) + dy, p.y))

func _fill(poly: PackedVector2Array, col: Color, dy := 0.0) -> void:
	if poly.size() < 3:
		return
	var c := Vector2.ZERO
	for p in poly:
		c += p
	c /= float(poly.size())
	for i in poly.size():
		_tri(c, poly[i], poly[(i + 1) % poly.size()], col, dy)

func _ribbon(poly: PackedVector2Array, col: Color, w: float, closed := true, dy := 0.01) -> void:
	var n := poly.size()
	var last := n if closed else n - 1
	for i in last:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var d := (b - a)
		if d.length() < 0.001:
			continue
		var nrm := Vector2(d.y, -d.x).normalized() * w * 0.5
		_tri(a + nrm, a - nrm, b + nrm, col, dy)
		_tri(b + nrm, a - nrm, b - nrm, col, dy)

func _ring(c: Vector2, r: float, col: Color, w := 0.08) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		pts.append(c + Vector2(sin(a), cos(a)) * r)
	_ribbon(pts, col, w)

func _sync_shapes() -> void:
	shapes_mesh.clear_surfaces()
	shapes_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for b in sim.blobs:
		if not b.alive:
			continue
		if b.move != "":
			any = true
			_draw_move(b)
		if b.under:
			any = true
			_draw_under(b)
	for r in sim.rules_on():                                        # what the experience rules are doing (rules/<id>.gd draw)
		r.draw(self, sim)
		any = true
	if sim.style != null:
		sim.style.draw(self, sim)
		any = true
	if sim.bonding != null and sim.bonding.style_id != "":
		sim.bonding.draw_ground(self)
		any = true
	if fx != null:
		fx.draw(self)
	var p = sim.player
	if p != null and p.alive:
		var tg = sim.blob_by_id(p.target)
		if tg != null and tg.alive:
			var pr: float = 0.0 if fx == null or not fx.on() else fx.target_pulse
			_ring(tg.pos, tg.r + 0.35 + 0.3 * pr, Color(1, 0.95, 0.3, 0.9), 0.1 + 0.1 * pr)           # impact on: the ring pulses on each bite
			any = true
	# a surface needs at least one triangle (a rule may draw nothing): always add an invisible one
	_tri(Vector2(0, 0), Vector2(0, 0.001), Vector2(0.001, 0), Color(0, 0, 0, 0))
	shapes_mesh.surface_end()

## A dug-in or submerged blob: yours is a dashed outline on the ground, a foe's (when it is not shown as a mound) a ripple ring; under water both are cyan rings.
func _draw_under(b) -> void:
	var water: bool = Arena.in_water(b.pos)
	var col := Color(0.55, 0.9, 1.0, 0.95) if water else (Color(1.0, 1.0, 1.0, 0.95) if b.team != "foe" else Color(0.8, 0.55, 0.3, 0.9))
	var r: float = b.r + 0.25
	if water or b.team == "foe":
		_ring(b.pos, r, col, 0.07)
		return
	for i in 14:                                                 # dashes
		var a0 := TAU * float(i) / 14.0
		var a1 := a0 + TAU / 14.0 * 0.55
		var seg := PackedVector2Array([b.pos + Vector2(sin(a0), cos(a0)) * r, b.pos + Vector2(sin(a1), cos(a1)) * r])
		_ribbon(seg, col, 0.09, false)

## The colours of a wind-up wedge: the lab's yellow, or (impact on, a foe's) the growing orange wedge that turns bright in its last 100 ms.
func _wedge(b, prog: float) -> Dictionary:
	if fx != null and fx.on() and b.team == "foe":
		return fx.wedge(b, prog)
	return {"fill": Color(WINDUP_COLOR, 0.28), "edge": WINDUP_COLOR, "w": 0.09}

func _draw_move(b) -> void:
	var m: Dictionary = b.mv
	var own: bool = b.team != "foe"
	var fill := OWN_FILL if own else FOE_FILL
	var kind: String = m.kind
	var prog := clampf(b.t / maxf(m.windup_s, 0.01), 0.0, 1.0)
	if kind == "drop":
		kind = "circle"                                          # a drop attack's shape is the circle on the ground below the blob
	match kind:
		"cone", "back_cone", "circle":
			var full := Shapes.outline(kind, b.pos, b.yaw, m.reach, m.arc, TARGET_R)
			if b.phase == Blob.PH_WINDUP:
				var wc := _wedge(b, prog)
				_fill(Shapes.outline(kind, b.pos, b.yaw, m.reach, m.arc, TARGET_R, maxf(prog, 0.05)), wc.fill)
				_ribbon(full, wc.edge, wc.w)
			elif b.phase == Blob.PH_ACTIVE:
				_fill(full, fill)
				_ribbon(full, Color(1, 1, 1, 0.95), 0.1)
			else:
				_ribbon(full, RECOVERY_COLOR, 0.06)
		"dash":
			var lane_reach: float = m.reach
			var slope := float(m.lab.get("slope", 0.0))
			if slope > 0.0:                                      # a stoop or a leap ends where it reaches the ground: the lane stops there
				lane_reach = minf(lane_reach, (float(m.zA) if b.phase != Blob.PH_WINDUP else b.z) / slope)
			var lane := Shapes.outline("dash", b.pos, b.yaw if b.phase == Blob.PH_WINDUP else Shapes.yaw_of(b.dir), lane_reach, 0.0, b.r)
			if b.phase == Blob.PH_WINDUP:
				var part := Shapes.outline("dash", b.pos, b.yaw, lane_reach, 0.0, b.r, maxf(prog, 0.05))
				var wc2 := _wedge(b, prog)
				_fill(part, wc2.fill)
				_ribbon(lane, wc2.edge, wc2.w)
			elif b.phase == Blob.PH_ACTIVE:
				_fill(lane, fill)
				_ribbon(lane, Color(1, 1, 1, 0.95), 0.1)
			else:
				_ribbon(lane, RECOVERY_COLOR, 0.06)
		"projectile":
			var n := int(m.proj_count)
			for i in n:
				var a: float = b.yaw + float(m.proj_spread) * (float(i) - float(n - 1) * 0.5)
				var lane := Shapes.outline("line", b.pos, a, m.reach, 0.0, 0.18)
				if b.phase == Blob.PH_WINDUP:
					_fill(Shapes.outline("line", b.pos, a, m.reach, 0.0, 0.18, maxf(prog, 0.05)), Color(WINDUP_COLOR, 0.3))
					_ribbon(lane, WINDUP_COLOR, 0.07)
				elif b.phase == Blob.PH_ACTIVE:
					_fill(lane, fill)
				else:
					_ribbon(lane, RECOVERY_COLOR, 0.05)
		"guard":
			if b.phase == Blob.PH_ACTIVE or b.phase == Blob.PH_WINDUP:
				var arc: float = m.arc
				var col := SHIELD_FILL if b.phase == Blob.PH_ACTIVE else Color(SHIELD_FILL, 0.2)
				if arc >= TAU - 0.01:
					_ring(b.pos, b.r + 0.3, Color(SHIELD_FILL, 0.9), 0.14)
					var disc := PackedVector2Array()
					for i in 28:
						var a := TAU * float(i) / 28.0
						disc.append(b.pos + Vector2(sin(a), cos(a)) * (b.r + 0.3))
					_fill(disc, col)
				else:
					var poly := Shapes.outline("cone", b.pos, b.yaw, b.r + 0.9, arc, 0.0)
					_fill(poly, col)
					_ribbon(poly, Color(SHIELD_FILL, 0.95), 0.08)
		"dodge":
			var dst: Vector2 = b.pos + b.dir * m.reach
			var l := PackedVector2Array([b.pos, dst])
			_ribbon(l, WINDUP_COLOR if b.phase == Blob.PH_WINDUP else Color(1, 1, 1, 0.8), 0.12, false)
