extends SceneTree
## I1-2 evidence: writes the baked look maps as JPG (R forest, G meadow, B bank; clearing is added in white) for the grey box and the Star massif.
##   nice -n 10 timeout 300 godot --headless --audio-driver Dummy --path godot --script res://devtools/tools/look_map_dump.gd -- out=/abs/dir
const LookMap := preload("res://game/island/look_map.gd")
const Cache := preload("res://game/island/terrain_cache.gd")
const TerrainData := preload("res://game/island/terrain_data.gd")

func _initialize() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	for isl in ["greybox", "star"]:
		var params := Cache.game_params(1, isl)
		var entry := Cache.load_entry(params)
		var d := TerrainData.new()
		d.setup(entry, false)
		var b: Dictionary = LookMap.bake(d)
		var img := Image.create_from_data(b.n, b.n, false, Image.FORMAT_RGBA8, b.bytes)
		for y in b.n:
			for x in b.n:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(minf(c.r + c.a * 0.5, 1.0), minf(c.g + c.a * 0.5, 1.0), minf(c.b + c.a * 0.5, 1.0)))
		img.save_jpg(out.path_join("look-map-%s.jpg" % isl), 0.88)
		print("LOOKMAP ", isl, " ", b.n, " ", b.source)
	quit()
