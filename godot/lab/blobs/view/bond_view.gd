extends Node3D
## The 3D side of bonding: a ring under each wild or yielding blob (colour = mood), the comfort ring of the gift style, the food prop, and the gestures
## (a hop lifts the body, a bow or a throat pulse squashes it). It sits next to view3d.gd and reads the sim; it changes only its own nodes and, after
## view3d.sync(), the lift and squash of the blob bodies. Rings and food are nodes created on demand.

const Arena := preload("res://lab/blobs/core/arena_def.gd")
const MOODS := {"calm": Color(0.4, 0.9, 0.5), "wary": Color(1.0, 0.85, 0.3), "scared": Color(0.5, 0.7, 1.0), "angry": Color(1.0, 0.3, 0.25), "yield": Color(0.95, 0.95, 0.95)}

var lab
var rings := {}                  # blob id -> MeshInstance3D
var comfort: MeshInstance3D
var food: MeshInstance3D
var fruit_nodes: Array = []      # the gift fruit (default rules): a glowing sphere each

func build(l) -> void:
	lab = l
	comfort = _torus(0.97, 1.0, Color(1.0, 0.9, 0.4, 0.9))
	comfort.visible = false
	food = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.28
	sph.height = 0.56
	food.mesh = sph
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.55, 0.15)
	m.emission_enabled = true
	m.emission = Color(0.5, 0.2, 0.0)
	food.material_override = m
	food.visible = false
	add_child(food)

func _torus(inner: float, outer: float, col: Color) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 48
	t.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = t
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	mi.material_override = m
	add_child(mi)
	return mi

func sync() -> void:
	var sim = lab.sim
	var bc = sim.bonding
	var live := {}
	for b in bc.wild_blobs():
		live[b.id] = true
		if not rings.has(b.id):
			rings[b.id] = _torus(b.r * 1.25, b.r * 1.25 + 0.1, Color.WHITE)
		var ring: MeshInstance3D = rings[b.id]
		var c: Color = MOODS.get(b.mood, Color(0.8, 0.8, 0.8))
		(ring.material_override as StandardMaterial3D).albedo_color = c
		ring.position = Vector3(b.draw_pos.x, Arena.ground_y(b.draw_pos.x, b.draw_pos.y) + 0.1, b.draw_pos.y)
	for id in rings.keys():
		if not live.has(id):
			rings[id].queue_free()
			rings.erase(id)
	comfort.visible = false
	if bc.style_id == "gift" and not bc.att.is_empty() and sim.tuning.get_i("gift.classic") == 1:
		var w = sim.blob_by_id(int(bc.att.wild))
		var s = bc.style()
		if w != null and s != null:
			var cf: float = s.comfort(bc, bc.att)
			comfort.visible = true
			comfort.scale = Vector3(cf, 1.0, cf)
			comfort.position = Vector3(w.draw_pos.x, Arena.ground_y(w.draw_pos.x, w.draw_pos.y) + 0.12, w.draw_pos.y)
	for i in bc.fruits.size() if bc.style_id == "gift" else 0:
		while fruit_nodes.size() <= i:
			var fm := MeshInstance3D.new()
			var fs := SphereMesh.new()
			fs.radius = 0.3
			fs.height = 0.6
			fm.mesh = fs
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1.0, 0.55, 0.15)
			mat.emission_enabled = true
			mat.emission = Color(0.9, 0.4, 0.05)
			mat.emission_energy_multiplier = 1.4
			fm.material_override = mat
			add_child(fm)
			fruit_nodes.append(fm)
		var fr: Dictionary = bc.fruits[i]
		var fn: MeshInstance3D = fruit_nodes[i]
		fn.visible = str(fr.state) != "eaten"
		var fpos: Vector2 = fr.pos
		fn.position = Vector3(fpos.x, Arena.ground_y(fpos.x, fpos.y) + (1.3 if str(fr.state) == "carried" else 0.34), fpos.y)
	for i in fruit_nodes.size():
		if bc.style_id != "gift" or i >= bc.fruits.size():
			fruit_nodes[i].visible = false
	food.visible = false
	if bc.food != null and str(bc.food.state) != "eaten":
		food.visible = true
		var fp: Vector2 = bc.food.pos
		food.position = Vector3(fp.x, Arena.ground_y(fp.x, fp.y) + (1.3 if str(bc.food.state) == "carried" else 0.32), fp.y)
	# gestures: after view3d.sync() set the bodies
	for b in sim.blobs:
		if not lab.view.nodes.has(b.id) or not b.alive:
			continue
		var n: Dictionary = lab.view.nodes[b.id]
		if b.lift != 0.0:
			n.root.position.y += b.lift
		if b.squash != 1.0 and b.down <= 0.0:
			var sc: Vector3 = n.body.scale
			n.body.scale = Vector3(sc.x, sc.y * b.squash, sc.z)
			n.body.position.y = n.h * 0.5 * b.squash
