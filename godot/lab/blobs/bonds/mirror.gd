extends "res://lab/blobs/core/bond_base.gd"
## mirror: copy its moves. The wild blob does a move (hop, bow, spin, step left, step right: each a clear gesture with a 0.5 s tell), then you copy it
## inside a window. The sequence grows from 1 to 3 moves; each finished sequence is a third of the trust. Keys: 1 hop, 2 bow, 3 spin, Q step left, E step right
## ("left" is your left as you face it). No lanes, no beat: you watch the blob. A wrong or late copy costs trust and it shows the sequence again;
## three wrong copies and it gives up.

const MOVES := ["hop", "bow", "spin", "left", "right"]
const KEYS := {"1": "hop", "2": "bow", "3": "spin", "q": "left", "e": "right"}
const GAP_S := 0.35                   # starting value: pause between the gestures of a sequence
const PAUSE_S := 1.0                  # starting value: pause before a sequence is shown
const APPROVE_S := 1.0                # starting value: how long it celebrates a finished sequence

func title() -> String:
	return "mirror: copy its moves"

func line() -> String:
	return "COPY: it does a move (hop, bow, spin, step); then do the same moves in order.  1 hop  2 bow  3 spin  Q step left  E step right."

func help() -> Array:
	return ["1 hop   2 bow   3 spin   Q step left   E step right   (left = your left as you face it)",
			"Watch the whole sequence, wait for YOUR TURN, copy it in order within a few seconds. 1 move, then 2, then 3 = bond.   J stop"]

func claims(_bc, att: Dictionary, k: String) -> bool:
	return not att.is_empty() and KEYS.has(k)

func begin(bc, att: Dictionary, _w) -> void:
	att["stage"] = 1
	att["seq"] = [_pick(bc)]
	_phase(att, "pause")

func _pick(bc) -> String:
	return MOVES[bc.sim.rng.randi() % MOVES.size()]

func _phase(att: Dictionary, ph: String) -> void:
	att["ph"] = ph
	att["ph_t"] = 0.0
	att["i"] = 0
	att["sub"] = "tell"

func status(_bc, att: Dictionary, _w) -> String:
	return "watch" if att.ph in ["pause", "show"] else ("copy %d of %d" % [int(att.i) + 1, att.seq.size()] if att.ph == "copy" else "good")

func update(bc, att: Dictionary, w, dt: float) -> void:
	var sim = bc.sim
	var tn = sim.tuning
	att.ph_t += dt
	var tell: float = tn.get_f("mirror.tell_s")
	var gs: float = tn.get_f("mirror.gesture_s")
	match str(att.ph):
		"pause":
			if att.ph_t >= PAUSE_S:
				_phase(att, "show")
		"show":
			var g: String = att.seq[int(att.i)]
			match str(att.sub):
				"tell":
					w.squash = 1.0 - 0.18 * clampf(att.ph_t / tell, 0.0, 1.0)         # it crouches: the tell
					if att.ph_t >= tell:
						att.sub = "do"
						att.ph_t = 0.0
						sim.events.append({"type": "sound", "lane": -2, "who": "wild"})
				"do":
					apply_gesture(bc, w, g, clampf(att.ph_t / gs, 0.0, 1.0), dt, sim.player)
					if att.ph_t >= gs:
						att.sub = "gap"
						att.ph_t = 0.0
				"gap":
					if att.ph_t >= GAP_S:
						att.i += 1
						att.ph_t = 0.0
						att.sub = "tell"
						if int(att.i) >= att.seq.size():
							_phase(att, "copy")
							att["deadline"] = tn.get_f("mirror.window_s")
		"copy":
			if att.has("pg"):
				var pg: Dictionary = att.pg
				pg.t += dt
				apply_gesture(bc, sim.player, pg.g, clampf(pg.t / gs, 0.0, 1.0), dt, w)
				if pg.t >= gs:
					att.erase("pg")
			if att.ph_t >= float(att.deadline):
				_wrong(bc, att, "too slow")
		"approve":
			w.lift = 0.35 * absf(sin(att.ph_t * 9.0))
			if att.ph_t >= APPROVE_S:
				att.stage += 1
				att.seq.append(_pick(bc))
				_phase(att, "pause")
	if att.has("pg") and att.ph != "copy":
		var pg2: Dictionary = att.pg
		pg2.t += dt
		apply_gesture(bc, sim.player, pg2.g, clampf(pg2.t / gs, 0.0, 1.0), dt, w)
		if pg2.t >= gs:
			att.erase("pg")
	if sim.gap(sim.player, w) > tn.get_f("bond.range") + 4.0:
		bc.finish("gave_up", "you walked away")

## The gesture `g` of blob `b` at progress p (0..1); `other` is the blob it faces (the sides of a step are the player's left and right).
func apply_gesture(bc, b, g: String, p: float, dt: float, other) -> void:
	var tn = bc.sim.tuning
	match g:
		"hop":
			b.lift = 0.9 * sin(PI * p)
		"bow":
			b.squash = 1.0 - 0.5 * sin(PI * p)
		"spin":
			b.yaw = wrapf(b.yaw + TAU / maxf(tn.get_f("mirror.gesture_s"), 0.1) * dt, -PI, PI)
		"left", "right":
			var pl = bc.sim.player
			var wl = bc.sim.blob_by_id(int(bc.att.wild)) if not bc.att.is_empty() else null
			if wl == null:
				return
			var to_w: Vector2 = (wl.pos - pl.pos)
			to_w = to_w.normalized() if to_w.length() > 0.01 else Vector2(0, 1)
			var left := Vector2(to_w.y, -to_w.x)                 # the player's left as it faces the wild
			var sgn := 1.0 if g == "left" else -1.0
			var gs := maxf(tn.get_f("mirror.gesture_s"), 0.1)
			b.pos += left * sgn * tn.get_f("mirror.step_m") * PI * cos(PI * p) / gs * dt
		_:
			pass

func key(bc, att: Dictionary, w, k: String, _stamp: float) -> void:
	var g: String = KEYS[k]
	att["pg"] = {"g": g, "t": 0.0}
	bc.sim.events.append({"type": "sound", "lane": -3, "who": "you"})
	if str(att.ph) != "copy":
		return
	var want: String = att.seq[int(att.i)]
	if g != want:
		_wrong(bc, att, "wrong move (%s, wanted %s)" % [g, want])
		return
	att.i += 1
	att["deadline"] = float(att.ph_t) + bc.sim.tuning.get_f("mirror.window_s")
	if int(att.i) >= att.seq.size():
		var goal: float = 100.0 * float(att.stage) / float(bc.sim.tuning.get_i("mirror.max_len"))
		bc.add_trust(att, goal - float(att.trust))
		if float(att.trust) < 99.9:
			_phase(att, "approve")

func _wrong(bc, att: Dictionary, why: String) -> void:
	att.misses += 1
	bc.add_trust(att, -bc.sim.tuning.get_f("mirror.wrong_trust"))
	bc.say("wrong: " + why)
	bc.sim.events.append({"type": "judge", "res": "miss", "err_ms": 0, "lane": -1})
	if int(att.misses) >= bc.sim.tuning.get_i("mirror.miss_limit"):
		bc.finish("gave_up", "%d wrong copies" % int(att.misses))
		return
	_phase(att, "pause")

func wild_ctrl(bc, att: Dictionary, w, _dt: float) -> Variant:
	if str(att.ph) == "show" and str(att.sub) == "do" and str(att.seq[int(att.i)]) == "spin":
		return {}
	var d: Vector2 = bc.sim.player.pos - w.pos
	return {"face": atan2(d.x, d.y)}

func draw(h, bc, att: Dictionary, _w) -> void:
	var R := Rect2(h.size.x - 330.0, 76.0, 314.0, 118.0)
	h.draw_rect(R, Color(0.04, 0.05, 0.09, 0.82))
	var ph := str(att.ph)
	var word := "WATCH" if ph in ["pause", "show"] else ("YOUR TURN" if ph == "copy" else "YES")
	h._text(R.position + Vector2(14, 28), word, Color(1.0, 0.85, 0.35) if ph == "copy" else Color(0.75, 0.95, 0.8), 22)
	var x := R.position.x + 14.0
	for i in att.seq.size():
		var done: bool = ph == "copy" and i < int(att.i) or ph == "approve"
		var col := Color(0.5, 0.9, 0.5) if done else Color(0.45, 0.5, 0.6)
		h.draw_rect(Rect2(x + float(i) * 34.0, R.position.y + 40, 26, 14), col)
	h._text(R.position + Vector2(14, 78), "1 hop   2 bow   3 spin   Q step left   E step right", h.DIM, 13)
	h.bar(Rect2(R.position.x + 14, R.position.y + 90, R.size.x - 28, 12), float(att.trust) / 100.0, Color(0.5, 0.85, 0.5))
	h._text(R.position + Vector2(14, 116), "sequence %d of %d   wrong %d" % [int(att.stage), bc.sim.tuning.get_i("mirror.max_len"), int(att.misses)], h.WHITE, 13)
