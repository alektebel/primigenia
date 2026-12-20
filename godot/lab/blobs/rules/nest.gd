extends "res://lab/blobs/core/rule_base.gd"
## nest (scenario nest): a circle with eggs. A raider that reaches an egg carries it off (towards the way it came in); a hit on a carrier makes it drop the egg (the raider cannot grab again
## for `nest.regrab_s`); a dropped egg goes back into the nest when you or a friend stand on it, or by itself after `nest.return_s`. A carrier that reaches the edge is gone with the egg.
## Lose: no egg left. Win: every raider (the waves rule sends them) dead or gone, with at least one egg left.

var eggs: Array = []             # {state: nest | carried | dropped | lost, pos, home, carrier, t}
var drops := 0
var fled := 0
var returned := 0
var lost_eggs := 0

func title() -> String:
	return "nest: keep your eggs from the raiders"

func reset(sim) -> void:
	eggs = []
	drops = 0
	fled = 0
	returned = 0
	lost_eggs = 0
	var n: Dictionary = sim.scenario.get("nest", {})
	var c := centre(sim)
	var count := int(n.get("eggs", 3))
	for i in count:
		var a := TAU * float(i) / float(maxi(count, 1))
		var home: Vector2 = c + Vector2(sin(a), cos(a)) * float(n.get("r", 3.5)) * 0.4
		eggs.append({"state": "nest", "pos": home, "home": home, "carrier": -1, "t": 0.0})

func centre(sim) -> Vector2:
	var n: Dictionary = sim.scenario.get("nest", {})
	var p: Array = n.get("pos", [0, -6])
	return Vector2(float(p[0]), float(p[1]))

func radius(sim) -> float:
	return float(sim.scenario.get("nest", {}).get("r", 3.5))

func counters() -> Dictionary:
	return {"eggs_left": eggs_left(), "eggs_lost": lost_eggs, "egg_drops": drops, "raiders_fled": fled}

func eggs_left() -> int:
	var n := 0
	for e in eggs:
		if str(e.state) != "lost":
			n += 1
	return n

func carrying(b) -> bool:
	for e in eggs:
		if str(e.state) == "carried" and int(e.carrier) == b.id:
			return true
	return false

## The nearest egg a raider may take (in the nest or dropped), null when none.
func free_egg_for(b):
	var best = null
	var bd := 1e9
	for e in eggs:
		if str(e.state) in ["nest", "dropped"]:
			var d: float = (e.pos as Vector2).distance_to(b.pos)
			if d < bd:
				bd = d
				best = e
	return best

## Where a carrier runs to: the arena edge on the line from the nest through the place the raider came from.
func exit_point(b) -> Vector2:
	var home: Vector2 = b.brain_mem.get("home", b.pos)
	var c := Vector2.ZERO
	var d: Vector2 = (home - c).normalized() if home.length() > 0.5 else Vector2(0, 1)
	var hx := Arena.HALF - 0.4
	var hz := Arena.layout_half_z - 0.4
	var t := 1e9
	if absf(d.x) > 0.001:
		t = minf(t, ((hx if d.x > 0.0 else -hx) - b.pos.x) / d.x)
	if absf(d.y) > 0.001:
		t = minf(t, ((hz if d.y > 0.0 else -hz) - b.pos.y) / d.y)
	return b.pos + d * maxf(t, 0.0)

func _at_edge(p: Vector2) -> bool:
	return absf(p.x) >= Arena.HALF - 1.0 or absf(p.y) >= Arena.layout_half_z - 1.0

func hud_lines(sim) -> Array:
	var carriers := 0
	for e in eggs:
		if str(e.state) == "carried":
			carriers += 1
	return ["NEST: %d of %d eggs left%s. Hit a raider that carries an egg: it drops it; stand on a dropped egg to put it back." % [eggs_left(), eggs.size(), ("  (%d being carried off)" % carriers) if carriers > 0 else ""]]

func step(sim, dt: float) -> void:
	var regrab: float = sim.tuning.get_f("nest.regrab_s")
	for e in eggs:
		match str(e.state):
			"carried":
				var c = sim.blob_by_id(int(e.carrier))
				if c == null or not c.alive:
					_drop(sim, e, e.pos)
				else:
					e.pos = c.pos
					if _at_edge(c.pos):                           # gone with the egg
						e.state = "lost"
						lost_eggs += 1
						fled += 1
						c.alive = false
						c.rs["gone"] = true
						c.died_at = sim.time
						sim.events.append({"type": "gone", "id": c.id, "pos": c.pos, "t": sim.time})
			"dropped":
				e.t = float(e.t) + dt
				var saved := false
				for o in sim.blobs:
					if o.alive and o.team != "foe" and o.pos.distance_to(e.pos) < o.r + 0.7:
						saved = true
				if saved or float(e.t) >= sim.tuning.get_f("nest.return_s"):
					e.state = "nest"
					e.pos = e.home
					returned += 1
					sim.events.append({"type": "egg_back", "pos": e.home, "t": sim.time})
		if str(e.state) in ["nest", "dropped"]:
			for r in sim.blobs:
				if r.team == "foe" and r.alive and r.brain_id == "raider" and not carrying(r) and sim.time >= float(r.rs.get("no_pick_until", 0.0)) and r.stagger <= 0.0 and r.stun <= 0.0 \
						and r.pos.distance_to(e.pos) < r.r + 0.7:
					e.state = "carried"
					e.carrier = r.id
					sim.events.append({"type": "egg_taken", "id": r.id, "pos": r.pos, "t": sim.time})
					break

func _drop(sim, e: Dictionary, at: Vector2) -> void:
	e.state = "dropped"
	e.pos = at
	e.carrier = -1
	e.t = 0.0
	drops += 1
	sim.events.append({"type": "egg_drop", "pos": at, "t": sim.time})

func on_hit(sim, _att, d, dmg: float, _m: Dictionary) -> void:
	if dmg <= 0.0 or d.team != "foe":
		return
	for e in eggs:
		if str(e.state) == "carried" and int(e.carrier) == d.id:
			_drop(sim, e, d.pos)
			d.rs["no_pick_until"] = sim.time + sim.tuning.get_f("nest.regrab_s")

func verdict(sim) -> String:
	return "lost" if eggs_left() == 0 else ""

func bot_pick(sim, p, foes: Array, kind: String):
	if kind == "mash":
		return null
	var best = null
	var bd := 1e9
	for e in foes:
		var d: float = e.pos.distance_to(centre(sim))                       # the raider nearest the eggs ...
		if carrying(e) and e.pos.distance_to(p.pos) < 9.0:
			d -= 100.0                                                       # ... unless a carrier is near enough to catch
		if d < bd:
			bd = d
			best = e
	return best

func bot_urgent(_sim, foe) -> bool:
	return carrying(foe) and foe.pos.distance_to(_sim.player.pos) < 9.0

func draw(view, sim) -> void:
	var c := centre(sim)
	view._ring(c, radius(sim), Color(0.85, 0.7, 0.35, 0.8), 0.14)
	for e in eggs:
		var col := Color(1.0, 0.95, 0.75, 0.95)
		match str(e.state):
			"carried":
				col = Color(1.0, 0.3, 0.2, 0.95)
			"dropped":
				col = Color(1.0, 0.85, 0.2, 0.6 + 0.4 * sin(sim.time * 10.0))
			"lost":
				continue
		view._ring(e.pos, 0.35, col, 0.2)
		if str(e.state) == "carried":
			var cb = sim.blob_by_id(int(e.carrier))
			if cb != null:
				view._ring(cb.pos, cb.r + 0.6, Color(1.0, 0.3, 0.2, 0.9), 0.14)
				view._ribbon(PackedVector2Array([cb.pos, exit_point(cb)]), Color(1.0, 0.3, 0.2, 0.35), 0.1, false)

func tag(_sim, b) -> String:
	return "  CARRIES EGG" if b.team == "foe" and carrying(b) else ""
