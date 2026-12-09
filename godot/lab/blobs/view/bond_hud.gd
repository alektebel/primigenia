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
	h.size = hud_node.size
	h._all(lab)

func _all(lab) -> void:
	var sim = lab.sim
	var bc = sim.bonding
	var s = bc.style()
	if s == null:
		return
	_wild_labels(lab, bc)
	var a: Dictionary = bc.att
	var w = sim.blob_by_id(int(a.wild)) if not a.is_empty() else null
	# the one line (top, under the status block) and the status
	var y := 208.0
	var txt: String = s.line()
	var tw: float = hud.font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(6, y - 18, minf(tw + 24.0, size.x - 12.0), 26), Color(0.05, 0.15, 0.08, 0.8))
	_text(Vector2(14, y), txt, GOOD, 14)
	var st := ""
	if not a.is_empty():
		st = "bonding with %s: %s    trust %d    J stops" % [w.name, s.status(bc, a, w), int(a.trust)]
	else:
		st = "N next style   J starts a bond with the nearest wild blob (the grey-green one, or a foe that yielded)"
	_text(Vector2(14, y + 26), "bond   %s   -   %s" % [s.id, st], WARN, 14)
	if bc.note != "" and bc.note_t > 0.0:
		_text(Vector2(14, y + 48), bc.note, WHITE, 15)
	if not a.is_empty():
		s.draw(self, bc, a, w)
	elif s.id == "gift":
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
		_text(Vector2(sp.x - tw * 0.5, sp.y - 80), word, col, 14)
		var at = bc.attempt_for(b)
		if at != null:
			var r := Rect2(sp.x - 45, sp.y - 58, 90, 9)
			bar(r, float(at.trust) / 100.0, Color(0.4, 0.9, 0.45) if float(at.trust) >= 99.0 else Color(0.95, 0.8, 0.3))
			var tt := "trust %d" % int(at.trust)
			_text(Vector2(sp.x - hud.font.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, sp.y - 63), tt, WHITE, 12)
