extends "res://game/tests/goals_test.gd"
# Soak (docs/briefs/soak-4-result.md): goals_test plus measurements; prints one "SOAK {json}" line. Changes nothing the bot does unless `saveload` is given.
#   ... --script res://game/tests/soak_goals.gd -- seed=N order=friend_first|nest_first [saveload]
var saveload := false
var saves: Array = []
var saved_keys := {}
var m := {"eggs_start": -1, "eggs_min": 99, "eggs_end": -1, "eggs_in_mound_max": 0, "raids": [], "friends_max": 0, "lost": false, "max_dist": 0.0}
var last_raid := -1
var soak_done := false
var only_key := ""
var trace := false
var card_tick := -1
var card_open := false

func _play() -> void:
	saveload = "saveload" in OS.get_cmdline_user_args()
	trace = "trace" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only_key = a.substr(5)
			saveload = true
	await super._play()

func _report() -> void:
	card_open = bool(ui.end_card.open)
	card_tick = tick()
	await super._report()

func _watch_guidance(state: Dictionary) -> void:
	super._watch_guidance(state)
	var parts: Dictionary = state.get("parts", {})
	var eggs := int(parts.get("eggs", -1))
	if m.eggs_start < 0:
		m.eggs_start = eggs
	m.eggs_min = mini(m.eggs_min, eggs)
	m.eggs_end = eggs
	m.lost = m.lost or bool(parts.get("lost", false))
	var mound := Guide.nest(state, "raider")
	m.eggs_in_mound_max = maxi(m.eggs_in_mound_max, int(mound.get("eggs_held", 0)))
	var rk := int(mound.get("raid_kind", 0))
	if rk != last_raid:
		last_raid = rk
		m.raids.append([int(state.tick), rk])
	var friends := 0
	for c in state.get("pack", []):
		var e: Dictionary = state.entities[int(c.id)]
		if bool(e.get("bonded", false)) and not bool(e.get("family", false)) and not bool(e.get("dead", false)):
			friends += 1
	m.friends_max = maxi(m.friends_max, friends)
	m.max_dist = maxf(m.max_dist, Vector2(float(state.entities[0].x), float(state.entities[0].z)).length())

func _do(g: Dictionary) -> void:
	if saveload and (only_key == "" or only_key == String(g.key)) and not saved_keys.has(String(g.key)) and int(state().active) < 0 and _editor() == null:
		saved_keys[String(g.key)] = true
		await _save_load(String(g.key))
	if trace and String(g.key).begins_with("herd_") and tick() % 16 < 2:
		var n := Guide.nest(state(), "grazer")
		print("  trace t=%d %s arrow=%s selected=%d locked=%d mode=%s singer=%d leader=%d call_i=%d call_n=%d scatter=%d err=%s me=%s" % [tick(), g.key, str(g.args), sui.selected_id, sui.locked_id, ui.mode,
			int(n.get("singer", -1)), int(n.get("leader", -1)), int(n.get("call_i", -1)), int(n.get("call_n", -1)), int(n.get("scatter_t", -1)), str(state().get("last_error", "")), _here()])
	if "near" in OS.get_cmdline_user_args() and String(g.key) == "pass_go":      # walk onto the mark: goals_test stops 6 m short of a 5 m trigger
		_keys_up()
		await walk_to(Vector2(g.x, g.z), 2.0, 400, func(): return int(state().active) >= 0)
		return
	await super._do(g)

func _facts() -> Dictionary:
	var s := state()
	var owned := []
	for p in s.parts.get("discovered", []):
		if bool(p.get("owned", false)):
			owned.append(String(p.id))
	var pack := []
	for p in s.get("pack", []):
		pack.append(int(p.id))
	pack.sort()
	var mound := Guide.nest(s, "raider")
	var done: Array = fq.quest.done_at.keys()
	done.sort()
	return {"hash": str(game.stage.world.hash()), "tick": tick(), "eggs": int(s.parts.eggs), "pack": pack, "dna": int(s.social.dna_total), "bal": int(s.social.dna_balance),
		"owned": owned, "mound": str(mound.get("state")), "raid_kind": int(mound.get("raid_kind", -1)), "eggs_held": int(mound.get("eggs_held", 0)), "done": done,
		"flags": JSON.stringify(fq.quest.flags), "pos": [snappedf(float(me().x), 0.01), snappedf(float(me().z), 0.01)]}

func _save_load(at: String) -> void:
	var was_paused: bool = game.stage.paused
	game.stage.paused = true
	await frames(2)
	game.stage.drain_orders()          # what save_game() does first: take it before the facts, so they are what the file holds
	var before := _facts()
	var err: String = island.save_game()
	var err2: String = island.load_game() if err == "" else "not saved"
	var after := _facts()               # at once: load_game is synchronous and the loaded world is not paused
	await frames(3)
	var diff := []
	for k in before:
		if JSON.stringify(before[k]) != JSON.stringify(after[k]):
			diff.append("%s: %s -> %s" % [k, before[k], after[k]])
	saves.append({"at": at, "tick": before.tick, "err": err + err2, "diff": diff})
	print("  saveload %s t=%d err=%s diff=%s" % [at, before.tick, err + err2, str(diff)])
	game.stage.paused = was_paused
	game.stage.timescale = 8.0
	last_act = -100

func _finish() -> void:
	if not soak_done:
		soak_done = true
		var out := m.duplicate()
		out.seed = seed_n
		out.order = loop_order
		out.saveload = saveload
		out.saves = saves
		if game != null and game.stage != null and fq != null:
			out.end_card = card_open
			out.card_tick = card_tick
			out.end = tick()
			out.hash = str(game.stage.world.hash())
			out.tasks = task_at
			out.timeline = timeline
			out.deaths = died_at
			out.last_key = last_key
			out.pos = [snappedf(float(me().x), 0.1), snappedf(float(me().z), 0.1)]
			out.mound = str(Guide.nest(state(), "raider").get("state", ""))
		out.errors = log.errors.slice(0, 20)
		print("SOAK " + JSON.stringify(out))
	super._finish()
