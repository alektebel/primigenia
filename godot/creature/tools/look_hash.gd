extends SceneTree
## Mesh hash of the 15 review creatures, skull mouths off and on. Look-only proof tool.
##   godot --headless --path godot --script res://creature/tools/look_hash.gd -- [out.txt]
## Prints "<id> off <hash>" / "<id> on <hash>" per creature, and a final line "ALL <hash>". Uses the overrides file the game would read
## (CPORE_LOOK_OVERRIDES=none for none). Runs on code that has no overrides too (it only uses existing APIs), so the same file proves
## "no file == the build before the override layer" when run in a copy of the old tree.
const Exemplars := preload("res://creature/exemplars.gd")
const IDS := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "merodeador", "hatchling",
	"starters/a_grazer", "starters/b_runner", "starters/c_sprawler", "starters/d_knuckle", "starters/e_first"]

func _init() -> void:
	_run.call_deferred()

## Node names Godot makes up ("@MeshInstance3D@12") carry a counter that depends on how many nodes the process made before: dropped from the hash.
static var _auto := RegEx.create_from_string("@\\d+")

static func creature_hash(c: Node3D) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var n := 0
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		ctx.update(("%s|%s|%s" % [_auto.sub(str(c.get_path_to(m)), "@", true), str(m.transform), str(m.visible)]).to_utf8_buffer())
		for s in m.mesh.get_surface_count():
			ctx.update(var_to_bytes(m.mesh.surface_get_arrays(s)))
		n += 1
		if OS.get_environment("LOOK_HASH_DETAIL") != "":
			var h2 := HashingContext.new()
			h2.start(HashingContext.HASH_SHA256)
			for s in m.mesh.get_surface_count():
				h2.update(var_to_bytes(m.mesh.surface_get_arrays(s)))
			print("  ", c.get_path_to(m), " ", str(m.transform), " ", h2.finish().hex_encode().substr(0, 8))
	ctx.update(("n=%d" % n).to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)

func _run() -> void:
	var lines: PackedStringArray = []
	var all := HashingContext.new()
	all.start(HashingContext.HASH_SHA256)
	for mode in [false, true]:
		for id in IDS:
			Exemplars.NEW_MOUTH = mode
			var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
			var c := Creature.new()
			root.add_child(c)
			c.load_genome(g)
			var h := creature_hash(c)
			lines.append("%s %s %s" % [id, "on" if mode else "off", h])
			all.update(h.to_utf8_buffer())
			c.free()
	lines.append("ALL %s" % all.finish().hex_encode().substr(0, 16))
	var text := "\n".join(lines)
	print(text)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		var f := FileAccess.open(a[0], FileAccess.WRITE)
		f.store_string(text + "\n")
	quit()
