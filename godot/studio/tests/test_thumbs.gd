extends SceneTree
## Every tile of the palette has a picture: the model the baker photographs has a mesh, and, with a screen, the picture itself is not empty.
## (The mouth "Fauces" came out blank: built as the mouth of the head, it is skin of the head and has no mesh of its own.)
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_thumbs.gd      (under xvfb without --headless: the pictures too)
const LEAST := .01                 # of the picture covered by something solid: the emptiest real ones, insect wings and the antenna, have .022 and .025; a blank one has 0. Starting value
var fails := 0
var checks := 0

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)

func _triangles(n: Node) -> int:
	var t := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				t += (mi.mesh as Mesh).surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size()
	return t

func _init() -> void:
	await process_frame
	var ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	for i in 6:
		await process_frame
	var ids: Array = ui.palette_buttons.keys()
	ok(ids.size() >= 49, "a tile for each of the 49 parts of the alpha (%d)" % ids.size())
	for sd in ["Starter E", "Merodeador"]:
		ui.model.new_from_seed(sd)
		for i in 4:
			await process_frame
		var was: bool = ui.view.creature.maker.welded
		var baker = load("res://studio/thumb_baker.gd").new(ui.view.creature)
		root.add_child(baker)
		for id in ids:
			ok(_triangles(baker.model_for(id).node) > 0, "%s, %s: the tile has something to show" % [sd, id])
		ok(ui.view.creature.maker.welded == was, "%s: the baker leaves the maker as it was" % sd)
		if DisplayServer.get_name() != "headless":
			var least := {"id": "", "k": 1.0}
			for id in ids:
				baker.request(id)
			for k in 3000:
				if baker.textures.size() == ids.size():
					break
				await process_frame
			for id in ids:
				var k := 0.0
				if baker.textures.has(id):
					var img: Image = baker.textures[id].get_image()
					for y in img.get_height():
						for x in img.get_width():
							k += float(img.get_pixel(x, y).a > .5)
					k /= img.get_width() * img.get_height()
				ok(k > LEAST, "%s, %s: the picture covers %.3f of its tile" % [sd, id, k])
				if k < least.k:
					least = {"id": id, "k": k}
			print("  %s: the emptiest picture is %s, %.3f" % [sd, least.id, least.k])
		baker.queue_free()
	print("thumbs: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
