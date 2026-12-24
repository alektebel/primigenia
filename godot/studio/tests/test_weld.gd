extends SceneTree
## ED-2 / PART-2. Baselines from 20b4ddef, single-precision Vector3 bytes. espinodo_jabali = the old Espinodo body (SP-1 gave Espinodo pincers, no welded mouth); garfio re-recorded after its SP-1 body (A250 batch-2); espinodo_jabali re-recorded for the longer tail (A254: spine resampled, head anchors move <= 12 mm). Starter E resized in A251.
const BASELINE := {
	"starters/e_first": "6f4628f7d7fd8069bac8e646512002397d9e9c4e030ef3c849c14579520cfe11",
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
	# The reference is always the OLD mouth (MOUTH_V3=0, NEW_MOUTH off). Against it: the patched skull mouth (v2, MOUTH_V3=0) and, as the game draws
	# these species by default, the v3 one (craneo.gd). A run with MOUTH_V3=0 tests v2 only.
	var env0 := OS.get_environment("MOUTH_V3")
	for mode in (["0"] if env0 == "0" else ["0", env0]):
		_all(mode)
	OS.set_environment("MOUTH_V3", env0)
	Ex.NEW_MOUTH = enabled
	await process_frame
	print("weld checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))

func _all(mode: String) -> void:
	for id in BASELINE:
		var genome: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		Ex.NEW_MOUTH = false
		OS.set_environment("MOUTH_V3", "0")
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
		OS.set_environment("MOUTH_V3", mode)
		var welded := cache.instantiate(genome)
		var Craneo := preload("res://creature/craneo.gd")
		var wants := mode == "1" or (mode != "0" and str(genome.name) in Craneo.DEFAULT_ON)   # "1" with NEW_MOUTH: every creature with a skull of its own
		check((welded.jaw_bone >= 0) == wants, id + " v3 mouth: default for the alpha's species, all with MOUTH_V3=1, none with MOUTH_V3=0")
		if welded.jaw_bone >= 0:
			# mouth v3 (CPORE_NEW_MOUTH=1 MOUTH_V3=1, craneo.gd): a skull mouth with a jaw bone, no welded strip
			check(old._weld_part < 0 and old.jaw_bone < 0 and welded._weld_half == 0 and welded.jaw_bone >= 0, id + " cache separates mouths (v3 skull mouth)")
			_drops_v3(id, genome)
		else:
			check(old._weld_part < 0 and welded._weld_half > 0, id + " cache separates mouths")
			_drops(id, genome)
		if id == "starters/e_first":
			for action in ["bite", "eat", "sing"]:
				_jaws(genome, welded, action)
		old.free()
		welded.free()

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

## Mouth v3: the snout is the skull's skin appended to the body mesh; parts mount on the anchor surface (eyes and horns do not move). A click
## on the snout maps to the nearest point of that mount surface (Creature._v3_pick); the part mounts there.
func _drops_v3(id: String, genome: Dictionary) -> void:
	var model := Model.new()
	check(model.import_doc(genome).ok, id + " editor import (v3)")
	var view := View.new()
	root.add_child(view)
	view.set_genome(model.get_doc())
	var c: Creature = view.creature
	var arrays := c.body_mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var first := Creature.NS * Creature.RN
	check(vertices.size() > first + 100, id + " the snout's skin is part of the body mesh (v3)")
	# targets: appended snout vertices facing up or sideways (where a player would drop an eye or a horn)
	var up := []
	for index in range(first, vertices.size()):
		if normals[index].y > .3:
			up.append(index)
	var targets := []   # six of them, spread over the snout (Garfio carries its head low: fewer face up)
	for i in mini(6, up.size()):
		targets.append(up[i * (up.size() - 1) / 5])
	check(targets.size() >= 4, id + " snout targets (v3)")
	var worst := 0.0
	for index in targets:
		var target := vertices[index]
		var normal := normals[index]
		var hit := view.hit_body(target + normal * .1, -normal)
		check(not hit.is_empty() and hit.point.distance_to(target) < .02, id + " ray hits muzzle %d (v3)" % index)
		if hit.is_empty():
			continue
		var on: Vector3 = c.anchor(hit.t, hit.ang).p
		# The snout is not a mount surface: a part dropped on it mounts on the head behind. At the tip of the long snouts (omnivore, boar) that is
		# up to .28 of the head's size away (it was .20 when only the short cat snout was tested). Limit .30: a starting value, see the stage 2 note.
		var allow := .3 * 2.0 * c.mount_radius(1.0)
		check(on.distance_to(hit.point) < allow, "%s pick maps to the mount surface within the head growth (%.3f m < %.3f, v3)" % [id, on.distance_to(hit.point), allow])
		var again: Dictionary = c._v3_pick(on)
		check(not again.is_empty() and (c.anchor(again.t, again.ang).p as Vector3).distance_to(on) < .005, id + " pick of the mount point is stable (v3)")
		var eye := model.add_part("ojo", hit.t, hit.ang)
		check(eye >= 0, id + " add eye (v3)")
		var edited := model.get_doc()
		edited.parts.push_front(edited.parts.pop_back())
		view.set_genome(edited)
		c = view.creature
		var nearest := INF
		for e in c.parts:
			if e.index == 0 and e.type == "ojo":
				nearest = minf(nearest, view.to_local(e.node.global_position).distance_to(c.anchor(hit.t, hit.ang).p))
		worst = maxf(worst, nearest)
		check(nearest <= .02, "%s mount %d distance to its mount point %.6f (v3)" % [id, index, nearest])
	print(id, " worst eye mount error (v3) ", worst)
	view.free()

func _jaws(genome: Dictionary, welded: Creature, action: String) -> void:
	var mode := OS.get_environment("MOUTH_V3")
	Ex.NEW_MOUTH = false
	OS.set_environment("MOUTH_V3", "0")
	var h := Harness.new()
	h.genome_override = genome
	h.build(root, "", Harness.load_raw())
	Ex.NEW_MOUTH = true
	OS.set_environment("MOUTH_V3", mode)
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
		check(is_equal_approx(jaw.rotation.x, _expected_jaw(jaw, reference.rotation.x)), "%s frame %d" % [action, frame])
	print(action, " peak opening above rest ", peak, " final ", jaw.rotation.x)
	check(peak > .01 and absf(jaw.rotation.x - _expected_jaw(jaw, rest)) < .001, action + " opens and settles")
	h.free_all()
	h.layer = null  # Release the harness captured by its action_event callback.

## The jaw of a skull mouth with its own largest opening (mouth_looks.gd `gape`, meta gape_max on the jaw) follows the same action value as the
## old jaw, scaled to that opening; with no gape_max it is the old jaw's angle.
func _expected_jaw(jaw: Node3D, old_angle: float) -> float:
	var gm := float(jaw.get_meta("gape_max", 0.0))
	if gm <= 0.0:
		return old_angle
	return gm * clampf((old_angle - .06) / (.75 * float(Harness.Rig.GAPE.fauces)), 0.0, 1.0)
