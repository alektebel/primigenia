extends RefCounted
## A player stand-in for the tests and the bot table: a foe brain (brawler, skirmisher...) drives the player's blob through the same style rules.
## `play(sim, seconds)` steps the sim at 60 Hz and gives the brain's controls to the player each tick.

static func play(sim, brain, seconds: float, stop_on_end := true) -> void:
	var n := int(seconds * 60.0)
	for i in n:
		sim.player_ctrl = brain.ctrl(sim, sim.player, 1.0 / 60.0) if sim.player.alive else {}
		sim.step(1.0 / 60.0)
		if stop_on_end and sim.fight.state != "on":
			break
