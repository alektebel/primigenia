extends SceneTree
## Dumps the lower-jaw skin and lip of every mouth look (plus each lower tooth's root and tip) (jaw-local vertices, closed jaw: +z toward the chin, +y up, the hinge at the origin) as JSON for
## tools/eval/measure_jaw.py `ours`, which measures them with the same code that measures the real mandibles. Look only.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/jaw_dump.gd -- OUT.json [looks]
const Ex := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Probe := preload("res://creature/tools/look_probe.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const LOOK_ORDER := ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0]
	var which: Array = LOOK_ORDER if args.size() < 2 or args[1] == "all" else Array(args[1].split(","))
	var probe := Probe.new()
	Ex.NEW_MOUTH = true
	var items := []
	for look in which:
		for cfg in ["natural", "thick", "thin"]:
			for tier in ["high", "low"]:
				if tier == "low" and cfg != "natural":
					continue
				root.get_node("Game").settings.quality = tier
				var animal := Creature.new()
				root.add_child(animal)
				Fauces.look_override = look
				if cfg == "natural":
					var nat: Array = Probe.NATURAL[look]
					animal.load_genome(probe._genome(nat[0], nat[1]))
				else:
					animal.build(probe._specimen(1 if cfg == "thick" else 2))
				Fauces.look_override = ""
				animal.pose_legs_rest()
				ActionRig.apply_parts(animal, {"parts": {"jaw": 0.0, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})
				var node: Node3D = null
				for p in animal.parts:
					if p.type == "fauces" and int(p.side) == 1:
						node = p.node
						break
				var jaw: Node3D = node.get_meta("jaw")
				var inv := jaw.global_transform.affine_inverse()
				var verts := []
				var faces := []
				var tris := 0
				var teeth := []
				for mi in jaw.find_children("*", "MeshInstance3D", true, false):
					var nm := str(mi.name)
					var geo: CreatureGeo = mi.get_meta("geo")
					var xf: Transform3D = inv * mi.global_transform
					if nm.begins_with("Tooth"):
						var root_p: Vector3 = xf * Vector3.ZERO
						var tip: Vector3 = root_p
						for v in geo.pos:
							var w: Vector3 = xf * v
							if w.distance_to(root_p) > tip.distance_to(root_p):
								tip = w
						teeth.append({"root": [root_p.x, root_p.y, root_p.z], "tip": [tip.x, tip.y, tip.z], "kind": str(mi.get_meta("kind", ""))})
						continue
					# the jaw's own surface: skin and lip (teeth, tongue, pharynx and the gum lining are not part of the bone line)
					if not (nm.begins_with("MandibleSkin") or nm.begins_with("Lip")):
						continue
					tris += geo.idx.size() / 3
					var base := verts.size()
					for k in range(0, geo.idx.size(), 3):
						faces.append([base + geo.idx[k], base + geo.idx[k + 1], base + geo.idx[k + 2]])
					for v in geo.pos:
						var w: Vector3 = xf * v
						verts.append([snappedf(w.x, .0001), snappedf(w.y, .0001), snappedf(w.z, .0001)])
				items.append({"key": "%s_%s_%s" % [look, cfg, tier], "look": look, "cfg": cfg, "tier": tier, "verts": verts, "faces": faces, "teeth": teeth, "tris": tris})
				animal.free()
				await process_frame
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"items": items}))
	f.close()
	quit()
