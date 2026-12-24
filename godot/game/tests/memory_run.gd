extends "res://game/tests/goals_test.gd"
# Memory of a long session (A266.6): a new game left running 15 game minutes, the pause screen opened every minute; the engine's own memory and its counts once a minute.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/memory_run.gd [-- minutes=15]
# The evolve leak is another branch's (integration/creator): nobody evolves here.
func _play() -> void:
	var minutes := 15
	for a in OS.get_cmdline_user_args():
		if a.begins_with("minutes="):
			minutes = int(a.substr(8))
	wall_limit_s = 6000.0
	game.stage.debug_now({"op": 6, "a": 1})       # nobody dies: a death ends in the hatch, another subject
	var first := {}
	for m in minutes + 1:
		if m > 0:
			await ticks(600)
			ui.set_paused(true)
			await frames(2)
			ui.set_paused(false)
			await frames(2)
		var now := {"mb": OS.get_static_memory_usage() / 1048576.0, "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "objects": Performance.get_monitor(Performance.OBJECT_COUNT), "resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)}
		if m == 1:
			first = now
		print("MEM minute=%d tick=%d engine=%.1f MB nodes=%d objects=%d resources=%d orphans=%d" % [m, tick(), now.mb, now.nodes, now.objects, now.resources, now.orphans])
		if m == minutes:
			check(now.mb - first.mb < 60.0, "from minute 1 to %d the memory grows %.1f MB (STARTING VALUE: under 60)" % [m, now.mb - first.mb])

func _report() -> void:
	pass
