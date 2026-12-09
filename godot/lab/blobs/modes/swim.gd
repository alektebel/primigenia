extends "res://lab/blobs/modes/ground.gd"
## Movement mode "swim": the pond (west side). In the water you swim (swim.speed_k of the gait speed, slower than on land), no dash move starts (the style's
## Space dash neither), no_water moves are refused. X dives for swim.dive_s seconds: under water you are unseen by foes and only a stomp hits you;
## X again, or the time, brings you up. The attack from the water is `lunge_from_water`: from within swim.edge_m of the shore, a dash onto the land.
## On land the mode is the ground's. Numbers: data/tunables/swim.json (starting values).

func title() -> String:
	return "swim (pond: X dives, lunge from the water's edge)"

func kit_id() -> String:
	return "swimmer"

func foe_brain() -> String:
	return "brawler"

func dash_ok(_sim, b) -> bool:
	return not Arena.in_water(b.pos)

## The keys this mode's panel line names in some state: they are the mode's, not the fight style's (Space dash, Q / E dodge), in every state of the mode.
func keys() -> Array:
	return ["X"]

func line(sim, b) -> String:
	if b.under:
		return "SWIM  UNDER WATER %.1f s: unseen, only a stomp hits you. X comes up. 1 lunge_from_water (from near the shore)" % float(b.ms.get("dive_t", 0.0))
	if Arena.in_water(b.pos):
		return "SWIM  in the pond: slower, no dash moves. X dives %.0f s (unseen). 1 lunge_from_water when within %.0f m of the shore" % [sim.tuning.get_f("swim.dive_s"), sim.tuning.get_f("swim.edge_m")]
	return "SWIM  walk into the pond (west, the blue disc). In the water: X dives, 1 lunges from the edge onto the shore"

func status(_sim, b) -> String:
	if b.under:
		return "UNDER WATER %.1f s" % float(b.ms.get("dive_t", 0.0))
	return "swimming" if Arena.in_water(b.pos) else ""

func enter(_sim, b) -> void:
	b.under = false
	b.ms["dive_cd"] = 0.0
	var c := Vector2(float(Arena.POND[0]), float(Arena.POND[1]))
	if b.team == "foe":
		var slot := int(b.ms.get("slot", 0))
		b.pos = c + Vector2(-1.5 + 1.2 * float(slot), -1.2)
		b.yaw = PI * 0.5
	else:
		b.pos = c + Vector2(2.6, 0.0)
		b.yaw = PI * 0.5
	b.vel = Vector2.ZERO

func exit(_sim, b) -> void:
	b.under = false

func can_start(sim, b, m: Dictionary) -> String:
	var lab: Dictionary = m.get("lab", {})
	if b.under and not lab.get("surface", false):
		return "under water: X comes up"
	if Arena.in_water(b.pos) and "dash" in m.flags and str(lab.get("state", "")) != "water":
		return "no dash moves in the water"
	return super.can_start(sim, b, m)

func move(sim, b, it: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var c: Dictionary = it.get("ctrl", {})
	var water: bool = Arena.in_water(b.pos)
	b.ms["dive_cd"] = maxf(0.0, float(b.ms.get("dive_cd", 0.0)) - dt)
	if b.under:
		b.ms["dive_t"] = float(b.ms.get("dive_t", 0.0)) - dt
		if float(b.ms.dive_t) <= 0.0 or not water or not b.controllable() or (bool(c.get("act", false)) and b.move == ""):
			b.under = false
			b.ms["dive_cd"] = t.get_f("swim.dive_cd_s")
	elif water and bool(c.get("act", false)) and b.controllable() and b.move == "" and float(b.ms.dive_cd) <= 0.0:
		b.under = true
		b.ms["dive_t"] = t.get_f("swim.dive_s")
	var k := 1.0
	if water:
		k = t.get_f("swim.speed_k") / 0.6                 # the walker's water factor 0.6 is applied inside walk(); a swimmer replaces it
		if b.under:
			k *= t.get_f("swim.dive_k")
	walk(sim, b, it, dt, k)
