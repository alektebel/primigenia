extends RefCounted
## The owner's label file: append-only, one JSON line per label, flushed and closed after each line, so a crash loses nothing already pressed.
## Default user://movement_labels.jsonl; the bot and the tests point it elsewhere with --label-file= / path_override.

const DEFAULT_PATH := "user://movement_labels.jsonl"

var path := DEFAULT_PATH

func _init(p: String = "") -> void:
	if p != "":
		path = p

func append(line: Dictionary) -> bool:
	var f: FileAccess
	if FileAccess.file_exists(path):
		f = FileAccess.open(path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("label_store: cannot write %s (error %d)" % [path, FileAccess.get_open_error()])
		return false
	f.store_line(JSON.stringify(line))
	f.flush()
	f.close()
	return true

## Every readable line, oldest first. A half-written last line (a crash mid-write) is skipped, not an error.
func read_all() -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var ln := f.get_line().strip_edges()
		if ln == "":
			continue
		var j := JSON.new()
		if j.parse(ln) == OK and j.data is Dictionary:
			out.append(j.data)
	f.close()
	return out

func count() -> int:
	return read_all().size()

## The git commit of the build the owner is watching, "+dirty" when the tree has changes; "unknown" outside a checkout. Cached for the run.
static var _build := ""
static func build_id() -> String:
	if _build != "":
		return _build
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var out: Array = []
	var rc := OS.execute("git", ["-C", root, "rev-parse", "--short=8", "HEAD"], out, false)
	if rc != 0 or out.is_empty():
		_build = "unknown"
		return _build
	var sha := str(out[0]).strip_edges()
	var st: Array = []
	OS.execute("git", ["-C", root, "status", "--porcelain", "--untracked-files=no"], st, false)
	_build = sha + ("+dirty" if not st.is_empty() and str(st[0]).strip_edges() != "" else "")
	return _build
