extends SceneTree
## godot --headless --path godot --script res://game/tests/dig_probe_cli.gd -- <body,body> [ramp list -1,1,2] [out file]
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var P = load("res://devtools/zoo/dig_probe.gd")
	var a := OS.get_cmdline_user_args()
	var lines := PackedStringArray()
	for b in a[0].split(","):
		for ver in P.DigAnim.VERSIONS:
			for rk in (a[1] if a.size() > 1 else "-1,1,2").split(","):
				var r: Dictionary = P.run(root, b, ver, int(rk))
				lines.append("%-9s %-8s %2.0f deg legs %d  joint_above %6.1f (rest %6.1f) cm  cross %6.1f cm  flips %3d  foot_min %5.1f (rest %5.1f) leg %d  head_min %6.1f (rest %6.1f)" % [b, ver.left(1), r.deg, r.legs, r.joint_above_cm, r.rest_joint_cm, r.cross_cm, r.flips, r.foot_min_cm, r.rest_foot_cm, r.worst_leg, r.head_min_cm, r.rest_head_cm])
				print(lines[-1], " ", r.get("detail", ""))
	if a.size() > 2:
		var f := FileAccess.open(a[2], FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
	quit(0)
