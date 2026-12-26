extends SceneTree
## Dumps, for every mouth look, the teeth and the skin/lip triangles of both jaws in WORLD space at N jaw openings from closed to the largest gape,
## for tools/eval/eval_pierce.py (triangle-level intersection test: no tooth may cross the skin or lip of the OPPOSITE jaw). Look only.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/pierce_dump.gd -- OUT.json [looks] [samples]
const Ex := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Probe := preload("res://creature/tools/look_probe.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const LOOK_ORDER := ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear", "omnivore", "hyena", "hyena_heavy", "hyena_sabre"]

func _initialize() -> void:
	_run.call_deferred()

func _tris(mi: MeshInstance3D, out: Array) -> void:
	var geo: CreatureGeo = mi.get_meta("geo")
	var xf := mi.global_transform
	for k in range(0, geo.idx.size(), 3):
		var t := []
		for j in 3:
			var w: Vector3 = xf * geo.pos[geo.idx[k + j]]
			t.append([snappedf(w.x, .00001), snappedf(w.y, .00001), snappedf(w.z, .00001)])
		out.append(t)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var which: Array = LOOK_ORDER if args.size() < 2 or args[1] == "all" else Array(args[1].split(","))
	var n := 12 if args.size() < 3 else int(args[2])
	var probe := Probe.new()
	Ex.NEW_MOUTH = true
	var items := []
	var nat := Probe.NATURAL.duplicate()
	for look in which:
		for tier in ["high", "low"]:
			root.get_node("Game").settings.quality = tier
			var animal := Creature.new()
			root.add_child(animal)
			Fauces.look_override = look
			var spec: Array = nat[look]
			animal.load_genome(probe._genome(spec[0], spec[1]))
			Fauces.look_override = ""
			animal.pose_legs_rest()
			var node: Node3D = null
			for p in animal.parts:
				if p.type == "fauces" and int(p.side) == 1:
					node = p.node
					break
			var jaw: Node3D = node.get_meta("jaw")
			var samples := []
			var up_teeth := []
			var up_skin := []
			var up_lip := []
			for i in n:
				var v := .85 * float(i) / float(n - 1)
				ActionRig.apply_parts(animal, {"parts": {"jaw": v, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})
				var lo_teeth := []
				var lo_skin := []
				var lo_lip := []
				for mi in node.find_children("*", "MeshInstance3D", true, false):
					var nm := str(mi.name)
					var lower := jaw.is_ancestor_of(mi)
					if nm.begins_with("Tooth"):
						_tris(mi, lo_teeth if lower else up_teeth) if (i == 0 or lower) else null
					elif nm.begins_with("Lip"):
						_tris(mi, lo_lip if lower else up_lip) if (i == 0 or lower) else null
					elif nm.begins_with("MandibleSkin") or nm.begins_with("MaxillaSkin") or nm.begins_with("NosePad"):
						_tris(mi, lo_skin if lower else up_skin) if (i == 0 or lower) else null
				samples.append({"jaw": v, "angle": snappedf(jaw.rotation.x, .0001), "lo_teeth": lo_teeth, "lo_skin": lo_skin, "lo_lip": lo_lip})
			items.append({"look": look, "tier": tier, "up_teeth": up_teeth, "up_skin": up_skin, "up_lip": up_lip, "samples": samples})
			animal.free()
			await process_frame
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"items": items}))
	f.close()
	quit()
