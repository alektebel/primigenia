extends RefCounted
## Experiences: a whole fight in one preset (experiences/<id>.json). Not a plug-in (it lives in core/). `apply` sets the fight style, the numbers, the rules,
## and (unless `rules_only`) the kit, the foes and the friends, then restarts the fight. `capture` makes a preset out of what is on screen (F5 saves it).
##
## A preset: {title, note, lines: [3 strings], style, kit: id or [4 move ids], player_size, foes: [{brain, kit, size}], friends: n, rules: [ids],
##            numbers: {"<key>": value}}  (the keys are the ones F5 saves in a pick: "global.x", "melee.x", "move:bite.windup", "<rule>.x").

const Registry := preload("res://lab/blobs/core/registry.gd")

## Applies preset `id`. `lab` (optional) is the lab node: it changes the style and remembers the combination for the marks. Returns false if there is no such preset.
static func apply(sim, id: String, rules_only := false, lab = null) -> bool:
	var data = sim.data
	id = data.exp_for(id)
	var e: Dictionary = data.experiences.get(id, {})
	if e.is_empty():
		return false
	sim.tuning.reset_all()
	var nums: Dictionary = e.get("numbers", {})
	for k in nums:
		if sim.tuning.has_key(k):
			sim.tuning.set_value(k, float(nums[k]))
	var sid := str(e.style)
	var st = sim.registry.get_item("styles", sid)
	if st != null:
		if lab != null:
			lab.set_style(sid)
		else:
			sim.style = st
	sim.rules = []
	for rid in e.get("rules", []):
		var r = sim.registry.get_item("rules", str(rid))
		if r != null:
			sim.rules.append(r)
	if not rules_only:
		var kit = e.get("kit", "biter")
		var kit_id: String = "exp:" + id if kit is Array else str(kit)
		sim.config.player_kit = kit_id
		sim.config.player_size = str(e.get("player_size", "medium"))
		var foes: Array = e.get("foes", [])
		sim.config.foe_list = foes.duplicate(true)
		sim.config.n_foes = foes.size()
		if not foes.is_empty():
			sim.config.foe_brain = str(foes[0].get("brain", "brawler"))
			sim.config.foe_kit = str(foes[0].get("kit", "bite_only"))
			sim.config.foe_size = str(foes[0].get("size", "medium"))
		sim.config.n_friends = int(e.get("friends", 0))
		sim.config.foe_mode = "ground"
		sim.config.foe_mix = []
		sim.config.n_wild = 0
		sim.config["carry"] = bool(e.get("carry", false))                      # a bond made here stays through the retries (sim.on_bonded)
		sim.config.arena = e.get("arena", {})                                  # a scenario's layout, spawn spots and starting health (the scenarios brief)
		sim.config.player_at = e.get("player_at", null)
		sim.config.player_hp = float(e.get("player_hp", 1.0))
		sim.config.friends_at = e.get("friends_at", [])
		sim.bonding.set_style(str(e.get("bond", "")))                           # a scenario may start with a bonding style on (loop: copy)
		sim.mode = sim.registry.get_item("modes", "ground")
	sim.exp_id = id
	sim.scenario = e if e.has("scenario") else {}
	sim.scenario_id = str(e.get("scenario", ""))
	sim.reset_fight()
	if not rules_only:
		sim.set_kit(sim.player, sim.config.player_kit)
	if lab != null:
		lab._combo_changed()
	return true

## The preset that describes the fight on screen now (what F5 saves).
static func capture(sim, title: String) -> Dictionary:
	var foes: Array = []
	for b in sim.blobs:
		if b.team == "foe" and not b.has_meta("extra_wild"):
			foes.append({"brain": b.brain_id, "kit": b.kit_id, "size": b.size})
	var ids: Array = []
	for r in sim.rules:
		ids.append(r.id)
	var nums := {}
	for k in sim.tuning.over:
		nums[k] = sim.tuning.over[k]
	return {"title": title, "note": "saved from the lab (F5): the numbers, rules, kit and foes on screen then", "lines": ["saved from the lab: %s style, kit %s" % [sim.style.id, sim.config.player_kit], "%d foes, %d friends, rules: %s" % [foes.size(), int(sim.config.n_friends), ", ".join(ids) if not ids.is_empty() else "none"], "based on: %s" % sim.exp_id],
			"style": sim.style.id, "kit": (sim.player.kit as Array).duplicate(), "player_size": sim.config.player_size, "foes": foes, "friends": int(sim.config.n_friends), "rules": ids, "numbers": nums}

## Writes a captured preset to `dir` (user://blob_lab/experiences/). Returns the id (the file name without .json), "" if it could not be written.
static func save(dir: String, e: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
	var id := "saved_" + stamp
	var n := 1
	while FileAccess.file_exists("%s/%s.json" % [dir, id]):
		id = "saved_%s_%d" % [stamp, n]
		n += 1
	var f := FileAccess.open("%s/%s.json" % [dir, id], FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(e, "\t"))
	return id

static func next_id(data, cur: String, dir: int) -> String:
	var order: Array = data.experience_order
	if order.is_empty():
		return ""
	return order[posmod(order.find(cur) + dir, order.size())]
