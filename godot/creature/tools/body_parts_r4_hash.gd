extends SceneTree
## hash.gd : per body and leg, a hash of the upper, lower and foot meshes (vertices, normals, skin weights) and whether there is a haunch
const Creatures := preload("res://creature/tools/realism_creatures.gd")
func _initialize() -> void:
	_run.call_deferred()
func _h(n: Node) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var ms := []
	CreatureFit._meshes(n, ms)
	for mi in ms:
		var g: CreatureGeo = mi.get_meta("geo")
		ctx.update(g.pos.to_byte_array()); ctx.update(g.nrm.to_byte_array()); ctx.update(g.skin.to_byte_array()); ctx.update(g.idx.to_byte_array())
	return ctx.finish().hex_encode().substr(0, 12)
func _run() -> void:
	await process_frame
	var list := []
	for id in ["a_grazer", "b_runner", "c_sprawler", "d_knuckle"]:
		list.append([id, JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/%s.json" % id))])
	list.append(["merodeador", JSON.parse_string(FileAccess.get_file_as_string("res://game/data/merodeador.json"))])
	for id in Creatures.ids():
		list.append([id, Creatures.genome(id)])
	for s in range(101, 121):
		list.append(["seed%d" % s, CreatureFit.random_genome(s)])
	for e in list:
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(JSON.stringify(e[1]))
		var i := 0
		for l in c.legs:
			print("H %-10s leg%d side%d haunch=%s upper %s lower %s foot %s" % [e[0], i, l.side, str(l.hip_marker.get_node_or_null("haunch") != null), _h(l.upper), _h(l.lower), _h(l.foot)])
			i += 1
		c.queue_free()
		await process_frame
	quit()
