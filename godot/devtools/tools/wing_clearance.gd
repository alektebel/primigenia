extends SceneTree
## Do our wings pass through the body, the legs or the ground, in every pose? (The self-collision checker reads only the base,
## folded mesh: this applies the blend shapes and the hinge too.) Headless.
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/tools/wing_clearance.gd -- <genome.json> [...]
## Vertices within ROOT of the shoulder are left out (the wing grows from the body there). Depth is against the spine's round
## sections (body) and straight segments of the leg's thickness (legs).
const LocoWing := preload("res://locomotion/loco_wing.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const ROOT := .18          ## share of the half-span around the shoulder that is not tested


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in OS.get_cmdline_user_args():
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var c := Creature.new()
		root.add_child(c)
		c.build(g)
		c.pose_legs_rest()
		await process_frame
		var info := {}
		for e in c.parts:
			if e.node.has_meta("wing_info"):
				info = e.node.get_meta("wing_info")
		if info.is_empty():
			print("NO WING ", path)
			continue
		var poses := [["folded", "ground", 0.0, 0.0], ["opening .1", "glide", 0.03, 0.0], ["opening .2", "glide", 0.06, 0.0],
			["spread", "glide", 0.0, 0.0], ["beat top", "flap", 0.0, 0.0], ["beat low", "flap", 0.0, .5], ["beat upstroke", "flap", 0.0, .75], ["display", "display", 0.0, 0.0]]
		for p in poses:
			ActionRig.reset(c)
			if p[1] == "display":
				ActionRig.apply_parts(c, {"parts": {"jaw": 0.0, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 1.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})
			elif p[1] != "ground":
				var w := LocoWing.new(30.0, info)
				w.step(p[2], {"mode": p[1]})
				w.phase = p[3]
				LocoWing.apply(c, w.channels())
			await process_frame
			_measure(c, str(g.name), p[0], info)
		c.queue_free()
		await process_frame
	quit()


func _measure(c: Creature, name: String, pose: String, info: Dictionary) -> void:
	var spine := []
	var bx: Transform3D = c.body_root.global_transform
	var look: Dictionary = c.get_meta("look_body") if c.has_meta("look_body") else {}
	var rads = look.r if not look.is_empty() else c.rad
	for p in (look.c if not look.is_empty() else c.rest):
		spine.append(bx * (p as Vector3))
	var legs := []
	for l in c.legs:
		legs.append([l.hip_marker.global_position, l.lower.global_position, float(l.width)])
		legs.append([l.lower.global_position, l.foot.global_position, float(l.width)])
	var total := 0
	var in_body := 0
	var in_leg := 0
	var deep_body := 0.0
	var deep_leg := 0.0
	var low := 1e9
	for e in c.parts:
		if not e.hooks.has("wing"):
			continue
		var wing: Node3D = e.hooks.wing
		var shoulder: Vector3 = e.node.global_position
		var skip: float = ROOT * float(info.span)
		for mi in wing.get_meta("wing_meshes", []):
			var m: ArrayMesh = mi.mesh
			var base: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var shapes := m.surface_get_blend_shape_arrays(0)
			var h: float = mi.get_blend_shape_value(0)
			var s: float = mi.get_blend_shape_value(1)
			var hv: PackedVector3Array = shapes[0][Mesh.ARRAY_VERTEX]
			var sv: PackedVector3Array = shapes[1][Mesh.ARRAY_VERTEX]
			var xf: Transform3D = mi.global_transform
			for i in base.size():
				var v: Vector3 = xf * (base[i] * (1.0 - h - s) + hv[i] * h + sv[i] * s)
				low = minf(low, v.y)
				if v.distance_to(shoulder) < skip:
					continue
				total += 1
				var d := 0.0
				for k in spine.size() - 1:
					var q := Geometry3D.get_closest_point_to_segment(v, spine[k], spine[k + 1])
					d = maxf(d, float(rads[k]) * .9 - v.distance_to(q))
				if d > .01:
					in_body += 1
					deep_body = maxf(deep_body, d)
				var dl := 0.0
				for seg in legs:
					var q := Geometry3D.get_closest_point_to_segment(v, seg[0], seg[1])
					dl = maxf(dl, seg[2] - v.distance_to(q))
				if dl > .01:
					in_leg += 1
					deep_leg = maxf(deep_leg, dl)
	print("CLEAR %s | %s | body %d/%d deepest %.3f m | legs %d deepest %.3f m | lowest y %.3f m" % [name, pose, in_body, total, deep_body, in_leg, deep_leg, low])
