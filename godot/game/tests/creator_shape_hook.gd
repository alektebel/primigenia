extends RefCounted
## Reshapes the body the first time a bot opens the creator, with the same calls as the survey (creator_shape_lib.gd).
var shape := {}
var done := false

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shape="):
			shape = JSON.parse_string(a.substr(6))

func reshape(editor):
	if editor == null or done or shape.is_empty():
		return editor
	done = true
	var r: Dictionary = load("res://game/tests/creator_shape_lib.gd").shaped(editor.model.doc.duplicate(true), shape)
	if not r.ok:
		printerr("FAIL: shape refused: ", r.error)
		return editor
	editor.model.begin()
	editor.model.doc = r.genome
	editor.model._touch()
	editor.model.end()
	print("reshaped ", JSON.stringify(shape), " ", load("res://game/tests/creator_shape_lib.gd").core_reads(r.genome))
	return editor
