extends "res://game/tests/first_quest_e2e.gd"
# FL1 skeleton: real click-walk / B / skill presses / bite; no debug operations.
# Later briefs add raid, nest HP, beats, evolution and both orders to this harness.
var capture_long_fight := false
var loop_dodges := 0
var loop_raid := -1
var loop_egg := -1
var loop_fight := -1
var loop_friend := -1
var loop_nest := -1
var loop_recruit := -1
var loop_evolve := -1
var loop_order := "friend_first"
var loop_island := "greybox"
var loop_bites := 0
var replay_start := PackedByteArray()
var replay_from := 0
var replay_segments: Array = []
var spawn_only := false
var siblings_at_start: Array = []
var loop_deaths := 0
var loop_gap := 0
var loop_last_stimulus := 0
var loop_was_dead := false
var loop_stalls := 0

func _run() -> void:
	wall_limit_s = 1400.0
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("order="):
			loop_order = arg.substr(6)
		elif arg.begins_with("island="):
			loop_island = arg.substr(7)
	check(loop_order in ["friend_first", "nest_first"], "valid route order")
	game.settings.merge({"seed": seed_n, "first_loop": true, "island": loop_island, "grass": 0,
		"wild": true, "herds": true, "secrets": false, "quality": "low", "onboarding": 0x1ff}, true)
	for arg in OS.get_cmdline_user_args():
		if arg == "faceoff":      # ALPHA-1: the old duel fight (the default is the pointer fight, Game.POINTER_DEFAULT); keeps the fallback proven
			game.pointer_mode = false
		elif arg == "spawn-only":
			spawn_only = true
		elif arg == "capture-long-fight":
			capture_long_fight = true
	change_scene_to_file("res://game/main.tscn")
	if not check(await until(func(): return _scene_is("main_menu.gd"), 3000), "menu boots"):
		return _finish()
	current_scene.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd")), "first-loop island boots"):
		return _finish()
	island = current_scene
	game.stage.paused = true
	sui = island.stage_ui
	ui = sui.ui
	fq = island.first_quest
	await frames(3)
	for c in state().get("pack", []):
		if bool(ent(int(c.id)).get("family", false)):
			siblings_at_start.append(int(c.id))
	check(siblings_at_start.size() == 3, "AL-3 three siblings in pack at hatch")
	check(sui.pack_slots.rows.size() == 3, "three portraits with health and disband controls")
	# FL7's original two-followers gate is extended to three by A174.
	print("first_loop hatch seed=%d sibs=%d tick=%d" % [seed_n, siblings_at_start.size(), tick()])
	check(game.stage.cur.loadout.known == 1, "bite is the only known attack at boot")
	check(island._genome.parts.filter(func(p): return p.type == "pata").size() == 2, "boot body has two mirrored leg pairs")
	var jaws := false
	for part in game.stage.cur.parts.discovered:
		if part.id == "fauces":
			jaws = bool(part.owned) and int(part.level) == 1
	check(jaws, "new-game jaws are owned at level one")
	check(ui.minimap.nest_sites.size() == 2, "both nest minimap icons are present")
	# Existing Sweet Straw lore (flora.json): its low heart is sweet. FL1 only
	# verifies food flora near home; FL4 introduces the actual reed pickup node.
	var food_distance := INF
	for prop in island.props.records:
		if prop.id == "paja_dulce":
			food_distance = minf(food_distance, Vector2(prop.p.x, prop.p.z).distance_to(island._nest))
	print("first_loop food seed=%d visual_sweet_straw_m=%.2f" % [seed_n, food_distance])
	check(food_distance <= 30.0, "food flora within 30m of home")
	check(game.stage.log_debug.is_empty(), "boot uses no debug operations")
	if not check(island.first_loop_sites.size() == 2, "both nests placed"):
		return _finish()
	var rect := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for kind in ["grazer", "raider"]:
		var p: Vector2 = island.first_loop_sites[kind].pos
		var marker := Vector3(p.x, game.data.ground(p.x, p.y) + 2.5, p.y)
		var screen: Vector2 = island.camera.unproject_position(marker)
		print("first_loop projection seed=%d kind=%s screen=%s camera=%s" % [seed_n, kind, screen, island.camera.position])
		check(not island.camera.is_position_behind(marker) and rect.has_point(screen), "%s marker inside spawn view (sight=0)" % kind)
	check(loop_island != "greybox" or island.valley_props != null, "greybox valley props exist")
	if island.valley_props != null:
		var guard: Node3D = island.valley_props.guard
		var tip := guard.position + Vector3.UP * 5.0
		var screen: Vector2 = island.camera.unproject_position(tip)
		check(not island.camera.is_position_behind(tip) and rect.has_point(screen), "Pass guard silhouette inside spawn view (giant_sight=0)")
		print("first_loop giant projection seed=%d screen=%s" % [seed_n, screen])
	await _capture_spawn()
	if spawn_only:
		return _finish()
	replay_start = game.stage.world.snapshot()
	replay_from = game.stage.log_inputs.size()
	game.world_ticked.connect(_observe_loop)
	game.stage.timescale = TIMESCALE
	game.stage.paused = false
	await _loop_raid()
	if loop_order == "friend_first":
		await _loop_befriend()
	var destination: Vector2 = island.first_loop_sites.raider.pos
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false}
	await walk_to(destination, 2.0, 5000, func(): return int(state().active) >= 0)
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false}     # a player lets go of Shift: held, it keeps spending the fight's stamina
	if int(state().active) >= 0:
		if loop_fight < 0:
			loop_fight = tick()
		sui.select_id(int(state().active) + 1)
		ui.set_mode(&"attack")
	# The four windows follow the rules of review-rules (one reed) and A263 (the chase). 12 seeds x 2 orders on alpha-candidate-4, ticks: fight 117-128,
	# friend 761-2136, recruit 1701-3042, evolve 2997-4349.
	check(loop_fight >= 30 and loop_fight <= 300, "first raid fight starts between 30 and 300 ticks")
	await _loop_break_nest()
	if loop_order == "nest_first":
		await _loop_befriend()
	await _loop_second_friend()
	await _loop_meal()
	await _loop_evolve()
	game.stage.paused = true
	check(game.stage.log_debug.is_empty(), "play uses no debug operations")
	check(loop_deaths <= 1, "FL5 at most one death before evolution")
	check(loop_gap <= 900, "FL5 stimulus gap at most 900 ticks")
	var replay := CporeWorld.new()
	check(replay.set_field(game.terrain) == 0 and replay.restore(replay_start) == 0, "replay restores initial snapshot and terrain")
	for segment in replay_segments + [{"inputs": game.stage.log_inputs.slice(replay_from)}]:
		for input in segment.inputs:
			if input.has("run"):
				replay.set_run(int(input.run) != 0)
				replay.set_walk(int(input.get("walk", 0)) != 0)
			if int(input.get("jump", 0)) != 0:
				replay.jump()
			replay.step(input)
		if segment.has("edit"):
			check(replay.nest_edit(segment.edit) == 0, "replay accepts the same nest edit")
	check(replay.hash() == game.stage.cur.hash, "replay produces the same final hash")
	print("first_loop seed=%d island=%s order=%s sight=0 raid=%d fight=%d egg=%d friend=%d recruit=%d nest=%d evolve=%d deaths=%d gap=%d bites=%d stalls=%d hash=%s" % [seed_n, loop_island, loop_order, loop_raid, loop_fight, loop_egg, loop_friend, loop_recruit, loop_nest, loop_evolve, loop_deaths, loop_gap, loop_bites, loop_stalls, game.stage.cur.hash])
	_finish()

## A263.2: the thief is running with the egg at the first step; look for two seconds, bite it and return the dropped egg.
func _loop_raid() -> void:
	var eggs0 := int(state().parts.eggs) + 1
	var scout := [-1]
	var mask := int(_mound().get("raiders", 0))
	for i in 32:
		if (mask >> i) & 1:
			scout[0] = i + 1
	var on_raid := func(sample: Dictionary):
		for ev in sample.get("social_events", []):
			if int(ev.type) != 35:
				continue
			if int(ev.move) == 3:
				loop_egg = int(ev.tick)
	game.world_ticked.connect(on_raid)
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false}
	loop_raid = tick()
	if not check(scout[0] > 0 and int(_mound().raid_kind) == 2 and eggs0 == 3, "A263.2: play opens with one of the three eggs on the scout"):
		game.world_ticked.disconnect(on_raid)
		return
	await ticks(20)
	sui.select_id(scout[0])
	if game.pointer_mode:
		_pbite(scout[0])          # pointer fight: click the foe = LOCK + repeating ATTACK
	else:
		ui.set_mode(&"attack")
		ui._press(0)
	await until(func(): return int(state().active) >= 0, 2000)      # one click runs it down
	if int(state().active) >= 0:
		loop_fight = tick()
		await _fight_catching_breath()
	var n := _mound()
	check(int(n.get("food_left", 0)) == 1, "hit drops an egg node")
	if int(n.get("food_left", 0)) == 1:
		await walk_to(Vector2(float(n.food_x), float(n.food_z)), 1.0, 600)
		game.stage.queue_order({"verb": 15, "target": int(n.food_id)})
		await ticks(2)
	check(loop_egg >= 0 and int(state().parts.eggs) == eggs0, "eat returns the stolen egg")
	print("first_loop raid seed=%d raid=%d fight=%d egg=%d" % [seed_n, loop_raid, loop_fight, loop_egg])
	game.world_ticked.disconnect(on_raid)

## FL2: fight what comes, walk to the raider mound and bite it until it breaks (the bite order is the real verb: the click on the mound).
## FL7 restores the A187 gate. Population win-rate band is measured separately; FL5 checks pacing.
func _loop_break_nest() -> void:
	var started := tick()
	var mound_id := 3202
	var dna0 := int(state().social.dna_balance)
	var reward := [-1]
	var break_seen := [false]
	# Nest reward is a distinct event 15 (DNA) after 34/1. Kills and exploration
	# during the approach also raise the balance, so the balance delta is not the reward.
	var on_reward := func(sample: Dictionary):
		for ev in sample.get("social_events", []):
			if int(ev.type) == 34 and int(ev.target) == mound_id and int(ev.move) == 1:
				break_seen[0] = true
			elif break_seen[0] and int(ev.type) == 15 and int(ev.move) == 3:
				reward[0] = int(ev.value)
				break_seen[0] = false
	game.world_ticked.connect(on_reward)
	var nest: Dictionary = {}
	var deaths := 0
	var was_dead := false
	while tick() - started <= 6000 and not lineage_over(state().parts):
		if game.stage.paused: # a respawn's headless hatch completes on the next deferred frame
			await frames(1)
			continue
		var is_dead := bool(me().get("dead", false))
		if is_dead and not was_dead:
			deaths += 1
		was_dead = is_dead
		if is_dead:
			await frames(1)
			continue
		if int(state().active) >= 0:
			await _fight_catching_breath()
			continue
		nest = _mound()
		if nest.is_empty() or str(nest.state) == "broken":
			break
		if Vector2(me().x - float(nest.x), me().z - float(nest.z)).length() > 6.0:
			# the planner (GO) takes the player into the hollow; the bite order itself walks in a straight line (as an attack on a creature does)
			await walk_to(Vector2(float(nest.x), float(nest.z)), 4.0, 3000, func(): return int(state().active) >= 0)
			continue
		if game.stage._order_queue.is_empty():     # the C bite order ends with each bite: send it again (a rejected one on cooldown changes nothing)
			game.stage.queue_order({"verb": 5, "target": mound_id, "move": 0})
			loop_bites += 1
			if loop_bites % 50 == 1:
				print("first_loop nest try=%d tick=%d last_error=%s stamina=%.1f dist=%.1f hp=%s active=%d" % [loop_bites, tick(), str(state().get("last_error", "")), float(me().stamina), Vector2(me().x - float(nest.x), me().z - float(nest.z)).length(), str(nest.hp), int(state().active)])
		await frames(4)
	nest = _mound()
	var broken := not nest.is_empty() and str(nest.state) == "broken"
	if broken:
		loop_nest = tick()
	var found := false
	for part in state().parts.discovered:
		if part.id == "pua":
			found = true
	var dna_gain := int(state().social.dna_balance) - dna0
	var gone := -1
	if broken and not game.stage.paused:
		await ticks(2) # timed loop continues while survivors leave
		gone = 0
		for id in nest.get("members", []):
			if bool(ent(int(id)).get("hidden", false)) or bool(ent(int(id)).get("dead", false)):
				gone += 1
	if lineage_over(state().parts):
		deaths = maxi(deaths, 1)     # the run stops paused when the lineage ends, before a dead flag may be seen
	print("first_loop nest seed=%d broken=%s break_tick=%d bites_ordered=%d nest_hp=%s deaths=%d ticks=%d pua=%s dna_gain=%d lineage_ended=%s gone=%d/%d" % [seed_n, "yes" if broken else "no", loop_nest, loop_bites, str(nest.get("hp", "?")), deaths, tick() - started, str(found), dna_gain, str(lineage_over(state().parts)), gone, nest.get("members", []).size()])

	check(broken, "raider mound breaks with siblings")
	check(found, "broken mound discovers pua")
	game.world_ticked.disconnect(on_reward)
	check(int(reward[0]) == 25, "broken mound grants 25 DNA")
	check(loop_nest >= 0 and loop_nest <= 6600, "FL5 nest broken by tick 6600")
	check(_grazer_nest().get("members", []).all(func(id): return bool(ent(int(id)).bonded) or not bool(ent(int(id)).dead)), "wild grazers survive raids; recruited fighters can die (A108)")
	var lost := 0
	for id in siblings_at_start:
		if bool(ent(id).get("dead", false)):
			lost += 1
	print("first_loop sibs_lost=%d dodge_orders=%d" % [lost, loop_dodges])

const V_ATTACK_ORDER := 5

static func lineage_over(parts: Dictionary) -> bool:
	return bool(parts.get("lost", false))

## Read the visible sidestep/hold and charge, like combat_bots.c's dodge policy.
## Contact estimate uses the public move table and observed body radii. It is
## test-agent input selection only; C still owns attacks, motion and evasion.
static func charge_response(sample: Dictionary) -> int:
	var fighters: Array = sample.get("combat", {}).get("fighters", [])
	var pc: Dictionary = {}
	for f in fighters:
		if int(f.world_id) == 0:
			pc = f
	if pc.is_empty():
		return 0
	var player: Dictionary = sample.entities[0]
	var pr := maxf(0.6 if int(player.radius_cm) == 0 else float(player.radius_cm) * 0.01, 0.4)
	var moves: Array = CporeWorld.moves()
	var charge: Dictionary = moves[1]
	var dodge: Dictionary = moves[5]
	var waiting := false
	for f in fighters:
		if int(f.world_id) <= 0 or int(f.team) != 1 or not bool(f.alive):
			continue
		var target := int(f.get("target", -1))
		if target < 0:
			target = int(f.get("lock", -1))
		if target != 0:
			continue
		if bool(f.get("raid_hold", false)):
			waiting = true # leave the player's action free for the advertised lunge
			continue
		if int(f.move) != 1 or int(f.phase) not in [1, 2]:
			continue
		var foe: Dictionary = sample.entities[int(f.world_id)]
		var er := 0.6 if int(foe.radius_cm) == 0 else float(foe.radius_cm) * 0.01
		var distance := Vector2(float(foe.x) - float(player.x), float(foe.z) - float(player.z)).length()
		var travel := int(maxf(0.0, distance - pr - er - 0.35) / (float(charge.reach) / float(charge.active)))
		if travel >= int(charge.active) - (int(f.phase_tick) if int(f.phase) == 2 else 0):
			continue
		var remaining := (int(f.phase_length) - int(f.phase_tick) if int(f.phase) == 1 else 0) + travel
		if int(pc.phase) == 0 and int(pc.get("stun", 0)) == 0 and float(pc.stamina) >= float(dodge.stamina) + 2.0 and remaining >= int(dodge.windup) and remaining <= int(dodge.windup) + int(dodge.active) - 1:
			return 9
		waiting = true
	return 1 if waiting else 0

## Explicit WAIT cancels a standing FLEE/ATTACK: CONTINUE keeps spending.
## Finish only a foe below half the public level-one bite damage (a conservative
## one-bite margin); otherwise retain the existing low-health escape policy.
static func fight_verb(player: Dictionary, foe: Dictionary) -> int:
	if float(player.stamina) <= 12.0:
		return 1
	if float(player.hp) < 25.0 and float(foe.hp) > float(CporeWorld.moves()[0].damage) * 0.5:
		return 6
	return 5

## Like first_quest_e2e's `_fight_out`, but a player out of breath stops pressing (any press spends or restarts the regen delay: two exhausted
## fighters that keep pressing stand 17 m apart for 5000 ticks) and lets the stamina come back before the next bite.
func _fight_catching_breath() -> void:
	if game.pointer_mode:
		await _pointer_fight()
		return
	var f0 := tick()
	game.stage.timescale = minf(TIMESCALE, 4.0)
	sui._pending_attack = null
	while int(state().active) >= 0 and tick() - f0 < 900 and not lineage_over(state().parts):
		if capture_long_fight and tick() - f0 >= 300:
			game.stage.paused = true
			var snapshot := FileAccess.open("/tmp/fl3-stall.cpstate", FileAccess.WRITE)
			snapshot.store_buffer(game.stage.world.snapshot())
			snapshot.close()
			var field := FileAccess.open("/tmp/fl3-stall.field", FileAccess.WRITE)
			field.store_var(game.terrain)
			field.close()
			var observed := FileAccess.open("/tmp/fl3-stall.json", FileAccess.WRITE)
			observed.store_string(JSON.stringify(state()))
			observed.close()
			print("first_loop captured long fight seed=%d tick=%d /tmp/fl3-stall.{cpstate,field,json}" % [seed_n, tick()])
			quit(0)
			return
		var id := int(state().active) + 1
		if sui.selected_id != id:
			sui.select_id(id)
		ui.set_mode(&"attack")
		var response := charge_response(state())
		var verb := response if response else fight_verb(me(), ent(id))
		if verb == 9:
			sui._pending_attack = null
			sui._send({"verb": 9, "dir": 0}, "dodge the charge")
			loop_dodges += 1
		elif verb == 1 or verb == 6:
			sui._pending_attack = null
			sui._send({"verb": verb}, "rest" if verb == 1 else "flee")
		elif tick() - f0 < 70:
			# Bring the enemy toward the pack while A108's reaction delay runs.
			var centre := Vector2.ZERO
			var count := 0
			for c in state().get("pack", []):
				var e := ent(int(c.id))
				centre += Vector2(float(e.x), float(e.z))
				count += 1
			if count > 0:
				centre /= count
				var heading := (centre - Vector2(float(me().x), float(me().z))).normalized()
				sui._send({"verb": 3, "hx": roundi(heading.x * 32767), "hz": roundi(heading.y * 32767)}, "cover pack")
		else:
			ui._press(0)
		await frames(1)

	game.stage.timescale = TIMESCALE

## Pointer fight (A232): the careful player (`_pbite`, `_dash_out` come from first_quest_e2e). Click the foe, dash out of a wedge, flee under 25 hp.
func _pointer_fight() -> void:
	var f0 := tick()
	var last_damage := f0            # last tick anyone in the fight lost hp
	var hp_seen := {}                # world id -> hp
	var stalled := false             # reported once per fight
	game.stage.timescale = minf(TIMESCALE, 8.0)
	while int(state().active) >= 0 and tick() - f0 < 900 and not lineage_over(state().parts):
		var id := int(state().active) + 1
		for f in state().combat.fighters:
			var w := int(f.world_id)
			if float(f.hp) < float(hp_seen.get(w, -1.0)) - 0.01:
				last_damage = tick()
			hp_seen[w] = float(f.hp)
		if OS.has_environment("E2E_TRACE") and tick() % 50 == 0:
			print("   pf t%d hp %.0f foe#%d hp %.0f kept %d paused %s ts %.1f dist %.1f foe %.1f,%.1f me %.1f,%.1f phase %s" % [tick(), float(me().hp), id, float(ent(id).hp), sui.pf.kept_target.call(), str(game.stage.paused), game.stage.timescale, dist_to(id), float(ent(id).x), float(ent(id).z), float(me().x), float(me().z), str(state().combat.fighters.map(func(f): return [int(f.world_id), int(f.phase), bool(f.alive)]))])
		if float(me().hp) < 25.0 and float(ent(id).hp) > 10.0:
			sui._send({"verb": 6}, "flee")
		else:
			_pbite(id)
			# RULE-1: a player who dashes out of every wind-up and never walks in is never hit and never hits; the game has no timeout for it. 300 ticks (FL3's
			# long-fight window) in which nobody loses hp is a stall, and a stall is a FAILED run, with its state. The bot then stops dashing until
			# somebody is hurt, only so that the later windows are still measured.
			if tick() - last_damage < 300:
				_dash_out()
			elif not stalled:
				stalled = true
				loop_stalls += 1
				check(false, "fight stalemate: nobody lost hp for 300 ticks (tick %d, hp %.0f and %.0f of foe %d, stamina %.0f and %.0f, %.1f m apart)" % [tick(), float(me().hp), float(ent(id).hp), id, float(me().stamina), float(ent(id).stamina), dist_to(id)])
		await frames(1)
	game.stage.timescale = TIMESCALE

func _fight_out(_start: int) -> void:
	await _fight_catching_breath()

func _mound() -> Dictionary:
	for n in state().get("nests", []):
		if int(n.id) == 3202:
			return n
	return {}

func _grazer_nest() -> Dictionary:
	for n in state().get("nests", []):
		if str(n.kind) == "grazer":
			return n
	return {}

# One reed, then each friend's own two phrases (R2). Re-approach the live leader
# after a raid/scatter instead of waiting at an obsolete click destination.
static func reed_on_approach(home: Vector2, leader: Vector2, reed: Vector2) -> bool:
	# Collect provisions on the way when they lie between HOME and the herd.
	# A reed beyond the herd still belongs to the later foraging journey.
	return home.distance_to(reed) + reed.distance_to(leader) <= home.distance_to(leader) * 1.1

var loop_replaced := false

func _loop_befriend(second := false) -> void:
	var n := _grazer_nest()
	if not check(not n.is_empty(), "grazer nest exists"):
		return
	var leader := int(n.leader)
	var existing: Array = n.members.filter(func(id): return bool(ent(int(id)).bonded))
	if second and existing.is_empty():
		return
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false, "walk": true}
	if (second or loop_order == "nest_first") and dist_to(leader) > 25.0:
		# The HOME corridor is the dry route around the knoll between hollows.
		# Cancel the last fight/recruit intent before giving new ground clicks.
		sui.cancel_verb()
		island.player_input.keys_override.walk = false
		await walk_to(island._nest, 8.0, 900)
		var reed := Vector2(float(n.food_x), float(n.food_z))
		if not second and reed_on_approach(island._nest, Vector2(float(ent(leader).x), float(ent(leader).z)), reed):
			await walk_to(reed, 1.5, 1800)
			game.stage.queue_order({"verb": 15, "target": int(n.food_id)})
			await ticks(2)
			check(bool(_grazer_nest().carried_reed), "collect the approach reed through eat")
		await walk_to(Vector2(float(ent(leader).x), float(ent(leader).z)), 18.0, 1800)
		island.player_input.keys_override.walk = true
	var started := tick()
	while tick() - started < 1800:
		n = _grazer_nest()
		if int(n.beat) >= 1 and int(n.scatter_t) == 0:
			break
		await walk_to(Vector2(float(ent(leader).x), float(ent(leader).z)), 5.0, 60)
		await frames(3)
	n = _grazer_nest()
	print("first_loop approach seed=%d second=%s tick=%d beat=%d scatter=%d" % [seed_n, second, tick(), int(n.beat), int(n.scatter_t)])
	if not check(int(n.beat) >= 1 and int(n.scatter_t) == 0, "beat1 quiet approach (or nearby raid help)"):
		return
	while int(_grazer_nest().beat) == 1:
		n = _grazer_nest()
		print("first_loop reed tick=%d left=%d leader=(%.1f,%.1f) reed=(%.1f,%.1f)" % [tick(), int(n.food_left), float(ent(leader).x), float(ent(leader).z), float(n.food_x), float(n.food_z)])
		if not bool(n.carried_reed):
			await walk_to(Vector2(float(n.food_x), float(n.food_z)), 1.5, 1800)
			game.stage.queue_order({"verb": 15, "target": int(n.food_id)})
			await ticks(2)
		if not check(bool(_grazer_nest().carried_reed), "reed picked through eat"):
			return
		await walk_to(Vector2(float(ent(leader).x), float(ent(leader).z)), 2.0, 1800)
		sui.select_id(leader)
		await ticks(1)
		check(ui.petals.gift_item == 0 and ui.petals.gift_count == 1, "carried reed appears as one plant gift")
		_key(KEY_G)
		var given := tick()
		while tick() - given < 150 and bool(_grazer_nest().carried_reed):
			await frames(1)
		if not check(not bool(_grazer_nest().carried_reed), "reed gift completes before another pickup"):
			return
	if not check(int(_grazer_nest().beat) >= 2, "beat2 reeds shared"):
		return
	await walk_to(Vector2(float(ent(leader).x), float(ent(leader).z)), 10.0, 1800)
	var friend := -1
	var heard := []                      # the length of each call answered whole
	started = tick()
	while tick() - started < 900 and friend < 0:      # R2: two phrases, one note a third of a second; the second grazer may let the first one settle in the pack for 30 s
		n = _grazer_nest()
		if int(n.call_n) > 0 and int(n.scatter_t) == 0:
			if int(n.call_i) == int(n.call_n) - 1:
				heard.append(int(n.call_n))
			if sui.selected_id != int(n.singer) or ui.mode != &"befriend":
				ui.set_mode(&"befriend")
				sui.lock_target(int(n.singer))
			ui._press(int(n.call[int(n.call_i)]))
			await ticks(3)
		else:
			await frames(1)
			if tick() % 100 == 0 and OS.has_environment("E2E_TRACE"):
				print("   song wait t%d nest %s me %.1f,%.1f members %s" % [tick(), str(n), float(me().x), float(me().z), str(n.members.map(func(i): return [i, ent(int(i)).get("dead"), ent(int(i)).get("bonded"), ent(int(i)).x, ent(int(i)).z]))])
		for member in n.members:
			if int(member) not in existing and bool(ent(int(member)).bonded):
				friend = int(member)
	print("first_loop song seed=%d second=%s calls=%s ticks=%d" % [seed_n, second, str(heard), tick() - started])
	# A243.1: a call for a replacement friend starts with 3 notes; the 4-note call is for a second living friend.
	var living_friends: Array = n.members.filter(func(id): return int(id) != friend and bool(ent(int(id)).bonded) and not bool(ent(int(id)).get("dead", false)))
	var count := 4 if second and not living_friends.is_empty() else 3
	check(heard == [count, count + 1], "two phrases, %d notes and one more (%s)" % [count, str(heard)])
	if not check(friend > 0, "call bonds a new non-leader grazer"):
		return
	check(not bool(ent(leader).bonded), "leader never bonds")
	await _join_grazer(friend)
	if second:
		loop_recruit = tick()
		check(_in_pack(friend) and (count == 3 or existing.any(func(id): return _in_pack(int(id)))), "two grazers share the pack")
		# a replacement call (the first friend was lost, A243.1) waits for a regrown reed: the pacing window is for the plain second invitation
		if count == 3:
			loop_replaced = true
		# who breaks the mound first is through it with the pack in under half a minute (A265.2: about 26 s here, 60 s alone before) and calls the herd right after
		var least := 900 if loop_order == "nest_first" else 1500
		check(loop_replaced or (loop_recruit >= least and loop_recruit <= 3600), "FL5 recruit pacing %d–3600 ticks (%d)" % [least, loop_recruit])
	else:
		loop_friend = tick()
		check(_in_pack(friend), "first grazer travels in pack")
		check(loop_friend >= 600 and loop_friend <= 2400, "FL5 first friend in pack pacing 600–2400 ticks")
	island.player_input.clear_destination()
	sui.cancel_verb()

func _loop_second_friend() -> void:
	await _loop_befriend(true)
	# A243.1: when the first friend was lost, the call above bonded a replacement; call once more for the second friend.
	var grazers := 0
	for c in state().get("pack", []):
		var e := ent(int(c.id))
		if bool(e.get("bonded", false)) and not bool(e.get("dead", false)) and not bool(e.get("family", false)):
			grazers += 1
	if grazers < 2:
		await _loop_befriend(true)

func _join_grazer(id: int) -> void:
	if _in_pack(id):
		return
	if state().get("pack", []).size() >= 3:
		var sibling := -1
		var weakest := INF
		for member in state().pack:
			var candidate := int(member.id)
			var e := ent(candidate)
			if not bool(e.get("family", false)) or bool(e.get("dead", false)):
				continue
			# Send the wounded/retreating sibling home; keep the two healthy
			# siblings for the mound instead of dismissing the nearest one.
			var health := float(e.hp) / maxf(float(e.get("hp_max", 100.0)), 1.0)
			if str(member.get("mode", "")) in ["home", "retreat"]:
				health -= 1.0
			if health < weakest:
				weakest = health
				sibling = candidate
		if not check(sibling > 0, "living sibling can free a slot"):
			return
		sui._send({"verb": 22, "target": sibling}, "send sibling home")
		await ticks(2)
		print("first_loop disband tick=%d sibling=%d in_pack=%s bonded=%s error=%s distance=%.1f" % [tick(), sibling, _in_pack(sibling), bool(ent(sibling).bonded), str(state().get("last_error", "")), Vector2(float(ent(sibling).x) - float(me().x), float(ent(sibling).z) - float(me().z)).length()])
		check(not _in_pack(sibling) and bool(ent(sibling).bonded), "disband keeps sibling bonded")
	await walk_to(Vector2(float(ent(id).x), float(ent(id).z)), 14.0, 900)
	sui.arm_verb(&"recruit")
	sui.lock_target(id)
	await ticks(2)

func _in_pack(id: int) -> bool:
	for c in state().get("pack", []):
		if int(c.id) == id:
			return true
	return false

func _capture_spawn() -> void:
	if evidence_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(evidence_dir)
	await frames(30)
	root.get_texture().get_image().save_jpg("%s/fl7-slots-seed%d.jpg" % [evidence_dir, seed_n], 0.93)
	# A plan-view capture uses the same built scene, without moving the world.
	var old: Transform3D = island.camera.transform
	var centre: Vector2 = island._nest
	island.chase_enabled = false
	island.camera.position = Vector3(centre.x, game.data.ground(centre.x, centre.y) + 220, centre.y + 0.01)
	island.camera.look_at(Vector3(centre.x, 0, centre.y), Vector3.FORWARD)
	var overlay := Control.new()
	root.add_child(overlay)
	overlay.draw.connect(func():
		var c: Vector2 = island.camera.unproject_position(Vector3(centre.x, game.data.ground(centre.x, centre.y), centre.y))
		for radius in [60.0, 90.0]:
			var points := PackedVector2Array()
			for k in 129:
				var a := k * TAU / 128.0
				var p: Vector2 = centre + Vector2(cos(a), sin(a)) * radius
				points.append(island.camera.unproject_position(Vector3(p.x, game.data.ground(p.x, p.y), p.y)))
			overlay.draw_polyline(points, Color(1, 0.8, 0.2), 2.0)
		for kind in island.first_loop_sites:
			var p: Vector2 = island.first_loop_sites[kind].pos
			var s: Vector2 = island.camera.unproject_position(Vector3(p.x, game.data.ground(p.x, p.y), p.y))
			overlay.draw_circle(s, 5, Color.GREEN if kind == "grazer" else Color.RED)
			overlay.draw_line(c, s, Color.WHITE, 1.0))
	overlay.queue_redraw()
	await frames(3)
	root.get_texture().get_image().save_jpg("%s/fl6a-overview-seed%d.jpg" % [evidence_dir, seed_n], 0.93)
	overlay.queue_free()
	island.camera.transform = old
	island.chase_enabled = true

func _finish() -> void:
	check(log.errors.is_empty(), "no script/runtime errors (%s)" % str(log.errors.slice(0, 3)))
	OS.remove_logger(log)
	print("first loop e2e: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

# GL-0's opening ledger includes a carcass meal. Return to the defeated
# raiders for provisions before taking the next generation back to HOME.
func _loop_meal() -> void:
	if lineage_over(state().parts):
		return
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "walk": true, "run": false, "sprint": false}
	var mound := _mound()
	var eaten: Array = []
	while int(state().social.food) < int(state().social.food_max):
		var corpse := -1
		var distance := INF
		for id in mound.get("members", []):
			var e := ent(int(id))
			if int(id) in eaten or not bool(e.get("dead", false)) or int(e.get("meat", 0)) <= 0:
				continue
			var d := Vector2(float(e.x) - float(mound.x), float(e.z) - float(mound.z)).length()
			if d < distance:
				distance = d
				corpse = int(id)
		if corpse < 0:
			break
		eaten.append(corpse)
		if not await walk_to(Vector2(float(ent(corpse).x), float(ent(corpse).z)), 2.0, 900):
			continue
		var food := int(state().social.food)
		sui.social_order("eat", corpse, 0)
		var started := tick()
		while tick() - started < 100 and int(ent(corpse).get("meat", 0)) > 0 and int(state().social.food) < int(state().social.food_max):
			await frames(1)
		check(int(state().social.food) > food, "carcass meal restores provisions")
		island.player_input.clear_destination()
		sui.cancel_verb()
	check(not eaten.is_empty(), "GL-0 carcass meal has provisions")
	print("first_loop meal seed=%d tick=%d food=%d carcasses=%d" % [seed_n, tick(), int(state().social.food), eaten.size()])

func _loop_evolve() -> void:
	if lineage_over(state().parts):
		check(false, "lineage ended before evolution")
		return
	await walk_to(island._nest, 5.0, 2500)
	if int(state().active) >= 0:
		await _fight_catching_breath()
		await walk_to(island._nest, 5.0, 2500)
	print("first_loop dna at the nest, before the growth: total=%d balance=%d tick=%d" % [int(state().social.dna_total), int(state().social.dna_balance), tick()])
	check(int(state().social.dna_total) >= int(state().social.first_growth_dna), "A205 first growth lifetime threshold reached (core first_growth_dna, A242.11)")
	sui.open_nest_editor()
	await frames(10)
	var editor = _editor()
	if not check(editor != null, "home nest editor opens"):
		return
	editor.model.add_part("pua")
	editor._nest_refresh()
	await frames(3)
	var edit_seg := {"inputs": game.stage.log_inputs.slice(replay_from).duplicate(true), "edit": JSON.stringify(editor._nest_doc())}
	var count0 := int(state().get("ancestry", {}).get("count", 0))
	editor.nest_evolve_button.pressed.emit()
	if int(state().get("ancestry", {}).get("count", 0)) > 1:
		loop_evolve = tick()
	# QA-1: a refused edit changes nothing in the world and does not restart the input log, so it is not a replay segment (recording it replayed the inputs twice
	# and read as a determinism failure in seed 42 nest_first, where the nest never broke and the edit was refused with -11).
	if int(state().get("ancestry", {}).get("count", 0)) > count0:
		replay_segments.append(edit_seg)
		replay_from = 0
	await frames(30)
	check(_editor() == null, "spines accepted at nest")
	var least := 1600 if loop_order == "nest_first" else 2700
	check(loop_evolve >= least and loop_evolve <= 5400, "FL5 evolution pacing %d–5400 ticks (%d)" % [least, loop_evolve])
	check(fq.log.any(func(row): return str(row.id) == "evolve"), "FL5 quest records evolution with owned spines")
	if seed_n == 1 and loop_order == "friend_first" and loop_island == "greybox" :
		# The end card opens the valley with no new chain (review-feel F4). This file is the start of the old Further chain for first_quest_e2e, so it is put on it here.
		fq.quest = fq.quest.get_script().new("res://game/data/quests/second.json")
		fq.quest.skip()       # hunt and friend were taught in the prologue
		fq.quest.skip()
		check(island.save_scenario("res://scenarios/creature/after_first_loop", "scenario", "FL5 seed 1 after first evolution") == "", "save Further starting snapshot")

func _observe_loop(sample: Dictionary) -> void:
	var dead := bool(sample.entities[0].get("dead", false))
	if dead and not loop_was_dead:
		loop_deaths += 1
	loop_was_dead = dead
	var now := int(sample.tick)
	var nearby: bool = not sample.get("social_events", []).is_empty()
	var player := Vector2(float(sample.entities[0].x), float(sample.entities[0].z))
	for e in sample.entities.slice(1):
		if not bool(e.get("family", false)) and not bool(e.get("dead", false)) and not bool(e.get("hidden", false)) and player.distance_to(Vector2(float(e.x), float(e.z))) <= 30.0:
			nearby = true
	loop_gap = maxi(loop_gap, now - loop_last_stimulus)
	if nearby:
		loop_last_stimulus = now
