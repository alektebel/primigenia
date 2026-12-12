extends "res://lab/blobs/core/bond_base.gd"
## song: repeat the song (docs/plans/song-repeat.md, A220). The wild blob sings a phrase of two notes (do = key 1, mi = key 2) as notes fall down two lanes;
## they sound when they cross the line. Round = call, 2-beat count-in, your answer, 2-beat rest. Cell A, cell B, A, B ... until trust reaches 60, then the
## whole song (A+B); bond only on a whole song with no miss. Perfect within 70 ms, Good within 150 ms (A220), narrowed by the crowding rule where notes are close.
## The clock is att.t (seconds since J). A press is stamped at the frame it arrives (bc.now(frac)), not at the 60 Hz tick.
## Numbers: data/tunables/song.json. Guide: L cycles full, auto, ghost, beat lines.

const CELLS := {                                   # [beat, lane]; lane 0 = do (key 1), lane 1 = mi (key 2). Rondo's first song, plan 2.2 (a starting value)
	"A": [[0.0, 1], [1.0, 1], [2.0, 0], [3.0, 0]],
	"B": [[0.0, 0], [0.5, 0], [1.0, 1], [3.0, 1]],
}
const CELL_BEATS := 4.0
const GRACE_S := 2.0                               # starting value: a sprint or an attack still going on when J is pressed does not scare it
const GUIDES := ["full", "auto", "ghost", "beat lines"]

func title() -> String:
	return "song: repeat the song (do, mi)"

func line() -> String:
	return "SING BACK: it sings notes down two lanes; after a 2-beat count, press the same keys (1 low, 2 high) as each note reaches the line. L = guide."

func help() -> Array:
	return ["1 low note   2 high note   (press as the note touches the line: Perfect within 70 ms, Good within 150 ms)",
			"Round: it sings, 2 beats count-in, you answer, 2 beats rest.  Cells A, B, then the WHOLE song with no miss = bond",
			"L guide: full / auto / ghost / beat lines    J stop    do not sprint or attack near it"]

func claims(_bc, att: Dictionary, k: String) -> bool:
	return k == "l" or (not att.is_empty() and (k == "1" or k == "2"))

func begin(bc, att: Dictionary, _w) -> void:
	att["rounds"] = 0
	att["cell_i"] = 0
	att["seen"] = {}
	att["since_clean"] = 0
	att["perfect"] = 0
	att["good"] = 0
	att["last_judge"] = {}
	att["key_t"] = [-9.0, -9.0]                      # screen only: when key 1 and key 2 were last pressed (the key caps light)
	att["round"] = _plan(bc, att, lookahead(bc))

func lookahead(bc) -> float:
	return bc.sim.tuning.get_f("song.lookahead_s")

func beat(bc) -> float:
	return bc.sim.tuning.get_f("song.beat_ms") / 1000.0

## A round starting its call at time t0.
func _plan(bc, att: Dictionary, t0: float) -> Dictionary:
	var b := beat(bc)
	var whole: bool = float(att.trust) >= bc.sim.tuning.get_f("song.whole_trust")
	var cells: Array = ["A", "B"] if whole else ["A" if int(att.cell_i) % 2 == 0 else "B"]
	var kind := "whole" if whole else str(cells[0])
	var notes: Array = []
	for ci in cells.size():
		for n in CELLS[cells[ci]]:
			notes.append([(float(ci) * CELL_BEATS + float(n[0])) * b, int(n[1])])
	var len_s: float = float(cells.size()) * CELL_BEATS * b
	var r := {"kind": kind, "t0": t0, "len": len_s, "t_count": t0 + len_s, "t_ans": t0 + len_s + 2.0 * b, "call": [], "ans": [], "knock": [false, false]}
	r["t_end"] = float(r.t_ans) + len_s
	r["t_next"] = float(r.t_end) + 2.0 * b
	var crowd: bool = bc.sim.tuning.get_i("song.crowd") == 1
	var pmax: float = bc.sim.tuning.get_f("song.perfect_ms") / 1000.0
	var gmax: float = bc.sim.tuning.get_f("song.good_ms") / 1000.0
	for i in notes.size():
		var t: float = notes[i][0]
		var gap := 1e9
		for j in notes.size():
			if j != i:
				gap = minf(gap, absf(float(notes[j][0]) - t))
		var pw := minf(pmax, 0.12 * gap) if crowd else pmax
		var gw := minf(gmax, 0.30 * gap) if crowd else gmax
		r.call.append({"t": t0 + t, "lane": notes[i][1], "sounded": false})
		r.ans.append({"t": float(r.t_ans) + t, "lane": notes[i][1], "res": "", "err": 0.0, "pw": pw, "gw": gw})
	return r

func guide_level(bc, att: Dictionary) -> String:
	var g: int = bc.sim.tuning.get_i("song.guide")
	match g:
		0: return "full"
		2: return "ghost"
		3: return "beat"
	var r: Dictionary = att.round
	if str(r.kind) == "whole" or att.seen.has(str(r.kind)):
		return "ghost"
	return "full"

func phase(att: Dictionary) -> String:
	var r: Dictionary = att.round
	var c: float = att.t
	if c < float(r.t0):
		return "ready" if int(att.rounds) == 0 else "rest"
	if c < float(r.t_count):
		return "call"
	if c < float(r.t_ans):
		return "count"
	if c < float(r.t_end):
		return "answer"
	return "rest"

func status(bc, att: Dictionary, _w) -> String:
	match phase(att):
		"ready", "call": return "listen"
		"count": return "get ready"
		"answer": return "your turn"
	return "rest"

func update(bc, att: Dictionary, w, dt: float) -> void:
	var sim = bc.sim
	var r: Dictionary = att.round
	var c: float = att.t
	var b := beat(bc)
	for n in r.call:
		if not n.sounded and c >= float(n.t):
			n.sounded = true
			sim.events.append({"type": "sound", "lane": n.lane, "who": "wild"})
			bc.pulse(w, 1.0 + 0.2 * float(n.lane) + 0.12)
			w.lift = 0.25 * float(n.lane)
	for k in 2:
		if not r.knock[k] and c >= float(r.t_count) + float(k) * b:
			r.knock[k] = true
			sim.events.append({"type": "sound", "lane": -1, "who": "wild"})
	for n in r.ans:
		if n.res == "" and c > float(n.t) + float(n.gw):
			_judge(bc, att, n, "miss", c - float(n.t))
	var all_done := true
	for n in r.ans:
		if n.res == "":
			all_done = false
	if all_done:
		_end_round(bc, att)                                # every note judged: the round is over (the rest and the next call are already timed)
		if att.is_empty():
			return
	var p = sim.player
	if sim.gap(p, w) > sim.tuning.get_f("bond.range") + 4.0:
		bc.finish("gave_up", "you walked away")
		return
	var close: bool = sim.gap(p, w) < sim.tuning.get_f("song.scare_m") and c > GRACE_S
	if close and (p.vel.length() > sim.tuning.get_f("bond.fast_mps") or p.move != ""):
		bc.add_trust(att, -sim.tuning.get_f("song.scare_trust"))
		bc.finish("scared", "sprint or attack near it")

func _judge(bc, att: Dictionary, n: Dictionary, res: String, err: float) -> void:
	n.res = res
	n.err = err
	att["last_judge"] = {"res": res, "err_ms": int(round(err * 1000.0)), "lane": n.lane, "at": att.t}
	bc.sim.events.append({"type": "judge", "res": res, "err_ms": int(round(err * 1000.0)), "lane": n.lane})
	match res:
		"perfect":
			att.perfect += 1
			bc.add_trust(att, bc.sim.tuning.get_f("song.trust_perfect"))
		"good":
			att.good += 1
			bc.add_trust(att, bc.sim.tuning.get_f("song.trust_good"))
		"miss":
			att.misses += 1
	att.trust = minf(float(att.trust), 99.0)               # only a clean whole song takes it to 100

func _end_round(bc, att: Dictionary) -> void:
	var r: Dictionary = att.round
	var misses := 0
	for n in r.ans:
		if n.res == "miss":
			misses += 1
	var clean := misses == 0
	att.seen[str(r.kind)] = true
	att.rounds += 1
	att["since_clean"] = 0 if clean else int(att.since_clean) + misses
	if str(r.kind) == "whole":
		if clean:
			bc.add_trust(att, 100.0)
			return
		att.trust = minf(float(att.trust), bc.sim.tuning.get_f("song.fail_trust"))
		bc.say("not the whole song: back to the parts")
	else:
		att.cell_i += 1
	if int(att.since_clean) >= bc.sim.tuning.get_i("song.miss_limit"):
		bc.finish("gave_up", "%d misses" % int(att.since_clean))
		return
	if int(att.rounds) >= bc.sim.tuning.get_i("song.bored_rounds"):
		bc.finish("gave_up", "bored: %d rounds, no bond" % int(att.rounds))
		return
	att["round"] = _plan(bc, att, float(r.t_next))

func key(bc, att: Dictionary, _w, k: String, stamp: float) -> void:
	var sim = bc.sim
	if k == "l":
		sim.tuning.set_value("song.guide", float((sim.tuning.get_i("song.guide") + 1) % 4))
		bc.say("guide: %s" % GUIDES[sim.tuning.get_i("song.guide")])
		return
	var lane := int(k) - 1
	sim.events.append({"type": "sound", "lane": lane, "who": "you"})
	if att.is_empty():
		return
	if att.has("key_t") and lane >= 0 and lane < 2:
		att.key_t[lane] = float(att.t)
	var t: float = stamp - sim.tuning.get_f("song.latency_ms") / 1000.0
	var best = null
	var bd := 1e9
	for n in att.round.ans:
		if n.res != "":
			continue
		var d := absf(t - float(n.t))
		if d <= float(n.gw) and d < bd:
			bd = d
			best = n
	if best == null:
		return                                             # a stray press: ignored (stage_song.c)
	if int(best.lane) != lane:
		_judge(bc, att, best, "miss", t - float(best.t))
		return
	_judge(bc, att, best, "perfect" if bd <= float(best.pw) else "good", t - float(best.t))

func wild_ctrl(bc, _att: Dictionary, w, _dt: float) -> Variant:
	var d: Vector2 = bc.sim.player.pos - w.pos
	return {"face": atan2(d.x, d.y)}

# ---- the screen: two lanes, notes falling to a line ---------------------------------------------------------------------------

func draw(h, bc, att: Dictionary, _w) -> void:
	var r: Dictionary = att.round
	var c: float = att.t
	var R := Rect2(h.size.x - 330.0, 214.0, 314.0, 486.0)
	h.draw_rect(R, Color(0.04, 0.05, 0.09, 0.86))
	var ph := phase(att)
	var big: String = {"ready": "LISTEN", "call": "LISTEN", "count": "GET READY", "answer": "YOUR TURN", "rest": "REST"}[ph]
	var kind_s: String = "WHOLE SONG" if str(r.kind) == "whole" else "part %s" % str(r.kind)
	h._text(R.position + Vector2(14, 36), big, Color(1.0, 0.85, 0.35) if ph == "answer" else Color(0.75, 0.95, 0.8), 34)
	var what: String = {"ready": "it sings: watch the notes fall", "call": "it sings: watch the notes fall", "count": "count in: your turn starts on the 3rd beat", "answer": "press 1 / 2 as each note touches the line", "rest": "rest: the next call is coming"}[ph]
	for k in h._wrap(what, 16, 286.0).size():
		h._text(R.position + Vector2(14, 62.0 + 20.0 * float(k)), h._wrap(what, 16, 286.0)[k], Color(1.0, 0.95, 0.75) if ph == "answer" else h.DIM, 16)
	h._text(R.position + Vector2(14, 104), "%s     round %d     guide: %s" % [kind_s, int(att.rounds) + 1, GUIDES[bc.sim.tuning.get_i("song.guide")] if bc.sim.tuning.get_i("song.guide") != 1 else "auto (%s)" % guide_level(bc, att)], h.DIM, h.FS_SMALL)
	var top := R.position.y + 124.0
	var line_y := R.end.y - 190.0
	var fall := line_y - top
	var la := lookahead(bc)
	var lane_x := [R.position.x + 40.0, R.position.x + 166.0]
	var lane_w := 108.0
	for i in 2:
		h.draw_rect(Rect2(lane_x[i], top, lane_w, fall + 26.0), Color(0.12, 0.14, 0.2, 0.9))
	var guide := guide_level(bc, att)
	var b := beat(bc)
	var wild_col := Color(0.62, 0.74, 0.55)
	var own_col := Color(0.35, 0.6, 1.0)
	# the call: always solid, falls and sounds at the line
	for n in r.call:
		_note(h, lane_x[int(n.lane)], lane_w, line_y, fall, float(n.t) - c, la, wild_col, false, 1.0)
	if guide == "beat":
		for k in int(float(r.len) / b) + 1:
			var dt_k: float = float(r.t_ans) + float(k) * b - c
			if dt_k < -0.1 or dt_k > la:
				continue
			var y: float = line_y - dt_k / la * fall
			h.draw_line(Vector2(lane_x[0], y), Vector2(lane_x[1] + lane_w, y), Color(1, 1, 1, 0.25), 2.0)
	else:
		for n in r.ans:
			if n.res != "":
				continue
			_note(h, lane_x[int(n.lane)], lane_w, line_y, fall, float(n.t) - c, la, own_col, guide == "ghost", 1.0)
	h.draw_rect(Rect2(lane_x[0] - 6, line_y - 2, lane_x[1] + lane_w - lane_x[0] + 12, 5), Color(1, 1, 1, 0.9))
	# the two key caps under the lanes: they light when the key is pressed
	var kt: Array = att.get("key_t", [-9.0, -9.0])
	for i in 2:
		var cap := Rect2(lane_x[i] + 14.0, line_y + 14.0, lane_w - 28.0, 56.0)
		var on: bool = c - float(kt[i]) < 0.18
		h.draw_rect(cap, Color(1.0, 0.85, 0.3, 0.98) if on else Color(0.2, 0.22, 0.3, 0.98))
		h.draw_rect(cap, Color(0.9, 0.92, 0.96), false, 3.0)
		h._text(cap.position + Vector2(cap.size.x * 0.5 - 9.0, 40), str(i + 1), Color(0.1, 0.1, 0.12) if on else Color(1, 1, 1), 34)
		h._text(Vector2(lane_x[i] + 30.0, line_y + 90), ["low  (do)", "high  (mi)"][i], h.DIM, 14)
	if ph == "count":
		var kb := clampi(int((c - float(r.t_count)) / b) + 1, 1, 2)
		h._text(Vector2(R.position.x + 80, line_y - 56), "count", h.DIM, 16)
		for k in 2:
			h._text(Vector2(R.position.x + 146 + 50.0 * float(k), line_y - 46), str(k + 1), Color(1.0, 0.9, 0.3) if k + 1 == kb else Color(1, 1, 1, 0.35), 54)
	var j: Dictionary = att.last_judge
	if not j.is_empty() and c - float(j.at) < 0.9:
		var col: Color = {"perfect": Color(1.0, 0.9, 0.3), "good": Color(0.6, 1.0, 0.6), "miss": Color(1.0, 0.4, 0.4)}[j.res]
		col.a = clampf(1.0 - (c - float(j.at)) / 0.9, 0.0, 1.0)
		h._text(Vector2(R.position.x + 40, line_y - 12), ("%s  %+d ms" % [str(j.res).to_upper(), int(j.err_ms)]) if j.res != "miss" else "MISS", col, 26)
	var y2 := R.end.y - 40.0
	h.bar(Rect2(R.position.x + 14, y2, R.size.x - 28, 14), float(att.trust) / 100.0, Color(0.5, 0.85, 0.5), 0.6)
	h._text(Vector2(R.position.x + 14, y2 + 32), "trust %d  (whole song at the mark)   miss %d" % [int(att.trust), int(att.misses)], h.WHITE, h.FS_SMALL)

## A falling note: dt = seconds until it reaches the line (negative: just crossed). `outline` = the ghost look (fades in the last 40 % of the fall).
func _note(h, x: float, w: float, line_y: float, fall: float, dt: float, la: float, col: Color, outline: bool, alpha: float) -> void:
	if dt < -0.12 or dt > la:
		return
	var p := 1.0 - dt / la
	var y := line_y - dt / la * fall
	var a := alpha * clampf(p / 0.12, 0.0, 1.0)
	if outline and p > 0.6:
		a *= lerpf(1.0, 0.1, (p - 0.6) / 0.4)
	col.a = a
	var rect := Rect2(x + 8.0, y - 10.0, w - 16.0, 20.0)
	if outline:
		h.draw_rect(rect, col, false, 2.0)
	else:
		h.draw_rect(rect, col)
