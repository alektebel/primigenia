extends "res://game/tests/first_loop_e2e.gd"
## A261: the prologue bot (friend, raid on the nest and the stolen egg, fight, first evolution). `--genome=<file>` plays it with a reshaped body from the start;
## 'shape={...}' reshapes it in the editor at the first evolution.
## Not on seed 1 with order=friend_first: first_loop_e2e.gd then saves scenarios/creature/after_first_loop, the first-quest golden's start, with the reshaped body.
const Hook := preload("res://game/tests/creator_shape_hook.gd")
var hook := Hook.new()

func _editor():
	return hook.reshape(super())

func _run() -> void:
	if seed_n == 1 and not "order=nest_first" in OS.get_cmdline_user_args():
		printerr("FAIL: seed 1 friend_first would overwrite the after_first_loop scenario: use another seed or order=nest_first")
		return quit(1)
	await super()
