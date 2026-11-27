extends SceneTree
## Headless checks only: never label dummy-renderer timing as a software GL result.
func _initialize() -> void:
	var scene: Node = load("res://bl_play.tscn").instantiate()
	root.add_child(scene)
	_run(scene)

func _run(scene: Node) -> void:
	for _i in 4:
		await process_frame
	var results := []
	var failures := 0
	for id in [1, 2, 3, 4, 5, 6, 7]:
		scene.goto_preset(id)
		for _i in 3:
			await process_frame
		var waited := 0
		while scene.veg and not scene.veg.is_settled() and waited < 200:
			await process_frame
			waited += 1
		var p: Vector3 = scene.cam.position
		var inside := absf(p.x)<505 and absf(p.z)<505
		var slope: float = scene.data.slope_deg(p.x,p.z)
		var settled: bool = scene.veg.is_settled() if scene.veg else true
		var context_ready: bool = scene.terrain_node.context.built
		var valid: bool = context_ready and inside and settled and is_finite(p.y) and (slope<30 if id in [1,4] else true)
		if not valid:
			failures += 1
		var row := {"preset":id,"crop":scene.current_crop,"camera_local":[p.x,p.y,p.z],"camera_world":[p.x+scene.data.origin.x,p.z+scene.data.origin.y],"ground_slope_deg":slope,"inside_crop":inside,"context_ready":context_ready,"settled":settled,"valid":valid,"loaded_scatter":scene.veg.stats.duplicate() if scene.veg else {}}
		results.append(row)
		print("BL_VALIDATE ",JSON.stringify(row))
	var args := OS.get_cmdline_user_args()
	if args.size()>0:
		var f := FileAccess.open(args[0],FileAccess.WRITE)
		f.store_string(JSON.stringify({"renderer":"headless dummy; no visual or performance result","failures":failures,"presets":results},"\t"))
	quit(1 if failures else 0)
