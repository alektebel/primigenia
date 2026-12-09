extends RefCounted
## Foe brain "wild": a grey-green blob that wanders near where it is, looks at you when you come close, and has a mood (shown as a ring colour and a word):
##   calm (wanders, turns to look at you inside bond.notice_m), wary (faces you, backs off if you are within 5 m), scared (sprints away from you),
##   angry (not this brain: it hands over to the brawler brain). It does not fight; hit it and it turns hostile (the controller does that).
## During a bonding attempt the bonding style may take over its controls (sim.bonding.wild_ctrl). A fast player near it makes it wary.
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""

func title() -> String:
	return "wild: wanders, notices you, moods (a bond target)"

func ctrl(sim, b, dt: float) -> Dictionary:
	var mem: Dictionary = b.brain_mem
	if not mem.has("home"):
		mem["home"] = b.pos
		mem["goal"] = b.pos
		mem["wait"] = 0.0
		b.wild = true
		b.passive = true
		b.mood = "calm"
	var o = sim.bonding.wild_ctrl(b, dt)
	if o != null:
		return o
	var p = sim.player
	if p == null or not p.alive:
		return {}
	var tun = sim.tuning
	var d: float = b.pos.distance_to(p.pos)
	var u: Vector2 = U.to(b, p)
	if b.mood != "calm" and sim.time > float(mem.get("mood_until", 0.0)):
		b.mood = "calm"
	if d < 6.0 and p.vel.length() > tun.get_f("bond.fast_mps") and b.mood == "calm":
		sim.bonding.set_mood(b, "wary", 3.0)
	if sim.time < float(mem.get("leave_until", 0.0)):
		return {"move": U.steer_around_rocks(b.pos, -u), "gait": 1 if b.mood == "scared" else 0, "face": atan2(-u.x, -u.y)}
	match b.mood:
		"scared":
			if d > 18.0:
				sim.bonding.set_mood(b, "wary", 2.0)
				return {}
			return {"move": U.steer_around_rocks(b.pos, -u), "gait": 2, "face": atan2(-u.x, -u.y)}
		"wary":
			var out := {"face": atan2(u.x, u.y)}
			if d < 5.0:
				out["move"] = U.steer_around_rocks(b.pos, -u)
				out["gait"] = 0
			return out
	if d < tun.get_f("bond.notice_m"):
		return {"face": atan2(u.x, u.y)}
	if float(mem.wait) > 0.0:
		mem["wait"] = float(mem.wait) - dt
		return {}
	var goal: Vector2 = mem.goal
	mem["walk_t"] = float(mem.get("walk_t", 0.0)) + dt
	if b.pos.distance_to(goal) < 0.4 or float(mem.walk_t) > 8.0:          # arrived, or stuck behind a rock for 8 s: another goal
		mem["walk_t"] = 0.0
		var home: Vector2 = mem.home
		mem["goal"] = home + Vector2(sim.rng.randf_range(-4, 4), sim.rng.randf_range(-4, 4))
		mem["wait"] = sim.rng.randf_range(1.0, 3.0)
		return {}
	return {"move": U.steer_around_rocks(b.pos, (goal - b.pos).normalized()), "gait": 0}
