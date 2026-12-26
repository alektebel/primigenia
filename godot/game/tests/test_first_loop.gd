extends RefCounted
# FL1 step 0: authored geometry, full-resolution generation and cache separation.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")

func run(t) -> void:
	var raid_bot = load("res://game/tests/first_loop_e2e.gd")
	t.check(raid_bot.reed_on_approach(Vector2.ZERO, Vector2(70, -28), Vector2(44, -13)), "FL5 collect a visible reed between HOME and the herd before walking past it")
	t.check(not raid_bot.reed_on_approach(Vector2.ZERO, Vector2(70, -28), Vector2(70, -59)), "FL5 a reed beyond the herd waits for the quiet approach")
	t.check(not raid_bot.lineage_over({"eggs": 2, "lost": false}), "FL3 a respawn hatch pause is not the end of a lineage")
	t.check(raid_bot.lineage_over({"eggs": 0, "lost": true}), "FL3 C lost flag ends the run")
	t.eq(raid_bot.fight_verb({"hp": 19.5, "stamina": 0.7}, {"hp": 4.0}), 1, "FL3 exhausted bot explicitly waits, cancelling a standing flee")
	t.eq(raid_bot.fight_verb({"hp": 19.5, "stamina": 13.0}, {"hp": 4.0}), 5, "FL3 bot finishes the last one-bite foe instead of fleeing forever")
	t.eq(raid_bot.fight_verb({"hp": 19.5, "stamina": 80.0}, {"hp": 60.0}), 6, "FL3 bot still escapes a dangerous foe at low health")
	var observed := {"entities": [{"x": 0.0, "z": 0.0, "radius_cm": 64}, {"x": 0.0, "z": 4.0, "radius_cm": 60}], "combat": {"fighters": [
		{"world_id": 0, "phase": 0, "stamina": 100.0},
		{"world_id": 1, "team": 1, "alive": true, "target": 0, "move": 1, "phase": 1, "phase_tick": 9, "phase_length": 10}]}}
	t.eq(raid_bot.charge_response(observed), 9, "FL3 bot dodges a charge at its contact window")
	observed.combat.fighters[1].phase_tick = 2
	t.eq(raid_bot.charge_response(observed), 1, "FL3 bot reserves its action during the early lunge tell")
	observed.combat.fighters[1].move = -1
	t.eq(raid_bot.charge_response(observed), 0, "FL3 no lunge tell leaves the normal bite policy in charge")
	observed.combat.fighters[1].raid_hold = true
	var imminent: Dictionary = observed.combat.fighters[1].duplicate(true)
	imminent.raid_hold = false
	imminent.world_id = 2
	observed.entities.append(observed.entities[1].duplicate(true))
	imminent.move = 1
	imminent.phase_tick = 9
	observed.combat.fighters.append(imminent)
	t.eq(raid_bot.charge_response(observed), 9, "FL3 an imminent off-lock lunge takes priority over another foe's hold")
	_fl5(t)
	_starter(t)
	_settings(t)
	_markers(t)
	_no_climate(t)
	var path := "res://game/data/islands/greybox.isl"
	if not t.check(FileAccess.file_exists(path), "greybox blob shipped"):
		return
	var blob := FileAccess.get_file_as_bytes(path)
	var info: Dictionary = CporeTerrain.island_info(blob)
	if not t.eq(info.get("error", -1), 0, "greybox blob parses"):
		return
	t.eq(info.id, "greybox", "greybox id")
	for seed_n in [1, 7, 42]:
		var params: Dictionary = Cache.game_params(seed_n, "greybox")
		t.check(Cache.cache_path(params) != Cache.cache_path(Cache.game_params(seed_n)), "islands have separate cache keys")
		var started := Time.get_ticks_msec()
		var entry: Dictionary = Cache.build(params, CporeTerrain.new(), "", false)
		var ms := Time.get_ticks_msec() - started
		if not t.eq(entry.get("error", -1), 0, "greybox generates seed %d" % seed_n):
			continue
		t.check(ms <= 10000, "W13 generation + maps <= 10s (got %dms)" % ms)
		var data := Data.new()
		data.setup(entry, false)
		var points := [Vector2.ZERO, Vector2(-65, -37.5), Vector2(65, -37.5), Vector2(0, -500)]
		var heights := []
		var depths := []
		for i in points.size():
			var p: Vector2 = points[i]
			var h: float = data.ground(p.x, p.y)
			heights.append(snappedf(h, 0.01))
			t.check(h > 1.0 and not data.is_pond_at(p.x, p.y), "landmark %d dry seed %d" % [i, seed_n])
			if i < 3:
				var mean := 0.0
				for k in 16:
					var a := k * TAU / 16.0
					mean += data.ground(p.x + cos(a) * 30, p.y + sin(a) * 30) / 16.0
				depths.append(snappedf(mean - h, 0.01))
				t.check(mean - h >= 1.5, "hollow %d depth %.2f seed %d" % [i, mean - h, seed_n])
			else:
				t.check(h > 65, "needle rises above gentle ground")
		var pond := Vector2(0, 40)
		t.check(data.is_pond_at(pond.x, pond.y), "small home pond seed %d" % seed_n)
		_sites(t, data, entry, seed_n)
		print("first_loop geometry seed=%d ms=%d heights=%s depths=%s pond=%.2f" % [seed_n, ms, heights, depths, data.ground(pond.x, pond.y)])

func _starter(t) -> void:
	var path := "res://game/data/starters/e_first.json"
	if not t.check(FileAccess.file_exists(path), "e_first starter exists"):
		return
	var profile_script := preload("res://game/stage/profile.gd")
	var genome := profile_script.load_json(path)
	var manifest := profile_script.load_json("res://game/data/parts.json")
	var converted := profile_script.from_studio(genome, manifest)
	if not t.check(converted.ok, "starter projects to combat profile"):
		return
	var legs := 0
	for part in genome.parts:
		if part.type == "pata":
			legs += 2
	t.eq(legs, 4, "starter has four legs")
	var model := preload("res://studio/model.gd")
	t.check(model.STARTER_SEEDS.has("e_first"), "creator recognizes first-loop starter")
	t.eq(int(converted.profile.radius_cm), 51, "A251 starter E projects to a 51 cm radius")
	var world := CporeWorld.new()
	var setup: Dictionary = CporeWorld.default_setup(1)
	setup.player = converted.profile
	t.eq(world.reset(setup), 0, "starter world reset")
	var player: Dictionary = world.state().entities[0]
	var egg := {"kind": "raider", "food_left": 1, "food_x": player.x + 1.85, "food_z": player.z}
	var sample := {"entities": [player], "nests": [egg]}
	var interact := preload("res://game/stage/interact.gd")
	t.check(interact.items(sample)[0].in_reach, "starter can collect an egg just inside 1.86 m")
	egg.food_x = player.x + 1.87
	t.check(not interact.items(sample)[0].in_reach, "starter egg prompt keeps the 15 cm safety margin")
	t.eq(world.state().loadout.known, 1 << 0, "starter knows bite only (CB_BITE=0)")
	var setup_script := preload("res://game/stage/stage_setup.gd")
	if not t.check(setup_script.new().has_method("apply_starter_parts"), "new game grants the jaws through legacy API"):
		return
	t.eq(setup_script.new().call("apply_starter_parts", world), 0, "starting jaws accepted")
	var owned := false
	for part in world.state().parts.discovered:
		if part.id == "fauces":
			owned = part.owned and int(part.level) == 1
	t.check(owned, "fauces owned at level one in the shop")

func _settings(t) -> void:
	var script = load("res://game/game.gd")
	var game = script.new()
	t.check(bool(game.settings.get("first_loop", false)), "fresh settings enable first loop")
	if not t.check(game.has_method("island_choice"), "island setting resolves first-loop default"):
		game.free()
		return
	t.eq(game.island_choice(), "greybox", "new first-loop game selects greybox")
	game.settings.first_loop = false
	t.eq(game.island_choice(), "star", "old game selects Star massif")
	var original: String = script.SETTINGS_PATH
	script.SETTINGS_PATH = "user://fl1-old-settings.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("game", "seed", 7)
	t.eq(cfg.save(script.SETTINGS_PATH), OK, "write isolated old settings")
	game.settings.first_loop = true
	game.load_settings()
	t.eq(game.settings.first_loop, true, "old preferences do not disable the default for a fresh game")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(script.SETTINGS_PATH))
	script.SETTINGS_PATH = original
	if t.check(game.has_method("apply_scenario_settings"), "saved profiles carry the first-loop setting"):
		game.pending_scenario = {"dict": {"island": {"seed": 7}}}
		game.settings.first_loop = true
		game.apply_scenario_settings()
		t.eq(game.settings.first_loop, false, "old profile defaults to old loop")
		t.eq(game.island_choice(), "star", "old profile defaults to Star massif")
		game.pending_scenario = {"dict": {"first_loop": true, "island": {"seed": 42, "id": "greybox"}}}
		game.apply_scenario_settings()
		t.check(game.settings.first_loop and game.island_choice() == "greybox" and game.settings.seed == 42, "FL1 profile restores loop, island and seed")
	game.free()

func _sites(t, data, entry: Dictionary, seed_n: int) -> void:
	var setup = load("res://game/stage/stage_setup.gd").new()
	if not t.check(setup.has_method("find_nest_site"), "nest-site search exists"):
		return
	var probe := CporeWorld.new()
	t.eq(probe.set_field(entry), 0, "site probe has field")
	t.eq(probe.reset({"terrain": 2}), 0, "site probe reset")
	var nest: Vector2 = setup.find_nest(data)
	var taken := []
	for kind in ["grazer", "raider"]:
		var found = setup.loop_site(data, nest, "Grazer hollow" if kind == "grazer" else "Raider hollow", taken, probe)
		if not t.check(found != null, "%s site exists seed %d" % [kind, seed_n]):
			return
		var p: Vector2 = found
		var distance := nest.distance_to(p)
		t.check(distance >= 60.0 - 0.01 and distance <= 90.0 + 0.01, "%s 60 to 90 m from the nest (A156)" % kind)
		t.check(setup.hollow_depth(data, p) >= 1.5, "%s is a hollow" % kind)
		t.check(not setup.in_sight(data, nest, p, 2.5), "%s is found, not seen from the nest (A257)" % kind)
		t.check(setup.line_dry(data, nest, p) and setup.shore_ok(data, p), "%s dry approach and shore" % kind)
		t.check(probe.can_walk(nest.x, nest.y, p.x, p.y, 0.6), "%s C probe can walk" % kind)
		if not taken.is_empty():
			t.check(p.distance_to(taken[0]) >= 80.0, "nests at least 80m apart")
			t.check(absf((p - nest).angle_to(taken[0] - nest)) >= deg_to_rad(100.0), "nests at least 100 degrees apart")
		taken.append(p)
		print("first_loop site seed=%d kind=%s nest=%s pos=%s d=%.2f depth=%.2f" % [seed_n, kind, nest, p, distance, setup.hollow_depth(data, p)])
	_spawns(t, setup, data, probe, seed_n)


# The prologue's opening on the real valley (alpha-candidate-4: the rules of review-rules on the land of valley-terrain).
func _opening(t, data, nest: Vector2, state: Dictionary, seed_n: int) -> void:
	var valley := preload("res://game/tests/test_first_loop_valley.gd")
	var scout := Vector2.INF
	var herd := {}
	for n in state.nests:
		if String(n.kind) == "grazer":
			herd = n
		elif String(n.kind) == "raider":
			for id in n.members:
				var p := Vector2(state.entities[int(id)].x, state.entities[int(id)].z)
				if p.distance_to(nest) < scout.distance_to(nest):
					scout = p
	t.check(absf(scout.distance_to(nest) - 14.0) < 0.1, "A263.2 the thief is 14 m from the nest at the first step (%.1f) seed %d" % [scout.distance_to(nest), seed_n])
	t.check(valley.sees(data, nest, 1.0, scout, 0.6), "R1 and the ridge does not hide it: the player at the nest sees it (%s) seed %d" % [scout, seed_n])
	var line: Array = preload("res://game/island/nest_markers.gd").raid_trail(nest, Vector2(herd.x, herd.z), Vector2(state.nests.filter(func(n): return String(n.kind) == "raider")[0].x, state.nests.filter(func(n): return String(n.kind) == "raider")[0].z))
	t.check(scout.distance_to(Geometry2D.get_closest_point_to_segment(scout, line[0], line[1])) < 0.3, "R1 and it stands on the trodden trail, out of the tall grass seed %d" % seed_n)
	# the easy way in from the nest is the gap the stream runs through, then straight to the herd (docs/evidence/valley-terrain/plan.jpg)
	var reed := Vector2(herd.food_x, herd.food_z)
	var at := Vector2(herd.x, herd.z)
	var gap := Vector2(-44, -6)
	t.check(reed.distance_to(Geometry2D.get_closest_point_to_segment(reed, gap, at)) < 4.0, "R2 the reed lies on the way in along the stream (%s) seed %d" % [reed, seed_n])
	t.check(valley.sees(data, gap, 1.0, reed, 1.0), "R2 and is seen from the gap seed %d" % seed_n)

func _spawns(t, script, data, probe, seed_n: int) -> void:
	if not t.check(script.has_method("add_first_loop"), "first-loop roster exists"):
		return
	var manifest := preload("res://game/stage/profile.gd").load_json("res://game/data/parts.json")
	var player := preload("res://game/stage/profile.gd").from_studio(preload("res://game/stage/profile.gd").load_json("res://game/data/starters/e_first.json"), manifest)
	var plan := {}
	var configured: Dictionary = script.build(data, seed_n, player.profile, script.garfio_profile(manifest), true, probe, true, false, plan, true)
	t.eq(configured.family.size(), 3, "A174 authored family positions")
	t.eq(probe.reset(configured), 0, "FL7 family setup accepted")
	var family_state: Dictionary = probe.state()
	_opening(t, data, configured.nest, family_state, seed_n)
	t.eq(family_state.pack.size(), 3, "AL-3 three occupied slots")
	t.eq(family_state.entities.size(), configured.wild.size() + 4, "family appended after roster")
	for member in family_state.pack:
		var e: Dictionary = family_state.entities[int(member.id)]
		t.check(bool(e.family) and bool(e.bonded) and not bool(e.counts_progress), "own-species bonded sibling without progression credit")
		t.check(Vector2(float(e.x), float(e.z)).distance_to(configured.nest) <= 11.0, "sibling inside HOME circle")
		t.eq(e.hp_max, configured.player.hp, "sibling uses player profile")
	var panel := preload("res://ui/pack_slots.gd").new()
	t.root.add_child(panel)
	if panel.rows.is_empty():
		panel._ready()
	panel.refresh(family_state, preload("res://game/stage/profile.gd").load_json("res://game/data/starters/e_first.json"), seed_n)
	t.eq(panel.rows.size(), 3, "right panel has exactly three slots")
	for row in panel.rows:
		t.check(int(row.id) > 0 and row.health.value == family_state.entities[int(row.id)].hp, "portrait slot shows C health")
		t.check(row.label.text != "" and not row.button.disabled, "sibling named with an enabled disband button")
	var orders := []
	panel.recruit.connect(func(id): orders.append(id))
	panel.rows[0].button.pressed.emit()
	t.eq(orders, [int(panel.rows[0].id)], "panel emits recruit intent without mutating C")
	panel.free()
	t.eq(probe.reset(probe.get_setup()), 0, "expanded family setup round-trips")
	t.eq(probe.state().pack.size(), 3, "no duplicate family on reset")
	t.check(configured.wild.size() <= 24, "FL1 roster within 24 slots")
	var counts := {}
	for w in configured.wild:
		counts[w.species] = counts.get(w.species, 0) + 1
	t.eq(counts.get(0, 0), 4, "four Rondo grazers")
	t.eq(counts.get(1, 0), 4, "four Zanco")
	t.eq(counts.get(2, 0), 5, "five Espinodo raiders")
	t.eq(counts.get(3, 0), 1, "Garfio remains entity one")
	t.check(Vector2(configured.wild[0].home_x, configured.wild[0].home_z).distance_to(configured.nest) >= 150.0, "Garfio at least 150m out")
	t.check(Vector2(configured.wild[0].home_x, configured.wild[0].home_z).distance_to(configured.nest) <= 175.0, "Garfio inside ring foot (<=175m)")
	t.check(plan.has("first_loop") and plan.first_loop.grazer.leader > 1, "grazer leader tagged")
	var hp := []
	var radii := []
	for w in configured.wild:
		if w.species == 2:
			hp.append(int(w.profile.hp))
			radii.append(int(w.profile.radius_cm))
	t.check(configured.wild.filter(func(w): return w.species == 2).all(func(w): return int(w.profile.charge) == 5), "FL3 raider lunge profile")
	t.eq(radii, [42, 42, 48, 48, 67], "raider radius: scout .42 m, guard and leader at 80 % (A251 + owner 2026-12-22 option A)")
	t.eq(hp, [45, 45, 81, 81, 90], "FL3 scout, guard and big HP (200-seed C population table)")
	t.eq(probe.reset(configured), 0, "C accepts FL1 roster")
	# FL2: the nests are in the C setup and in the state JSON
	t.eq(configured.nests.size(), 3, "FL2 three nests in the setup (home, grazers, raiders)")
	t.eq([configured.nests[0].kind, configured.nests[1].kind, configured.nests[2].kind], [0, 1, 2], "FL2 nest kinds")
	t.eq(configured.nests[2].members.size(), 5, "FL2 raider mound has five members")
	t.eq(float(configured.nests[2].hp), 190.0, "FL5 mound pacing starting hp 190")
	var st: Dictionary = probe.state()
	t.check(st.has("nests") and st.nests.size() == 3, "FL2 state has the nests")
	var grazers: Dictionary = st.nests[1]
	t.eq(int(st.nests[2].food_id), 3300, "FL3 egg uses reserved slot zero")
	t.eq([int(st.nests[2].raid_kind), int(st.nests[2].eggs_held), int(st.parts.eggs)], [2, 1, 2], "A263.2: the scout is on its way home with one of the three eggs")
	var near_scouts := range(st.entities.size()).filter(func(i): return i > 0 and int(st.nests[2].members.find(i)) >= 0 and absf(Vector2(float(st.entities[i].x) - float(st.nests[0].x), float(st.entities[i].z) - float(st.nests[0].z)).length() - 14.0) < 0.5)
	t.eq(near_scouts.size(), 1, "A263.2: one scout is 14 m from the nest")
	t.eq(int(grazers.get("food_id", -1)), 3301, "FL4 sap reed target reserved at 3300+k")
	t.eq(int(grazers.get("food_left", -1)), 1, "R2 one sap reed")
	t.eq(bool(grazers.get("carried_reed", true)), false, "FL4 starts without a carried reed")
	var food_pos := Vector2(float(grazers.get("food_x", 0)), float(grazers.get("food_z", 0)))
	var reed_distance := food_pos.distance_to(Vector2(float(grazers.x), float(grazers.z)))
	t.check(reed_distance >= 14.999 and reed_distance <= 30.001, "FL4 reeds 15–30m from grazer nest seed %d" % seed_n)
	t.check(not data.is_pond_at(food_pos.x, food_pos.y), "FL4 reeds dry seed %d" % seed_n)
	t.eq(int(grazers.get("beat", -1)), 0, "FL4 starts on quiet approach")
	t.eq(int(grazers.get("call_n", -1)), 0, "FL4 starts without a call")
	t.eq(int(st.nests[2].id), 3202, "FL2 raider nest id 3200+k")
	t.eq(float(st.nests[0].hp_max), 0.0, "FL2 the home has no hp (never a target)")
	t.eq(float(st.nests[2].hp_max), 190.0, "FL5 mound hp_max in state")
	t.eq(int(st.nests[2].leader), configured.nests[2].leader + 1, "FL2 big raider leads")

func _markers(t) -> void:
	var path := "res://game/island/nest_markers.gd"
	if not t.check(FileAccess.file_exists(path), "visual nest markers exist"):
		return
	var markers = load(path).new()
	for kind in ["grazer", "raider"]:
		var mesh: ArrayMesh = markers.geometry(kind)
		t.check(absf(mesh.get_aabb().end.y - 2.5) < 0.01, "%s marker top exactly 2.5m" % kind)
	# FL2: the hp bar model and the remains swap
	t.check(not markers.bar_model({"hp_max": 0.0, "hp": 0.0, "state": "alive"}).show, "FL2 no bar on a nest without hp")
	t.eq(markers.bar_model({"hp_max": 300.0, "hp": 75.0, "state": "alive"}), {"show": true, "fill": 0.25}, "FL2 bar fill follows hp")
	t.check(not markers.bar_model({"hp_max": 300.0, "hp": 0.0, "state": "broken"}).show, "FL2 no bar on broken remains")
	t.check(markers.remains_geometry("raider").get_aabb().end.y < 0.5, "FL2 remains mesh is flat")
	markers.free()

class BareTerrain extends RefCounted:
	func has_climate() -> bool:
		return false
	func ground(x: float, _z: float) -> float:
		return 5.0 if x > 15.0 and x < 30.0 else 0.0

func _no_climate(t) -> void:
	var script = load("res://game/stage/stage_setup.gd")
	t.check(not script.in_sight(BareTerrain.new(), Vector2.ZERO, Vector2(60, 0), 2.5), "bare island still ray-tests marker occlusion")

func _fl5(t) -> void:
	var q = preload("res://game/stage/quest.gd").new()
	t.eq(q.steps().map(func(s): return s.id), ["egg_back", "friend", "recruit", "nest", "evolve", "giant"], "FL5 first-loop chain, then the giant (A257)")
	var st := {"tick": 100, "entities": [{}, {"species": 0}, {"species": 0}], "pack": [], "nests": [{"kind": "raider", "state": "alive"}], "social_events": [{"type": 35, "move": 3}], "social": {"dna_total": 100}, "ancestry": {"count": 1}, "parts": {"discovered": [{"id": "pua", "owned": true}]}}
	t.eq(q.update(st), ["egg_back"], "FL5 returned egg completes first step")
	st.social_events = []
	st.nests[0].state = "broken"
	t.eq(q.update(st), ["nest"], "FL5 nest can precede friends")
	st.pack = [{"id": 1}]
	t.eq(q.update(st), ["friend"], "FL5 grazer must join pack")
	st.pack.append({"id": 2})
	t.eq(q.update(st), ["recruit"], "FL5 two simultaneous grazers")
	t.eq(q.update(st), [], "FL5 owned spines alone are no evolution")
	st.ancestry.count = 2
	t.eq(q.update(st), ["evolve"], "FL5 evolution requires lifetime DNA and new generation")
	t.eq(q.update(st), [], "the giant is not seen from nowhere")
	st.entities[0] = {"x": 2.0, "z": -134.0}       # greybox_landmarks.gd OVERLOOK
	st.active = 3
	t.eq(q.update(st), [], "nor in a fight")
	st.active = -1
	t.eq(q.update(st), ["giant"], "the giant is seen from the overlook")
	t.check(q.holds({"type": "evolved", "dna": 60}, st), "FL5 stage test reads lifetime DNA")
	st.social.dna_total = 59
	t.check(not q.holds({"type": "evolved", "dna": 60}, st), "GL-0 S2 needs all 60 lifetime DNA")
	st.social.dna_total = 60
	st.social.dna_balance = 0
	t.check(q.holds({"type": "evolved", "dna": 60}, st), "FL5 spending never delays threshold")
	st.parts.discovered[0].owned = false
	t.check(not q.holds({"type": "part_owned", "id": "pua"}, st), "FL5 discovery alone is not ownership")
	st.entities[1].dead = true
	t.check(not q.holds({"type": "pack_species", "species": 0, "count": 2}, st), "FL5 dead packmate does not count")
	st.entities[1].dead = false
	st.entities[1].family = true
	t.check(not q.holds({"type": "pack_species", "species": 0, "count": 2}, st), "FL5 own-species sibling is not a grazer")
	var saved = q.to_dict()
	var restored = preload("res://game/stage/quest.gd").new()
	restored.from_dict(saved)
	t.check(restored.finished(), "FL5 parallel completions survive save")
	var early = preload("res://game/stage/quest.gd").new()
	st.social_events = []
	st.nests[0].state = "alive"       # ALPHA-3: a broken mound now also gives the egg back, so this case needs the mound standing
	st.pack = []
	t.eq(early.update(st), [], "FL5 nothing is done before the egg is back")
	t.eq(early.active_steps().map(func(s): return s.id), ["egg_back", "friend"], "A265.3: a friend can be made while the egg is away, the mound waits for the egg")
	st.pack = [{"id": 1}, {"id": 2}]
	t.eq(early.update(st), ["friend"], "A265.3: and that friend counts")
	early.skip()
	t.eq(early.active_steps().map(func(s): return s.id), ["recruit", "nest"], "FL5 card offers both paths")
	st.nests[0].state = "broken"
	early.update(st)
	var partial = preload("res://game/stage/quest.gd").new()
	partial.from_dict(early.to_dict())
	t.eq(partial.done_at, early.done_at, "FL5 partial independent progress survives save")
	var bar = preload("res://ui/petals.gd").new()
	bar.view_size = Vector2(1280, 720)
	bar.set_items([{"id": "sing"}, {"id": "dance"}, {"id": "charm"}, {"id": "pose"}], &"befriend")
	bar.set_gift(0, 1)
	t.check(bar.bar_mode() and bar.count() == 4, "FL5 social skills use bottom bar")
	t.eq(bar.petal_pos(0), bar.bar_pos(0), "FL5 no social arc")
	bar.set_cooldowns([0.75, 0, 0, 0])
	t.eq(bar.cooldown_at(0), 0.0, "FL5 social skill has no inherited attack cooldown")
	t.check(bar.gift_pos().y > bar.bar_pos(0).y, "FL5 gift second row")
	bar.call_event({"type": 36, "move": 4, "value": 36}, {"call_n": 3, "call_i": 0})
	t.eq(bar.call_notes, [0, 1, 2], "FL5 decode leader call")
	bar.call_event({"type": 36, "move": 7, "value": 0}, {})
	t.check(bar._missed == 0 and bar._missed_t > 0.0, "R3: the missed note goes red while the call is said again")
	bar.set_items([{"id": "bite"}], &"attack")
	t.eq(bar.bar_pos(0), Vector2(550, 580), "FL5 attack layout stays unchanged at 1280x720")
	bar.free()
