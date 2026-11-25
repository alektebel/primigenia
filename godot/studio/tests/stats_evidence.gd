extends SceneTree
## Evidence for the stats tile (JPG, ES/EN, before and after edits, tile and drawer):
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --resolution 1280x720 --path godot --script res://studio/tests/stats_evidence.gd -- <out_dir> <tag>
const Studio := preload("../ui/studio.gd")
var ui
var out := "/tmp"
var tag := "1280"

func _frames(k: int) -> void:
	for i in k:
		await process_frame

func _shot(name: String) -> void:
	await _frames(3)
	var img := root.get_texture().get_image()
	var path := out.path_join("%s-%s.jpg" % [tag, name])
	img.save_jpg(path, .8)
	print("saved ", path, " ", img.get_size())

func _settle() -> void:
	ui.stats_tile.flush()
	await _frames(30)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: tag = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	ui = Studio.new()
	root.add_child(ui)
	await _frames(8)
	var m = ui.model
	m.new_from_seed("Starter B")
	ui.set_stats_open(true)
	await _frames(6)
	ui.frame_creature()
	await _settle()
	ui.stats_tile.reference = ui.stats_tile.current.duplicate(true)
	ui.stats_tile._show()
	await _shot("es-0-before")
	ui.stats_tile._last_change = -100000
	m.add_part("fauces")
	m.add_part("pata")
	await _settle()
	await _shot("es-1-after-edit")
	ui._stats_preview("cuerno", true)
	ui.stats_tile.flush()
	await _settle()
	await _shot("es-2-hover-preview")
	ui._stats_preview("cuerno", false)
	ui.set_lang("en")
	await _frames(4)
	ui.set_stats_open(true)
	ui.stats_tile.request(m.doc)
	await _settle()
	await _shot("en-3-english")
	ui.set_details_open(true)
	await _settle()
	await _shot("en-4-with-details")
	quit(0)
