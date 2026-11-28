extends RefCounted
## The "did it read?" checklist of the loop lab (K). One line per beat; the owner marks each "read" or "didn't read", and the marks are saved to
## user://loop_lab_checks.json and printed as one line, so an agent can read them. `seen` is filled by the arena when the beat happened on screen.

const PATH := "user://loop_lab_checks.json"
const FIGHT := [
	["notice", "Notice: the scout lifts its head and turns to you"],
	["lockon", "Lock-on: the camera swings behind you on the foe line"],
	["windup", "Wind-up: the crouch and draw back, yours and its"],
	["lunge", "Lunge: the committed dash"],
	["dodge", "Dodge: Q / E hop sideways, S + Q / E back"],
	["punish", "Punish: a hit in its recovery flinches and staggers it"],
	["flee_kill", "Flee or kill: under 30 % it runs, head up, tail out"],
	["eat", "Eat: F on the carcass"],
	["siblings_join", "Siblings join about 3 s after your first bite"],
]
const SONG := [
	["approach", "Approach: walk up to the Rondo"],
	["song_mode", "Song mode: Tab, you stand planted, the lane bar shows"],
	["phrase_heard", "Phrase heard: the notes and glyphs from its mouth"],
	["answer_judged", "Answer judged: Perfect, Good or Miss at the hit line"],
	["trust_fills", "Trust fills: the bar over the Rondo"],
	["bond", "Bond: the hop and the tail flick"],
	["recruit_refused", "U with full slots is refused, the panel pulses"],
	["send_home", "Send a sibling home: it trots to the nest stone"],
	["recruit", "Recruit: the Rondo trots in, its portrait fills the slot"],
]

var mode := "fight"
var marks := {}          # beat id -> "read" | "no"
var seen := {}           # beat id -> true
var path := PATH
var write_file := true

func beats() -> Array:
	return SONG if mode == "song" else FIGHT

func mark(id: String, value: String) -> void:
	marks[id] = value
	save()

func mark_seen(id: String) -> void:
	seen[id] = true

func clear() -> void:
	marks = {}
	seen = {}

## Writes the marks of this arena into the shared file (the other arena's marks are kept) and returns the printed line.
func save() -> String:
	var all := {}
	if write_file and FileAccess.file_exists(path):
		var old = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(old) == TYPE_DICTIONARY:
			all = old
	all[mode] = {"marks": marks, "seen": seen.keys()}
	if write_file:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(all, "\t"))
			f.close()
	var parts: PackedStringArray = []
	for b in beats():
		parts.append("%s=%s" % [b[0], str(marks.get(b[0], "-"))])
	var line := "loop lab checks (%s): %s" % [mode, " ".join(parts)]
	print(line)
	return line
