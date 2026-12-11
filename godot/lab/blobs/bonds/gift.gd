extends "res://lab/blobs/core/bond_base.gd"
## gift, in three visible steps (mouse only; the old rules stay behind gift.classic 1):
##   1 Fetch:   three fruit lie in the arena (glowing circles). Left click one: your blob walks to it and picks it up (it is carried).
##   2 Approach calmly: the creature keeps a comfort ring on the ground (it shrinks as it trusts you); a meter over it shows calm <-> scared. Inside the outer zone
##              (comfort x gift.zone_k) moving fast scares it and walking does not: with click-move the blob WALKS when the click (or the held cursor) is within
##              gift.walk_band_m of it and RUNS when it is farther; a right click (dash) inside the zone always scares it. Staying calm in the zone raises trust to
##              gift.calm_cap, and it needs gift.eat_trust before it will take food.
##   3 Offer and back off: with a fruit in hand, left click the ground near the creature (inside the green ring): the fruit is put down there. Then walk away past
##              the second ring (gift.back_off_m): the creature comes, eats, trust jumps by gift.offer_trust. Two gifts bond.
## The coach (bottom right) shows one line at a time with a 1-2-3 step indicator; a word over the creature says why trust dropped ("too fast", "too close").
## A click on the creature while carrying a fruit starts the attempt; it also starts by itself when you come within gift.auto_m carrying one. J works as before.
## gift.classic 1 = the earlier rules (E picks up and drops one food prop, head-on / side-on postures, waiting alone to 40).

const AUTO_M := 12.0               # classic: an attempt starts when you are this close to a wild blob
const HEAD_ON_COS := 0.82          # classic: facing within about 35 degrees of it is head-on
const SIDE_ON_COS := 0.45          # classic: between about 63 and 117 degrees is side-on
const STILL_MPS := 0.8             # classic: slower than this is "stopped"
const SPRINT_MPS := 7.5            # classic: faster than this is a sprint (run is 6, sprint 9)
const FRUIT_SPOTS := [Vector2(6, -9), Vector2(-6, -9), Vector2(0, -13)]      # where the three fruit lie (near the start of the player at (0, -7))

func title() -> String:
	return "gift: fetch a fruit, approach calmly, put it down and back off"

func classic(bc) -> bool:
	return bc.sim.tuning.get_i("gift.classic") == 1

func line() -> String:
	return "GIFT: 1 click a fruit.  2 Walk up to the creature slowly (short clicks; running or a dash scares it).  3 Click near it to put the fruit down, then step back."

func help() -> Array:
	if bc_classic_hint:
		return ["Do not run at it, face it head-on or sprint: that scares it. Stop, turn side-on (it does not like being stared at) and wait.",
				"E near the food picks it up, E again drops it. Drop it close to the blob (inside the 6 m), then back off 4 m: it eats and trusts you more.",
				"The ring on the ground is how close it lets you come: it shrinks as it trusts you.    J stop (J starts it again)"]
	return ["1 left click a fruit: you walk to it and pick it up.   2 walk to the creature slowly: short left clicks (inside the small ring you walk, farther you run); running or right click scares it.",
			"3 left click the ground near it (inside the green ring) to put the fruit down, then walk back out of the orange ring: it comes and eats. Two gifts bond.   J stop"]

var bc_classic_hint := false

func claims(bc, _att: Dictionary, k: String) -> bool:
	return classic(bc) and k == "e" and bc.food != null and (str(bc.food.state) == "carried" or bc.food_near_player())

func greets(_bc) -> bool:
	return true

func greet(bc, _w) -> String:
	if classic(bc):
		return ""
	if bc.carried < 0:
		bc.say("pick up a fruit first: click one")
		return ""
	return "start"

func greet_m(_bc) -> float:
	return 0.0

func begin(bc, att: Dictionary, _w) -> void:
	att["gifts"] = 0
	att["scares"] = 0
	att["sprint_cd"] = 0.0
	att["last_gain"] = 0.0
	att["posture"] = "-"
	att["eating"] = false
	att["fear"] = 0.0
	att["zone_t"] = 0.0
	att["told"] = false
	bc_classic_hint = classic(bc)

func auto_start(bc, w) -> bool:
	if classic(bc):
		return bc.last.is_empty() and bc.sim.gap(bc.sim.player, w) < AUTO_M
	return bc.carried >= 0 and bc.sim.time - bc.last_end_t > 6.0 and bc.sim.gap(bc.sim.player, w) < bc.sim.tuning.get_f("gift.auto_m")

func comfort(bc, att: Dictionary) -> float:
	var tn = bc.sim.tuning
	return lerpf(tn.get_f("gift.comfort_far"), tn.get_f("gift.comfort_near"), clampf(float(att.get("trust", 0.0)) / 100.0, 0.0, 1.0))

## The outer zone: inside it the speed of the player matters.
func zone_of(bc, att: Dictionary) -> float:
	return comfort(bc, att) * bc.sim.tuning.get_f("gift.zone_k")

func click_gait(bc, att: Dictionary, remaining: float) -> int:
	if classic(bc) or att.is_empty():
		return -1
	var w = bc.sim.blob_by_id(int(att.wild))
	if w == null or bc.sim.player.pos.distance_to(w.pos) >= zone_of(bc, att):
		return -1
	return 0 if remaining <= bc.sim.tuning.get_f("gift.walk_band_m") else 1

func meter(_bc, att: Dictionary, _w) -> float:
	return clampf(float(att.get("fear", 0.0)), 0.0, 1.0) if not att.is_empty() and att.has("fear") else -1.0

# ---- the fruit ---------------------------------------------------------------------------------------------------------------------

func tick(bc, dt: float) -> void:
	if classic(bc):
		return
	var sim = bc.sim
	var tn = sim.tuning
	if bc.fruits.is_empty():
		for i in tn.get_i("gift.fruit_n"):
			bc.fruits.append({"pos": FRUIT_SPOTS[i % FRUIT_SPOTS.size()], "home": FRUIT_SPOTS[i % FRUIT_SPOTS.size()], "state": "ground", "t": 0.0})
	var p = sim.player
	for i in bc.fruits.size():
		var f: Dictionary = bc.fruits[i]
		f.t = float(f.t) + dt
		if str(f.state) == "carried":
			f.pos = p.pos + p.fwd() * 0.8
		elif str(f.state) == "eaten" and float(f.t) > tn.get_f("gift.respawn_s"):
			f.state = "ground"
			f.pos = f.home
			f.t = 0.0
	if p == null or not p.alive:
		return
	if bc.carried >= 0 and str(bc.fruits[bc.carried].state) != "carried":
		bc.carried = -1
	if bc.fetch >= 0 and bc.carried < 0:
		var ft: Dictionary = bc.fruits[bc.fetch]
		if str(ft.state) != "ground":
			bc.fetch = -1
		elif p.pos.distance_to(ft.pos) <= tn.get_f("gift.pick_m"):
			ft.state = "carried"
			ft.t = 0.0
			bc.carried = bc.fetch
			bc.fetch = -1
			sim.events.append({"type": "sound", "lane": -4, "who": "you"})
			bc.say("you have a fruit: walk up to the creature slowly")

## A left click: on a fruit on the ground = go and pick it up (the pointer walks there); with a fruit in hand and an attempt running, on the ground near the
## creature = put it down there (the click is used up).
func clicks(bc, _c: Dictionary, dn) -> bool:
	if classic(bc):
		return false
	var sim = bc.sim
	var tn = sim.tuning
	var pos: Vector2 = dn.pos
	if bc.carried < 0:
		for i in bc.fruits.size():
			if str(bc.fruits[i].state) == "ground" and (bc.fruits[i].pos as Vector2).distance_to(pos) <= tn.get_f("gift.fruit_click_m"):
				bc.fetch = i
				return false                                     # the click is also the walk to it
		bc.fetch = -1
		return false
	if bc.att.is_empty() or int(bc.att.wild) < 0:
		return false
	var w = sim.blob_by_id(int(bc.att.wild))
	if w == null:
		return false
	var cd: float = pos.distance_to(w.pos)
	if cd > tn.get_f("gift.place_m") or cd < w.r + 0.5:
		return false
	if sim.player.pos.distance_to(pos) > tn.get_f("gift.reach_m"):
		bc.say("too far to put it down: walk closer slowly, then click near it")
		return false
	var f: Dictionary = bc.fruits[bc.carried]
	f.state = "dropped"
	f.pos = pos
	f.t = 0.0
	bc.carried = -1
	bc.halt_player()
	sim.events.append({"type": "sound", "lane": -4, "who": "you"})
	if float(bc.att.trust) < tn.get_f("gift.eat_trust"):
		bc.pop(w, "not yet: stay calm")
	return true

func _dropped(bc) -> Dictionary:
	for f in bc.fruits:
		if str(f.state) == "dropped":
			return f
	return {}

# ---- the attempt -------------------------------------------------------------------------------------------------------------------

func status(bc, att: Dictionary, _w) -> String:
	if classic(bc):
		if att.eating:
			return "it is eating"
		if bc.food != null and str(bc.food.state) == "carried":
			return "carrying food: E drops it"
		return "posture: %s" % str(att.posture)
	return "step %d of 3: %s" % [int(coach(bc, att, _w).step), str(att.posture)]

func update(bc, att: Dictionary, w, dt: float) -> void:
	if classic(bc):
		_update_classic(bc, att, w, dt)
		return
	var sim = bc.sim
	var tn = sim.tuning
	var p = sim.player
	var d: float = w.pos.distance_to(p.pos)
	var cf := comfort(bc, att)
	var zone: float = cf * tn.get_f("gift.zone_k")
	var speed: float = p.vel.length()
	att.sprint_cd = maxf(0.0, float(att.sprint_cd) - dt)
	att.fear = maxf(0.0, float(att.fear) - 0.5 * dt)
	var dashed: bool = bc.ctrl.has("rclick") or bc.ctrl.has("rmb_down")
	var posture := "far"
	if att.eating:
		_eat_step(bc, att, w, dt)
	else:
		_try_gift(bc, att, w)
	if d < zone:
		att.zone_t = float(att.zone_t) + dt
		posture = "calm"
		if dashed or (p.dash_t > 0.0 and speed > 7.5):
			posture = "dashing"
			if float(att.sprint_cd) <= 0.0:
				att.sprint_cd = 1.5
				bc.add_trust(att, -tn.get_f("gift.sprint_trust"))
				att.fear = 1.0
				bc.pop(w, "a dash scares it")
		elif speed > tn.get_f("gift.calm_mps") and float(att.zone_t) > tn.get_f("gift.grace_s"):
			posture = "too fast"
			bc.add_trust(att, -tn.get_f("gift.scare_s") * dt)
			att.fear = minf(float(att.fear) + 1.4 * dt, 1.0)
			bc.pop(w, "too fast")
		else:
			if speed <= tn.get_f("gift.calm_mps") and float(att.trust) < tn.get_f("gift.calm_cap"):
				bc.add_trust(att, minf(tn.get_f("gift.calm_gain") * dt, tn.get_f("gift.calm_cap") - float(att.trust)))
		if d < cf * 0.8 and not att.eating:
			posture = "too close"
			bc.add_trust(att, -tn.get_f("gift.close_s") * dt)
			att.fear = minf(float(att.fear) + 0.6 * dt, 1.0)
			bc.pop(w, "too close")
	else:
		att.zone_t = 0.0
	if float(att.fear) >= 0.8 and w.mood != "scared":
		bc.set_mood(w, "scared", 1.5)
		att.scares += 1
	elif float(att.fear) >= 0.3 and w.mood == "calm":
		bc.set_mood(w, "wary", 1.0)
	elif float(att.fear) < 0.15 and w.mood in ["wary", "scared"] and sim.time > float(w.brain_mem.get("mood_until", 0.0)):
		bc.set_mood(w, "calm", 0.5)
	att.posture = posture
	if float(att.trust) <= 0.0 and int(att.scares) >= 2:
		bc.finish("gave_up", "scared off")
		return
	if float(att.t) - float(att.last_gain) > tn.get_f("gift.idle_s"):
		bc.finish("gave_up", "nothing happened for %d s" % int(tn.get_f("gift.idle_s")))

## A fruit that was put down near the creature, the player far enough from it, the creature trusting enough and not scared: it goes and eats.
func _try_gift(bc, att: Dictionary, w) -> void:
	var f: Dictionary = _dropped(bc)
	if f.is_empty():
		return
	var tn = bc.sim.tuning
	var ok: bool = float(att.trust) >= tn.get_f("gift.eat_trust") and w.mood != "scared" and w.pos.distance_to(f.pos) <= tn.get_f("gift.place_m") + 2.0 \
			and bc.sim.player.pos.distance_to(f.pos) >= tn.get_f("gift.back_off_m")
	if ok:
		att.eating = true

func _eat_step(bc, att: Dictionary, w, dt: float) -> void:
	var f: Dictionary = _dropped(bc)
	var tn = bc.sim.tuning
	if f.is_empty() or bc.sim.player.pos.distance_to(f.pos) < tn.get_f("gift.back_off_m") - 0.5 or w.mood == "scared":
		att.eating = false
		return
	if w.pos.distance_to(f.pos) < w.r + 0.45:
		f.state = "eaten"
		f.t = 0.0
		att.eating = false
		att.gifts += 1
		bc.add_trust(att, tn.get_f("gift.offer_trust"))
		bc.set_mood(w, "calm", 4.0)
		att.fear = 0.0
		bc.pulse(w, 1.25)
		bc.sim.events.append({"type": "sound", "lane": -5, "who": "wild"})

func wild_ctrl(bc, att: Dictionary, w, _dt: float) -> Variant:
	var sim = bc.sim
	var p = sim.player
	var u: Vector2 = (p.pos - w.pos).normalized()
	if att.eating:
		var f: Dictionary = bc.food if classic(bc) else _dropped(bc)
		if not f.is_empty():
			var dv: Vector2 = f.pos - w.pos
			return {"move": dv.normalized(), "gait": 0, "face": atan2(dv.x, dv.y)}
	if w.mood == "scared":
		return {"move": -u, "gait": 2, "face": atan2(-u.x, -u.y)}
	var d: float = w.pos.distance_to(p.pos)
	if d < comfort(bc, att) * 0.9:
		return {"move": -u, "gait": 0, "face": atan2(u.x, u.y)}
	return {"face": atan2(u.x, u.y)}

# ---- the coach and what is drawn -----------------------------------------------------------------------------------------------

## What to do right now: {step: 1..3, line: the one line, sub: a second line}.
func coach(bc, att: Dictionary, w) -> Dictionary:
	var tn = bc.sim.tuning
	var running: bool = not att.is_empty()
	var f: Dictionary = _dropped(bc)
	if not f.is_empty():
		if running and att.eating:
			return {"step": 3, "line": "3  It is coming to eat. Stay out of the orange ring.", "sub": ""}
		if running and float(att.trust) < tn.get_f("gift.eat_trust"):
			return {"step": 3, "line": "3  It does not trust you yet: step back and wait calmly.", "sub": "It needs trust %d first (now %d)." % [int(tn.get_f("gift.eat_trust")), int(att.trust)]}
		return {"step": 3, "line": "3  Step back out of the orange ring (%d m from the fruit)." % int(tn.get_f("gift.back_off_m")), "sub": "Then it comes and eats."}
	if bc.carried >= 0:
		if not running:
			return {"step": 2, "line": "2  Walk up to the creature slowly. Click it, or come within %d m." % int(tn.get_f("gift.auto_m")), "sub": "Walk: short clicks. Running or a right click scares it."}
		if w != null and bc.sim.player.pos.distance_to(w.pos) <= tn.get_f("gift.place_m") + tn.get_f("gift.reach_m") * 0.5 and float(att.trust) >= tn.get_f("gift.eat_trust"):
			return {"step": 3, "line": "3  Put it down near the creature: click inside the green ring.", "sub": "Then step back."}
		return {"step": 2, "line": "2  Walk closer slowly. Short clicks walk, long ones run and scare it.", "sub": "Stay calm in the big ring: trust %d, it needs %d." % [int(att.trust), int(tn.get_f("gift.eat_trust"))]}
	return {"step": 1, "line": "1  Pick up a fruit: left click one of the glowing circles.", "sub": ""}

func ground(view, bc, att: Dictionary, w) -> void:
	if classic(bc):
		return
	var tn = bc.sim.tuning
	var p = bc.sim.player
	for i in bc.fruits.size():
		var f: Dictionary = bc.fruits[i]
		if str(f.state) == "ground":
			view._ring(f.pos, 0.55, Color(1.0, 0.6, 0.2, 0.9 if bc.carried < 0 else 0.35), 0.1)         # click it: a glowing circle
			if bc.carried < 0:
				view._ring(f.pos, 0.85, Color(1.0, 0.7, 0.3, 0.35), 0.05)
	if w == null:
		return
	var running: bool = not att.is_empty()
	if running:
		var cf := comfort(bc, att)
		view._ring(w.pos, cf, Color(1.0, 0.9, 0.4, 0.9), 0.1)                                              # the comfort ring
		view._ring(w.pos, cf * tn.get_f("gift.zone_k"), Color(1.0, 0.6, 0.2, 0.28), 0.06)                  # the outer zone: speed matters inside it
		if p.pos.distance_to(w.pos) < zone_of(bc, att):
			view._ring(p.pos, tn.get_f("gift.walk_band_m"), Color(0.5, 0.9, 1.0, 0.45), 0.06)              # the walk band: a click inside it walks, outside it runs
			var cur = bc.ctrl.get("cursor", null)
			if cur != null and (cur as Vector2).distance_to(p.pos) <= tn.get_f("gift.walk_band_m"):
				_feet(view, cur, p.pos, Color(0.5, 0.9, 1.0, 0.9))
	if bc.carried >= 0 and running:
		view._ring(w.pos, tn.get_f("gift.place_m"), Color(0.4, 1.0, 0.5, 0.55), 0.09)                       # click inside it to put the fruit down
		view._ring(w.pos, w.r + 0.5, Color(0.4, 1.0, 0.5, 0.35), 0.05)
	var f: Dictionary = _dropped(bc)
	if not f.is_empty():
		view._ring(f.pos, tn.get_f("gift.back_off_m"), Color(1.0, 0.55, 0.15, 0.85), 0.1)                   # the second ring: back out of it

## A pair of footprints at `at`, pointing away from `from`.
static func _feet(view, at: Vector2, from: Vector2, col: Color) -> void:
	var u: Vector2 = (at - from).normalized() if at.distance_to(from) > 0.01 else Vector2(0, 1)
	var side := Vector2(u.y, -u.x)
	for s in [-1.0, 1.0]:
		var c: Vector2 = at + side * 0.18 * s
		view._ribbon(PackedVector2Array([c - u * 0.18, c + u * 0.18]), col, 0.16, false)

func draw(h, bc, att: Dictionary, w) -> void:
	if classic(bc):
		_draw_classic(h, bc, att, w)
		return
	var wv = w if w != null else bc.nearest_wild()
	var cc := coach(bc, att, wv)
	var R := Rect2(h.size.x - 520.0, h.size.y - 372.0, 500.0, 150.0)
	h.draw_rect(R, Color(0.04, 0.05, 0.09, 0.84))
	for i in 3:                                                                                          # 1 - 2 - 3
		var b := Rect2(R.position.x + 14.0 + float(i) * 46.0, R.position.y + 12.0, 38.0, 34.0)
		var cur: bool = int(cc.step) == i + 1
		h.draw_rect(b, Color(1.0, 0.75, 0.25) if cur else (Color(0.25, 0.5, 0.3) if int(cc.step) > i + 1 else Color(0.16, 0.18, 0.24)))
		h._text(b.position + Vector2(13, 25), str(i + 1), Color(0.1, 0.1, 0.1) if cur else h.WHITE, 20)
	h._text(R.position + Vector2(160, 36), ["Fetch", "Approach calmly", "Offer, then back off"][int(cc.step) - 1], Color(1.0, 0.85, 0.35), 18)
	for k in 2:
		var txt: String = str(cc.line) if k == 0 else str(cc.sub)
		var lines: Array = h._wrap(txt, 14, 470.0)
		for j in lines.size():
			h._text(R.position + Vector2(14, 72.0 + float(k) * 40.0 + float(j) * 18.0), lines[j], h.WHITE if k == 0 else h.DIM, 14 if k == 0 else 13)
	if not att.is_empty():
		h._text(R.position + Vector2(14, 142), "trust %d   gifts %d of 2   %s" % [int(att.trust), int(att.gifts), str(att.posture)], h.DIM, 13)

# ---- the classic rules (gift.classic 1) -------------------------------------------------------------------------------------------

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

func _update_classic(bc, att: Dictionary, w, dt: float) -> void:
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
		_eat_step_classic(bc, att, w, dt)
	else:
		_try_gift_classic(bc, att, w)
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

func _try_gift_classic(bc, att: Dictionary, w) -> void:
	var f = bc.food
	if f == null or str(f.state) != "dropped":
		return
	var tn = bc.sim.tuning
	if w.pos.distance_to(f.pos) <= tn.get_f("gift.near_m") and bc.sim.player.pos.distance_to(f.pos) >= tn.get_f("gift.back_off_m"):
		att.eating = true

func _eat_step_classic(bc, att: Dictionary, w, dt: float) -> void:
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

func _draw_classic(h, bc, att: Dictionary, w) -> void:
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
