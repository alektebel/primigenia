extends SceneTree
## PART-2 audit. Species in the valley, old (joints 0) or new (joints 3), under software GL:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot \
##     --script res://creature/tools/part_audit_shots.gd -- <outdir> <joints level> <species:part,part> ...
## Per species: a chase view at game distance and one close view centred on each named part.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	CreatureJoints.level = int(a[1])
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(960, 540))
	for spec in a.slice(2):
		var id: String = spec.get_slice(":", 0)
		var tag := id.get_file()
		var wanted: PackedStringArray = spec.get_slice(":", 1).split(",")
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		stage.world_root.add_child(c)
		assert(c.load_genome(g)["ok"])
		var len: float = c.rest[0].distance_to(c.rest[Creature.NS - 1])
		var mid: Vector3 = CreaturePreview.mid_target(c)
		for i in 4:
			await process_frame
		stage.orbit(mid + Vector3(0, .2, 0), .75, .2, len * 1.9 + 3.0, 42.0)
		(await stage.capture(self, 4) as Image).save_jpg("%s/%s_chase.jpg" % [out, tag], .92)
		for e in c.parts:
			if e.type in wanted and e.side == 1:
				stage.orbit(e.node.global_position, .75, .2, maxf(len * .3, 1.6), 36.0)
				(await stage.capture(self, 4) as Image).save_jpg("%s/%s_%s_close.jpg" % [out, tag, e.type], .92)
				stage.orbit(e.node.global_position, 2.2, .15, maxf(len * .3, 1.6), 36.0)
				(await stage.capture(self, 4) as Image).save_jpg("%s/%s_%s_close2.jpg" % [out, tag, e.type], .92)
		print(id, " parts ", c.parts.map(func(e): return e.type))
		c.queue_free()
	quit()
