extends "res://game/tests/goals_test.gd"
# Stills of the second alpha candidate: the goals bot plays with stills, and at two moments it also asks to befriend a sibling (picked, then Befriend on the mode ring)
# so that the refusal, the task card and, the second time, the "task done" line are on screen together.
#   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path godot --script res://game/tests/alpha_candidate_2_evidence.gd -- seed=1 order=friend_first stills=<dir>

var asked := {}

func _do(g: Dictionary) -> void:
	for moment in ["start", "task_done"]:
		if asked.has(moment) or (moment == "task_done" and task_at.is_empty()):
			continue
		asked[moment] = true
		for i in range(1, game.stage.cur.entities.size()):
			var e: Dictionary = game.stage.cur.entities[i]
			if bool(e.get("family", false)) and not bool(e.get("dead", false)):
				sui.select_id(i)
				ui.ring.choose_mode(&"befriend")
				await frames(2)
				print("refusal %s t=%d entity=%d line='%s' moment='%s' view=%s card=%s" % [moment, tick(), i, ui.words.whisper_text, ui.words.moment_text, ui.words.size, ui.quest_card.card_rect()])
				await _still("rechazo_%s" % moment)
				sui.cancel_verb()
				ui.clear_selection()
				break
	await super._do(g)
