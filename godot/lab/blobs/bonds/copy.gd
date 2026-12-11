extends "res://lab/blobs/core/bond_base.gd"
## copy: repeat its moves with the mouse. The creature shows a sequence of gestures (a 0.5 s tell, then the move, each with a sound of its own); at YOUR TURN you
## repeat it from memory with the verbs the fight uses, in order, each inside a window:
##   step left / step right  the creature hops to its side  ->  left click the ground beside your blob on that side (left = your left as you face it)
##   dash                    a dart forward and back        ->  right click
##   bow                     it sinks and holds             ->  hold the left button on your own blob 0.4 s, release
##   spin                    it turns once                  ->  circle the cursor around your blob (hover, no button; 3/4 of a turn is enough), or middle click
## Start: left click a calm wild blob (or a yielded foe): your blob walks up and the attempt starts. Sequences are 2, 3, 4 gestures long (copy.len_start, copy.max_len);
## each finished one fills a pip of trust. Wrong or late: it shakes its head, shows the same sequence again, a miss is counted; three misses in one sequence and it
## walks off. A click on the creature shows the sequence again (free once per sequence). During your turn nothing hints the next gesture; after two misses the
## first one is hinted. The gestures read the clicks in sim.bonding.ctrl (the same controls the lab and the bots send), so they are testable without a window.

const GESTURES := ["left", "right", "dash", "bow", "spin"]
const NAMES := {"left": "step left", "right": "step right", "dash": "dash", "bow": "bow", "spin": "spin"}
const HOW := {"left": "left click beside you, on your left", "right": "left click beside you, on your right", "dash": "right click", "bow": "hold left on yourself, release", "spin": "circle the cursor around yourself (or middle click)"}
const SOUND := {"left": -6, "right": -6, "dash": -7, "bow": -8, "spin": -9}      # lanes of view/bond_audio.gd: a sound of its own for each kind of gesture
const SOUND_YES := -10
const SOUND_NO := -11

func title() -> String:
	return "copy: repeat its moves with the mouse"

func line() -> String:
	return "COPY: click a creature to greet it, then repeat its moves in order: click beside you = step, right click = dash, hold on yourself = bow, circle the cursor = spin."

func help() -> Array:
	return ["Left click a calm creature: walk up and greet it.  Watch the moves, wait for YOUR TURN, then repeat them in order.",
			"step: left click the ground beside you on that side   dash: right click   bow: hold left on yourself 0.4 s, release   spin: circle the cursor around yourself (or middle click)",
			"A click on the creature shows the moves again (free once per sequence).  Three misses in one sequence and it walks off.   J stops"]

func greets(_bc) -> bool:
	return true

func greet(_bc, _w) -> String:
	return "walk"

func greet_m(bc) -> float:
	return bc.sim.tuning.get_f("copy.greet_m")

func status(_bc, att: Dictionary, _w) -> String:
	return "watch" if att.ph in ["pause", "show"] else ("copy %d of %d" % [int(att.i) + 1, att.seq.size()] if att.ph == "copy" else "good")

# ---- the attempt ------------------------------------------------------------------------------------------------------------

func stages(bc) -> int:
	return maxi(bc.sim.tuning.get_i("copy.max_len") - bc.sim.tuning.get_i("copy.len_start") + 1, 1)

func begin(bc, att: Dictionary, _w) -> void:
	att["stage"] = 1
	if bool(att.get("from_yield", false)) and stages(bc) > 1:
		att["stage"] = 2                                       # a foe that yielded starts with a head start: the shortest sequence is done
		att["trust"] = maxf(float(att.trust), 100.0 / float(stages(bc)))
	att["seq"] = _new_seq(bc, bc.sim.tuning.get_i("copy.len_start") + int(att.stage) - 1)
	att["seq_misses"] = 0
	att["reshow_free"] = true
	att["spin_sum"] = 0.0
	att["spin_prev"] = null
	att["spin_t"] = 0.0
	att["bow"] = null
	att["pg"] = null
	att["flash"] = {}
	att["done"] = []
	_phase(att, "pause")

func _new_seq(bc, n: int) -> Array:
	var out: Array = []
	for i in n:
		var g: String = GESTURES[bc.sim.rng.randi() % GESTURES.size()]
		if out.size() >= 2 and out[-1] == g and out[-2] == g:
			g = GESTURES[(GESTURES.find(g) + 1) % GESTURES.size()]
		out.append(g)
	return out

func _phase(att: Dictionary, ph: String) -> void:
	att["ph"] = ph
	att["ph_t"] = 0.0
	att["i"] = 0
	att["sub"] = "tell"

func update(bc, att: Dictionary, w, dt: float) -> void:
	var sim = bc.sim
	var tn = sim.tuning
	att.ph_t += dt
	var tell: float = tn.get_f("copy.tell_s")
	var gs: float = maxf(tn.get_f("copy.gesture_s"), 0.1)
	match str(att.ph):
		"pause":
			if att.ph_t >= tn.get_f("copy.pause_s"):
				_phase(att, "show")
		"show":
			var g: String = att.seq[int(att.i)]
			match str(att.sub):
				"tell":
					w.squash = 1.0 - 0.18 * clampf(att.ph_t / maxf(tell, 0.05), 0.0, 1.0)         # it crouches: the tell
					if att.ph_t >= tell:
						att.sub = "do"
						att.ph_t = 0.0
						sim.events.append({"type": "sound", "lane": SOUND[g], "who": "wild"})
				"do":
					_perform(bc, w, g, clampf(att.ph_t / gs, 0.0, 1.0), dt)
					if att.ph_t >= gs:
						att.sub = "gap"
						att.ph_t = 0.0
				"gap":
					if att.ph_t >= tn.get_f("copy.gap_s"):
						att.i += 1
						att.ph_t = 0.0
						att.sub = "tell"
						if int(att.i) >= att.seq.size():
							_phase(att, "copy")
							att["deadline"] = tn.get_f("copy.window_s")
							att["done"] = []
		"copy":
			_read_input(bc, att, w)
			if not att.is_empty() and str(att.ph) == "copy" and att.ph_t >= float(att.deadline):
				_wrong(bc, att, w, "too slow")
		"approve":
			w.lift = 0.35 * absf(sin(att.ph_t * 9.0))
			if att.ph_t >= tn.get_f("copy.approve_s"):
				att.stage += 1
				att.seq = _new_seq(bc, tn.get_i("copy.len_start") + int(att.stage) - 1)
				att.seq_misses = 0
				att.reshow_free = true
				_phase(att, "pause")
		"shake":
			w.yaw += sin(att.ph_t * 30.0) * 0.12                        # it shakes its head
			if att.ph_t >= 0.8:
				_phase(att, "pause")
	if att.is_empty():
		return
	if sim.gap(sim.player, w) > tn.get_f("copy.away_m"):
		bc.finish("gave_up", "you walked away")

## The gesture `g` of the creature at progress p (0..1). Left and right are the player's left and right as it faces the creature.
func _perform(bc, w, g: String, p: float, dt: float) -> void:
	var tn = bc.sim.tuning
	var gs := maxf(tn.get_f("copy.gesture_s"), 0.1)
	var to_p: Vector2 = bc.sim.player.pos - w.pos
	to_p = to_p.normalized() if to_p.length() > 0.01 else Vector2(0, -1)
	match g:
		"bow":
			w.squash = 1.0 - 0.5 * sin(PI * p)
		"spin":
			w.yaw = wrapf(w.yaw + TAU / gs * dt, -PI, PI)
		"left", "right":
			var left := Vector2(-to_p.y, to_p.x)                       # the player's left as it faces the creature
			var sgn := 1.0 if g == "left" else -1.0
			w.pos += left * sgn * tn.get_f("copy.step_m") * PI * cos(PI * p) / gs * dt
			w.lift = 0.25 * sin(PI * p)
		"dash":
			w.pos += to_p * tn.get_f("copy.dash_m") * PI * cos(PI * p) / gs * dt                  # a dart at you and back

# ---- reading the mouse ---------------------------------------------------------------------------------------------------------

## The player's left as it faces the creature (the sides of a step).
func _left(bc, w) -> Vector2:
	var to_w: Vector2 = w.pos - bc.sim.player.pos
	to_w = to_w.normalized() if to_w.length() > 0.01 else Vector2(0, 1)
	return Vector2(to_w.y, -to_w.x)

## Which gesture (if any) is a click at ground point `pos`: a step when it lands beside the player (more sideways than forward, at least copy.step_min_m away).
func step_of(bc, w, pos: Vector2) -> String:
	var tn = bc.sim.tuning
	var v: Vector2 = pos - bc.sim.player.pos
	var lat := v.dot(_left(bc, w))
	var fwd := sqrt(maxf(v.length_squared() - lat * lat, 0.0))
	if absf(lat) >= tn.get_f("copy.step_min_m") and absf(lat) >= fwd and v.length() <= tn.get_f("copy.step_max_m"):
		return "left" if lat > 0.0 else "right"
	return ""

func _read_input(bc, att: Dictionary, w) -> void:
	var sim = bc.sim
	var tn = sim.tuning
	var c: Dictionary = bc.ctrl
	var p = sim.player
	var dn = c.get("click", c.get("lmb_down", null))
	var up = c.get("click", c.get("lmb_up", null))
	if dn != null:
		var pos: Vector2 = dn.pos
		if pos.distance_to(w.pos) <= w.r + 0.9 and pos.distance_to(w.pos) < pos.distance_to(p.pos):
			_reshow(bc, att, w)                                         # a click on the creature: show it again (a click on both of you, after a dash, is yours)
			return
		if pos.distance_to(p.pos) <= tn.get_f("copy.bow_r"):
			att["bow"] = {"t0": float(att.t)}                           # the left button goes down on your own blob: a bow if it is held
		else:
			var st := step_of(bc, w, pos)
			if st != "":
				_got(bc, att, w, st)
				return
	if up != null and att.get("bow", null) != null:
		var held: float = float(att.t) - float(att.bow.t0)
		att["bow"] = null
		if held >= tn.get_f("copy.bow_s"):
			_got(bc, att, w, "bow")
			return
	if att.get("bow", null) != null:
		p.squash = 1.0 - 0.45 * clampf((float(att.t) - float(att.bow.t0)) / maxf(tn.get_f("copy.bow_s"), 0.05), 0.0, 1.0)      # it sinks while you hold
	if c.has("rclick") or c.has("rmb_down"):
		_got(bc, att, w, "dash")
		return
	if c.has("mmb"):
		_got(bc, att, w, "spin")
		return
	if _circle(bc, att, c.get("cursor", null)):
		_got(bc, att, w, "spin")

## The cursor going round the player: the angle it covers around the blob, summed while it keeps one direction at a radius of copy.spin_min_r .. copy.spin_max_r.
func _circle(bc, att: Dictionary, cur) -> bool:
	var tn = bc.sim.tuning
	if cur == null:
		att.spin_prev = null
		att.spin_sum = 0.0
		return false
	var v: Vector2 = (cur as Vector2) - bc.sim.player.pos
	var r := v.length()
	if r < tn.get_f("copy.spin_min_r") or r > tn.get_f("copy.spin_max_r"):
		att.spin_prev = null
		att.spin_sum = 0.0
		return false
	var a := atan2(v.y, v.x)
	var prev = att.get("spin_prev", null)
	att.spin_prev = a
	if prev == null:
		att.spin_sum = 0.0
		att.spin_t = 0.0
		return false
	var d := wrapf(a - float(prev), -PI, PI)
	if absf(d) < 0.003:
		att.spin_t = float(att.get("spin_t", 0.0)) + bc.sim.dt
		if float(att.spin_t) > 0.7:
			att.spin_sum = 0.0                                          # it stopped: a new circle
		return false
	if absf(d) > 1.2:
		att.spin_sum = 0.0                                              # a jump, not a sweep
		return false
	att.spin_t = 0.0
	if signf(d) != signf(float(att.spin_sum)) and float(att.spin_sum) != 0.0:
		att.spin_sum = 0.0                                              # it turned round: start again
	att.spin_sum = float(att.spin_sum) + d
	if absf(float(att.spin_sum)) >= TAU * tn.get_f("copy.spin_turn"):
		att.spin_sum = 0.0
		att.spin_prev = null
		return true
	return false

func _got(bc, att: Dictionary, w, g: String) -> void:
	att["pg"] = {"g": g, "t": 0.0}
	att["flash"] = {"g": g, "t": 0.0}
	bc.sim.events.append({"type": "sound", "lane": SOUND[g], "who": "you"})
	var want: String = att.seq[int(att.i)]
	if g != want:
		_wrong(bc, att, w, "wrong move (%s, wanted %s)" % [NAMES[g], NAMES[want]])
		return
	att.done.append(g)
	att.i += 1
	att["deadline"] = float(att.ph_t) + bc.sim.tuning.get_f("copy.window_s")
	if int(att.i) >= att.seq.size():
		bc.add_trust(att, maxf(100.0 * float(att.stage) / float(stages(bc)) - float(att.trust), 0.0))
		bc.sim.events.append({"type": "sound", "lane": SOUND_YES, "who": "wild"})
		bc.pulse(w, 1.18)
		if float(att.trust) < 99.9:
			_phase(att, "approve")

func _reshow(bc, att: Dictionary, w) -> void:
	if bool(att.reshow_free):
		att.reshow_free = false
		bc.say("it shows the moves again")
		_phase(att, "pause")
	else:
		_wrong(bc, att, w, "you asked twice")

func _wrong(bc, att: Dictionary, w, why: String) -> void:
	att.misses += 1
	att.seq_misses += 1
	bc.add_trust(att, -bc.sim.tuning.get_f("copy.wrong_trust"))
	bc.say("miss: " + why)
	bc.sim.events.append({"type": "sound", "lane": SOUND_NO, "who": "wild"})
	bc.sim.events.append({"type": "judge", "res": "miss", "err_ms": 0, "lane": -1})
	if int(att.seq_misses) >= bc.sim.tuning.get_i("copy.miss_limit"):
		bc.finish("gave_up", "%d misses in one sequence" % int(att.seq_misses))
		return
	_phase(att, "shake")

func wild_ctrl(bc, att: Dictionary, w, _dt: float) -> Variant:
	if str(att.ph) == "show" and str(att.sub) == "do" and str(att.seq[int(att.i)]) == "spin":
		return {}
	var d: Vector2 = bc.sim.player.pos - w.pos
	return {"face": atan2(d.x, d.y)}

# ---- what is drawn ---------------------------------------------------------------------------------------------------------------

func ground(view, bc, att: Dictionary, _w) -> void:
	if att.is_empty() or str(att.ph) != "copy":
		return
	var tn = bc.sim.tuning
	var p = bc.sim.player
	var w = bc.sim.blob_by_id(int(att.wild))
	if w == null:
		return
	var left := _left(bc, w)
	var m: float = tn.get_f("copy.step_min_m") + 1.0
	view._ring(p.pos + left * m, 0.7, Color(0.6, 0.9, 1.0, 0.35), 0.07)                       # the two pads: left click here to step
	view._ring(p.pos - left * m, 0.7, Color(0.6, 0.9, 1.0, 0.35), 0.07)
	view._ring(p.pos, tn.get_f("copy.bow_r"), Color(0.9, 0.9, 0.5, 0.3), 0.05)                # hold the left button inside this ring: a bow
	var b = att.get("bow", null)
	if b != null:
		var f: float = clampf((float(att.t) - float(b.t0)) / maxf(tn.get_f("copy.bow_s"), 0.05), 0.0, 1.0)
		view._ring(p.pos, tn.get_f("copy.bow_r") * (1.0 - 0.4 * f), Color(0.5, 1.0, 0.5, 0.9) if f >= 1.0 else Color(1.0, 0.8, 0.3, 0.9), 0.09)
	var sa: float = absf(float(att.get("spin_sum", 0.0))) / (TAU * tn.get_f("copy.spin_turn"))
	if sa > 0.05:
		var pts := PackedVector2Array()
		var n := maxi(3, int(40.0 * clampf(sa, 0.0, 1.0)))
		var sg := signf(float(att.spin_sum))
		var a0 := atan2(((bc.ctrl.get("cursor", p.pos + Vector2(2, 0)) as Vector2) - p.pos).y, ((bc.ctrl.get("cursor", p.pos + Vector2(2, 0)) as Vector2) - p.pos).x)
		for i in n + 1:
			var a: float = a0 - sg * TAU * tn.get_f("copy.spin_turn") * clampf(sa, 0.0, 1.0) * float(n - i) / float(n)
			pts.append(p.pos + Vector2(cos(a), sin(a)) * 2.4)
		view._ribbon(pts, Color(0.9, 0.6, 1.0, 0.9), 0.12, false)

## An icon of gesture `g` centred on `c`, size `s`, drawn with lines.
static func icon(h, g: String, c: Vector2, s: float, col: Color) -> void:
	var wd := 3.0
	match g:
		"left", "right":
			var k := -1.0 if g == "left" else 1.0
			h.draw_line(c + Vector2(-s * k, 0), c + Vector2(s * k, 0), col, wd)
			h.draw_line(c + Vector2(s * k, 0), c + Vector2(s * 0.3 * k, -s * 0.6), col, wd)
			h.draw_line(c + Vector2(s * k, 0), c + Vector2(s * 0.3 * k, s * 0.6), col, wd)
			h.draw_line(c + Vector2(-s * k, -s * 0.5), c + Vector2(-s * k, s * 0.5), col, wd)
		"dash":
			for dx in [-0.45, 0.25]:
				h.draw_line(c + Vector2(s * (dx), -s * 0.6), c + Vector2(s * (dx + 0.5), 0), col, wd)
				h.draw_line(c + Vector2(s * (dx), s * 0.6), c + Vector2(s * (dx + 0.5), 0), col, wd)
		"bow":
			h.draw_line(c + Vector2(-s * 0.7, -s * 0.4), c + Vector2(0, s * 0.4), col, wd)
			h.draw_line(c + Vector2(s * 0.7, -s * 0.4), c + Vector2(0, s * 0.4), col, wd)
			h.draw_line(c + Vector2(-s * 0.7, s * 0.75), c + Vector2(s * 0.7, s * 0.75), col, wd)
		"spin":
			var prev := c + Vector2(cos(0.3), sin(0.3)) * s * 0.8
			for i in range(1, 15):
				var a := 0.3 + TAU * 0.78 * float(i) / 14.0
				var q := c + Vector2(cos(a), sin(a)) * s * 0.8
				h.draw_line(prev, q, col, wd)
				prev = q
			h.draw_line(prev, prev + Vector2(-s * 0.1, -s * 0.55), col, wd)
			h.draw_line(prev, prev + Vector2(s * 0.5, -s * 0.2), col, wd)

func draw(h, bc, att: Dictionary, w) -> void:
	var R := Rect2(h.size.x - 520.0, h.size.y - 372.0, 500.0, 150.0)
	h.draw_rect(R, Color(0.04, 0.05, 0.09, 0.82))
	var ph := str(att.ph)
	var word := "WATCH" if ph in ["pause", "show"] else ("YOUR TURN" if ph == "copy" else ("NO" if ph == "shake" else "YES"))
	h._text(R.position + Vector2(14, 30), word, Color(1.0, 0.85, 0.35) if ph == "copy" else (Color(1.0, 0.5, 0.45) if ph == "shake" else Color(0.75, 0.95, 0.8)), 24)
	var n: int = att.seq.size()
	var x0 := R.position.x + 20.0
	for i in n:
		var box := Rect2(x0 + float(i) * 66.0, R.position.y + 44.0, 56.0, 50.0)
		var filled: bool = (ph == "copy" and i < int(att.i)) or ph == "approve"
		h.draw_rect(box, Color(0.18, 0.4, 0.22, 0.95) if filled else Color(0.14, 0.16, 0.22, 0.95))
		if filled:
			icon(h, str(att.seq[i]), box.get_center(), 14.0, Color(0.7, 1.0, 0.75))
		elif ph == "show" and str(att.sub) in ["tell", "do"] and i == int(att.i):
			icon(h, str(att.seq[i]), box.get_center(), 14.0, Color(1.0, 0.9, 0.5))             # the creature is doing this one now
		elif ph == "copy" and i == 0 and int(att.seq_misses) >= bc.sim.tuning.get_i("copy.hint_after"):
			icon(h, str(att.seq[0]), box.get_center(), 14.0, Color(0.8, 0.8, 0.5, 0.6))        # after two misses the first one is hinted
	var lx := x0 + float(n) * 66.0 + 20.0
	var st: int = stages(bc)
	for i in st:                                                                                # the trust pips: one per sequence
		var pr := Rect2(lx + float(i) * 34.0, R.position.y + 52.0, 26.0, 26.0)
		h.draw_rect(pr, Color(0.55, 0.9, 0.5) if int(att.stage) > i + 1 or (int(att.stage) == i + 1 and ph == "approve") or float(att.trust) >= 99.9 else Color(0.2, 0.22, 0.3))
	h._text(Vector2(lx, R.position.y + 98.0), "trust %d" % int(att.trust), h.WHITE, 13)
	var hint := ""
	if ph == "copy":
		var fl: Dictionary = att.get("flash", {})
		hint = "do the moves in order; click the creature to see them again" + (" (free)" if bool(att.reshow_free) else " (costs a miss)")
		if not fl.is_empty():
			hint = "you did: " + NAMES[str(fl.g)]
	elif ph in ["pause", "show"]:
		hint = "watch the whole sequence" + ("" if ph == "pause" else ": " + NAMES[str(att.seq[mini(int(att.i), n - 1)])])
	h._text(R.position + Vector2(14, 118), hint, h.DIM, 13)
	h._text(R.position + Vector2(14, 138), "sequence %d of %d   misses %d (of %d in this one)" % [int(att.stage), st, int(att.misses), bc.sim.tuning.get_i("copy.miss_limit")], h.WHITE, 13)
