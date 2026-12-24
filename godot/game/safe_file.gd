extends RefCounted
## A text file that a kill in the middle of a write cannot spoil: the new text goes to `.tmp`, the old file becomes `.bak`, `.tmp` takes its place.
## At every instant `path` or `.bak` is whole. No step renames onto a file that exists (Windows would need "replace existing" for that).

const TRIES := 5                     # Windows: a virus scanner may hold a file it has just seen written
const TRY_MS := 20

## The file to read: `path`, or its backup when a kill fell between the two renames.
static func readable(path: String) -> String:
	return path if FileAccess.file_exists(path) or not FileAccess.file_exists(path + ".bak") else path + ".bak"

static func write(path: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var good := f.get_error() == OK      # a full disk: the old file stays
	f.close()
	if not good:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path) and not move(path, path + ".bak"):
		return false
	return move(tmp, path)

## Renames, over an older `to` if there is one.
static func move(from: String, to: String) -> bool:
	for i in TRIES:
		if FileAccess.file_exists(to):
			DirAccess.remove_absolute(to)
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		OS.delay_msec(TRY_MS)
	return false
