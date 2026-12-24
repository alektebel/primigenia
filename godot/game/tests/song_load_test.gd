extends "res://game/tests/goals_test.gd"
# Soak 4: a game saved while the herd leader calls and loaded in the same session: the keys answer at once (they did nothing until the call was repeated, about 22 s).
#   ... --script res://game/tests/song_load_test.gd -- seed=2 [order=friend_first]
const AT_ONCE_T := 12                # 1.2 s: a key every 4 ticks
var loaded_at := -1
var notes_at := []

func _call_of(s: Dictionary) -> Dictionary:
	for n in s.nests:
		if str(n.kind) == "grazer":
			return n
	return {}

func _do(g: Dictionary) -> void:
	if String(g.key) != "herd_answer":
		await super._do(g)
		return
	if loaded_at < 0:
		var before := _call_of(state())
		check(island.save_game() == "" and island.load_game() == "", "saved and loaded while it calls")
		var after := _call_of(state())
		check(int(after.call_n) == int(before.call_n) and int(after.call_i) == int(before.call_i), "the same call, at the same note")
		loaded_at = tick()
		await ticks(1)
		check(sui.selected_id == int(g.id) and sui.locked_id == int(g.id) and ui.mode == &"befriend", "the singer is taken again (selected %d, locked %d, mode %s)" % [sui.selected_id, sui.locked_id, ui.mode])
	var i0 := int(_call_of(state()).get("call_i", 0))
	var beat0 := int(_call_of(state()).get("beat", 0))
	await super._do(g)
	await ticks(1)
	var n := _call_of(state())
	if int(n.get("call_i", 0)) > i0 or int(n.get("beat", 0)) > beat0:
		notes_at.append(tick() - loaded_at)

func _watch_guidance(_s: Dictionary) -> void:
	if loaded_at >= 0 and tick() - loaded_at > 60 and not ui.end_card.open:
		check(not notes_at.is_empty() and int(notes_at[0]) <= AT_ONCE_T, "the first key after the load is a note (ticks after it: %s)" % str(notes_at))
		_finish()

func _report() -> void:
	check(loaded_at >= 0, "the herd called")
