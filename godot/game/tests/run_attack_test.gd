extends SceneTree
# Controls (playtest P2: 2d7828, 51d0b8, 4f8fe4) on the real island and the real C world:
#   1. selecting a creature (a click that picks it) keeps the current GO order; the creature goes on walking / sprinting
#   2. approaching to attack runs by default (and stops running in reach, so the strike lands)
#   3. approaching to befriend walks unless a sprint / run key is held
#      nice -n 10 timeout 900 godot --headless --path godot --script res://game/tests/run_attack_test.gd
const TerrainCache := preload("res://game/island/terrain_cache.gd")

var game
var island
var stage
var sui
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)

func _initialize() -> void:
	_run.call_deferred()

func st() -> Dictionary:
	return stage.world.state()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func pos(id: int) -> Vector2:
	var e: Dictionary = st().entities[id]
	return Vector2(float(e.x), float(e.z))

func nearest_rondo(skip: Array) -> int:
	for i in range(1, st().entities.size()):
		var e: Dictionary = st().entities[i]
		var sp: Dictionary = sui.species[int(e.species)] if int(e.species) >= 0 and int(e.species) < sui.species.size() else {}
		if str(sp.get("name", "")) == "Rondo" and not bool(e.dead) and not skip.has(i):
			return i
	return -1

# Teleport the player `d` metres from creature `id`, on whichever side is open ground.
func place_near(id: int, d: float) -> bool:
	var w: Dictionary = st().entities[id]
	for ang in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]:
		if stage.debug_now({"op": 1, "id": 0, "x": float(w.x) + cos(ang) * d, "z": float(w.z) + sin(ang) * d}) == 0:
			stage.step_ticks(2)
			return true
	return false

# Mean speed (m/s, 10 ticks a second) of the player over the next n ticks.
func speed_over(n: int) -> float:
	var p0 := pos(0)
	stage.step_ticks(n)
	return p0.distance_to(pos(0)) / (n * 0.1)

func click_on(id: int) -> void:
	# A real click: the mouse over the creature's body, through the island's own click handler
	var e: Dictionary = st().entities[id]
	var g: float = game.ground(float(e.x), float(e.z))
	var p: Vector2 = island.camera.unproject_position(Vector3(float(e.x), g + 0.6, float(e.z)))
	island._click_ground(true, p)

func _run() -> void:
	root.size = Vector2i(960, 540)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = false          # these suites test the Star valley (FL1 made the grey-box island the default)
	game.settings.island = "star"
	game.settings.grass = 500
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	# Wait by wall clock, not frames: with --fixed-fps a frame count runs out long before the island is built.
	var t_wait := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_wait < 60000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	if game.stage == null or current_scene == null or current_scene.get("stage_ui") == null:
		printerr("FAIL: the island was not built within 60 s")
		quit(1)
		return
	await settle(20)
	island = current_scene
	stage = game.stage
	sui = island.stage_ui
	stage.paused = true
	stage.debug_now({"op": 6, "a": 3})            # god mode, wild AI off
	var pi = island.player_input

	print("-- 1. selecting a creature keeps the GO order")
	var other := nearest_rondo([])
	check(other > 0, "a Rondo exists")
	place_near(other, 12.0)
	var me := pos(0)
	var away := (me - pos(other)).normalized()
	var far := me + away * 90.0
	pi.keys_override = {"forward": false, "back": false, "left": false, "right": false, "sprint": false, "run": false}
	pi.set_destination(far)
	stage.step_ticks(10)
	check(int(st().order.verb) == 2, "the click-walk is a GO order in C")
	var sp_walk := speed_over(10)
	# the creature stands off the path, to the side, so clicking it does not block the walk
	click_on(other)
	check(not sui.ui.selected.is_empty(), "the click selected the creature")
	check(pi.destination != null, "the destination survives the selection")
	var d_before := pos(0).distance_to(far)
	var sp_after := speed_over(10)
	check(int(st().order.verb) == 2, "C still holds the GO order after the selection")
	check(sp_after > 0.5 * sp_walk and sp_after > 0.5, "and the creature keeps moving (%.2f m/s, %.2f before)" % [sp_after, sp_walk])
	check(pos(0).distance_to(far) < d_before - 0.5, "toward the place it was sent to")
	# sprinting: a GO sent with the sprint key held (C keeps the flag of the order it was given; a repeated GO to the same place keeps the old one)
	pi.clear_destination()
	stage.step_ticks(30)
	pi.keys_override = {"forward": false, "back": false, "left": false, "right": false, "sprint": true, "run": false}
	pi.set_destination(pos(0) + away * 90.0)
	stage.step_ticks(15)                  # the gait ramps up
	var sp_sprint0 := speed_over(10)
	click_on(other)
	var sp_sprint1 := speed_over(10)
	check(sp_sprint0 > sp_walk * 1.3, "sprint key: faster than the walk (%.2f vs %.2f)" % [sp_sprint0, sp_walk])
	check(sp_sprint1 > sp_sprint0 * 0.8, "selecting while sprinting does not stop the sprint (%.2f -> %.2f)" % [sp_sprint0, sp_sprint1])
	pi.clear_destination()
	pi.keys_override = {"forward": false, "back": false, "left": false, "right": false, "sprint": false, "run": false}
	sui.ui.clear_selection()
	stage.step_ticks(30)

	print("-- 2. approach to befriend walks unless a key is held")
	stage.debug_now({"op": 6, "a": 3})
	var friend := nearest_rondo([])
	place_near(friend, 20.0)
	stage.step_ticks(3)
	sui.social_order("befriend", friend, 0)
	stage.step_ticks(3)
	var sp_bef := speed_over(10)
	check(sp_bef < sp_walk * 1.15 and sp_bef > 0.5, "befriend approach walks (%.2f m/s, walk %.2f)" % [sp_bef, sp_walk])
	sui._pending_social = null
	stage.queue_order({"verb": 1})
	stage.step_ticks(5)
	place_near(friend, 20.0)
	pi.keys_override = {"forward": false, "back": false, "left": false, "right": false, "sprint": false, "run": true}
	sui.social_order("befriend", friend, 0)
	stage.step_ticks(3)
	var sp_bef_run := speed_over(10)
	check(sp_bef_run > sp_walk * 1.3, "with the run key held, befriend approach runs (%.2f m/s)" % sp_bef_run)

	print("-- 3. approach to attack runs by default")
	pi.keys_override = {"forward": false, "back": false, "left": false, "right": false, "sprint": false, "run": false}
	sui._pending_social = null
	stage.queue_order({"verb": 1})
	stage.step_ticks(10)
	var tgt := nearest_rondo([])
	place_near(tgt, 20.0)
	pi.set_destination(pos(0) + (pos(tgt) - pos(0)).normalized() * 30.0)
	stage.step_ticks(5)
	var walk_ref := speed_over(10)       # the plain click-walk, for comparison
	pi.clear_destination()
	stage.step_ticks(40)
	place_near(tgt, 60.0)               # beyond the range where the fight starts by itself: the approach is the walk-up
	var hp0: float = float(st().entities[tgt].hp)
	sui.selected_id = tgt
	sui._pending_attack = {"target": tgt, "move": 0, "chain": false, "tick": int(st().tick)}
	stage.step_ticks(3)
	check(int(st().active) < 0, "no fight yet: this is the approach")
	var sp_att := speed_over(10)
	check(sp_att > walk_ref * 1.3, "attack approach runs (%.2f vs the walk %.2f m/s)" % [sp_att, walk_ref])
	var hit := false
	var stam0: float = float(st().get("player", {}).get("stamina", -1))
	for t in 400:
		stage.step_ticks(1)
		if float(st().entities[tgt].hp) < hp0:
			hit = true
			break
	check(hit, "the strike still lands (hp %.1f -> %.1f, started 60 m away)" % [hp0, float(st().entities[tgt].hp)])
	sui._pending_attack = null
	sui.cancel_verb()
	stage.step_ticks(5)

	print("run-attack tests: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
