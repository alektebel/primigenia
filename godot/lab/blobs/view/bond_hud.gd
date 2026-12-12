extends RefCounted
## The bonding part of the lab's 2D layer. `draw(hud, lab)` is called by hud.gd once per frame; it draws the one-line explanation, the status, the trust bar
## and mood word over each wild blob, the style's own panel (bonds/<id>.gd draw()), and the banner when a bond ends the fight. It only reads the lab.
## An instance is the drawing context given to a style's draw(): text(), rect helpers, bar(), size.

const WHITE := Color(1, 1, 1)
const DIM := Color(0.8, 0.82, 0.85)
const GOOD := Color(0.55, 1.0, 0.6)
const WARN := Color(1.0, 0.8, 0.3)
const FS_SMALL := 13
const MOODS := {"calm": Color(0.4, 0.9, 0.5), "wary": Color(1.0, 0.85, 0.3), "scared": Color(0.5, 0.7, 1.0), "angry": Color(1.0, 0.3, 0.25), "yield": Color(0.95, 0.95, 0.95)}

## One line for a style that is on while no attempt runs: what to do first (owner, 2026-12-12: "idk how to replicate movements or sing").
const START_HINT := {
	"song": "Song: go near a creature and press J, then answer with keys 1 and 2",
	"gift": "Gift: click a fruit to pick it up",
	"copy": "Copy: click a calm creature to greet it, then repeat its moves",
}

var hud
var size := Vector2.ZERO

func _text(p: Vector2, s: String, col := WHITE, fs := 15) -> void:
	hud._text(p, s, col, fs)

func draw_rect(r: Rect2, col: Color, filled := true, width := -1.0) -> void:
	hud.draw_rect(r, col, filled, width)

func draw_line(a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	hud.draw_line(a, b, col, width)

func bar(r: Rect2, f: float, col: Color, mark := -1.0) -> void:
	hud.draw_rect(r, Color(0, 0, 0, 0.75))
	hud.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2.0) * clampf(f, 0.0, 1.0), r.size.y - 2.0)), col)
	if mark >= 0.0:
		hud.draw_line(Vector2(r.position.x + r.size.x * mark, r.position.y - 3), Vector2(r.position.x + r.size.x * mark, r.end.y + 3), WHITE, 2.0)

static func draw(hud_node, lab) -> void:
	var h = (load("res://lab/blobs/view/bond_hud.gd")).new()
	h.hud = hud_node
	h.size = hud_node._sz()
	h._all(lab)

func _wrap(text: String, fs: int, max_w: float) -> Array:
	var out: Array = []
	var cur := ""
	for word in text.split(" "):
		var cand := (cur + " " + word) if cur != "" else word
		if cur != "" and hud.font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			out.append(cur)
			cur = word
		else:
			cur = cand
	if cur != "":
		out.append(cur)
	return out

func _all(lab) -> void:
	var sim = lab.sim
	var bc = sim.bonding
	var s = bc.style()
	if s == null:
		return
	_wild_labels(lab, bc)
	_pops(bc)
	var a: Dictionary = bc.att
	var w = sim.blob_by_id(int(a.wild)) if not a.is_empty() else null
	var coach := {}
	for r in sim.rules_on():                                                  # a scenario rule may coach in place of the style's own line (the angry titan)
		coach = r.coach(sim)
		if not coach.is_empty():
			break
	if not coach.is_empty():
		_coach(coach)
		if bc.note != "" and bc.note_t > 0.0:
			_text(Vector2(14, 308), bc.note, WHITE, 15)
	else:
		# the one line, the status and the note: a column of at most 620 px under the status block (the middle of the screen stays free for the blobs)
		var y := 222.0
		var txt: String = s.line()
		var ls := _wrap(txt, 14, 600.0)
		draw_rect(Rect2(6, y - 14, 628, 20.0 * ls.size() + 8.0), Color(0.05, 0.15, 0.08, 0.8))
		for l in ls:
			_text(Vector2(14, y), l, GOOD, 14)
			y += 20.0
		y += 14.0
		var st := ""
		if not a.is_empty():
			st = "bonding with %s: %s    trust %d    J stops" % [w.name, s.status(bc, a, w), int(a.trust)]
		else:
			st = "N next style   J starts a bond (a grey-green wild blob, or a foe that yielded)"
			if START_HINT.has(s.id):
				st = "N next style   %s" % START_HINT[s.id]
		for l in _wrap("bond   %s   -   %s" % [s.id, st], 14, 610.0):
			_text(Vector2(14, y), l, WARN, 14)
			y += 20.0
		if a.is_empty() and START_HINT.has(s.id) and not (s.id == "gift" and bc.carried >= 0):
			var hw: float = hud.font.get_string_size(START_HINT[s.id], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_rect(Rect2(size.x * 0.5 - hw * 0.5 - 14, size.y - 230, hw + 28, 40), Color(0.04, 0.05, 0.09, 0.85))
			_text(Vector2(size.x * 0.5 - hw * 0.5, size.y - 202), START_HINT[s.id], Color(1.0, 0.9, 0.5), 22)
		if bc.note != "" and bc.note_t > 0.0:
			for l in _wrap(bc.note, 15, 610.0):
				_text(Vector2(14, y), l, WHITE, 15)
				y += 20.0
	if not a.is_empty():
		s.draw(self, bc, a, w)
		if s.has_method("draw_over"):
			s.draw_over(self, bc, a, w)
	elif s.id == "gift" and coach.is_empty():
		s.draw(self, bc, a, null)
	if sim.fight.state == "bonded":
		var msg := "BONDED in %.1f s: it is your friend now   (R restarts, G / B marks this)" % float(bc.last.get("seconds", 0.0))
		var wd: float = hud.font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_rect(Rect2(size.x * 0.5 - wd * 0.5 - 12, 60, wd + 24, 36), Color(0, 0, 0, 0.6))
		_text(Vector2(size.x * 0.5 - wd * 0.5, 86), msg, GOOD, 22)

## Over each wild or yielding blob: the mood word and, while a bond runs on it, the trust bar. (The ring is drawn in 3D by bond_view.gd.)
func _wild_labels(lab, bc) -> void:
	for b in bc.wild_blobs():
		var sp = hud._screen(Vector3(b.draw_pos.x, b.ground_y + 1.9 * b.r / 0.6 + 0.45, b.draw_pos.y))
		if sp == null:
			continue
		var col: Color = MOODS.get(b.mood, WHITE)
		var word: String = b.mood if b.mood != "" else "wild"
		var tw: float = hud.font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(Vector2(sp.x - tw * 0.5, sp.y - 52), word, col, 14)
		var at = bc.attempt_for(b)
		var cur = bc.ctrl.get("cursor", null)
		if at == null and bc.att.is_empty() and cur != null and bc.style_id == "copy" and (cur as Vector2).distance_to(b.pos) <= b.r + 0.8:
			var gt := "click to greet"
			var gw: float = hud.font.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_rect(Rect2(sp.x - gw * 0.5 - 8, sp.y - 96, gw + 16, 28), Color(0.05, 0.2, 0.1, 0.9))
			_text(Vector2(sp.x - gw * 0.5, sp.y - 76), gt, GOOD, 20)
		if at != null:
			var r := Rect2(sp.x - 45, sp.y - 80, 90, 9)
			bar(r, float(at.trust) / 100.0, Color(0.4, 0.9, 0.45) if float(at.trust) >= 99.0 else Color(0.95, 0.8, 0.3))
			var mt: float = bc.style().meter(bc, at, b)
			if mt >= 0.0:                                                                  # the calm <-> scared meter
				var mr := Rect2(sp.x - 45, sp.y - 66, 90, 8)
				hud.draw_rect(mr, Color(0, 0, 0, 0.75))
				hud.draw_rect(Rect2(mr.position + Vector2(1, 1), Vector2((mr.size.x - 2.0) * 0.5, mr.size.y - 2.0)), Color(0.3, 0.75, 0.4))
				hud.draw_rect(Rect2(mr.position + Vector2(mr.size.x * 0.5, 1), Vector2((mr.size.x - 2.0) * 0.5, mr.size.y - 2.0)), Color(0.8, 0.3, 0.25))
				hud.draw_rect(Rect2(mr.position.x + (mr.size.x - 4.0) * mt, mr.position.y - 3, 4, mr.size.y + 6), WHITE)
				_text(Vector2(mr.position.x - 34, mr.position.y + 9), "calm", Color(0.55, 1.0, 0.6), 11)
				_text(Vector2(mr.end.x + 4, mr.position.y + 9), "scared", Color(1.0, 0.55, 0.5), 11)
			var tt := "trust %d" % int(at.trust)
			_text(Vector2(sp.x - hud.font.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, sp.y - 84), tt, WHITE, 12)

## A scenario coach: the steps 1 - 2 - 3 with the one line to do now (and one that says what just happened).
func _coach(c: Dictionary) -> void:
	var R := Rect2(6, 208, 628, 76)
	draw_rect(R, Color(0.05, 0.12, 0.08, 0.88))
	for i in int(c.steps):
		var b := Rect2(R.position.x + 10.0 + float(i) * 34.0, R.position.y + 8.0, 28.0, 26.0)
		var cur: bool = int(c.step) == i + 1
		draw_rect(b, Color(1.0, 0.75, 0.25) if cur else (Color(0.25, 0.5, 0.3) if int(c.step) > i + 1 else Color(0.16, 0.18, 0.24)))
		_text(b.position + Vector2(9, 20), str(i + 1), Color(0.1, 0.1, 0.1) if cur else WHITE, 17)
	_text(R.position + Vector2(120, 28), str(c.title), Color(1.0, 0.85, 0.35), 18)
	var ls := _wrap(str(c.line), 15, 600.0)
	for j in ls.size():
		_text(R.position + Vector2(12, 52.0 + float(j) * 18.0), ls[j], WHITE, 15)
	if str(c.get("flash", "")) != "":
		var fl := _wrap(str(c.flash), 15, 600.0)
		draw_rect(Rect2(6, R.end.y + 2, 628, 20.0 * fl.size() + 6), Color(0.35, 0.1, 0.05, 0.9))
		for j in fl.size():
			_text(Vector2(14, R.end.y + 19.0 + float(j) * 20.0), fl[j], Color(1.0, 0.85, 0.5), 15)
	elif str(c.get("sub", "")) != "":
		_text(R.position + Vector2(12, 52.0 + float(ls.size()) * 18.0), str(c.sub), DIM, 13)

## A word over a creature that says why trust dropped.
func _pops(bc) -> void:
	for q in bc.pops:
		var b = bc.sim.blob_by_id(int(q.id))
		if b == null:
			continue
		var sp = hud._screen(Vector3(b.draw_pos.x, b.ground_y + 1.9 * b.r / 0.6 + 0.45, b.draw_pos.y))
		if sp == null:
			continue
		var a: float = clampf(float(q.t) / 0.4, 0.0, 1.0)
		var tw: float = hud.font.get_string_size(str(q.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_rect(Rect2(sp.x - tw * 0.5 - 6, sp.y - 134, tw + 12, 26), Color(0.35, 0.08, 0.05, 0.85 * a))
		_text(Vector2(sp.x - tw * 0.5, sp.y - 115), str(q.text), Color(1.0, 0.85, 0.5, a), 18)
