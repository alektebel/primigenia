extends RefCounted
## The player's one game on disk (docs/briefs/save-resume.md). Beside `slot1.json`, the save, stand
##   slot1.json.bak        the save before it
##   slot1.safe.json       the last safe point: the start, a finished task, the player's own Save
##   slot1.prev.json       the game a new one took the place of
##   slot1.old-<time>.json a save this build cannot read, set aside

const Scenario := preload("res://devtools/scenario.gd")
const SafeFile := preload("res://game/safe_file.gd")
const TerrainCache := preload("res://game/island/terrain_cache.gd")

static var last_ok := true           # the last write reached the disk
static var _task := -1

static func path(kind := "") -> String:
	return "%s/%s%s.json" % [Scenario.save_dir, Scenario.SAVE_SLOT, kind]

## In the order they are tried.
static func files() -> Array:
	return [path(), path() + ".bak", path(".safe"), path(".safe") + ".bak"]

static func exists() -> bool:
	return files().any(func(p): return FileAccess.file_exists(p))

# --- write -------------------------------------------------------------------------------------------------------------------

## The disk is slower than a frame on some machines: the write runs on a worker thread. `wait`: the program or the scene is about to go.
static func write(text: String, safe_point: bool, wait := false) -> void:
	finish()
	var to: Array = [path(), path(".safe")] if safe_point else [path()]
	_task = WorkerThreadPool.add_task(func() -> void:
		last_ok = to.map(func(p): return SafeFile.write(p, text)).all(func(ok): return ok))
	if wait:
		finish()

static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

## A new game has begun: the one before it leaves the slot.
static func begin_new() -> void:
	finish()
	var old: String = SafeFile.readable(path())
	if FileAccess.file_exists(old):
		SafeFile.move(old, path(".prev"))
	for p in files():
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

## The lineage is over: what waits on the start screen is the safe point too, not the second before the last death.
static func back_to_safe() -> void:
	finish()
	var p := SafeFile.readable(path(".safe"))
	if FileAccess.file_exists(p):
		SafeFile.write(path(), FileAccess.get_file_as_string(p))

# --- read --------------------------------------------------------------------------------------------------------------------

## The game to go on with, or {}. What this build cannot read on the way to it is set aside.
static func open(from_safe := false) -> Dictionary:
	finish()
	var order := files()
	if from_safe:
		order = order.slice(2) + order.slice(0, 2)
	for p in order:
		if not FileAccess.file_exists(p):
			continue
		var parsed: Dictionary = Scenario.read_file(p)
		var why := unusable(parsed)
		if why == "":
			parsed["slot"] = true
			return parsed
		set_aside(p, why)
	return {}

## "" or why this build cannot go on with it. Everything that can be known before the island is built.
static func unusable(parsed: Dictionary) -> String:
	if not parsed.get("ok", false):
		return str(parsed.get("error", "unreadable"))
	var fresh: PackedByteArray = CporeWorld.new().snapshot()
	if parsed.state.size() < 48 or Scenario.state_is_old(parsed.state) or parsed.state.decode_u32(8) != fresh.decode_u32(8):
		return "made by another version of the world"
	if parsed.state.size() != fresh.size():
		return "the world in it is cut short"
	var isl: Dictionary = parsed.dict.get("island", {})
	if not isl.is_empty():
		if int(isl.get("terrain_version", -1)) != CporeTerrain.version():
			return "made on another version of the island"
		if isl.has("desc") and str(isl.desc) != island_desc(int(isl.get("seed", 1)), str(isl.get("id", "star"))):
			return "made on another island"
	return Scenario.genome_error(parsed.dict.get("genome", {}))

## The authored island and the generator that made it: known without generating it.
static var _desc := {}
static func island_desc(seed: int, id: String) -> String:
	var key := "%s/%d" % [id, seed]
	if not _desc.has(key):
		_desc[key] = "%s-%s" % [TerrainCache.resolve(TerrainCache.game_params(seed, id)).get("island_hash", ""), TerrainCache.generator_stamp()]
	return _desc[key]

static func set_aside(p: String, why: String) -> void:
	var to := path(".old-%d" % int(Time.get_unix_time_from_system()))
	while FileAccess.file_exists(to):
		to = to.trim_suffix(".json") + "b.json"
	print("save set aside: %s -> %s (%s)" % [p.get_file(), to.get_file(), why])
	SafeFile.move(p, to)
