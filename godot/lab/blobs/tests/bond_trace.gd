extends SceneTree
const Bots := preload("res://lab/blobs/tests/bond_bots.gd")
func _initialize() -> void:
	var a := Bots.arena("gift")
	var r := Bots.gift(a.sim, "perfect", 100.0)
	print(r.outcome)
	quit()
