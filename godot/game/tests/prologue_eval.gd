extends SceneTree
## EV-1 evals: `godot --headless --audio-driver Dummy --path godot --script res://game/tests/prologue_eval.gd -- bot=<name> seeds=1-20 [budget=30000] [v]`
## One line per run on stdout: `EVAL bot=<> seed=<> finished=<0|1> lost=<0|1> ticks=<> deaths=<> egg_back=<tick> friend=<> recruit=<> nest=<> evolve=<>
## active_evolve_dna=<lifetime DNA when the body change became active> ...`. Used by tools/eval/eval_clumsy.py and eval_dna.py.
const Lab := preload("res://game/tests/prologue_lab.gd")
const Bots := preload("res://game/tests/prologue_bots.gd")
const Clumsy := preload("res://game/tests/prologue_clumsy.gd")
const IDS := ["egg_back", "friend", "recruit", "nest", "evolve", "giant"]

func _init() -> void:
	var bot_name := "competent"
	var seeds: Array = [1]
	var budget := 30000
	var verbose := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("bot="):
			bot_name = a.substr(4)
		elif a.begins_with("seeds="):
			var s := a.substr(6)
			if "-" in s:
				seeds = range(int(s.split("-")[0]), int(s.split("-")[1]) + 1)
			else:
				seeds = [int(s)]
		elif a.begins_with("budget="):
			budget = int(a.substr(7))
		elif a == "v":
			verbose = true
	for sd in seeds:
		var lab := Lab.new(int(sd))
		var bot := Bots.new(lab, int(sd))
		bot.verbose = verbose
		var bad: Callable = Clumsy.make(bot_name, bot)
		if bot_name == "never-dash":
			bot.dash_enabled = false
		bot.play(budget, bad)
		var line := "EVAL bot=%s seed=%d finished=%d lost=%d ticks=%d deaths=%d" % [bot_name, sd, int(lab.finished()), int(lab.lost()), lab.tick(), lab.deaths]
		for id in IDS:
			line += " %s=%d" % [id, lab.task_tick(id)]
		for id in IDS:
			line += " dna_at_%s=%d" % [id, int(lab.active_at.get(id, {}).get("dna_total", -1))]
		line += " dna_end=%d" % int(lab.cur.social.dna_total)
		var hd: Dictionary = lab.herd()
		var leader_alive := 0
		var free_ng := 0
		var live_friends := 0
		for mid in hd.get("members", []):
			var me_: Dictionary = lab.ent(int(mid))
			var dead_: bool = bool(me_.get("dead", false))
			if int(mid) == int(hd.get("leader", -1)) and not dead_:
				leader_alive = 1
			elif not dead_ and not bool(me_.get("bonded", false)):
				free_ng += 1
			elif not dead_:
				live_friends += 1
		line += " dead_end=%s dashes=%d detours=%d" % [bot.end_reason if bot.end_reason != "" else "none", bot.dashes, bot.detours]
		line += " leader_alive=%d free_grazers=%d friends_alive=%d eggs=%d mound=%s" % [leader_alive, free_ng, live_friends, int(lab.cur.parts.eggs), str(lab.mound().get("state", "?"))]
		if verbose or not lab.finished():
			var m: Dictionary = lab.mound()
			line += " | me=(%.0f,%.0f) hp=%.0f mound=%s hp=%.0f at (%.0f,%.0f) order=%d eggs=%s pack=%d" % [float(lab.me().x), float(lab.me().z), float(lab.me().hp), str(m.get("state")), float(m.get("hp", 0)), float(m.get("x", 0)), float(m.get("z", 0)), int(lab.cur.order.verb), str(lab.cur.parts.eggs), lab.cur.pack.size()]
		print(line)
		if verbose and not lab.finished():
			print("STATE own=", JSON.stringify(lab.cur.get("blocked")), " me=", JSON.stringify(lab.me()).substr(0, 500), " order=", JSON.stringify(lab.cur.order), " error=", JSON.stringify(lab.cur.error), " cd=", lab.cur.cooldown_ticks, " accepted=", JSON.stringify(lab.cur.accepted), " outcome=", JSON.stringify(lab.cur.outcome), " pack=", JSON.stringify(lab.cur.pack).substr(0,300), " flags=", JSON.stringify(lab.cur.flags), " keys=", lab.cur.keys())
	quit()
