extends SceneTree
# EV-3 part 2, the real half: save at each class of state, restart the process, continue, compare. Two phases, two processes (tools/proof/save_continue_run.py):
#   phase=save dir=<d>   plays the first loop (real core, real quest.gd, the competent bot of EV-1), and at each class of state writes a save with the REAL
#                        Scenario.save through the REAL StageWorld node, plus the facts it must give back, plus the world hash 600 ticks later.
#   phase=load dir=<d>   a new process: builds the world a new game builds, reads each save with Scenario.read / state_is_old / load_into (what Continue
#                        calls), restores the quest from the save, and prints the same facts; then steps 600 ticks and prints the hash.
# Not covered (the island scene is not built): island.gd's props and hosts, the genome reload, the camera, the main-menu button itself.
const Lab := preload("res://game/tests/prologue_lab.gd")
const Bots := preload("res://game/tests/prologue_bots.gd")
const Bridge := preload("res://game/stage/stage_world.gd")
const Scenario := preload("res://devtools/scenario.gd")
const SEED := 1
var dir := ""
var phase := ""
var fails := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		elif a.begins_with("phase="):
			phase = a.substr(6)
	call_deferred("run")

func facts(lab) -> Dictionary:
	var c: Dictionary = lab.cur
	var m: Dictionary = lab.mound()
	var owned := []
	for p in c.parts.get("discovered", []):
		if bool(p.get("owned", false)):
			owned.append(String(p.id))
	owned.sort()
	var pack := []
	for p in c.get("pack", []):
		pack.append(int(p.id))
	pack.sort()
	return {"hash": str(c.hash), "tick": int(c.tick), "eggs": int(c.parts.eggs), "pack": pack, "dna_total": int(c.social.dna_total), "dna_balance": int(c.social.dna_balance),
		"owned": owned, "generation": int(c.get("ancestry", {}).get("count", 0)), "mound": str(m.get("state")), "raid_kind": int(m.get("raid_kind", -1)),
		"eggs_held": int(m.get("eggs_held", 0)), "food_left": int(m.get("food_left", 0)), "lost": bool(c.parts.get("lost", false)),
		"done": lab.quest.done_at.keys(), "flags": lab.quest.flags.duplicate(), "step": lab.quest.step}

func shim(lab) -> Node:
	var stage := Bridge.new()
	root.add_child(stage)
	stage.set_process(false)
	stage.world = lab.world
	stage.cur = lab.cur
	return stage

func save_point(lab, name: String, out: Dictionary) -> void:
	var stage := shim(lab)
	var info: Dictionary = lab.world.field_info()
	var isl := {"id": "greybox", "seed": info.seed, "terrain_version": CporeTerrain.version(), "terrain_hash": info.hash}      # what island.gd scenario_ctx records
	var ctx := {"first_loop": true, "pack": true, "quest": lab.quest.to_dict(), "island": isl, "genome": lab.player_genome, "time": {"timescale": 1.0, "paused": false}}
	var err := Scenario.save(stage, ctx, "%s/%s" % [dir, name], "save", "")
	if err != "":
		push_error(err)
		fails += 1
	var f := facts(lab)
	# 600 ticks later, nobody touching the controls: the hash must be the same after a restart
	var snap: PackedByteArray = lab.world.snapshot()
	var qd: Dictionary = lab.quest.to_dict()
	lab.steps(600)
	f["hash_after_600"] = str(lab.cur.hash)
	f["facts_after_600"] = facts(lab)
	out[name] = f
	lab.restore_from(snap)               # go on from the save point as if nothing happened
	lab.quest.from_dict(qd)
	stage.queue_free()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	if phase == "save":
		_save()
	else:
		_load()
	quit(1 if fails else 0)

func _save() -> void:
	var out := {}
	var lab = Lab.new(SEED)
	save_point(lab, "c00_new_game", out)
	var m: Dictionary
	var seen := {}
	for i in 4000:
		lab.step()
		m = lab.mound()
		var rk := int(m.get("raid_kind", 0))
		var held := int(m.get("eggs_held", 0))
		if rk == 1 and not seen.has("home"):
			seen["home"] = true
			save_point(lab, "c01_scout_on_its_way", out)
		if rk == 2 and held > 0 and not seen.has("carry"):
			seen["carry"] = true
			save_point(lab, "c02_egg_on_the_scout", out)
		if rk == 3 and held > 0 and not seen.has("mound"):
			seen["mound"] = true
			save_point(lab, "c03_egg_in_the_mound", out)
			break
	# the egg on the ground: a fresh raid, the scout is killed while it carries the egg
	var lab2 = Lab.new(SEED)
	for i in 4000:
		lab2.step()
		var m2: Dictionary = lab2.mound()
		if int(m2.get("raid_kind", 0)) == 2 and int(m2.get("eggs_held", 0)) > 0:
			var mask := int(m2.get("raiders", 0))
			for k in range(1, 32):
				if mask & (1 << (k - 1)):
					lab2.world.debug({"op": 3, "id": k})
					break
			lab2.steps(30)
			lab2.cur = lab2.world.state()
			if int(lab2.mound().get("food_left", 0)) == 1:
				save_point(lab2, "c04_egg_on_the_ground", out)
			break
	# the bot plays the quest; a save as each task is done
	var lab3 = Lab.new(SEED)
	var bot = Bots.new(lab3, SEED)
	for t in ["egg_back", "friend", "recruit", "nest", "evolve"]:      # the save points before the walk to the giant; after it: test_giant_seen.gd
		bot.play(16000, Callable(), t)
		if lab3.task_tick(t) < 0:
			printerr("the competent bot did not finish ", t)
			fails += 1
			break
		save_point(lab3, "c%02d_after_%s" % [5 + ["egg_back", "friend", "recruit", "nest", "evolve"].find(t), t], out)
	# the lineage lost: the player dies three times
	var lab4 = Lab.new(SEED)
	for k in 3:
		lab4.world.debug({"op": 3, "id": 0})
		lab4.steps(400)
	save_point(lab4, "c10_lineage_lost", out)
	var f := FileAccess.open("%s/facts.json" % dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("save phase: %d save points written" % out.size())

func _load() -> void:
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/facts.json" % dir))
	var names := want.keys()
	names.sort()
	var checked := 0
	for name in names:
		var lab = Lab.new(SEED)
		var stage := shim(lab)
		var path := "%s/%s.json" % [dir, name]
		var parsed := Scenario.read(path)
		var line := "SAVETIE %s" % name
		if not parsed.ok:
			printerr("FAIL %s: read: %s" % [name, parsed.error])
			fails += 1
			continue
		if Scenario.state_is_old(parsed.state):
			printerr("FAIL %s: a save made by this very build is called old" % name)
			fails += 1
			continue
		var res: Dictionary = Scenario.load_into(parsed, stage, {})
		if not res.ok:
			printerr("FAIL %s: load_into: %s" % [name, res.error])
			fails += 1
			continue
		lab.cur = lab.world.state()
		lab.quest = lab.quest.get_script().new("res://game/data/quests/first.json")
		lab.quest.from_dict(parsed.dict.get("quest", {}))
		var got: Dictionary = JSON.parse_string(JSON.stringify(facts(lab)))   # through JSON like the saved side: 1 and 1.0 are the same fact
		var w: Dictionary = want[name]
		var bad := []
		for k in ["hash", "tick", "eggs", "pack", "dna_total", "dna_balance", "owned", "generation", "mound", "raid_kind", "eggs_held", "food_left", "lost", "step"]:
			if JSON.stringify(got[k]) != JSON.stringify(w[k]):
				bad.append("%s: saved %s, continued %s" % [k, w[k], got[k]])
		var gd: Array = got["done"]
		gd.sort()
		var wd: Array = w["done"]
		wd.sort()
		if JSON.stringify(gd) != JSON.stringify(wd):
			bad.append("quest done: saved %s, continued %s" % [wd, gd])
		if JSON.stringify(got["flags"]) != JSON.stringify(w["flags"]):
			bad.append("quest flags: saved %s, continued %s" % [w["flags"], got["flags"]])
		# the quest must not pay or complete anything the save did not already hold, in the first ticks after Continue
		lab.steps(600)
		if str(lab.cur.hash) != str(w["hash_after_600"]):
			bad.append("600 ticks after Continue the world differs from the world that went on without a restart")
		var g2: Dictionary = JSON.parse_string(JSON.stringify(facts(lab)))
		var wa: Dictionary = w["facts_after_600"]
		gd = g2["done"]
		gd.sort()
		wd = wa["done"]
		wd.sort()
		if JSON.stringify(gd) != JSON.stringify(wd) or g2["dna_total"] != wa["dna_total"] or JSON.stringify(g2["flags"]) != JSON.stringify(wa["flags"]):
			bad.append("600 ticks after Continue the quest (done %s, DNA %d, flags %s) differs from the uninterrupted run (done %s, DNA %d, flags %s)" % [gd, g2["dna_total"], g2["flags"], wd, wa["dna_total"], wa["flags"]])
		checked += 1
		if bad.is_empty():
			print("%s ok  (tick %d, done %s, flags %s)" % [line, int(w["tick"]), wd, w["flags"]])
		else:
			fails += 1
			printerr("FAIL %s:\n  %s" % [name, "\n  ".join(bad)])
		stage.queue_free()
	print("save-continue-tie: %d save points continued, %d failures" % [checked, fails])
