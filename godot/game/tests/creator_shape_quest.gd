extends "res://game/tests/first_quest_e2e.gd"
## A261: the first-quest bot, with the body reshaped in the editor at its evolution (the shape goes through the editor's model, Evolve and the C core).
##   ... --fixed-fps 60 --script res://game/tests/creator_shape_quest.gd -- seed=1 'shape={"tail":0.3}'
const Hook := preload("res://game/tests/creator_shape_hook.gd")
var hook := Hook.new()

func _editor():
	return hook.reshape(super())
