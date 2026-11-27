extends SceneTree
## 30-frame dollies through each scatter distance band. Fixed camera height avoids
## terrain-following exposure changes. Raw frames allow regional remeasurement.
const BANDS := {"pebbles": [25.0,35.0], "plants": [90.0,120.0], "blocks": [180.0,230.0]}
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var band: String = args[1] if args.size()>1 else "blocks"
	if not BANDS.has(band):
		push_error("band must be pebbles, plants or blocks")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://bl_play.tscn").instantiate()
	root.add_child(scene)
	_run(scene,out,band)

func _run(scene: Node,out: String,band: String) -> void:
	for _i in 4:
		await process_frame
	scene.goto_preset(2)
	scene.walk=false
	var anchor: Vector2=scene.data.local(Vector2(-738,990))
	var direction := Vector3(0,0,-1)
	var b: Array=BANDS[band]
	var far_distance: float=b[1]+4.0
	var near_distance: float=b[0]-4.0
	var anchor_y: float=scene.data.h(anchor.x,anchor.y)
	# Raised enough to clear local terrain; the exact recorded path is in path.json.
	var clearance := 4.0 if band=="pebbles" else 18.0
	for j in 60:
		var distance := lerpf(near_distance,far_distance,j/59.0)
		clearance=maxf(clearance,scene.data.h(anchor.x,anchor.y+distance)-anchor_y+3.0)
	var height := anchor_y+clearance
	var path := []
	for k in 30:
		var distance := lerpf(far_distance,near_distance,k/29.0)
		var horizontal := sqrt(maxf(0.0,distance*distance-clearance*clearance))
		var p := Vector3(anchor.x,height,anchor.y+horizontal)
		scene.cam.position=p
		scene.cam.look_at(Vector3(anchor.x,anchor_y,anchor.y))
		for _i in 3:
			await process_frame
		var waited := 0
		while scene.veg and not scene.veg.is_settled() and waited<180:
			await process_frame
			waited+=1
		root.get_texture().get_image().save_jpg("%s/f%03d.jpg" % [out,k],.94)
		path.append({"frame":k,"camera":[p.x,p.y,p.z],"anchor_distance_3d":distance,"clearance":p.y-scene.data.h(p.x,p.z),"band":b,"settled":scene.veg.is_settled() if scene.veg else true})
	var f := FileAccess.open(out+"/path.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(path,"\t"))
	quit()
