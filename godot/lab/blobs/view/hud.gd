extends Control
## The lab's 2D layer: status block (top left), blob labels and bars (projected from the 3D view), key lines (bottom), help page, kit picker, mark
## prompts, damage popups. Plain text; nothing animates on a key press (AGENTS.md UI motion). It only reads the lab.

const BondHud := preload("res://lab/blobs/view/bond_hud.gd")
const Standing := preload("res://lab/blobs/core/standing.gd")

var lab                        # blob_lab.gd
const Arena := preload("res://lab/blobs/core/arena_def.gd")
var font: Font
var scenario_rows: Array = []     # the rects of the scenario list rows (the lab hit-tests clicks against them)

const FS := 15
const FS_SMALL := 13
const BG := Color(0, 0, 0, 0.55)
const WHITE := Color(1, 1, 1)
const DIM := Color(0.8, 0.82, 0.85)
const GOOD := Color(0.55, 1.0, 0.6)
const WARN := Color(1.0, 0.8, 0.3)

func _ready() -> void:
	font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

## The screen size to lay out against. A scene run by a script (the evidence stills, the tests) has had no layout pass, so `size` is 0 and everything placed
## from the bottom (the mode line, the key lines) was drawn above the screen: that was the stage 2 "mode line does not show" bug.
func _sz() -> Vector2:
	return size if size.x >= 2.0 and size.y >= 2.0 else get_viewport_rect().size

func _text(p: Vector2, s: String, col := WHITE, size := FS) -> void:
	draw_string(font, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _text_w(s: String, size := FS) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _panel(r: Rect2) -> void:
	draw_rect(r, BG)

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if lab == null or lab.sim == null:
		return
	_vignette()
	_blob_labels()
	_standing()
	_player_bar()
	_popups()
	_open_cursor()
	_status_block()
	_experience_panel()
	_scenario_banner()
	_mode_line()
	_keys_line()
	_banner()
	BondHud.draw(self, lab)
	match lab.ui:
		"help": _help_page()
		"picker": _picker()
		"scenarios": _scenario_picker()
		"reasons": _reasons()
		"text": _text_entry()

func _status_block() -> void:
	var sim = lab.sim
	var x := 12.0
	var y := 22.0
	var lines: Array = []
	lines.append(["style  %s   (F1-F4, Tab)" % lab.style_label(), WHITE])
	lines.append(["mode   you: %s   foe: %s   (M, Shift+M)" % [lab.mode_label(), str(sim.config.foe_mode) if (sim.config.foe_mix as Array).is_empty() else ", ".join(sim.config.foe_mix)], DIM])
	lines.append(["foe    brain %s   kit %s   x%d   size %s (you %s)%s   friends %d" % [sim.config.foe_brain, sim.config.foe_kit, int(sim.config.n_foes), sim.config.foe_size, sim.config.player_size, "" if int(sim.config.n_foes) > 0 else " (none)", int(sim.config.n_friends)], DIM])
	var sl: String = sim.style.status(sim) if sim.style != null else ""
	if sl != "":
		lines.append([sl, WARN])
	lines.append(["counters %s (C)   hit pause %d ms   pushback %.1f m   impact %s (.)" % ["ON" if sim.counters_on else "off", sim.tuning.get_i("global.hit_pause_ms"), sim.tuning.get_f("global.pushback_m"), "ON" if sim.impact.on() else "off"], DIM])
	var w := 640.0
	var h := 22.0 * (lines.size() + 1) + 88.0               # covers the kit slots, the tune lines and the last mark line
	_panel(Rect2(x - 6, 4, w, h))
	for l in lines:
		_text(Vector2(x, y), l[0], l[1])
		y += 20.0
	# kit slots with cooldown fill
	var p = sim.player
	_text(Vector2(x, y + 6), "kit    %s" % sim.player.kit_id, WHITE)
	var sx := x + 120.0
	for i in 4:
		var id: String = p.kit[i]
		var r := Rect2(sx + float(i) * 128.0, y - 8, 120, 28)
		draw_rect(r, Color(0.12, 0.12, 0.15, 0.9))
		if id != "":
			var cdv := float(p.cd.get(id, 0.0))
			var total := maxf(float(sim.tuning.move(id).get("cooldown", 0)) * 0.1, 0.01)
			if cdv > 0.0:
				draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(cdv / total, 0.0, 1.0), r.size.y)), Color(0.5, 0.2, 0.2, 0.7))
			var active: bool = p.move == id
			if active:
				draw_rect(r, Color(1, 1, 1, 0.18))
		var label := "%d %s" % [i + 1, id if id != "" else "-"]
		_text(r.position + Vector2(6, 19), label, WHITE if id != "" else DIM, FS_SMALL + 1)
		if id != "" and not lab.sim.style.allows(id):
			_text(r.position + Vector2(6, 38), "not here", WARN, FS_SMALL - 1)
		elif id != "":
			var why: String = sim.can_start(p, id)
			if why != "" and why != "busy" and not why.begins_with("cooldown") and why != "no stamina" and why != "latched on":
				_text(r.position + Vector2(6, 38), why.left(15), WARN, FS_SMALL - 1)
	y += 36.0
	# numbers
	var key: String = lab.tune_key()
	if key != "":
		var dflt: float = sim.tuning.default_of(key)
		var cur: float = sim.tuning.get_f(key)
		var tail := "" if is_equal_approx(dflt, cur) else "   (default %s)" % _num(dflt)
		_text(Vector2(x, y + 14), "tune [ ] pick   - = change   0 reset   %s = %s%s" % [key, _num(cur), tail], WARN)
		_text(Vector2(x, y + 32), sim.tuning.note_of(key).left(110), DIM, FS_SMALL)
	if lab.last_mark != "":
		_text(Vector2(x, y + 50), lab.last_mark, GOOD, FS_SMALL + 1)

## The ONE line (two when it is long) that says how to use the mode you are in right now: keys and state. Bottom of the screen, above the style's keys.
func _mode_line() -> void:
	var sim = lab.sim
	var p = sim.player
	if p == null:
		return
	var text: String = sim.mcall(sim.mode_of(p), "line", [sim, p], "")
	if text == "":
		return
	var parts: Array = []
	var words := text.split(" ")
	var cur := ""
	for w in words:
		if _text_w(cur + " " + w, FS_SMALL + 2) > _sz().x - 60.0 and cur != "":
			parts.append(cur)
			cur = w
		else:
			cur = (cur + " " + w) if cur != "" else w
	parts.append(cur)
	var kh: float = 20.0 * float(lab.hint_lines().size()) + 14.0
	var h := 22.0 * parts.size() + 8.0
	var y0 := _sz().y - kh - 6.0 - h - 6.0
	_panel(Rect2(8, y0, _sz().x - 16, h))
	var col := WARN if p.under or p.z > 0.1 else WHITE
	for i in parts.size():
		_text(Vector2(16, y0 + 19.0 + 22.0 * float(i)), parts[i], col, FS_SMALL + 2)

## The experience on screen: its name, its three lines, what each rule is doing right now (top right), and the last result card (Enter hides it).
func _experience_panel() -> void:
	var sim = lab.sim
	if sim.exp_id == "":
		return
	var e: Dictionary = lab.data.experiences.get(sim.exp_id, {})
	var rows: Array = []                                         # [text, colour, size]
	if sim.scenario_id != "":
		var order: Array = lab.data.scenario_order
		rows.append(["SCENARIO %d / %d   %s" % [order.find(sim.scenario_id) + 1, order.size(), sim.scenario_id.to_upper()], WHITE, FS + 3])
		for w in _wrap("Goal: " + str(sim.scenario.get("goal", "")), 66):
			rows.append([w, GOOD, FS_SMALL + 1])
	else:
		rows.append(["EXPERIENCE  %s" % str(e.get("title", sim.exp_id)).to_upper(), WHITE, FS + 3])
	for l in e.get("lines", []):
		for w in _wrap(str(l), 66):
			rows.append([w, DIM, FS_SMALL + 1])
	var rl: Array = []
	for r in sim.rules_on():
		rl.append_array(r.hud_lines(sim))
	if not rl.is_empty():
		rows.append(["", DIM, FS_SMALL])
		for l in rl:
			for w in _wrap(str(l), 66):
				rows.append([w, WARN, FS_SMALL + 1])
	var w := 560.0
	var h := 8.0
	for r in rows:
		h += 20.0 if int(r[2]) <= FS_SMALL + 1 else 26.0
	var x := _sz().x - w - 10.0
	_panel(Rect2(x - 6, 4, w, h))
	var y := 24.0
	for r in rows:
		_text(Vector2(x, y), str(r[0]), r[1], int(r[2]))
		y += 20.0 if int(r[2]) <= FS_SMALL + 1 else 26.0
	if lab.card_shown:
		var cl: Array = lab.card_lines(sim.last_card)
		var cw := 560.0
		var ch := 30.0 + 20.0 * cl.size() * 1.0
		var cy := h + 12.0
		_panel(Rect2(x - 6, cy, cw, ch + 22.0))
		_text(Vector2(x, cy + 20.0), "LAST FIGHT  (Enter hides)", GOOD, FS_SMALL + 1)
		var yy := cy + 42.0
		for l in cl:
			for ww in _wrap(str(l), 70):
				_text(Vector2(x, yy), ww, WHITE, FS_SMALL)
				yy += 18.0

## The scenario's one-line goal, large in the middle of the screen for the first 7 s of a fight (the name and the goal stay in the experience panel).
func _scenario_banner() -> void:
	var sim = lab.sim
	if sim.scenario_id == "" or sim.fight.t >= 7.0 or sim.fight.state != "on":
		return
	var order: Array = lab.data.scenario_order
	var title := "%d / %d   %s" % [order.find(sim.scenario_id) + 1, order.size(), sim.scenario_id.to_upper()]
	var goal: String = str(sim.scenario.get("goal", ""))
	var a := clampf((7.0 - sim.fight.t) / 1.0, 0.0, 1.0)
	var vs := _sz()
	var w: float = minf(maxf(_text_w(goal, 21), _text_w(title, 26)) + 40.0, vs.x - 40.0)
	var r := Rect2(vs.x * 0.5 - w * 0.5, vs.y * 0.46, w, 78)
	draw_rect(r, Color(0, 0, 0, 0.6 * a))
	_text(Vector2(r.position.x + 20, r.position.y + 30), title, Color(GOOD, a), 26)
	_text(Vector2(r.position.x + 20, r.position.y + 62), goal, Color(1, 1, 1, a), 21)

## ` : the list of scenarios (a click or the number starts one; Enter starts the marked row; Esc closes).
## The rows of the list (also what a click is tested against): the panel, then one rect per scenario.
func layout_scenarios() -> Rect2:
	var order: Array = lab.data.scenario_order
	var vs := _sz()
	var w := minf(vs.x - 80.0, 1100.0)
	var rh := 30.0
	var h := rh * order.size() + 70.0
	var x := vs.x * 0.5 - w * 0.5
	var y := maxf(vs.y * 0.5 - h * 0.5, 40.0)
	scenario_rows = []
	for i in order.size():
		scenario_rows.append(Rect2(x + 8, y + 40 + rh * i, w - 16, rh - 2))
	return Rect2(x, y, w, h)

func _scenario_picker() -> void:
	var order: Array = lab.data.scenario_order
	var vs := _sz()
	var panel := layout_scenarios()
	draw_rect(Rect2(0, 0, vs.x, vs.y), Color(0, 0, 0, 0.45))
	_panel(panel)
	_text(Vector2(panel.position.x + 16, panel.position.y + 26), "SCENARIOS   click or press the number   Up / Down + Enter   Esc closes   (F12 next, Shift+F12 previous)", GOOD, FS + 1)
	for i in order.size():
		var id: String = str(order[i])
		var e: Dictionary = lab.data.experiences.get(lab.data.exp_for(id), {})
		var r: Rect2 = scenario_rows[i]
		var here: bool = id == lab.sim.scenario_id
		draw_rect(r, Color(0.25, 0.4, 0.3, 0.85) if i == lab.picker_i else (Color(0.15, 0.2, 0.3, 0.8) if here else Color(0.1, 0.1, 0.13, 0.7)))
		_text(Vector2(r.position.x + 8, r.position.y + 20), "%s  %s%s" % ["0" if i == 9 else str(i + 1), id, "  (now)" if here else ""], WHITE, FS)
		_text(Vector2(r.position.x + 220, r.position.y + 20), str(e.get("goal", "")).left(110), DIM, FS_SMALL)

func _wrap(s: String, n: int) -> Array:
	var out: Array = []
	var cur := ""
	for word in s.split(" "):
		if cur != "" and cur.length() + 1 + word.length() > n:
			out.append(cur)
			cur = word
		else:
			cur = (cur + " " + word) if cur != "" else word
	if cur != "":
		out.append(cur)
	return out

func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.2f" % v

func _keys_line() -> void:
	var lines: Array = lab.hint_lines()
	var h := 20.0 * lines.size() + 14.0
	var vs := _sz()
	_panel(Rect2(8, vs.y - h - 6, vs.x - 16, h))
	var y := vs.y - h + 14.0
	for i in lines.size():
		_text(Vector2(16, y), str(lines[i]), WHITE if i < lines.size() - 2 else DIM, FS_SMALL + 1 if i < lines.size() - 2 else FS_SMALL)
		y += 20.0

## The result panel when a fight ends: the plain line, the one reason (core/standing.gd words), the numbers' source, and the buttons.
## `layout_card()` returns what the lab hit-tests a click against: [{id, rect, text}].
func layout_card() -> Array:
	var sim = lab.sim
	var out: Array = []
	if sim.fight.state != "won" and sim.fight.state != "lost":
		return out
	var vs := _sz()
	var w := 560.0
	var x := 12.0
	var y := 262.0
	var ids: Array = [["retry", "Retry  (R)"], ["stronger", "Get stronger"]] if sim.fight.state == "lost" else [["retry", "Again  (R)"]]
	if sim.fight.state == "lost" and sim.scenario_id == "titan_angry":                  # a calm creature would not help here: try again only
		ids = [["retry", "Try again  (R)"]]
	for i in ids.size():
		var bw := 250.0 if ids.size() == 2 else 200.0
		out.append({"id": ids[i][0], "text": ids[i][1], "rect": Rect2(x + 20.0 + float(i) * (bw + 20.0), y + 128.0, bw, 40.0)})
	return out

func _banner() -> void:
	var sim = lab.sim
	if sim.fight.state != "won" and sim.fight.state != "lost":
		return
	var won: bool = sim.fight.state == "won"
	var c: Dictionary = sim.last_card
	var vs := _sz()
	var w := 560.0
	var x := 12.0
	var y := 262.0                                              # left, under the status block: clear of the right-hand panels, the player and the key lines
	_panel(Rect2(x, y, w, 182))
	var lead := str(c.get("lead", "You won" if won else "You need to get stronger"))
	_text(Vector2(x + 20, y + 40), lead, GOOD if won else Color(1.0, 0.6, 0.45), 30)
	var rs: Array = _wrap(str(c.get("reason", "")), 56)
	for i in rs.size():
		_text(Vector2(x + 20, y + 72.0 + float(i) * 24.0), str(rs[i]), WHITE, 20)
	_text(Vector2(x + w - 150, y + 24), "%s %.1f s" % ["WON" if won else "LOST", float(sim.fight.t)], DIM, FS_SMALL)
	_text(Vector2(x + 20, y + 118), "R restarts   G / B marks this fight", DIM, FS_SMALL)
	for b in layout_card():
		var r: Rect2 = b.rect
		var hot: bool = r.has_point(get_local_mouse_position())
		draw_rect(r, Color(0.25, 0.45, 0.3, 0.95) if hot else Color(0.16, 0.22, 0.28, 0.95))
		draw_rect(r, Color(0.7, 0.8, 0.75, 0.6), false, 1.0)
		var tw := _text_w(str(b.text), 18)
		_text(Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + 27), str(b.text), WHITE, 18)

## A strength mark over every foe (1-5 pips or a skull) and, for the foe under the mouse, its word (easy, even, tough, deadly).
func _standing() -> void:
	var sim = lab.sim
	if sim.fight.state != "on":
		return
	var marks: Array = Standing.marks(sim)
	for m in marks:
		var b = sim.blob_by_id(int(m.id))
		if b == null or (b.under and sim.tuning.get_i("dig.foe_mound") == 0):
			continue
		var sp = _screen(Vector3(b.draw_pos.x, b.ground_y + b.z + 1.9 * b.r / 0.6 + 0.7, b.draw_pos.y))
		if sp == null:
			continue
		var col := _pip_col(int(m.pips), bool(m.skull))
		sp = Vector2(sp.x, maxf(sp.y, 292.0))                                            # a foe far up the screen keeps its mark below the top panels
		if bool(m.skull):
			var c := Vector2(sp.x, sp.y - 62)
			draw_circle(c, 10.0, Color(0.95, 0.95, 0.95))
			draw_rect(Rect2(c.x - 5, c.y + 6, 10, 7), Color(0.95, 0.95, 0.95))
			draw_circle(c + Vector2(-4, -1), 2.6, Color(0.15, 0.05, 0.05))
			draw_circle(c + Vector2(4, -1), 2.6, Color(0.15, 0.05, 0.05))
			draw_line(c + Vector2(-2, 9), c + Vector2(-2, 13), Color(0.15, 0.05, 0.05), 1.5)
			draw_line(c + Vector2(2, 9), c + Vector2(2, 13), Color(0.15, 0.05, 0.05), 1.5)
		else:
			for i in 5:
				var r := Rect2(sp.x - 33.0 + float(i) * 14.0, sp.y - 66, 11, 11)
				draw_rect(r, col if i < int(m.pips) else Color(0.12, 0.12, 0.15, 0.8))
				draw_rect(r, Color(0, 0, 0, 0.8), false, 1.0)
		if int(m.id) == int(lab.hover_foe):
			var mp := get_local_mouse_position()
			var word: String = str(m.word)
			var ww := _text_w(word, 20)
			draw_rect(Rect2(mp.x + 14, mp.y - 30, ww + 14, 28), Color(0, 0, 0, 0.7))
			_text(Vector2(mp.x + 21, mp.y - 9), word, col, 20)

static func _pip_col(pips: int, skull: bool) -> Color:
	if skull or pips >= 5:
		return Color(1.0, 0.3, 0.25)
	return [Color(0.5, 0.9, 0.5), Color(0.75, 0.9, 0.4), Color(1.0, 0.8, 0.3), Color(1.0, 0.55, 0.25)][clampi(pips - 1, 0, 3)]

func _screen(p: Vector3) -> Variant:
	var cam: Camera3D = lab.cam
	if cam == null or cam.is_position_behind(p):
		return null
	return cam.unproject_position(p)

func _blob_labels() -> void:
	var sim = lab.sim
	var order: Array = sim.blobs.filter(func(x): return x.alive) + sim.blobs.filter(func(x): return not x.alive)       # the living are placed first
	var placed: Array = []                                         # label boxes already drawn this frame: a later one moves down so none overlap (and none runs into the panels above)
	for b in order:
		if b.under and b.team == "foe" and b.alive and sim.tuning.get_i("dig.foe_mound") == 0:
			continue                                                # a hidden foe: nothing to see
		var top := Vector3(b.draw_pos.x, b.ground_y + b.z + 1.9 * b.r / 0.6 + 0.45, b.draw_pos.y)
		var sp = _screen(top)
		if sp == null:
			continue
		var base := Vector2(sp)
		var found := false
		for dx in [0.0, -150.0, 150.0]:                                          # the nearest free spot, kept between the top panels and the key lines
			for dy in [0.0, -28.0, 28.0, -56.0, 56.0, -84.0, 84.0]:
				var box := Rect2(base.x + dx - 90.0, base.y + dy - 54.0, 180.0, 58.0)
				var hit := box.position.y < 205.0 or box.end.y > _sz().y - 260.0
				for q in placed:
					if box.intersects(q):
						hit = true
				if not hit and not found:
					sp = base + Vector2(dx, dy)
					found = true
		if not found:
			if not b.alive:
				continue                                              # a fallen blob's label is dropped rather than printed over another
			sp = base
		placed.append(Rect2(sp.x - 90.0, sp.y - 54.0, 180.0, 58.0))
		var w := 70.0
		var bar := Rect2(sp.x - w * 0.5, sp.y - 12, w, 7)
		if _fx_on():
			_hp_bar(bar, b, 1.0)
		else:
			draw_rect(bar, Color(0, 0, 0, 0.7))
			var f := clampf(b.hp / b.hp_max, 0.0, 1.0)
			draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2((w - 2) * f, 5)), b.color().lightened(0.25) if b.alive else Color(0.3, 0.3, 0.3))
		if b == sim.player and sim.tuning.get_i("global.stamina_on") == 1:
			draw_rect(Rect2(sp.x - w * 0.5, sp.y - 4, w * clampf(b.stamina / 100.0, 0.0, 1.0), 3), Color(0.95, 0.85, 0.3))
		var tag = b.name
		if not b.alive:
			tag += " (down)"
		elif b.move != "":
			tag += "  %s %s" % [b.move, ["", "wind-up", "ACTIVE", "recover"][b.phase]]
		elif b.stagger > 0.0:
			tag += "  staggered"
		elif b.stun > 0.0:
			tag += "  stunned"
		elif b.down > 0.0:
			tag += "  knocked down"
		elif b.fear > 0.0:
			tag += "  afraid"
		for r in sim.rules_on():
			tag += r.tag(sim, b)
		if b.alive and sim.impact.on() and sim.impact.opening_left(b) > 0.0:
			tag += "  OPEN %.1f" % sim.impact.opening_left(b)
		if b.burn > 0.0:
			tag += "  burning"
		if b.bleed > 0.0:
			tag += "  bleeding"
		if b.slow > 0.0:
			tag += "  slowed"
		var tw := _text_w(tag, FS_SMALL)
		_text(Vector2(sp.x - tw * 0.5, sp.y - 18), tag, WHITE, FS_SMALL)
		if b.alive:
			var st: String = sim.mcall(sim.mode_of(b), "status", [sim, b], "")
			if st != "":
				var sw := _text_w(st, FS_SMALL)
				_text(Vector2(sp.x - sw * 0.5, sp.y + 15), st, Color(0.7, 0.95, 1.0) if b.under else WARN, FS_SMALL)
			if b.z > 0.3 and st == "":
				var hs := "%.1f m up" % b.z
				_text(Vector2(sp.x - _text_w(hs, FS_SMALL) * 0.5, sp.y + 15), hs, WARN, FS_SMALL)
			var onbr: int = int(b.ms.get("on", -1))
			if b.ms.has("bal") and onbr >= 0 and not bool(b.ms.get("air", false)):    # the balance bar of a blob on a branch: a marker between the limits
				var bw := 70.0
				var by: float = sp.y + 26.0
				draw_rect(Rect2(sp.x - bw * 0.5, by, bw, 6), Color(0, 0, 0, 0.7))
				var wide: bool = float(Arena.BRANCHES[onbr].w) >= sim.tuning.get_f("canopy.wide_m")
				var bal := clampf(float(b.ms.bal), -1.0, 1.0)
				draw_rect(Rect2(sp.x - 1, by - 1, 2, 8), Color(1, 1, 1, 0.5))
				draw_rect(Rect2(sp.x + bal * (bw * 0.5) - 3, by - 1, 6, 8), GOOD if absf(bal) < 0.5 else (WARN if absf(bal) < 0.8 else Color(1, 0.4, 0.4)) if not wide else Color(0.6, 0.6, 0.7))
		if b.alive:
			for r in sim.rules_on():
				r.blob_hud(self, sim, b, sp)
		if b.alive and b.team == "friend" and bool(b.brain_mem.get("resting", false)):         # a friend in trouble: a pulsing red "!" over it
			var pz := 26 + int(6.0 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)))
			_text(Vector2(sp.x - _text_w("!", pz) * 0.5, sp.y - 52), "!", Color(1.0, 0.25, 0.2), pz)
		if b.msg_t > 0.0 and b.msg != "":
			var mw := _text_w(b.msg, FS_SMALL + 1)
			_text(Vector2(sp.x - mw * 0.5, sp.y - 34), b.msg, WARN, FS_SMALL + 1)

## Fix 1: the cursor over an open foe says so (a gold word and a ring at the mouse), so the free hit is not missed.
func _open_cursor() -> void:
	if not _fx_on() or lab.cam == null:
		return
	var sim = lab.sim
	var cur = lab._cursor_ground()
	if cur == null:
		return
	for e in sim.enemies_of(sim.player):
		if e.alive and sim.impact.opening_left(e) > 0.0 and (e.pos - (cur as Vector2)).length() <= e.r + sim.tuning.get_f("pointer.pick_m") + 0.6:
			var mp := get_viewport().get_mouse_position()
			draw_arc(mp, 20.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.15), 3.0)
			_text(mp + Vector2(26, 6), "OPEN: free heavy hit", Color(1.0, 0.82, 0.15), FS + 1)
			return

func _popups() -> void:
	for p in lab.popups:
		var life: float = float(p.get("life", 0.9))
		var k: float = clampf(float(p.age) / life, 0.0, 1.0)
		var rise: float = 1.6 * (1.0 - pow(1.0 - k, 2.0)) if life < 0.89 else float(p.age) * 1.2        # impact numbers rise with an ease-out and fade over the last 40 %
		var sp = _screen(Vector3(p.pos.x, float(p.get("h", 2.2)) + rise, p.pos.y))
		if sp == null:
			continue
		var col: Color = p.color
		col.a = clampf(1.0 - p.age / life, 0.0, 1.0) if life >= 0.89 else clampf((1.0 - k) / 0.4, 0.0, 1.0)
		var size := int(p.get("size", 18))
		_text(sp + Vector2(-_text_w(str(p.text), size) * 0.5, -10), p.text, col, size)

# ---- the reacting HUD (impact pass, brief C13 and C14) ------------------------------------------------------------------------------

func _fx_on() -> bool:
	return lab.fx != null and lab.fx.on()

## A health bar that reacts: the lost chunk stays white then drains, the bar shakes on a heavy hit, a low bar pulses.
func _hp_bar(bar: Rect2, b, k: float) -> void:
	var st: Dictionary = lab.fx.bar_state(b)
	var r := Rect2(bar.position + Vector2(float(st.shake) * k, 0), bar.size)
	draw_rect(r, Color(0, 0, 0, 0.7))
	var inner := Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2))
	if float(st.trail) > float(st.frac):
		draw_rect(Rect2(inner.position + Vector2(inner.size.x * float(st.frac), 0), Vector2(inner.size.x * (float(st.trail) - float(st.frac)), inner.size.y)), Color(1, 1, 1, 0.95))
	var col: Color = b.color().lightened(0.25) if b.alive else Color(0.3, 0.3, 0.3)
	if bool(st.low):
		col = col.lerp(Color(1, 0.2, 0.2), float(st.pulse))
		draw_rect(r.grow(2.0), Color(1, 0.3, 0.3, 0.35 + 0.5 * float(st.pulse)), false, 2.0)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * float(st.frac), inner.size.y)), col)

## Your own bar: large, bottom centre, above the key lines, with the hit counter.
func _player_bar() -> void:
	if not _fx_on():
		return
	var p = lab.sim.player
	if p == null:
		return
	var vs := _sz()
	var kh: float = 20.0 * float(lab.hint_lines().size()) + 14.0
	var mode_h := 0.0
	var mt: String = lab.sim.mcall(lab.sim.mode_of(p), "line", [lab.sim, p], "")
	if mt != "":
		mode_h = 56.0
	var w := 460.0
	var bar := Rect2(vs.x * 0.5 - w * 0.5, vs.y - kh - mode_h - 52.0, w, 20.0)
	_hp_bar(bar, p, 1.6)
	var hp_txt := "%d / %d" % [int(ceil(maxf(p.hp, 0.0))), int(p.hp_max)]
	_text(Vector2(bar.position.x + 8, bar.position.y + 15), hp_txt, WHITE, FS_SMALL)
	var combo: int = lab.sim.impact.combo
	if combo >= 2:
		var pop: float = clampf(1.0 - lab.fx.combo_pop / 0.15, 0.0, 1.0)
		var size := int(24.0 + 8.0 * pop)
		_text(Vector2(bar.end.x + 14, bar.position.y + 20), "x%d" % combo, Color(1.0, 0.9, 0.3), size)

## Low health (under impact.vignette_hp): the screen edge reddens.
func _vignette() -> void:
	if not _fx_on():
		return
	var a: float = lab.fx.vignette()
	if a <= 0.0:
		return
	var s := _sz()
	var d := 140.0
	var c0 := Color(0.85, 0.05, 0.05, a)
	var c1 := Color(0.85, 0.05, 0.05, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, d), Vector2(0, d)]), PackedColorArray([c0, c0, c1, c1]))
	draw_polygon(PackedVector2Array([Vector2(0, s.y - d), Vector2(s.x, s.y - d), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([c1, c1, c0, c0]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(d, 0), Vector2(d, s.y), Vector2(0, s.y)]), PackedColorArray([c0, c1, c1, c0]))
	draw_polygon(PackedVector2Array([Vector2(s.x - d, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x - d, s.y)]), PackedColorArray([c1, c0, c0, c1]))

func _help_page() -> void:
	draw_rect(Rect2(Vector2.ZERO, _sz()), Color(0, 0, 0, 0.72))          # the screen behind is dimmed so its text does not show through the page
	var r := Rect2(_sz().x * 0.5 - 620, 8, 1240, _sz().y - 16)
	draw_rect(r, Color(0.05, 0.06, 0.1, 1.0))
	var y := r.position.y + 24.0
	var x := r.position.x + 16.0
	var lines: Array = ["BLOB LAB - keys (the same table is in godot/lab/blobs/README.md)",
		"Move: WASD (camera relative)  Shift/Ctrl sprint  Alt walk.  Camera: right-drag orbit, wheel zoom, middle click or Home behind you",
		"Style: F1 duel  F2 melee  F3 target  F4 softlock  Tab next.   Kit: K, Shift+K foe kit, U custom picker.   Foes: O brain  P add  Shift+P remove",
		"  I friend  Shift+I foe in the next mode  Z foe size  Shift+Z your size  C counters  R restart  T target  F hold lock (softlock)",
		"Attacks: 1 2 3 4 (the kit's slots).  Duel: Q / E dodge.  Melee, softlock: Space dash.   [ ] pick a number, - = change, 0 reset, F5 save, F9 load",
		"Modes: M yours (ground fly canopy dig swim climb), Shift+M the foes'.  The line above the keys says how to use the mode you are in.",
		"  A mode that names a key owns it: Space = take off / climb / jump / stick (fly, canopy, climb): then Space is not a dash.  X = down / dig / dive / let go / step off.",
		"  Q / E = lean in canopy: then they are not the duel dodge.   fly: run, then Space.  canopy: hold Space at the trunk.  dig: X on the brown disc.  swim: X in the pond.",
		"Bonding: N bond style (off song mirror gift playfight), J start / stop a bond with the nearest wild blob (grey-green) or a foe that yielded.",
		"  While a bond runs its keys win: song 1 2 (L guide), mirror 1 2 3 Q E, gift E near the food, playfight none.  Before it runs, and for other keys, they do not.",
		"  You can bond only on the ground: in the air, dug in, under water or on a wall the screen says why.  Fly mode landed is fine.",
		"Experiences (whole fights): F6 duelist  F7 brawler  F8 hunter  F10 pack leader  F11 jaws; Shift+Tab next; F5 saves the fight as a new one.  ` = the scenario list (10 scenarios), F12 / Shift+F12 = next / previous scenario.",
		"  Enter shows / hides the result card of the last fight (also in user://blob_lab/fights.jsonl).  Pack leader: 5 all on my target, 6 back to me.  Jaws: hold 1 to latch, let go before the throw, X shakes a small foe.",
		"Pointer (the scenarios): click a foe = attack it, click the ground = lunge there (F: lunge / spit / leap), right click = move, middle drag = camera.  7 cursor aims, 8 hold to charge, 9 swipe.",
		"  . (period) = impact pass on / off: hit-stop, knockback, squash, flash, damage numbers, shake, sounds, foes that step back, the wedge, the opening after you lunge out of it, the reacting health bars.",
		"Marks: G good  B off (then 1..6, Enter; the reasons are the bond's while a bond style is on)  V cannot tell  Y a few words.  Esc closes this page, or quits.",
		"", "Right now:"]
	for l in lab.hint_lines():
		lines.append("  " + str(l))
	lines.append("")
	lines.append("A blob swells and the shape of its attack is drawn on the ground in yellow while it winds up. Red = foe, blue = you, green = friend, grey-green = wild.")
	lines.append("Marks go to user://blob_lab/marks.jsonl. python3 tools/lab/blob_marks.py stats prints the tables.")
	for i in lines.size():
		_text(Vector2(x, y), str(lines[i]), WHITE if i == 0 else (GOOD if str(lines[i]) == "Right now:" else DIM), FS + 2 if i == 0 else FS_SMALL)
		y += 19.0

func _picker() -> void:
	var r := Rect2(_sz().x * 0.5 - 300, 90, 600, 470)
	draw_rect(r, Color(0.05, 0.06, 0.1, 0.92))
	var x := r.position.x + 16.0
	var y := r.position.y + 26.0
	_text(Vector2(x, y), "CUSTOM KIT  - Up/Down choose a move, 1-4 puts it in that slot, Backspace empties the slot, U or Esc closes", WHITE, FS_SMALL + 1)
	y += 24.0
	var kit: Array = lab.sim.data.kits["custom"]
	for i in 4:
		_text(Vector2(x, y), "slot %d: %s" % [i + 1, kit[i] if kit[i] != "" else "-"], WARN)
		y += 20.0
	y += 8.0
	for i in lab.sim.data.move_order.size():
		var id: String = lab.sim.data.move_order[i]
		var m: Dictionary = lab.sim.tuning.move(id)
		var sel: bool = i == lab.picker_i
		if sel:
			draw_rect(Rect2(x - 6, y - 15, 560, 19), Color(1, 1, 1, 0.14))
		_text(Vector2(x, y), "%-14s w%d a%d r%d  reach %.1f  dmg %d  %s" % [id, m.windup, m.active, m.recovery, m.reach, m.damage, m.role], WHITE if sel else DIM, FS_SMALL)
		y += 19.0

func _reasons() -> void:
	var r := Rect2(_sz().x * 0.5 - 330, _sz().y * 0.5 - 70, 660, 130)
	draw_rect(r, Color(0.05, 0.06, 0.1, 0.92))
	var x := r.position.x + 14.0
	var y := r.position.y + 26.0
	_text(Vector2(x, y), "OFF - why?  press the numbers, then Enter  (Esc cancels)", WHITE)
	y += 30.0
	var why: Array = lab.why_list()
	var line := ""
	for i in why.size():
		var on: bool = (i + 1) in lab.why_sel
		line += "%s%d %s    " % ["[x] " if on else "[ ] ", i + 1, why[i]]
		if i == 2:
			_text(Vector2(x, y), line, GOOD if (1 in lab.why_sel or 2 in lab.why_sel or 3 in lab.why_sel) else WHITE, FS_SMALL + 1)
			y += 24.0
			line = ""
	_text(Vector2(x, y), line, WHITE, FS_SMALL + 1)

func _text_entry() -> void:
	var r := Rect2(_sz().x * 0.5 - 330, _sz().y * 0.5 - 50, 660, 90)
	draw_rect(r, Color(0.05, 0.06, 0.1, 0.92))
	_text(r.position + Vector2(14, 26), "A FEW WORDS (Enter saves, Esc cancels):", WHITE)
	_text(r.position + Vector2(14, 58), lab.text_buf + "_", WARN, FS + 2)
