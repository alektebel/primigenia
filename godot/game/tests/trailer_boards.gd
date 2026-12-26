extends "res://game/tests/cine_boards.gd"
# Stills for the trailer's storyboard (docs/plans/trailer.md): cine_boards.gd with the valley dressed in the trees the owner downloaded (owner 2026-12-25: "you have not updated trees or art to suit
# the ones we have downloaded"). A look test: nothing here ships and nothing is imported; the .glb files are read from outside the repo at run time.
#   godot ... --script res://game/tests/trailer_boards.gd -- boards=res://game/tests/trailer_boards.json out=<dir> trees=<folder of the .glb files> [only=a,b]
# On top of a cine_boards board: trees [[name, x, z, height m, turn deg], ...], tint, sun [turn, height, energy], dust [x, z, y, size m], full (no crop).
# All CC BY 4.0 (credit needed if they ship): "Big banyan tree", "Low poly big old tree" by iGauravRajput; "Tree low poly lowpoly" by 00amza;
# "Peak, cliff, mountain, rock" by Metazeon; "Gravel Rally tree pack" by deni_spa (a tree of it is written "pack:Beech (autumn)").
const FILES := {"banyan": "big_banyan_tree_3d_model_free.glb", "old": "low_poly_big_old_tree_3d_model_free.glb", "leafy": "tree_low_poly_lowpoly.glb",
	"peak": "peak_cliff_mountain_rock.glb", "pack": "gravel_rally_tree_pack_27_trees_3_seasons.glb"}
const TINT := {"leafy": Color(1.0, 0.92, 0.72), "banyan": Color(1.05, 0.86, 0.66), "old": Color(1.05, 0.95, 0.9), "peak": Color(1.0, 0.85, 0.74)}
var trees := ""
var kit := {}
var scenes := {}
var dressed := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("trees="): trees = a.substr(6)
	super()

## The .glb as [mesh with every part baked in, base at 0, height 1]; `one` keeps each child as its own mesh.
func _load(tree: String) -> Array:
	if kit.has(tree):
		return kit[tree]
	var file := tree.get_slice(":", 0)
	if not scenes.has(file):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(trees + "/" + FILES[file], st) != OK:
			push_error("no tree " + tree)
			return []
		scenes[file] = doc.generate_scene(st)
		scenes[file].visible = false
		root.add_child(scenes[file])
	var top: Node = scenes[file]
	if tree.contains(":"):
		for n in top.find_children("*", "Node3D", true, false):
			if String(n.name).begins_with(tree.get_slice(":", 1)) and n.get_child_count() > 0:
				top = n
				break
	var out_list: Array = []
	var by := {}
	var parts := top.find_children("*", "ImporterMeshInstance3D", true, false) + top.find_children("*", "MeshInstance3D", true, false)
	for n in parts:
		by.get_or_add(parts.find(n) if tree == "leafy" else 0, []).append(n)
	for k in by:
		var box := AABB()
		var first := true
		for n in by[k]:
			var m: Mesh = n.mesh.get_mesh() if n.mesh is ImporterMesh else n.mesh
			var b: AABB = n.global_transform * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var foot := Vector2.ZERO
		var seen := 0
		for n in by[k]:
			var m: Mesh = n.mesh.get_mesh() if n.mesh is ImporterMesh else n.mesh
			for s in m.get_surface_count():
				for v: Vector3 in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					var w: Vector3 = n.global_transform * v
					if w.y < box.position.y + box.size.y * 0.06:
						foot += Vector2(w.x, w.z)
						seen += 1
		foot /= maxi(1, seen)
		var fix := Transform3D(Basis().scaled(Vector3.ONE / box.size.y), Vector3.ZERO) * Transform3D(Basis(), -Vector3(foot.x, box.position.y, foot.y))
		var tools := {}
		for n in by[k]:
			var m: Mesh = n.mesh.get_mesh() if n.mesh is ImporterMesh else n.mesh
			for s in m.get_surface_count():
				var mat: Material = m.surface_get_material(s)
				if not tools.has(mat):
					tools[mat] = SurfaceTool.new()
				tools[mat].append_from(m, s, fix * n.global_transform)
		var mesh := ArrayMesh.new()
		for mat in tools:
			var bm: BaseMaterial3D = mat.duplicate()
			bm.cull_mode = BaseMaterial3D.CULL_DISABLED
			bm.metallic = 0.0
			bm.roughness = 0.95
			bm.metallic_specular = 0.1
			if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or tree == "leafy":
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.35
			bm.normal_enabled = false
			var arr: Array = tools[mat].commit_to_arrays()
			bm.albedo_color = TINT.get(tree, Color.WHITE)
			bm.vertex_color_use_as_albedo = false
			if tree.contains(":") and arr[Mesh.ARRAY_COLOR] != null:      # the 27-tree pack keeps its colour in the points, with alpha 0; the forest's instances mix point colours up, so each part gets its mean
				var sum := Vector3.ZERO
				for c: Color in arr[Mesh.ARRAY_COLOR]:
					sum += Vector3(c.r, c.g, c.b)
				sum /= arr[Mesh.ARRAY_COLOR].size()
				bm.albedo_color = Color(sum.x, sum.y * 0.92, sum.z)
			for extra in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
				arr[extra] = null                      # the big tree's trunk has three texture layouts: with them the surface is refused
			if tree.contains("ine (") and bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				bm.albedo_color = Color(0.36, 0.31, 0.27)
				bm.albedo_texture = null
			if bm.albedo_texture != null:         # a picture read at run time has no smaller copies of itself: far leaves would glitter
				var img: Image = bm.albedo_texture.get_image()
				if img.is_compressed():
					img.decompress()
				if tree == "banyan" and bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					img.adjust_bcs(1.0, 1.0, 0.5)         # its leaves are a green nothing else in the valley has
				if tree.contains("ine ("):                    # the pack's pines: black needles and brick-red bark in this light
					img.adjust_bcs(1.0 if bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else 2.4, 1.0, 0.3)
				img.generate_mipmaps()
				bm.albedo_texture = ImageTexture.create_from_image(img)
			if tree == "leafy" or bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]      # leaves lit as one round crown, not as single cards
				var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in vv.size():
					if vv[i].y > 0.38:
						nn[i] = ((vv[i] - Vector3(0, 0.5, 0)).normalized() + Vector3(0, 0.45, 0)).normalized()
				arr[Mesh.ARRAY_NORMAL] = nn
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, bm)
		out_list.append(mesh)
		print("tree ", tree, " triangles ", mesh.get_faces().size() / 3, " surfaces ", mesh.get_surface_count(), " box ", mesh.get_aabb())
	if not tree.contains(":"):
		scenes[file].free()
		scenes.erase(file)
	kit[tree] = out_list
	return out_list

## A bush as the painted one sits in its unit box: from 0.18 up (paint_forest.gd S1_BOTTOM), about 0.55 high.
func _low(m: Mesh) -> Mesh:
	var out_mesh := ArrayMesh.new()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in vv.size():
			vv[i] = vv[i] * 0.55 + Vector3(0, 0.17, 0)
		arr[Mesh.ARRAY_VERTEX] = vv
		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out_mesh.surface_set_material(s, m.surface_get_material(s))
	return out_mesh

## Every painted tree of the ring and of the valley becomes a downloaded one, in the same place at the same height.
func _dress() -> void:
	dressed = true
	var leafy := _load("leafy")
	var woods := {PaintTree.P1: [_load("pack:Pine (summer)")[0], leafy[1], leafy[0]],
		PaintTree.B1: [leafy[0], leafy[1], leafy[1]], PaintTree.S1: [_low(_load("pack:Hazel (summer)")[0]), _low(_load("pack:Bush (summer)")[0])]}
	var n := 0
	if island.paint_forest != null:
		island.paint_forest.settle()
	for home in [[island.paint_forest, "_kit"], [island.props, "paint_kit"]]:
		if home[0] == null:
			continue
		var of := {}
		var held: Dictionary = home[0].get(home[1])
		for key in held:
			if held[key] is Mesh and key is Array:
				of[held[key]] = key
		for mi in home[0].find_children("*", "MultiMeshInstance3D", true, false):
			var key = of.get(mi.multimesh.mesh)
			if key == null:
				continue
			var near: bool = key[2] == PaintTree.HI if key[0] is String and key[0] != "r" else not key[3]
			if key[0] == "r":
				key = [key[1], key[2]]
			if not woods.has(key[0]):
				continue
			if not near:           # one mesh at every distance: it is light enough (816 triangles)
				mi.visible = false
				continue
			mi.multimesh.mesh = woods[key[0]][int(key[1]) % woods[key[0]].size()]
			mi.visibility_range_begin = 0.0
			mi.visibility_range_end = 0.0
			n += mi.multimesh.instance_count
	print("dressed ", n, " trees")

## Where a big tree stands: on the lowest ground under its roots.
func _foot(x: float, z: float, tall: float) -> Vector3:
	var p := at(x, z)
	for i in 12:
		p.y = minf(p.y, at(x + cos(i * TAU / 12) * tall * 0.13, z + sin(i * TAU / 12) * tall * 0.13).y)
	p.y = maxf(p.y, at(x, z).y - tall * 0.05)        # on a steep hill the roots show rather than the trunk drowning
	return p - Vector3(0, tall * 0.012, 0)

func _board(id: String, b: Dictionary) -> void:
	for q in island.find_children("Hp*", "MeshInstance3D", true, false):      # the mound's health bar, back strip too
		q.layers = 1 << 19
	if not dressed and trees != "":
		_dress()
	o = Vector2(b.o[0], b.o[1]) if b.has("o") else island._nest
	var to: Vector2 = Vector2(b.to[0], b.to[1]) if b.has("to") else island.first_loop_sites.raider.pos
	yaw = atan2(to.x - o.x, to.y - o.y)
	for q in b.get("trees", []):
		var mi := MeshInstance3D.new()
		mi.mesh = _load(q[0])[0]
		island.add_child(mi)
		temp.append(mi)
		mi.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[4]))).scaled(Vector3.ONE * float(q[3])), _foot(q[1], q[2], float(q[3])) - Vector3(0, q[5] if q.size() > 5 else 0.0, 0))
	if b.has("peak"):                            # the plain stone needle beyond the pass, dressed as a real crag: [height m, m towards us, turn, m aside]
		var mark: Vector2 = preload("res://game/island/greybox_landmarks.gd").read().marks["Far grey needle"]
		var pk := MeshInstance3D.new()
		pk.mesh = _load("peak")[0]
		island.add_child(pk)
		temp.append(pk)
		var tall: float = b.peak[0]
		print("needle ", mark, " top ", game.visual_ground(mark.x, mark.y), " foot ", game.visual_ground(mark.x + 60, mark.y))
		pk.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(b.peak[2])).scaled(Vector3.ONE * tall), Vector3(mark.x + b.peak[3], game.visual_ground(mark.x + 60, mark.y) - 0.06 * tall, mark.y + b.peak[1]))
	if b.has("dust"):
		for q in b.dust:
			_dust(q)
	if b.has("rim"):                             # a low light from behind: [turn from z in degrees, height in degrees, energy, r, g, b]
		var l := DirectionalLight3D.new()
		island.add_child(l)
		temp.append(l)
		l.light_color = Color(b.rim[3], b.rim[4], b.rim[5])
		l.light_energy = b.rim[2]
		l.shadow_enabled = false
		l.global_rotation = Vector3(-deg_to_rad(b.rim[1]), yaw + deg_to_rad(b.rim[0]), 0)
	var mound: Node3D = island.first_loop_markers.markers.get("raider") if island.first_loop_markers != null else null
	if b.has("burst") and mound != null:
		mound.scale.y = 0.42
		_burst(b.burst)
	await super(id, b)
	if mound != null:
		mound.scale.y = 1.0

## The mound coming apart: earth and its striped spikes in the air. [x, z, how many, how far m]
func _burst(q: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in int(q[2]):
		var m := MeshInstance3D.new()
		var spike := i % 4 == 0
		if spike:
			var c := CylinderMesh.new()
			c.top_radius = 0.01
			c.bottom_radius = 0.11
			c.height = 1.3
			c.radial_segments = 8
			m.mesh = c
		else:
			var c := SphereMesh.new()
			c.radial_segments = 6
			c.rings = 3
			c.radius = 0.5
			c.height = 0.8
			m.mesh = c
			m.scale = Vector3.ONE * r.randf_range(0.12, 0.62) * Vector3(1, r.randf_range(0.6, 1.0), 1)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.86, 0.82, 0.74) if spike else Color(0.27, 0.21, 0.16).lightened(r.randf_range(0.0, 0.15))
		mat.roughness = 1.0
		m.material_override = mat
		island.add_child(m)
		temp.append(m)
		var a := r.randf_range(0, TAU)
		var d := float(q[3]) * pow(r.randf(), 0.6)
		m.global_position = at(q[0] + cos(a) * d, q[1] + sin(a) * d, 0.6 + (float(q[3]) * 1.15 - d * 0.7) * r.randf_range(0.35, 1.0))
		m.rotation = Vector3(r.randf_range(-1, 1), r.randf_range(0, TAU), r.randf_range(-1.2, 1.2))

## A soft cloud of kicked-up earth: [x, z, y, size m, how thick]
func _dust(q: Array) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.80, 0.70, 0.55, float(q[4])))
	g.set_color(1, Color(0.80, 0.70, 0.55, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 9:
		var m := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * float(q[3]) * r.randf_range(0.5, 1.1)
		qm.material = mat
		m.mesh = qm
		island.add_child(m)
		temp.append(m)
		m.global_position = at(q[0] + r.randf_range(-0.7, 0.7) * q[3], q[1] + r.randf_range(-0.5, 0.5) * q[3], q[2] + r.randf_range(0.0, 0.3) * q[3])
