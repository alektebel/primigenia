extends SceneTree
## Popping check: a 30-frame dolly straight through one LOD band, a still per frame (frames f000.jpg ...), centre crop luminance is compared by tools/forest_real/measure.py pop.
## usage: godot --path . --script res://fr_pop.gd -- <out dir> <band: hi|mid|far|grass> ; run with xvfb (see run.sh). Software GL: the metric is about LOD switching, not the look.
const BANDS := {
	# band: [start x, start z, yaw deg, metres moved per frame, eye height]
	"hi": [150.0, 95.0, -90.0, 1.5, 6.0],      # tree hi -> mid LOD (dither between 130 and 170 m): move towards the trees from outside the band
	"mid": [150.0, 95.0, -90.0, 3.0, 25.0],    # mid -> far cones (330 to 420 m)
	"grass": [-8.0, 52.0, -65.0, 0.6, 1.2],    # grass fade (40 to 57 m)
}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var band: String = args[1] if args.size() > 1 else "hi"
	DirAccess.make_dir_recursive_absolute(out)
	var scn: Node = load("res://fl_play.tscn").instantiate()
	root.add_child(scn)
	_run(scn, out, band)

func _run(scn: Node, out: String, band: String) -> void:
	for _i in 10:
		await process_frame
	var b: Array = BANDS[band]
	scn.goto_preset(1)
	scn.walk = false
	var yaw := deg_to_rad(b[2])
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
	# start 170 m (hi), 420 m (mid) or 57 m (grass) from the nearest target, walk through the band
	var back: float = {"hi": 175.0, "mid": 430.0, "grass": 60.0}[band]
	var start: Vector3 = Vector3(b[0], 0.0, b[1]) - dir * back
	scn.yaw = yaw
	scn.pitch = deg_to_rad(-2.0)
	for k in 30:
		var p: Vector3 = start + dir * float(b[3]) * k
		scn.cam.position = Vector3(p.x, scn.data.h(p.x, p.z) + float(b[4]), p.z)
		scn._apply_look()
		var waited := 0
		while (scn.veg != null and not scn.veg.is_settled() and waited < 400) or waited < 3:
			await process_frame
			waited += 1
		var img := root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg("%s/f%03d.jpg" % [out, k], 0.9)
	quit()
