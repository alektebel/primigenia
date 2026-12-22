extends SceneTree
## ED-2 / PART-2. Baselines from 20b4ddef, single-precision Vector3 bytes. espinodo_jabali = the old Espinodo body (SP-1 gave Espinodo pincers, no welded mouth); garfio re-recorded after its SP-1 body (A250 batch-2); espinodo_jabali re-recorded for the longer tail (A254: spine resampled, head anchors move <= 12 mm).
const BASELINE := {
	"starters/e_first": "59f3b38c4c01d11b623b9b62a3a6a78298b1cf54a2f95c02d67c91d260f00ee8",
	"espinodo_jabali": "c9dffbee2e43bd7cdaad824c6c128ba47421a2714340606bd1e2974b0e343ee3",
	"garfio": "894be19eb66f320ac0805c177390864aecfaca387c925ab61030ac8ff8e56d86",
	"merodeador": "b8468d8546a879d9060047d64ba712392b632d68690911a1162acc9754ee573b",
}
const Ex := preload("res://creature/exemplars.gd")
const Harness := preload("res://actions/test/harness.gd")
const Cache := preload("res://creature/creature_cache.gd")
const Model := preload("res://studio/model.gd")
const View := preload("res://studio/creature_view_real.gd")
var checks := 0
var failures := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)

func _init() -> void:
	await process_frame
	var enabled := Ex.NEW_MOUTH
	print("Weld suite initial switch ", enabled)
	for id in BASELINE:
		var genome: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		Ex.NEW_MOUTH = false
		var cache := Cache.new()
		var old := cache.instantiate(genome)
		var pts := PackedVector3Array()
		for i in range(90, 101):
			for a in [0., 1.4, -1.4]:
				pts.append(old.anchor(i / 100., a).p)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(pts.to_byte_array())
		check(digest.finish().hex_encode() == BASELINE[id], id + " unchanged head positions")
		Ex.NEW_MOUTH = true
		var welded := cache.instantiate(genome)
		check(old._weld_part < 0 and welded._weld_half > 0, id + " cache separates mouths")
		_drops(id, genome)
		if id == "starters/e_first":
			for action in ["bite", "eat", "sing"]:
				_jaws(genome, welded, action)
		old.free()
		welded.free()
	Ex.NEW_MOUTH = enabled
	await process_frame
	print("weld checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))

func _drops(id: String, genome: Dictionary) -> void:
	var model := Model.new()
	check(model.import_doc(genome).ok, id + " editor import")
	var view := View.new()
	root.add_child(view)
	view.set_genome(model.get_doc())
	var c: Creature = view.creature
	# Aim at actual vertices of the appended skin, independent of anchor().
	var arrays := c.body_mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var width := c._weld_half * 2 + 1
	var end := vertices.size() - 1 - c._weld_half
	check(c.anchor(1.0, 0).p.distance_to(vertices[end]) < .0001, id + " exact last vertex")
	var middle := end - width * 2
	var worst := 0.0
	for index in [middle, middle - 5, middle + 5, end]:
		var target := vertices[index]
		var normal := normals[index]
		# Move just inside the last row to avoid a grazing ray missing the boundary.
		if index == end:
			target = target.lerp(vertices[end - width], .05)
		var hit := view.hit_body(target + normal * .1, -normal)
		check(not hit.is_empty() and hit.point.distance_to(target) < .02, id + " ray hits muzzle %d" % index)
		if hit.is_empty():
			continue
		check(c.anchor(hit.t, hit.ang).p.distance_to(hit.point) < .001, id + " signed pick round trip")
		var eye := model.add_part("ojo", hit.t, hit.ang)
		check(eye >= 0, id + " add eye")
		# Rebuild with the eye before the mouth, as in a nest edit that
		# replaces the starter mouth after placing its eyes.
		var edited := model.get_doc()
		edited.parts.push_front(edited.parts.pop_back())
		view.set_genome(edited)
		var nearest := INF
		for e in c.parts:
			if e.index == 0 and e.type == "ojo":
				nearest = minf(nearest, view.to_local(e.node.global_position).distance_to(hit.point))
		worst = maxf(worst, nearest)
		check(nearest <= .02, "%s mount %d distance %.6f" % [id, index, nearest])
	print(id, " worst eye mount error ", worst)
	view.free()

func _jaws(genome: Dictionary, welded: Creature, action: String) -> void:
	Ex.NEW_MOUTH = false
	var h := Harness.new()
	h.genome_override = genome
	h.build(root, "", Harness.load_raw())
	Ex.NEW_MOUTH = true
	var jaw: Node3D
	for e in welded.parts:
		if e.index == welded._weld_part:
			jaw = e.hooks.get("jaw")
	var reference: Node3D = h.jaw_node()
	check(jaw != null and reference != null and welded.is_ancestor_of(jaw) and jaw.get_child_count() > 0, action + " live jaw hooks")
	if jaw == null or reference == null:
		h.free_all()
		return
	h.layer.idle_on = false
	h.sf.end_fight()
	h.run(.5)
	match action:
		"bite":
			h.sf.in_fight = true
			h.sf.begin(0, 0)
		"eat":
			h.food_pos = Vector3(0, .15, h.map.length * .45)
			h.eat_t0 = h.sf.tick
		"sing":
			h.layer.trigger("sing")
	var peak := 0.0
	var rest := reference.rotation.x
	for frame in 240:
		if frame == 120 and action == "bite":
			check(h.sf.fighters[0].move < 0, "bite recovered before leaving combat")
			h.sf.end_fight()
		if frame == 120 and action == "eat":
			h.eat_t0 = -1
		h.frame(1.0 / 60)
		Harness.Rig.apply_parts(welded, h.ctl.pose.act)
		peak = maxf(peak, reference.rotation.x - rest)
		check(is_equal_approx(jaw.rotation.x, reference.rotation.x), "%s frame %d" % [action, frame])
	print(action, " peak opening above rest ", peak, " final ", jaw.rotation.x)
	check(peak > .01 and absf(jaw.rotation.x - rest) < .001, action + " opens and settles")
	h.free_all()
	h.layer = null  # Release the harness captured by its action_event callback.
