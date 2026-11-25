extends SceneTree
## godot --headless --path godot --script res://game/tests/slope_probe_cli.gd -- <body,body> <ramps 0,1,2,3> <dirs up,down,across> <gaits walk,run> [out file] [tunables lateral=0.35,guard=0]
## Prints one line per (body, ramp, dir, gait): the worst frame of each measure (see devtools/zoo/slope_probe.gd).
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var P = load("res://devtools/zoo/slope_probe.gd")
	var a := OS.get_cmdline_user_args()
	var Ctl = load("res://locomotion/loco_controller.gd")
	if a.size() > 5:
		for kv in a[5].split(","):
			var p2 := kv.split("=")
			if p2[0] == "lateral":
				Ctl.LATERAL_FOLLOW = float(p2[1])
			elif p2[0] == "guard":
				load("res://creature/creature_leg_chain.gd").knee_guard = p2[1] == "1"
	var lines := PackedStringArray()
	lines.append("body dir gait deg | frames v | foot knee ankle belly tail snout deep cm | joint_above cross flips | pitch_err(max,min) deg | stretch(max,min,stance) | slid")
	for b in a[0].split(","):
		for rk in a[1].split(","):
			for d in a[2].split(","):
				for g in a[3].split(","):
					var r: Dictionary = P.run(root, b, int(rk), d, g == "run")
					lines.append("%-9s %-6s %-4s %2.0f | %3d %.1f | %5.1f %5.1f %5.1f %5.1f %5.1f %5.1f | %6.1f %6.1f %3d | %6.1f %6.1f | %.2f %.2f %.2f | %d  %s" % [b, d, g, r.deg, r.frames, r.speed,
						r.foot_deep, r.knee_deep, r.ankle_deep, r.belly_deep, r.tail_deep, r.snout_deep, r.joint_above, r.cross, r.flips,
						r.pitch_err_deg, r.pitch_err_min_deg, r.stretch, r.stretch_min, r.stance_stretch, r.slid, r.detail])
					print(lines[-1])
	if a.size() > 4 and a[4] != "-":
		var f := FileAccess.open(a[4], FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
	quit(0)
