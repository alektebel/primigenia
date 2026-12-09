extends "res://lab/blobs/core/bond_base.gd"
## gift: approach and gift. The wild blob keeps a comfort distance that shrinks as trust grows (the ring on the ground). Walking in fast, facing it head-on or
## sprinting inside the ring zone scares it (wary, trust drops); stopping, turning side-on and waiting calms it (trust rises, but waiting alone stops at 40).
## E picks up the food prop (near it), E again drops it; drop it near the blob and back off: it eats, trust jumps. Two or three gifts bond.
## It starts by itself when you come within 12 m (J stops it; after a stop or a give-up J starts it again).

const AUTO_M := 12.0               # starting value: an attempt starts when you are this close to a wild blob
const HEAD_ON_COS := 0.82          # starting value: facing within about 35 degrees of it is head-on
const SIDE_ON_COS := 0.45          # starting value: between about 63 and 117 degrees is side-on
const STILL_MPS := 0.8             # starting value: slower than this is "stopped"
const SPRINT_MPS := 7.5            # bond.fast_mps default: faster than this is a sprint (run is 6, sprint 9)

func title() -> String:
	return "gift: approach slowly, give food"

func line() -> String:
	return "GIFT: stand still and side-on to calm it, step closer slowly; E picks up food, E drops it near it; back off and it eats. 2-3 gifts bond."

func help() -> Array:
	return ["Do not run at it, face it head-on or sprint: that scares it. Stop, turn side-on (it does not like being stared at) and wait.",
			"E near the food picks it up, E again drops it. Drop it close to the blob (inside the 6 m), then back off 4 m: it eats and trusts you more.",
			"The ring on the ground is how close it lets you come: it shrinks as it trusts you.    J stop (J starts it again)"]

func claims(bc, _att: Dictionary, k: String) -> bool:
	return k == "e" and bc.food != null and (str(bc.food.state) == "carried" or bc.food_near_player())

func begin(bc, att: Dictionary, _w) -> void:
	att["gifts"] = 0
	att["scares"] = 0
	att["sprint_cd"] = 0.0
	att["last_gain"] = 0.0
	att["posture"] = "-"
	att["eating"] = false

func auto_start(bc, w) -> bool:
	return bc.last.is_empty() and bc.sim.gap(bc.sim.player, w) < AUTO_M

func comfort(bc, att: Dictionary) -> float:
	var tn = bc.sim.tuning
	return lerpf(tn.get_f("gift.comfort_far"), tn.get_f("gift.comfort_near"), clampf(float(att.get("trust", 0.0)) / 100.0, 0.0, 1.0))

func key(bc, att: Dictionary, w, k: String, _stamp: float) -> void:
	var p = bc.sim.player
	if str(bc.food.state) == "carried":
		bc.food.state = "dropped"
		bc.food.pos = p.pos + p.fwd() * 0.7
		bc.food.t = 0.0
		bc.sim.events.append({"type": "sound", "lane": -4, "who": "you"})
	else:
		bc.food.state = "carried"
		bc.food.t = 0.0

func status(bc, att: Dictionary, w) -> String:
	if att.eating:
		return "it is eating"
	if bc.food != null and str(bc.food.state) == "carried":
		return "carrying food: E drops it"
	return "posture: %s" % str(att.posture)

func update(bc, att: Dictionary, w, dt: float) -> void:
	var sim = bc.sim
	var tn = sim.tuning
	var p = sim.player
	att.sprint_cd = maxf(0.0, float(att.sprint_cd) - dt)
	var d: float = w.pos.distance_to(p.pos)
	var cf := comfort(bc, att)
	var zone: float = cf * tn.get_f("gift.zone_k")
	var speed: float = p.vel.length()
	var to_w: Vector2 = (w.pos - p.pos).normalized() if d > 0.01 else Vector2(0, 1)
	var facing: float = p.fwd().dot(to_w)
	var approaching: bool = p.vel.dot(to_w) > 0.5
	var posture := "-"
	if att.eating:
		_eat_step(bc, att, w, dt)
	else:
		_try_gift(bc, att, w)
	if d < zone:
		if speed > SPRINT_MPS:
			posture = "SPRINTING"
			if float(att.sprint_cd) <= 0.0:
				att.sprint_cd = 1.5
				att.scares += 1
				bc.add_trust(att, -tn.get_f("gift.sprint_trust"))
				bc.set_mood(w, "scared", 1.5)
		elif approaching and speed > tn.get_f("gift.calm_mps"):
			posture = "too fast"
			bc.add_trust(att, -tn.get_f("gift.scare_s") * dt)
			bc.set_mood(w, "wary", 1.0)
		elif approaching and facing > HEAD_ON_COS and speed > STILL_MPS:
			posture = "head-on"
			bc.add_trust(att, -tn.get_f("gift.scare_s") * 0.5 * dt)
			bc.set_mood(w, "wary", 1.0)
		elif speed < STILL_MPS and absf(facing) < SIDE_ON_COS and d >= cf * 0.8:
			posture = "calm: still, side-on"
			var cap := maxf(tn.get_f("gift.wait_cap"), float(att.trust))
			if float(att.trust) < cap:
				bc.add_trust(att, minf(tn.get_f("gift.calm_s") * dt, cap - float(att.trust)))
			if w.mood != "scared":
				bc.set_mood(w, "calm", 0.5)
		elif speed < STILL_MPS:
			posture = "still, but not side-on" if facing >= SIDE_ON_COS else "still"
		else:
			posture = "walking"
		if d < cf * 0.8 and not att.eating:
			bc.add_trust(att, -1.0 * dt)
			bc.set_mood(w, "wary", 0.6)
	att.posture = posture
	if float(att.trust) <= 0.0 and int(att.scares) >= 2:
		bc.finish("gave_up", "scared off")
		return
	if float(att.t) - float(att.last_gain) > tn.get_f("gift.idle_s"):
		bc.finish("gave_up", "nothing happened for %d s" % int(tn.get_f("gift.idle_s")))

## A food that was dropped near the blob while you stand far enough away: it goes and eats it.
func _try_gift(bc, att: Dictionary, w) -> void:
	var f = bc.food
	if f == null or str(f.state) != "dropped":
		return
	var tn = bc.sim.tuning
	if w.pos.distance_to(f.pos) <= tn.get_f("gift.near_m") and bc.sim.player.pos.distance_to(f.pos) >= tn.get_f("gift.back_off_m"):
		att.eating = true

func _eat_step(bc, att: Dictionary, w, dt: float) -> void:
	var f = bc.food
	if f == null or str(f.state) != "dropped":
		att.eating = false
		return
	if w.pos.distance_to(f.pos) < w.r + 0.45:
		f.state = "eaten"
		f.t = 0.0
		att.eating = false
		att.gifts += 1
		bc.add_trust(att, bc.sim.tuning.get_f("gift.gift_trust"))
		bc.set_mood(w, "calm", 4.0)
		bc.pulse(w, 1.25)
		bc.sim.events.append({"type": "sound", "lane": -5, "who": "wild"})

func wild_ctrl(bc, att: Dictionary, w, _dt: float) -> Variant:
	var sim = bc.sim
	var p = sim.player
	var u: Vector2 = (p.pos - w.pos).normalized()
	if att.eating and bc.food != null:
		var dv: Vector2 = bc.food.pos - w.pos
		return {"move": dv.normalized(), "gait": 0, "face": atan2(dv.x, dv.y)}
	if w.mood == "scared":
		return {"move": -u, "gait": 2, "face": atan2(-u.x, -u.y)}
	var d: float = w.pos.distance_to(p.pos)
	if d < comfort(bc, att) * 0.9:
		return {"move": -u, "gait": 0, "face": atan2(u.x, u.y)}
	return {"face": atan2(u.x, u.y)}

func draw(h, bc, att: Dictionary, w) -> void:
	var R := Rect2(h.size.x - 330.0, 76.0, 314.0, 150.0)
	h.draw_rect(R, Color(0.04, 0.05, 0.09, 0.82))
	var y := R.position.y + 26.0
	if att.is_empty():
		h._text(Vector2(R.position.x + 14, y), "GIFT  (J starts)", Color(1.0, 0.85, 0.35), 18)
		h._text(Vector2(R.position.x + 14, y + 26), "walk up slowly; E picks up the food prop", h.DIM, 13)
		return
	var cf := comfort(bc, att)
	var d: float = w.pos.distance_to(bc.sim.player.pos)
	h._text(Vector2(R.position.x + 14, y), str(att.posture).to_upper(), Color(1.0, 0.85, 0.35), 18)
	h._text(Vector2(R.position.x + 14, y + 24), "its comfort distance %.1f m    you are at %.1f m" % [cf, d], h.WHITE, 13)
	var food_s := "no food"
	if bc.food != null:
		food_s = {"ground": "food on the ground: walk to it, E", "carried": "carrying food: E drops it near it, then back off", "dropped": "food dropped: back off %d m" % int(bc.sim.tuning.get_f("gift.back_off_m")), "eaten": "eaten"}[str(bc.food.state)]
	h._text(Vector2(R.position.x + 14, y + 46), food_s, h.GOOD, 13)
	h.bar(Rect2(R.position.x + 14, y + 66, R.size.x - 28, 14), float(att.trust) / 100.0, Color(0.5, 0.85, 0.5), bc.sim.tuning.get_f("gift.wait_cap") / 100.0)
	h._text(Vector2(R.position.x + 14, y + 100), "trust %d   (waiting alone stops at the mark)   gifts %d" % [int(att.trust), int(att.gifts)], h.WHITE, 13)
