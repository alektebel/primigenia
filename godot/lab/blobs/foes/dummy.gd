extends RefCounted
## Foe brain "dummy": stands still and does nothing. A foe brain is one file with ctrl(sim, blob, dt) -> the same control dictionary the keys produce
## ({move, gait, face, fire, dodge, dash, hold, hold_press, pick, pick_pos}); the fight style turns it into an intent, so a foe obeys the same style rules.
var id := ""

func title() -> String:
	return "dummy: stands"

func ctrl(_sim, _b, _dt: float) -> Dictionary:
	return {}
