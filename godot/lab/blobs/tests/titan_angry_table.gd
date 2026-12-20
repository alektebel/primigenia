extends SceneTree
## The bot table of the angry titan (bonded %, deaths %, seconds, fruit used, copy misses over N seeds).
##   godot --headless --audio-driver Dummy --path godot --script res://lab/blobs/tests/titan_angry_table.gd -- [seeds=20] [friends=0|1] [kinds=patient,greedy,fighter,idle] [max_s=300]
const Bots := preload("res://lab/blobs/tests/titan_angry_bots.gd")

func _initialize() -> void:
	var n := 20
	var friends := false
	var kinds: Array = ["patient", "greedy", "fighter", "idle"]
	var max_s := 300.0
	for a in OS.get_cmdline_user_args():
		var kv := str(a).split("=")
		if kv.size() == 2:
			match kv[0]:
				"seeds": n = int(kv[1])
				"friends": friends = kv[1] == "1"
				"kinds": kinds = kv[1].split(",")
				"max_s": max_s = float(kv[1])
	print("angry titan, %d seeds, friends %s, max %.0f s" % [n, str(friends), max_s])
	print("%-8s %7s %7s %7s %9s %9s %7s %7s %8s" % ["bot", "bonded%", "dead%", "killed%", "sec(bond)", "sec(all)", "fruit", "cmiss", "resets"])
	for k in kinds:
		var b := 0
		var d := 0
		var kl := 0
		var sb := 0.0
		var sa := 0.0
		var fr := 0.0
		var cm := 0.0
		var rs := 0.0
		var times: Array = []
		for s in n:
			var r: Dictionary = Bots.run(k, 100 + s, max_s, friends)
			b += 1 if r.bonded else 0
			d += 1 if r.dead else 0
			kl += 1 if r.killed else 0
			if r.bonded:
				sb += r.seconds
				times.append(int(r.seconds))
			sa += r.seconds
			fr += r.fruit_used
			cm += r.copy_misses
			rs += r.resets
		print("%-8s %7.0f %7.0f %7.0f %9.1f %9.1f %7.1f %7.1f %8.1f   bond times %s" % [k, 100.0 * b / n, 100.0 * d / n, 100.0 * kl / n, sb / maxf(b, 1), sa / n, fr / n, cm / n, rs / n, str(times)])
	quit()
