extends SceneTree
## PARTS-all evidence. godot --rendering-driver opengl3 --path godot --script res://creature/tools/parts_all_shots.gd -- <mode> <outdir> [joints level] [width]
##   front   one head-on view per species (horns and eyes seen from ahead)
##   lineup  eight valley species plus the starter, two rows, three-quarter and side
##   valley  all eight valley species in the game's relative sizes, camera at the valley distance (about 11.8 m)
## Same camera and light as species_audit.gd, so before (main) and after (this branch) compare directly.
const SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0, "acechalunas": .8, "babosa": .85, "brujula": .6, "corona": .55, "merodeador": 1.0, "hatchling": 1.0}
const VALLEY := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]

func _initialize() -> void:
	_run.call_deferred()

func _load(stage: CreaturePreview, id: String, pos: Vector3) -> Creature:
	var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
	var c := Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(g)
	c.scale = Vector3.ONE * float(SCALE[id])
	c.position = pos
	return c

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var mode := a[0]
	var out := a[1]
	if a.size() > 2:
		CreatureJoints.level = int(a[2])
	DirAccess.make_dir_recursive_absolute(out)
	var w := int(a[3]) if a.size() > 3 else 960
	var stage := CreaturePreview.new(self, Vector2i(w, w * 9 / 16))
	if mode == "front":
		for id in SCALE:
			var c := _load(stage, id, Vector3.ZERO)
			for i in 4:
				await process_frame
			var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
			var len: float = c.rest[0].distance_to(c.rest[Creature.NS - 1]) * float(SCALE[id])
			var d := maxf(len * .2, .75) * float(SCALE[id]) + .3
			stage.orbit(head + Vector3(0, .02, 0), 0.0, .12, d, 34.0)
			(await stage.capture(self, 4)).save_jpg("%s/%s_front.jpg" % [out, id], .9)
			stage.orbit(head + Vector3(0, .02, 0), -.5, .3, d, 34.0)
			(await stage.capture(self, 4)).save_jpg("%s/%s_front34.jpg" % [out, id], .9)
			c.queue_free()
	elif mode == "lineup":
		# The eight valley species and the starter (hatchling) in two rows, the game's relative sizes. Three-quarter and side view.
		var rows := [["rondo", "zanco", "espinodo", "garfio", "acechalunas"], ["babosa", "brujula", "corona", "hatchling", "merodeador"]]
		var animals := []
		for r in rows.size():
			for k in rows[r].size():
				var c := _load(stage, rows[r][k], Vector3(k * 4.6 - 9.2, 0, -r * 5.5))
				animals.append(c)
		for c in animals:
			c.rotation.y = .62
		for i in 6:
			await process_frame
		stage.orbit(Vector3(0, .6, -2.4), 0.0, .3, 21.5, 40.0)
		(await stage.capture(self, 4)).save_jpg("%s/lineup.jpg" % out, .92)
		for c in animals:
			c.rotation.y = PI / 2
		for i in 4:
			await process_frame
		stage.orbit(Vector3(0, .6, -2.4), 0.0, .14, 21.5, 40.0)
		(await stage.capture(self, 4)).save_jpg("%s/lineup_side.jpg" % out, .92)
	elif mode == "valley":
		# A loose herd: two rows of four, facing the camera at an angle, like the wild groups the player meets.
		var spots := [Vector3(-5.2, 0, 1.5), Vector3(-1.8, 0, 2.6), Vector3(1.8, 0, 1.2), Vector3(5.4, 0, 2.4),
			Vector3(-4.0, 0, -2.6), Vector3(-0.6, 0, -1.5), Vector3(2.8, 0, -2.8), Vector3(5.8, 0, -1.4)]
		var cs := []
		for i in VALLEY.size():
			var c := _load(stage, VALLEY[i], spots[i])
			c.rotation.y = .55 + .25 * sin(i * 2.0)
			cs.append(c)
		for i in 6:
			await process_frame
		stage.orbit(Vector3(.3, .55, 0), .35, .42, 11.8, 48.0)
		(await stage.capture(self, 4)).save_jpg("%s/valley.jpg" % out, .92)
	quit()
