extends RefCounted
## A small valid save in the slot, without an island (for the tests of the start screen). `change` edits the 351 kB world before it is packed.
const Scenario := preload("res://devtools/scenario.gd")
const SaveSlot := preload("res://game/stage/save_slot.gd")

static func text(change := Callable(), tag := 0) -> String:
	var stage = preload("res://game/stage/stage_world.gd").new()
	stage.reset({"terrain": 0})
	var built: Dictionary = Scenario.build(stage, {"first_loop": true}, "save", "slot1", "", false)
	stage.free()
	built.json["tag"] = tag
	if change.is_valid():
		built.state = change.call(built.state)
	return Scenario.pack(built)

static func put(change := Callable()) -> void:
	SaveSlot.write(text(change), false, true)

static func another_version(s: PackedByteArray) -> PackedByteArray:
	s.encode_u32(12, CporeWorld.version() + 1)
	return s
