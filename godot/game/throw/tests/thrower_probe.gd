extends SceneTree
## Numbers of a genome for the throw test: mass, arm reach, wing flap capability, launch.c's release speed with the arm cap.
##   godot --headless --audio-driver Dummy --path godot --script res://game/throw/tests/thrower_probe.gd -- --genome=res://game/data/thrower.json
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")
const FlightTest := preload("res://game/player/flight_test.gd")
const Math := preload("res://game/throw/throw_math.gd")
func _initialize() -> void:
	var path := "res://game/data/thrower.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--genome="):
			path = a.substr(9)
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var c = load("res://creature/creature.gd").new()
	var r: Dictionary = c.load_genome(g)
	print("load ok ", r.ok, " ", r.get("errors", r))
	if not r.ok:
		quit(1)
		return
	var d: Dictionary = Adapter.loco_describe(c, 1.0)
	var m = Morph.analyse(d)
	var infos: Array = []
	for e in c.parts:
		if e.node.has_meta("wing_info"):
			infos.append(e.node.get_meta("wing_info"))
	var f := FlightTest.new(FlightTest.make_spec(float(m.mass), infos, float(m.body_length), float(m.com.y)))
	var rep := f.report()
	print("mass %.1f kg  hip %.2f  track %.2f  body_length %.2f  capability %s  power %.0f W vs %.0f W  stall %.1f" % [m.mass, m.hip_height, m.track_width, m.body_length, rep.capability, rep.power, rep.p_req, rep.stall])
	var cnt := 0
	for e in c.parts:
		if e.hooks.has("arm"):
			var arm: Node3D = e.hooks.arm
			cnt += 1
			var inv := arm.transform.affine_inverse()
			var far := 0.0
			var tip := 0.0
			for n in arm.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				var tr: Transform3D = arm.global_transform.affine_inverse() * mi.global_transform
				far = maxf(far, (tr * mi.get_aabb().get_center()).length())
				var arrs = mi.mesh.surface_get_arrays(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else []
				if arrs.size() > 0:
					for v in (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array):
						tip = maxf(tip, (tr * v).length())
			print("arm side %s reach: hand centre %.2f m, farthest vertex %.2f m" % [e.side, far, tip])
	var inp := {"body_g": int(m.mass * 1000), "stance_mm": int(m.track_width * 500), "height_mm": 1200, "limb_mm": 700, "muscle_g": int(m.mass * 150), "rock_g": 1000, "arms": 1, "brace_pm": 200}
	for L in [500, 600, 700, 800]:
		inp.limb_mm = L
		var o := Math.calc(inp)
		var rng := Math.fly(o.v, 40, 1200, 1000, 32768, 0)
		print("limb %d mm: can %d lift %d v %d mm/s -> range %.1f m  tip %d" % [L, o.can_lift, o.lift_pm, o.v, rng.land_x / 1000.0, o.tip_state])
	quit(0)
