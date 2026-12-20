extends SceneTree
## PART-1 audit. godot --path godot --script res://creature/tools/species_audit.gd -- <outdir> [species ids]
## Lineup (same camera as docs/evidence/godot/species-bodies/lineup.jpg), then a head close-up and a feet close-up per species.
func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var only: Array = Array(a.slice(1))
	var zoom := float(OS.get_environment("AUDIT_ZOOM")) if OS.get_environment("AUDIT_ZOOM") != "" else 1.0   # >1 steps back from the head
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(960, 540))
	var ids := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "merodeador", "hatchling", "brujula", "corona"]
	if not only.is_empty():
		ids = only
	var scale_of := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0, "acechalunas": .8, "babosa": .85, "merodeador": 1.0, "hatchling": 1.0, "brujula": .6, "corona": .55}
	for id in ids:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		stage.world_root.add_child(c)
		c.load_genome(g)
		c.scale = Vector3.ONE * float(scale_of[id])
		for i in 4:
			await process_frame
		var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
		var len: float = c.rest[0].distance_to(c.rest[Creature.NS - 1]) * float(scale_of[id])
		stage.orbit(head + Vector3(0, .02, 0), .75, .12, (maxf(len * .2, .75) * float(scale_of[id]) + .3) * zoom, 34.0)
		(await stage.capture(self, 4)).save_jpg("%s/%s_head.jpg" % [out, id], .9)
		stage.orbit(head + Vector3(0, .02, 0), 1.5708, .05, (maxf(len * .2, .75) * float(scale_of[id]) + .3) * zoom, 34.0)
		(await stage.capture(self, 4)).save_jpg("%s/%s_headside.jpg" % [out, id], .9)
		if c.legs.size() > 0:
			var foot: Vector3 = (c.legs[c.legs.size() - 1].foot as Node3D).global_position
			stage.orbit(foot + Vector3(0, .03, 0), .6, .25, .55 * float(scale_of[id]) + .35, 34.0)
			(await stage.capture(self, 4)).save_jpg("%s/%s_feet.jpg" % [out, id], .9)
		c.queue_free()
	var cs := []
	var x := 0.0
	for id in ids:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		stage.world_root.add_child(c)
		c.load_genome(g)
		c.scale = Vector3.ONE * float(scale_of[id])
		c.position = Vector3(x, 0, 0)
		x += 3.6 if id != "garfio" else 5.2
		cs.append(c)
	for i in 4:
		await process_frame
	var mid := Vector3(x * .5 - 2.0, 1.2, 0)
	stage.orbit(mid, .35, .12, x * .95, 40.0)
	(await stage.capture(self, 4)).save_jpg("%s/lineup.jpg" % out, .9)
	stage.orbit(mid, 1.5708, .08, x * 1.0, 40.0)
	(await stage.capture(self, 4)).save_jpg("%s/lineup_side.jpg" % out, .9)
	quit()
