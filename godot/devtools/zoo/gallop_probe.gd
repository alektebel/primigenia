extends SceneTree
## Gait probe on the straight U-turn lane: speed, gait, Froude, stride and cadence per half second, jog vs sprint.
## godot --headless --fixed-fps 30 --path godot --script res://devtools/zoo/gallop_probe.gd -- <body> <sprint 0|1> [ticks]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var args := OS.get_cmdline_user_args()
	var body: String = args[0] if args.size() > 0 else "startB"
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [body]
	z.course_name = "uturn"
	z.run_speed = 1.8
	z.sprint = args.size() > 1 and args[1] == "1"
	var n := int(args[2]) if args.size() > 2 else 150
	root.add_child(z)
	z.build()
	z.set_process(false)
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	var host = r.host
	for t in n:
		z.step_ticks(1)
		var st: Dictionary = z.stats(0)
		for k in 3:
			host.update(1.0 / 30.0, r.sw.sample(0, float(k + 1) / 3.0), {})
		if t % 5 == 4:
			var c = host.driver.controller
			var p: Dictionary = c.pose
			print("t=%3d v=%5.2f %-7s fr=%5.2f duty=%4.2f stride=%5.2f (%4.1f h) cad=%5.2f Hz bob=%5.3f" % [t, p.speed, p.gait, p.froude, p.duty, p.stride, p.stride / c._ref_h, p.cadence, p.bounce])
	print("ref_h=%.3f game_k=%.2f" % [host.driver.controller._ref_h, load("res://locomotion/loco_gait.gd").game_k])
	quit(0)
