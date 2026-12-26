extends "res://game/tests/goals_test.gd"
# Saves the owner's five fights (docs/briefs/fight-stress.md, AL-23) from one real game played by the goals bot: scenarios/creature/fight_1_thief ... fight_5_spines.
# Each starts with:  godot --path godot -- --scenario=creature/fight_1_thief   (made again with this script whenever the snapshot changes)
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/make_fights.gd -- seed=1 order=friend_first
var made := {}

func _save(name: String) -> void:
	if made.has(name):
		return
	made[name] = true
	game.stage.world.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
	game.stage.cur = game.stage.world.state()
	var speed: float = game.stage.timescale          # the bot plays fast; the owner does not
	game.stage.timescale = 1.0
	check(island.save_scenario("res://scenarios/creature/" + name, "scenario", "AL-23, seed %d" % seed_n) == "", "%s is saved (tick %d)" % [name, tick()])
	game.stage.timescale = speed

func _alone() -> void:
	for p in state().pack.duplicate():
		game.stage.world.debug({"op": 3, "id": int(p.id)})

func _before_mound() -> void:
	var m: Dictionary = {}
	for n in state().nests:
		if str(n.kind) == "raider":
			m = n
	var c := Vector2(float(m.x), float(m.z))
	var side := -c.normalized()
	game.stage.world.debug({"op": 1, "id": 0, "x": (c + side * 13.0).x, "z": (c + side * 13.0).y})
	var k := 0
	for p in state().pack:
		var at := c + side * 15.0 + side.orthogonal() * (k - 1) * 1.6
		game.stage.world.debug({"op": 1, "id": int(p.id), "x": at.x, "z": at.y})
		k += 1

func _play() -> void:
	_save("fight_1_thief")
	await super._play()

func _do(g: Dictionary) -> void:
	var done: Dictionary = fq.quest.done_at
	if done.has("egg_back") and not made.has("fight_2_scout") and int(state().active) < 0:
		var keep: PackedByteArray = game.stage.world.snapshot()
		_alone()
		game.stage.cur = game.stage.world.state()
		var here := _here()
		for i in range(1, state().entities.size()):
			if int(ent(i).species) == 2 and int(roundf(float(ent(i).radius_cm))) == 42 and not bool(ent(i).dead) and not made.has("fight_2_scout"):
				for turn in 16:
					var at := here + Vector2.from_angle(turn * TAU / 16.0) * 9.0
					if int(game.stage.world.debug({"op": 1, "id": i, "x": at.x, "z": at.y})) == 0:
						_save("fight_2_scout")
						break
		check(made.has("fight_2_scout"), "a scout can be put before the player")
		made["fight_2_scout"] = true
		game.stage.world.restore(keep)
		game.stage.cur = game.stage.world.state()
	if done.has("recruit") and not done.has("nest") and not made.has("fight_3_mound") and int(state().active) < 0:
		var keep: PackedByteArray = game.stage.world.snapshot()
		_before_mound()
		_save("fight_3_mound")
		_alone()
		_save("fight_4_mound_alone")
		game.stage.world.restore(keep)
		game.stage.cur = game.stage.world.state()
	if done.has("evolve") and not made.has("fight_5_spines"):
		for n in state().nests:
			if int(n.get("raid_kind", 0)) == 5 and int(n.get("raiders", 0)) > 0 and int(state().active) < 0:
				var near := false                # it has a 71 m walk: saved when it is almost there
				for i in range(1, state().entities.size()):
					near = near or ((int(n.raiders) >> (i - 1)) & 1 and dist_to(i) < 16.0)
				if not near:
					continue
				_save("fight_5_spines")
		if not made.has("fight_5_spines"):
			if int(state().active) >= 0 and _every(4):
				_pbite(int(state().active) + 1)
			await frames(1)
			return
	if made.has("fight_5_spines"):
		_finish()
		return
	await super._do(g)
