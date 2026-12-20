extends "res://lab/blobs/core/rule_base.gd"
## titan_angry (scenario titan_angry; docs/briefs/blob-lab-angry-titan.md, LAB-3): the titan is angry from the first second and cannot be greeted. Befriending it takes three stages:
##   1 tire its anger   anger starts at titan_angry.start (100). A strike that misses (nobody hurt) costs it titan_angry.miss_dmg; staying out of its reach (titan_angry.reach_m from its edge)
##                      without hitting it for titan_angry.hold_s costs titan_angry.calm_dps per second. A hit by you or a friend gives it titan_angry.hit_up. A hit while it eats: full anger.
##   2 feed it          below titan_angry.fruit_below it notices fruit: put one down near it (the gift verbs: click a fruit to pick it up, click beside the titan to put it down), back off
##                      titan_angry.back_off_m: it walks over and eats (titan_angry.eat_s, no attacks), anger -titan_angry.fruit_dmg. Above that anger the fruit is trampled.
##   3 greet it         at anger 0 it is wary (yellow ring, passive, no attacks): a left click on it starts copy with long sequences (copy.len_start .. copy.max_len, window copy.window_s,
##                      copy.miss_limit 1). One failed sequence: angry again at titan_angry.fail_anger. All sequences done: it is a friend.
## Second pass (owner, 2026-12-12, "very hard to befriend"): dodging and waiting cannot take anger under fruit_below (only fruit can); a greeting click while it is angry is a provocation (anger full,
## it charges at once); a fruit put down above half anger is trampled and costs trample_up; below half (and while wary, outside a greeting) anger creeps back creep_dps per second while you
## are inside its reach and it is not eating; a failed sequence sets it to fail_anger (60).
## Friends (the variant) hold back (friend_hold): they only fight in the titan_angry.hold_s seconds after YOU last hit it, so they do not undo the calming.
## The bonding style is gift in stages 1-2 (fruit, picking up) and copy in stage 3; this rule switches it. The titan blob is `wild` and `passive` only while it is wary (so the bond layer
## sees it as a creature to greet and the pointer cannot attack it); its strikes live in rules/titan.gd (this rule listens to strike_end).

var anger := 100.0
var mode := "angry"                  # angry | wary | bonded
var last_hit_t := -99.0              # the player's last hit on it (sim time)
var last_any_hit_t := -99.0          # the player's or a friend's
var eat := {}                        # {phase: "walk" | "eat", fruit: index, t}
var fruit_used := 0
var resets := 0
var dodged := 0                      # strikes that hurt nobody
var landed := 0
var trampled := 0
var killed := false
var flash := ""
var flash_t := 0.0
var edge_t := 0.0
var fled := false
var wary_since := -1.0
var last_provoke_t := -99.0
var provoked := 0

func title() -> String:
	return "titan_angry: tire it, feed it, then greet it"

func reset(sim) -> void:
	anger = f(sim, "start")
	mode = "angry"
	last_hit_t = -99.0
	last_any_hit_t = -99.0
	eat = {}
	fruit_used = 0
	resets = 0
	dodged = 0
	landed = 0
	trampled = 0
	killed = false
	flash = ""
	flash_t = 0.0
	edge_t = 0.0
	fled = false
	wary_since = -1.0
	last_provoke_t = -99.0
	provoked = 0
	var t = tb(sim)
	if t != null:
		_mood(sim, t)

func f(sim, k: String) -> float:
	return sim.tuning.get_f("titan_angry." + k)

func trule(sim):
	return sim.rule("titan")

func tb(sim):
	var r = trule(sim)
	return r.tbody(sim) if r != null else null

func counters() -> Dictionary:
	return {"anger": int(round(anger)), "angry_mode": mode, "fruit_used": fruit_used, "anger_resets": resets, "strikes_dodged": dodged, "strikes_landed": landed, "fruit_trampled": trampled, "provoked": provoked,
			"bonded": 1 if mode == "bonded" else 0, "killed": 1 if killed else 0, "fled": 1 if fled else 0}

func say(text: String) -> void:
	flash = text
	flash_t = 5.0

func half(sim) -> float:
	return f(sim, "fruit_below")

# ---- the mood of the titan: angry (a normal foe) or wary (a creature to greet) -----------------------------------------------------------------

func _mood(sim, t) -> void:
	var wary: bool = mode == "wary"
	t.wild = wary
	t.passive = wary
	t.yielding = false
	t.mood = "wary" if wary else ("calm" if mode == "bonded" else "angry")
	var r = trule(sim)
	if r != null:
		r.st["hold"] = mode != "angry" or not eat.is_empty()

func _set_angry(sim, value: float, why := "", floor_v := -1.0) -> void:
	var t = tb(sim)
	if floor_v >= 0.0:
		value = maxf(value, minf(anger, floor_v))                  # dodging and waiting only bring it down to floor_v (never below where it already is)
	anger = clampf(value, 0.0, f(sim, "start"))
	if mode == "wary" and anger > 0.0 and t != null:
		mode = "angry"
		wary_since = -1.0
		_mood(sim, t)
		if why != "":
			say(why)
	elif mode == "angry" and anger <= 0.0 and t != null:
		_go_wary(sim, t)

func _go_wary(sim, t) -> void:
	mode = "wary"
	anger = 0.0
	wary_since = sim.time
	eat = {}
	var r = trule(sim)
	if r != null:
		r.st["atk"] = ""
		r.st["wave"] = null
	_mood(sim, t)
	say("It is wary now: click it to greet it, then copy its moves exactly")

## A strike of the titan is over: it missed when nobody was hurt (the player or a friend left its shape in time).
func strike_end(sim, hit: bool) -> void:
	if mode != "angry":
		return
	if hit:
		landed += 1
		return
	dodged += 1
	_set_angry(sim, anger - f(sim, "miss_dmg"), "", half(sim))

func on_hit(sim, att, d, _dmg: float, _m: Dictionary) -> void:
	var r = trule(sim)
	if r == null or att.team == "foe" or not r.is_part(d) or mode == "bonded":
		return
	last_any_hit_t = sim.time
	if att == sim.player:
		last_hit_t = sim.time
	if not eat.is_empty():
		eat = {}
		_set_angry(sim, f(sim, "start"), "You hit it while it ate: it is furious")
		_mood(sim, tb(sim))
		return
	if mode == "wary" and not sim.bonding.att.is_empty():
		sim.bonding.finish("stopped", "you hit it")
	_set_angry(sim, anger + f(sim, "hit_up"), "You hit it: it is angry again" if mode == "wary" else "")

# ---- the fruit ----------------------------------------------------------------------------------------------------------------------------

func _dropped(sim) -> int:
	for i in sim.bonding.fruits.size():
		if str(sim.bonding.fruits[i].state) == "dropped":
			return i
	return -1

## A click beside the titan with a fruit in hand puts it down (the gift verb), a click on its body while it is angry is refused.
func click(sim, _c: Dictionary, dn) -> bool:
	var t = tb(sim)
	var bc = sim.bonding
	if t == null or sim.player == null or not sim.player.alive or mode == "bonded":
		return false
	var pos: Vector2 = dn.pos
	var d: float = pos.distance_to(t.pos)
	if mode == "angry" and bc.carried >= 0 and d <= t.r + f(sim, "drop_m") and d >= t.r + 0.2:
		if sim.player.pos.distance_to(pos) > sim.tuning.get_f("gift.reach_m"):
			bc.say("too far to put it down: get closer, then click beside it")
			return false
		var fr: Dictionary = bc.fruits[bc.carried]
		fr.state = "dropped"
		fr.pos = pos
		fr.t = 0.0
		bc.carried = -1
		bc.halt_player()
		sim.events.append({"type": "sound", "lane": -4, "who": "you"})
		return true
	if mode == "angry" and d <= t.r + 0.8 and bc.carried < 0:
		provoke(sim)
	return false

## A greeting click (or J) while it is angry reads as a provocation: anger full, and it charges at once.
func provoke(sim) -> void:
	var t = tb(sim)
	var r = trule(sim)
	if t == null or r == null or mode != "angry" or sim.time - last_provoke_t < 2.0:
		return
	last_provoke_t = sim.time
	provoked += 1
	eat = {}
	anger = f(sim, "start")
	r.st["pause_until"] = sim.time
	r.st["recover_until"] = sim.time
	r.st["force"] = "charge"
	_mood(sim, t)
	sim.bonding.pop(t, "It is still angry")
	say("It is still angry: it took your greeting as a challenge")

func bond_refuse(sim, w) -> String:
	var t = tb(sim)
	if t != null and w == t and mode == "angry":
		provoke(sim)
		return "It is still angry"
	return ""

func bond_end(sim, w, kind: String, why: String, out: Dictionary) -> bool:
	var t = tb(sim)
	if t == null or w != t:
		return false
	out["bond"] = "titan_angry"
	out["fruit_used"] = fruit_used
	out["anger_resets"] = resets
	if kind == "bonded":
		mode = "bonded"
		eat = {}
		_mood(sim, t)
		return false
	if kind == "stopped":
		return true
	resets += 1
	out["anger_resets"] = resets
	mode = "wary"
	_set_angry(sim, f(sim, "fail_anger"), "")
	mode = "angry"
	_mood(sim, t)
	say("That sequence failed (%s): it is angry again. Tire it out, then feed it." % why)
	return true

# ---- the step -----------------------------------------------------------------------------------------------------------------------------

func step(sim, dt: float) -> void:
	var t = tb(sim)
	var r = trule(sim)
	var bc = sim.bonding
	if t == null or r == null:
		return
	flash_t = maxf(0.0, flash_t - dt)
	if mode == "bonded" or t.team == "friend":
		mode = "bonded"
		for pid in [r.parts.head] + r.parts.legs:                    # a friend has no weak points
			var p = sim.blob_by_id(int(pid))
			if p != null and p.alive:
				p.alive = false
				p.hp = 0.0
				p.under = false
		return
	if not t.alive:
		killed = true
		return
	var p0 = sim.player
	# the arena edge: pressed against the wall for flee_s seconds is running away
	if p0 != null and p0.alive:
		var edge: bool = absf(p0.pos.x) >= Arena.HALF - 0.9 or absf(p0.pos.y) >= Arena.layout_half_z - 0.9
		edge_t = edge_t + dt if edge else 0.0
		if edge_t >= f(sim, "flee_s"):
			fled = true
	# the bond style: gift (fruit) while it is angry, copy when it is wary
	var want := "copy" if mode == "wary" else "gift"
	if bc.style_id != want and bc.att.is_empty():
		bc.set_style(want)
	if mode == "angry":
		if p0 != null and p0.alive and sim.time - last_hit_t >= f(sim, "hold_s") and eat.is_empty():
			var gap: float = p0.pos.distance_to(t.pos) - t.r
			if gap > f(sim, "reach_m"):
				_set_angry(sim, anger - f(sim, "calm_dps") * dt, "", half(sim))
		_fruit_step(sim, t, dt)
		if anger <= half(sim) and eat.is_empty() and p0 != null and p0.alive and p0.pos.distance_to(t.pos) - t.r <= f(sim, "reach_m"):
			anger = minf(anger + f(sim, "creep_dps") * dt, half(sim))        # it calms down only while you keep feeding it: standing in reach lets it simmer again
	elif mode == "wary" and sim.time - wary_since > f(sim, "wary_grace_s") and bc.att.is_empty() and bc.greet < 0 and p0 != null and p0.alive and p0.pos.distance_to(t.pos) - t.r <= f(sim, "reach_m"):
		_set_angry(sim, anger + f(sim, "creep_dps") * dt, "You waited too long in its reach: it is angry again")
	_mood(sim, t)

func _fruit_step(sim, t, dt: float) -> void:
	var bc = sim.bonding
	var i := _dropped(sim)
	if eat.is_empty():
		if i < 0 or mode != "angry":
			return
		var fr: Dictionary = bc.fruits[i]
		if anger > half(sim):
			fr.state = "eaten"
			fr.t = 0.0
			trampled += 1
			_set_angry(sim, anger + f(sim, "trample_up"))
			say("It trampled the fruit and got angrier: it is too angry to eat (anger must be %d or less, now %d)" % [int(half(sim)), int(anger)])
			bc.pop(t, "trampled it")
			return
		if sim.player.pos.distance_to(fr.pos) >= sim.tuning.get_f("gift.back_off_m"):
			eat = {"phase": "walk", "fruit": i, "t": 0.0}
		return
	var fr2: Dictionary = bc.fruits[int(eat.fruit)]
	if str(fr2.state) != "dropped" and str(eat.phase) == "walk":
		eat = {}
		return
	eat.t = float(eat.t) + dt
	if str(eat.phase) == "walk":
		if t.pos.distance_to(fr2.pos) <= t.r + 0.3 or float(eat.t) > 12.0:
			eat.phase = "eat"
			eat.t = 0.0
			fr2.state = "eaten"
			fr2.t = 0.0
			sim.events.append({"type": "sound", "lane": -5, "who": "wild"})
	elif float(eat.t) >= f(sim, "eat_s"):
		fruit_used += 1
		eat = {}
		sim.events.append({"type": "sound", "lane": -5, "who": "wild"})
		_set_angry(sim, anger - f(sim, "fruit_dmg"), "")
		if mode == "angry":
			say("It ate: anger %d. %s" % [int(anger), "Another fruit." if anger > 0.0 else ""])

## The titan's own controls while it walks to a fruit, eats, or watches (titan.gd asks this before it walks to its target).
func brain_override(sim, t, tg) -> Variant:
	if mode == "wary" or mode == "bonded":
		var u: Vector2 = (tg.pos - t.pos).normalized() if tg.pos.distance_to(t.pos) > 0.01 else t.fwd()
		var o := {"face": atan2(u.x, u.y), "gait": 0}
		var a = sim.bonding.wild_ctrl(t, sim.dt)                       # during copy the style may take over (it faces you; a spin lets it turn)
		return a if a != null else o
	if eat.is_empty():
		return null
	var fr: Dictionary = sim.bonding.fruits[int(eat.fruit)]
	if str(eat.phase) == "eat":
		return {"gait": 0}
	var dv: Vector2 = (fr.pos as Vector2) - t.pos
	return {"face": atan2(dv.x, dv.y), "gait": 1, "move": dv.normalized() * minf(f(sim, "walk_mps_k") * sim.tuning.get_f("titan.walk_mps") / 6.0, 1.0)}

func friend_hold(sim, b) -> bool:
	if mode == "bonded":
		return true
	return sim.time - last_hit_t >= f(sim, "hold_s")

func verdict(sim) -> String:
	if mode == "bonded":
		return "won"
	var p = sim.player
	if fled and p != null and p.alive:
		return "lost"
	return ""

# ---- the screen --------------------------------------------------------------------------------------------------------------------------

func coach(sim) -> Dictionary:
	var bc = sim.bonding
	var c := {"step": 1, "steps": 3}
	if flash != "" and flash_t > 0.0:
		c["flash"] = flash
	match mode:
		"bonded":
			return {"step": 3, "steps": 3, "title": "Friends", "line": "It is your friend now.", "sub": ""}
		"wary":
			c["step"] = 3
			c["title"] = "Greet it"
			if bc.att.is_empty():
				c["line"] = "3  It is wary. Left click it to greet it, then copy its moves exactly."
				c["sub"] = "Sequences of %d, %d, %d moves, %.1f s for each. One mistake and it is angry again (anger %d)." % [sim.tuning.get_i("copy.len_start"), sim.tuning.get_i("copy.len_start") + 1, sim.tuning.get_i("copy.max_len"), sim.tuning.get_f("copy.window_s"), int(f(sim, "fail_anger"))]
			else:
				c["line"] = "3  Copy what it does, in order. One mistake and it is angry again."
				c["sub"] = "Watch the whole sequence, then repeat it with the mouse (see HOW TO ANSWER)."
		_:
			if anger > half(sim):
				c["title"] = "Tire it out"
				c["line"] = "1  It is furious. Do not hit it: dodge its strikes. Each one that misses tires it."
				c["sub"] = "Anger %d. Staying out of its reach tires it slowly. Dodging only takes it to %d: after that it needs fruit." % [int(anger), int(half(sim))]
			else:
				c["step"] = 2
				c["title"] = "Feed it"
				if not eat.is_empty():
					c["line"] = "2  It is eating. Do not hit it."
					c["sub"] = "Anger %d. At 0 it turns wary." % int(anger)
				elif _dropped(sim) >= 0:
					c["line"] = "2  Back off %d m from the fruit: it will come and eat." % int(sim.tuning.get_f("gift.back_off_m"))
					c["sub"] = "Anger %d." % int(anger)
				elif bc.carried >= 0:
					c["line"] = "2  Put it down near the titan: click the ground beside it, then back off."
					c["sub"] = "Anger %d: each fruit takes %d off." % [int(anger), int(f(sim, "fruit_dmg"))]
				else:
					c["line"] = "2  It is calmer. Pick up a fruit: click one of the glowing circles."
					c["sub"] = "Anger %d. Dodge on while you carry it." % int(anger)
	return c

func hud_lines(sim) -> Array:
	return ["ANGRY TITAN: anger %d / %d   %s   fruit eaten %d   strikes dodged %d   resets %d" % [int(anger), int(f(sim, "start")), mode, fruit_used, dodged, resets]]

func blob_hud(h, sim, b, sp: Vector2) -> void:
	var t = tb(sim)
	if t == null or b != t:
		return
	var w := 150.0
	var r := Rect2(sp.x - w * 0.5, sp.y - 46.0, w, 14.0)
	h.draw_rect(r, Color(0, 0, 0, 0.8))
	var k: float = clampf(anger / maxf(f(sim, "start"), 1.0), 0.0, 1.0)
	h.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((w - 2.0) * k, r.size.y - 2.0)), Color(1.0, 0.3, 0.2) if anger > half(sim) else (Color(1.0, 0.75, 0.25) if anger > 0.0 else Color(0.5, 0.9, 0.5)))
	var hx: float = r.position.x + w * half(sim) / maxf(f(sim, "start"), 1.0)
	h.draw_line(Vector2(hx, r.position.y - 3), Vector2(hx, r.end.y + 3), Color(1, 1, 1), 2.0)
	h._text(Vector2(r.position.x, r.position.y - 6), "ANGER %d" % int(anger) if mode == "angry" else ("WARY" if mode == "wary" else "FRIEND"), Color(1.0, 0.85, 0.8), 14)

func draw(view, sim) -> void:
	var t = tb(sim)
	if t == null or not t.alive or mode == "bonded":
		return
	if mode == "angry":
		view._ring(t.pos, t.r * 1.12, Color(1.0, 0.2, 0.15, 0.85), 0.25)
		var i := _dropped(sim)
		if i >= 0 and eat.is_empty():
			view._ring(sim.bonding.fruits[i].pos, sim.tuning.get_f("gift.back_off_m"), Color(1.0, 0.55, 0.15, 0.85), 0.1)
		elif sim.bonding.carried >= 0:
			view._ring(t.pos, t.r + f(sim, "drop_m"), Color(0.4, 1.0, 0.5, 0.55), 0.12)             # click inside it (beside the titan) to put the fruit down
	else:
		view._ring(t.pos, t.r * 1.12, Color(1.0, 0.85, 0.3, 0.7), 0.15)

func goal_line(_sim) -> String:
	return ""

## The plain words of the card (core/standing.gd asks for them in this scenario).
func words(sim, card: Dictionary) -> Dictionary:
	if mode == "bonded":
		return {"lead": "You befriended what you could not beat", "reason": "Tired, fed, then greeted: %d fruit, %d dodged strikes, %d resets." % [fruit_used, dodged, resets], "kind": "bond"}
	if bool(card.get("won", false)):
		return {"lead": "You killed it", "reason": "It is dead, not a friend: you beat it, you did not befriend it.", "kind": "kill"}
	if fled:
		return {"lead": "You ran off", "reason": "You left by the arena edge: it is still angry.", "kind": "flee"}
	if anger > half(sim):
		return {"lead": "It was still angry", "reason": "Dodge its strikes to tire it", "kind": "angry"}
	if mode == "angry" and resets > 0:
		return {"lead": "It turned angry again", "reason": "Tire it out, then feed it before you greet it", "kind": "reset"}
	return {"lead": "It was not calm yet", "reason": "Feed it before you greet it", "kind": "feed"}
