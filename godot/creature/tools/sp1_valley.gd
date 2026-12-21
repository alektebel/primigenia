extends SceneTree
## SP-1 game-distance stills: the groups the first loop shows (grazer herd of 4 Rondo, raid mound of 5 Espinodo at 0.7/0.7/1.0/1.0/1.4,
## 4 Zanco, Garfio alone), camera 11.8 m away as in parts_all_shots.gd "valley" (preview stage, flat grass: NOT the greybox terrain).
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/sp1_valley.gd -- <outdir> [genome_dir] [width]
## genome_dir "" = res://game/data.  Writes herd.jpg raid.jpg zanco.jpg garfio.jpg all.jpg
const SCALE := {"rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0}
const SCENES := {
	"herd": [["rondo", 1.0, -1.5, 0.0, .5], ["rondo", 1.0, 0.9, -0.3, .8], ["rondo", 1.0, -0.2, 1.3, .3], ["rondo", 1.0, 2.0, 1.2, 1.0]],
	"raid": [["espinodo", .7, -1.6, 0.4, .6], ["espinodo", .7, 0.4, -0.2, 1.0], ["espinodo", 1.0, -0.3, 1.2, .4], ["espinodo", 1.0, 1.6, 0.9, .9], ["espinodo", 1.4, 0.3, 2.6, .7]],
	"zanco": [["zanco", 1.0, -2.2, 0.0, .5], ["zanco", 1.0, -0.6, 1.5, .8], ["zanco", 1.0, 1.0, -0.4, .3], ["zanco", 1.0, 2.4, 1.2, 1.0]],
	"garfio": [["garfio", 1.0, 0.0, 0.0, .6]],
	"all": [["rondo", 1.0, -5.2, 1.5, .5], ["rondo", 1.0, -3.9, 2.4, .8], ["zanco", 1.0, -1.8, 1.2, .4], ["zanco", 1.0, -0.4, 2.3, .9],
		["espinodo", .7, 1.4, 1.6, .6], ["espinodo", 1.0, 2.5, 2.4, 1.0], ["espinodo", 1.4, 3.8, 1.5, .5], ["garfio", 1.0, 5.4, 2.0, .7]],
}
var _dir := "res://game/data"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	if a.size() > 1 and a[1] != "":
		_dir = a[1]
	var w := int(a[2]) if a.size() > 2 else 960
	DirAccess.make_dir_recursive_absolute(out)
	var stage := CreaturePreview.new(self, Vector2i(w, w * 9 / 16))
	for name in SCENES:
		var cs := []
		for e in SCENES[name]:
			var c := Creature.new()
			stage.world_root.add_child(c)
			c.load_genome(JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [_dir, e[0]])))
			c.scale = Vector3.ONE * float(SCALE[e[0]]) * float(e[1])
			c.position = Vector3(e[2], 0, e[3])
			c.rotation.y = float(e[4])
			cs.append(c)
		for i in 6:
			await process_frame
		var cx := .3 if name == "all" else 0.0
		stage.orbit(Vector3(cx, .55, 1.0), .35, .42, 11.8, 48.0 if name == "all" else 30.0)
		(await stage.capture(self, 4)).save_jpg("%s/%s.jpg" % [out, name], .92)
		for c in cs:
			c.queue_free()
		for i in 2:
			await process_frame
	quit()
