extends RefCounted
## The plug-in registry of the blob lab. One folder per kind, one file per item, the file name is the id:
##   styles/<id>.gd   modes/<id>.gd   foes/<id>.gd   bonds/<id>.gd   rules/<id>.gd      (scripts, instantiated with .new())
##   moves/<id>.json  kits/<id>.json  data/tunables/<id>.json  experiences/<id>.json   (data, merged into the tables)
## A file whose name starts with "_" is skipped. Adding an item = adding a file; nothing here (or in any other item) is edited.

const ROOT := "res://lab/blobs/"
const KINDS := ["styles", "modes", "foes", "bonds", "rules"]

var items := {}          # kind -> {id: instance}
var errors: Array = []   # load problems, shown by the tests and the help page

static func file_ids(dir: String, ext: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		var n := f.trim_suffix(".remap")
		if n.begins_with("_") or not n.ends_with("." + ext):
			continue
		out.append(n.get_basename())
	out.sort()
	return out

func load_all() -> void:
	items.clear()
	errors.clear()
	for kind in KINDS:
		items[kind] = {}
		for id in file_ids(ROOT + kind, "gd"):
			var s = load("%s%s/%s.gd" % [ROOT, kind, id])
			if s == null or not s.can_instantiate():
				errors.append("%s/%s.gd does not load" % [kind, id])
				continue
			var inst = s.new()
			inst.set("id", id)
			items[kind][id] = inst

func ids(kind: String) -> Array:
	return (items.get(kind, {}) as Dictionary).keys()

func get_item(kind: String, id: String):
	return (items.get(kind, {}) as Dictionary).get(id, null)

## Ordered ids with the wanted ones first (the F1..F4 order of the styles, the cycle order of the foes).
func ordered(kind: String, first: Array) -> Array:
	var all := ids(kind)
	var out: Array = []
	for f in first:
		if f in all:
			out.append(f)
	for a in all:
		if a not in out:
			out.append(a)
	return out

static func read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var v = JSON.parse_string(f.get_as_text())
	return v
