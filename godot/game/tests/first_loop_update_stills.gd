extends "res://game/tests/first_loop_e2e.gd"
## Two stills for the 2026-12-09 first-loop-5 update: the prologue with the quest bar, and the raid ping on the minimap.
## xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/first_loop_update_stills.gd -- seed=1
const OUT := "res://../docs/evidence/first-loop/update"

func _save(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(OUT + "/" + name), 0.9)

func _capture_spawn() -> void:
	await frames(40)
	_save("prologue-quest-bar.jpg")

func _loop_raid() -> void:
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false}
	var started := tick()
	while tick() - started < 1200 and island.stage_ui.ui.minimap.raid_left <= 0.0:
		await frames(1)
	print("raid ping at tick %d raid_left=%.1f ping=%s mound=%s player=%s" % [tick(), island.stage_ui.ui.minimap.raid_left, island.stage_ui.ui.minimap.raid_ping, island.first_loop_sites.raider.pos, island.player_pos])
	game.stage.paused = true
	await frames(20)
	_save("raid-ping.jpg")
	_finish()
	await frames(5)
