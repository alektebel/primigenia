extends SceneTree
## Prints the bond bots' results (time to bond per style, idle and wrong bots). godot --headless --path godot --script res://lab/blobs/tests/bond_probe.gd -- [style ...]
const Bots := preload("res://lab/blobs/tests/bond_bots.gd")

func _initialize() -> void:
	var only: Array = OS.get_cmdline_user_args()
	for style in ["song", "mirror", "gift", "playfight"]:
		if not only.is_empty() and style not in only:
			continue
		for mode in ["perfect", "idle", "wrong"]:
			var a := Bots.arena(style)
			var r: Dictionary
			match style:
				"song": r = Bots.song(a.sim, mode if mode != "wrong" else "wrong_lane")
				"mirror": r = Bots.mirror(a.sim, mode)
				"gift": r = Bots.gift(a.sim, mode if mode != "wrong" else "sprint")
				"playfight":
					if mode == "wrong":
						a.sim.set_kit(a.sim.player, "charger")
					r = Bots.playfight(a.sim, mode if mode != "wrong" else "hard")
			print("%-9s %-8s bonded=%s seconds=%s ticks=%d outcome=%s" % [style, mode, r.bonded, r.seconds, r.ticks, r.outcome])
	quit()
