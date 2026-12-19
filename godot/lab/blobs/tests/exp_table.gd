extends SceneTree
## The bot table: 5 experiences x 3 bots x N seeds, headless. Prints the table and the degenerate flags, writes bot_table.json next to <out dir>.
##   nice -n 10 timeout 3000 godot --headless --audio-driver Dummy --path godot --script res://lab/blobs/tests/exp_table.gd -- <out dir> [seeds] [exp ...]
## Flags (brief LAB-4): mash wins over 90 %; careful wins under 20 %; idle survives over 60 s (median); any fight over 120 s; careful not clearly better
## than mash (win rate +15 points, or equal wins and 25 % less damage taken).
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const EXPS := ["duelist", "brawler", "hunter", "pack_leader", "jaws", "pointer"]
const KINDS := ["mash", "careful", "idle"]
const POINTER_IDS := ["pointer", "duel", "pair", "swarm", "pack", "nest", "hunt", "ambush", "titan", "titan_pack", "titan_flee"]      # the experiences that play with the pointer (they also get the opening bot)

func _initialize() -> void:
	_run.call_deferred()

static func summarize(rows: Array) -> Dictionary:
	var n := rows.size()
	var wins := 0
	var secs := 0.0
	var dmg_t := 0.0
	var dmg_g := 0.0
	var over120 := 0
	var surv: Array = []
	var timeouts := 0
	for r in rows:
		if r.won:
			wins += 1
		secs += float(r.seconds)
		dmg_t += float(r.dmg_taken)
		dmg_g += float(r.dmg_given)
		if float(r.seconds) > 120.0 or r.timeout:
			over120 += 1
		if r.timeout:
			timeouts += 1
		surv.append(float(r.survived_s))
	surv.sort()
	return {"n": n, "win": float(wins) / maxf(n, 1), "secs": secs / maxf(n, 1), "dmg_taken": dmg_t / maxf(n, 1), "dmg_given": dmg_g / maxf(n, 1), "over120": over120, "median_survive": surv[n / 2] if n > 0 else 0.0, "timeouts": timeouts}

static func flags(res: Dictionary) -> Array:
	var out: Array = []
	var m: Dictionary = res.mash
	var c: Dictionary = res.careful
	var i: Dictionary = res.idle
	if m.win > 0.9:
		out.append("mash wins %d%% (over 90)" % int(m.win * 100.0))
	if c.win < 0.2:
		out.append("careful wins %d%% (under 20)" % int(c.win * 100.0))
	if i.median_survive > 60.0:
		out.append("idle survives %.0f s (median, over 60)" % i.median_survive)
	for k in ["mash", "careful", "idle"]:
		if res[k].over120 > 0:
			out.append("%s: %d fights over 120 s" % [k, res[k].over120])
	var better: bool = (c.win - m.win >= 0.15) or (c.win >= m.win and c.dmg_taken <= 0.75 * m.dmg_taken)
	if not better:
		out.append("careful is not clearly better than mash (win %d%% vs %d%%, damage taken %.0f vs %.0f)" % [int(c.win * 100.0), int(m.win * 100.0), c.dmg_taken, m.dmg_taken])
	return out

func _run() -> void:
	var out := "docs/evidence/lab/blobs/experiences"
	var seeds := 20
	var only: Array = []
	var args: Array = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = str(args[0])
	if args.size() > 1:
		seeds = int(args[1])
	for i in range(2, args.size()):
		only.append(str(args[i]))
	DirAccess.make_dir_recursive_absolute(out)
	var table := {}
	var lines: Array = []
	lines.append("%-12s %-15s %5s %7s %9s %9s %7s %8s" % ["experience", "bot", "win%", "secs", "dmg taken", "dmg given", ">120s", "med surv"])
	for e in (EXPS if only.is_empty() else only):
		var res := {}
		var kinds: Array = KINDS + (["opening", "runner"] if e in POINTER_IDS else [])          # pointer: the bot that lunges out of wedges and bites the opening (impact pass)
		if OS.get_environment("TABLE_KINDS") != "":                    # TABLE_KINDS="runner": only these bots (a rerun of one column)
			kinds = Array(OS.get_environment("TABLE_KINDS").split(","))
		for k in kinds:
			var rows: Array = []
			for s in seeds:
				rows.append(Bots.run(e, k, 1000 + s))
			res[k] = summarize(rows)
			var r: Dictionary = res[k]
			if k == "runner":
				var ran := 0
				var ok := 0
				var okall := 0
				for row in rows:
					ran += 1 if row.runner_ran else 0
					ok += 1 if (row.runner_ran and row.runner_ok) else 0
					okall += 1 if row.runner_ok else 0
				r["runner_ran"] = ran
				r["runner_survived"] = ok
				r["runner_ok_all"] = okall
			lines.append("%-12s %-15s %5d %7.1f %9.0f %9.0f %7d %8.1f" % [e, ("pointer_" + k) if (e in POINTER_IDS and k != "idle") else k, int(r.win * 100.0), r.secs, r.dmg_taken, r.dmg_given, r.over120, r.median_survive])
			print(lines[-1])
			if k == "runner":
				lines.append("%-12s %-15s runner ran %d of %d fights, survived the 15 s in %d (%.0f %%); counting the fights it won first as survived: %.0f %%" % [e, "", r.runner_ran, seeds, r.runner_survived, 100.0 * r.runner_survived / maxf(r.runner_ran, 1), 100.0 * r.runner_ok_all / seeds])
				print(lines[-1])
		res["flags"] = flags(res) if res.has("mash") and res.has("careful") and res.has("idle") else []
		table[e] = res
		print("  FLAGS %s: %s" % [e, "; ".join(res.flags) if not res.flags.is_empty() else "none"])
	var f := FileAccess.open(out.path_join("bot_table.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(table, "\t"))
	f.close()
	var g := FileAccess.open(out.path_join("bot_table.txt"), FileAccess.WRITE)
	g.store_string("\n".join(lines) + "\n\n")
	for e in table:
		g.store_string("%s flags: %s\n" % [e, "; ".join(table[e].flags) if not table[e].flags.is_empty() else "none"])
	g.close()
	quit()
