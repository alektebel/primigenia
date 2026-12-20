extends RefCounted
## The owner's marks: good / off / cannot tell for the combination on screen, with reasons and a few words. Append-only JSONL in user://blob_lab/marks.jsonl
## (one line per mark). `python3 tools/lab/blob_marks.py stats` prints the style x kit table.

const WHY := ["too slow", "too fast", "unfair", "cannot read the foe", "clumsy controls", "boring"]
const WHY_BOND := ["too hard", "too easy", "cannot read what it wants", "too slow", "boring", "controls"]     # B while a bonding style is on screen

var dir := "user://blob_lab"
var build := "dev"

func marks_path() -> String:
	return dir + "/marks.jsonl"

func picks_dir() -> String:
	return dir + "/picks"

func experiences_dir() -> String:
	return dir + "/experiences"

func fights_path() -> String:
	return dir + "/fights.jsonl"

## Appends the result card of a finished fight (one line) to fights.jsonl.
func write_fight(card: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var rec := card.duplicate()
	rec["time"] = Time.get_datetime_string_from_system()
	rec["build"] = build
	var path := fights_path()
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return false
	f.seek_end()
	f.store_line(JSON.stringify(rec))
	return true

func bonds_path() -> String:
	return dir + "/bonds.jsonl"

## Appends one bonding attempt (the outcome the controller built: bond, bonded, seconds, misses, reason ...) to bonds.jsonl.
func write_bond(outcome: Dictionary, scenario: String, friends: int) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var rec := outcome.duplicate()
	rec["time"] = Time.get_datetime_string_from_system()
	rec["build"] = build
	rec["scenario"] = scenario
	rec["friends"] = friends
	var path := bonds_path()
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return false
	f.seek_end()
	f.store_line(JSON.stringify(rec))
	return true

## `ctx` is the lab's description of the combination (style, kit, foe_kit, foe_brain, mode, n_foes, seconds_played, numbers_changed, outcome).
func write(ctx: Dictionary, verdict: String, why: Array, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var rec := {"time": Time.get_datetime_string_from_system(), "build": build, "verdict": verdict, "why": why, "text": text}
	for k in ctx:
		rec[k] = ctx[k]
	var path := marks_path()
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return false
	f.seek_end()
	f.store_line(JSON.stringify(rec))
	return true

func read_all() -> Array:
	var out: Array = []
	var f := FileAccess.open(marks_path(), FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var v = JSON.parse_string(line)
		if v is Dictionary:
			out.append(v)
	return out
