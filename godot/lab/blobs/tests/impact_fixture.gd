extends SceneTree
## Writes tests/fixture/impact_off_cards.json: the fight card of pointer bots with every impact effect OFF, for fixed seeds. The impact test replays the
## same fights and requires the same cards (impact off reproduces the fight as it was before the impact module).
##   godot --headless --audio-driver Dummy --path godot --script res://lab/blobs/tests/impact_fixture.gd
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const KEYS := ["won", "seconds", "hits_given", "hits_taken", "dmg_given", "dmg_taken", "foe_attacks", "avoidable", "avoided", "distance"]

static func card_of(kind: String, seed_value: int) -> Dictionary:
	var c: Dictionary = Bots.run("pointer", kind, seed_value, 130.0)
	var out := {}
	for k in KEYS:
		out[k] = c[k]
	return out

func _initialize() -> void:
	var res := {}
	for kind in ["mash", "careful"]:
		for s in [1000, 1001, 1002]:
			res["%s_%d" % [kind, s]] = card_of(kind, s)
	var f := FileAccess.open("res://lab/blobs/tests/fixture/impact_off_cards.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "\t"))
	f.close()
	print(JSON.stringify(res))
	quit()
