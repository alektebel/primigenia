extends SceneTree
# EV-1 tie-in, the GDScript half: the five completion conditions of the first chain (game/stage/quest.gd, the real file) evaluated on
# the real state schema of the first-loop world (CporeWorld.state()) with the facts they read set to each combination, against the
# table the abstract model exports (tools/proof/prologue_model.py quest_table). Run by `make proof`.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/prologue_quest_tie.gd -- table=<json>
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Quest := preload("res://game/stage/quest.gd")
const Setup := preload("res://game/stage/stage_setup.gd")
const GRAZER := 0

func _init() -> void:
	var table_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("table="):
			table_path = a.substr(6)
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(table_path))
	var entry: Dictionary = Cache.build(Cache.game_params(1, "greybox"), CporeTerrain.new(), "", false)
	var data := Data.new()
	data.setup(entry, false)
	var setup = Setup.new()
	var probe := CporeWorld.new()
	probe.set_field(entry)
	probe.reset({"terrain": 2})
	var manifest := preload("res://game/stage/profile.gd").load_json("res://game/data/parts.json")
	var player := preload("res://game/stage/profile.gd").from_studio(preload("res://game/stage/profile.gd").load_json("res://game/data/starters/e_first.json"), manifest)
	var cfg: Dictionary = Setup.build(data, 1, player.profile, Setup.garfio_profile(manifest), true, probe, true, false, {}, true)
	var world := CporeWorld.new()
	world.set_field(entry)
	world.reset(cfg)
	var base: Dictionary = world.state()
	var fails := 0
	var grazers: Array = []
	for i in range(1, base.entities.size()):
		if int(base.entities[i].species) == GRAZER and not bool(base.entities[i].get("family", false)):
			grazers.append(i)
	print("quest-tie: real state has %d grazers, %d nests, pack %d" % [grazers.size(), base.nests.size(), base.pack.size()])
	for row in rows:
		var st: Dictionary = base.duplicate(true)
		st.pack = []
		for k in int(row.pack_grazers):
			st.pack.append({"id": grazers[k], "slot": k, "mode": "follow", "hp": 60.0})
		st.social_events = []
		if int(row.pickup) == 1:
			st.social_events = [{"type": 35, "move": 3, "tick": 1}]
		for n in st.nests:
			if str(n.kind) == "raider":
				n.state = "broken" if int(row.mound) == 1 else "alive"
		st.ancestry.count = 2 if int(row.evolved) == 1 else 1
		st.social.dna_total = int(row.dna_total)
		for p in st.parts.discovered:
			if str(p.id) == "pua":
				p.owned = int(row.evolved) == 1
		if int(row.evolved) == 1 and not st.parts.discovered.any(func(p): return str(p.id) == "pua"):
			st.parts.discovered.append({"id": "pua", "index": 15, "owned": true, "level": 1})
		var q := Quest.new("res://game/data/quests/first.json")
		for t in 8:
			q.update(st)
		var mask := 0
		for i in q.steps().size():
			if q.done_at.has(String(q.steps()[i].id)):
				mask |= 1 << i
		if mask != int(row.done):
			fails += 1
			printerr("FAIL: ", row, " quest.gd completed mask ", mask)
	print("quest-tie: %d cases, %d failures" % [rows.size(), fails])
	quit(1 if fails else 0)
