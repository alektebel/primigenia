extends RefCounted
## Foe brain "titan" (scenarios titan, titan_pack, titan_flee): the attacks, the walking and the weak points live in rules/titan.gd (the titan is not made of the move table);
## this brain only asks the rule what the titan does this tick.
var id := ""

func title() -> String:
	return "titan: walks slowly towards you, stomps, sweeps, bites down, charges (rules/titan.gd)"

func ctrl(sim, b, _dt: float) -> Dictionary:
	var r = sim.rule("titan")
	return r.brain_ctrl(sim, b) if r != null else {}
