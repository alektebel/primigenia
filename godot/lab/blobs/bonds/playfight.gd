extends "res://lab/blobs/core/bond_base.gd"
## playfight: the fight controls with no damage (playfight.damage_k 0 = none, a small number = tiny). The wild blob plays in rounds: it ENGAGES (one light attack
## every playfight.period_s), BACKS OFF, then RUNS. Trust rises when you match its energy: trade a light hit within 0.7 s of its attack, keep your distance while
## it backs off, chase it while it runs. It falls when you hit too hard (a move with 16+ damage), too often (4 hits in 2.5 s), hit it while it backs off or
## runs, or ignore it for 8 s. Hard hits can turn it hostile (playfight.hostile).

const PHASES := ["engage", "back", "run"]
const PHASE_S := {"engage": 6.0, "back": 2.5, "run": 3.5}          # starting values
const IGNORE_AFTER_S := 8.0                                          # starting value
const U := preload("res://lab/blobs/core/brain_util.gd")

func title() -> String:
	return "playfight: match its energy, no damage"

func line() -> String:
	return "PLAY-FIGHT: hit it softly when it attacks, back off when it backs off, chase it when it runs. Hard or endless hits make it angry."

func help() -> Array:
	return ["Use your normal attack keys. When it attacks, answer with a light hit right then (a bite or claw; not a charge or a tail).",
			"When it backs off, stay back. When it runs, chase it. Hitting it while it retreats, hitting hard, or ignoring it loses trust.   J stop"]

func begin(bc, att: Dictionary, _w) -> void:
	att["ph"] = "engage"
	att["ph_t"] = 0.0
	att["next_attack"] = 0.5
	att["last_attack"] = -9.0
	att["last_good"] = 0.0
	att["hits"] = []
	att["hard"] = 0
	att["trades"] = 0
	att["wmove"] = ""
	att["said"] = ""
	att["played"] = false            # you took part in this round (you hit it while it attacked): only then do backing off and chasing count

func hostile_on_give_up(_bc) -> bool:
	return false                                         # its own rule above (hard hits), not a give-up

func status(_bc, att: Dictionary, _w) -> String:
	return {"engage": "it attacks: answer lightly", "back": "it backs off: keep away", "run": "it runs: chase"}[str(att.ph)]

func on_any_hit(bc, att: Dictionary, e: Dictionary) -> void:
	var k: float = bc.sim.tuning.get_f("playfight.damage_k")
	var d = bc.sim.blob_by_id(int(e.def))
	var a = bc.sim.blob_by_id(int(e.att))
	if d == null or a == null:
		return
	var pair: bool = int(att.wild) in [int(e.att), int(e.def)] and (d.team != "foe" or a.team != "foe")
	if pair and float(e.dmg) > 0.0:
		d.hp = minf(d.hp_max, d.hp + float(e.dmg) * (1.0 - k))
		d.bleed = 0.0                                    # bleed and burn would keep taking health after the play: they are not part of it
		d.burn = 0.0

func on_hit(bc, att: Dictionary, w, e: Dictionary) -> bool:
	var tn = bc.sim.tuning
	if float(e.dmg) <= 0.0:
		return true
	var now: float = att.t
	att.hits.append(now)
	att.hits = att.hits.filter(func(x): return now - float(x) <= tn.get_f("playfight.often_s"))
	var hard: bool = float(tn.move(str(e.move)).get("damage", 0.0)) >= tn.get_f("playfight.hard_dmg")
	if hard:
		att.hard += 1
		bc.add_trust(att, -tn.get_f("playfight.hard_trust"))
		_say(bc, att, "too hard")
	elif str(att.ph) != "engage":
		bc.add_trust(att, -tn.get_f("playfight.push_trust"))
		_say(bc, att, "it was backing off")
	elif now - float(att.last_attack) <= tn.get_f("playfight.match_s"):
		bc.add_trust(att, tn.get_f("playfight.trade_trust"))
		att.trades += 1
		att.played = true
		att.last_good = now
		_say(bc, att, "trade")
	else:
		_say(bc, att, "off its beat")
	if att.hits.size() >= tn.get_i("playfight.often_n"):
		bc.add_trust(att, -tn.get_f("playfight.often_trust"))
		_say(bc, att, "too often")
	return true

func _say(bc, att: Dictionary, s: String) -> void:
	att["said"] = s
	att["said_t"] = att.t

func update(bc, att: Dictionary, w, dt: float) -> void:
	var sim = bc.sim
	var tn = sim.tuning
	att.ph_t += dt
	var ph := str(att.ph)
	if att.ph_t >= float(PHASE_S[ph]):
		att.ph = PHASES[(PHASES.find(ph) + 1) % 3]
		att.ph_t = 0.0
		ph = str(att.ph)
		if ph == "engage":
			att.next_attack = att.t + 0.4
			att.played = false
	if w.move != "" and str(att.wmove) == "":
		att.last_attack = att.t
	att.wmove = w.move
	var p = sim.player
	var g: float = sim.gap(p, w)
	var to_w: Vector2 = (w.pos - p.pos).normalized()
	if ph == "back" and att.played and g >= 3.5 and p.move == "":
		bc.add_trust(att, tn.get_f("playfight.backoff_s") * dt)
		att.last_good = att.t
	elif ph == "run" and att.played and g < 7.0 and p.vel.dot(to_w) > 1.0:
		bc.add_trust(att, tn.get_f("playfight.chase_s") * dt)
		att.last_good = att.t
	if att.t - float(att.last_good) > IGNORE_AFTER_S:
		bc.add_trust(att, -tn.get_f("playfight.ignore_s") * dt)
	if float(att.trust) <= 0.0 and int(att.hard) > 0:
		bc.finish("hostile" if tn.get_i("playfight.hostile") == 1 else "gave_up", "you hit too hard")
		return
	if float(att.trust) <= 0.0 and att.t - float(att.last_good) > IGNORE_AFTER_S + 7.0:
		bc.finish("gave_up", "you ignored it")
		return
	if g > tn.get_f("bond.range") + 6.0:
		bc.finish("gave_up", "you walked away")

func wild_ctrl(bc, att: Dictionary, w, _dt: float) -> Variant:
	var sim = bc.sim
	var tn = sim.tuning
	var p = sim.player
	var u := U.to(w, p)
	var g: float = sim.cs(w, p)
	var ph := str(att.ph)
	var face := atan2(u.x, u.y)
	match ph:
		"engage":
			var reach := U.basic_reach(sim, w)
			var out := {"face": face, "gait": 1}
			if g > reach * 0.75:
				out["move"] = U.steer_around_rocks(w.pos, u)
			if float(att.t) >= float(att.next_attack) and g <= reach + 0.3 and w.move == "":
				var slot := U.pick_slot(sim, w, g)
				if slot >= 0:
					out["fire"] = slot
					att.next_attack = float(att.t) + tn.get_f("playfight.period_s")
			return out
		"back":
			var away := U.steer_around_rocks(w.pos, -u)
			return {"face": face, "move": away if sim.gap(w, p) < 6.5 else Vector2.ZERO, "gait": 1}
		_:
			var side := Vector2(u.y, -u.x)
			var dir := U.steer_around_rocks(w.pos, (-u * 0.8 + side * 0.6).normalized())
			return {"move": dir * 0.65, "gait": 1, "face": atan2(dir.x, dir.y)}
	return {}

func draw(h, bc, att: Dictionary, _w) -> void:
	var R := Rect2(h.size.x - 330.0, 76.0, 314.0, 132.0)
	h.draw_rect(R, Color(0.04, 0.05, 0.09, 0.82))
	var ph := str(att.ph)
	var word: String = {"engage": "IT ATTACKS", "back": "IT BACKS OFF", "run": "IT RUNS"}[ph]
	var hint: String = {"engage": "answer with one light hit", "back": "keep your distance, do not hit", "run": "chase it"}[ph]
	h._text(R.position + Vector2(14, 28), word, Color(1.0, 0.85, 0.35), 22)
	h._text(R.position + Vector2(14, 50), hint, h.WHITE, 14)
	h.bar(Rect2(R.position.x + 14, R.position.y + 62, R.size.x - 28, 14), float(att.trust) / 100.0, Color(0.5, 0.85, 0.5))
	h._text(R.position + Vector2(14, 98), "trust %d   trades %d   damage x%.2f" % [int(att.trust), int(att.trades), bc.sim.tuning.get_f("playfight.damage_k")], h.WHITE, 13)
	if str(att.said) != "" and float(att.t) - float(att.said_t) < 1.5:
		h._text(R.position + Vector2(14, 120), str(att.said), h.WARN, 15)
