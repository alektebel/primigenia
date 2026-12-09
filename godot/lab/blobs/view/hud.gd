extends Control
## The lab's 2D layer: status block (top left), blob labels and bars (projected from the 3D view), key lines (bottom), help page, kit picker, mark
## prompts, damage popups. Plain text; nothing animates on a key press (AGENTS.md UI motion). It only reads the lab.

const BondHud := preload("res://lab/blobs/view/bond_hud.gd")

var lab                        # blob_lab.gd
var font: Font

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
	_blob_labels()
	_popups()
	_status_block()
	_keys_line()
	_banner()
	BondHud.draw(self, lab)
	match lab.ui:
		"help": _help_page()
		"picker": _picker()
		"reasons": _reasons()
		"text": _text_entry()

func _status_block() -> void:
	var sim = lab.sim
	var x := 12.0
	var y := 22.0
	var lines: Array = []
	lines.append(["style  %s   (F1 duel  F2 melee  F3 target  F4 softlock, Tab cycles)" % lab.style_label(), WHITE])
	lines.append(["mode   %s" % lab.mode_label(), DIM])
	lines.append(["foe    brain %s   kit %s   x%d   size %s (you %s)%s   friends %d" % [sim.config.foe_brain, sim.config.foe_kit, int(sim.config.n_foes), sim.config.foe_size, sim.config.player_size, "" if int(sim.config.n_foes) > 0 else " (none)", int(sim.config.n_friends)], DIM])
	lines.append(["counters %s (C)   hit pause %d ms   pushback %.1f m" % ["ON" if sim.counters_on else "off", sim.tuning.get_i("global.hit_pause_ms"), sim.tuning.get_f("global.pushback_m")], DIM])
	var w := 640.0
	var h := 22.0 * (lines.size() + 1) + 70.0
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

func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.2f" % v

func _keys_line() -> void:
	var lines: Array = lab.style.help()
	var base := "K kit  Shift+K foe kit  O foe brain  P/Shift+P foes  I friend  Z foe size (Shift+Z yours)  M mode  C counters  R restart  N bond style  J bond  F5 save pick  G good  B off  V cannot tell  Y words  ? help"
	var h := 20.0 * (lines.size() + 1) + 10.0
	var vs := size
	_panel(Rect2(8, vs.y - h - 6, vs.x - 16, h))
	var y := vs.y - h + 14.0
	for l in lines:
		_text(Vector2(16, y), str(l), WHITE, FS_SMALL + 1)
		y += 20.0
	_text(Vector2(16, y), base, DIM, FS_SMALL)

func _banner() -> void:
	var sim = lab.sim
	if sim.fight.state == "won" or sim.fight.state == "lost":
		var s := "WON in %.1f s" % sim.fight.t if sim.fight.state == "won" else "LOST"
		s += "   (R restarts, G / B marks this)"
		var w := _text_w(s, 22)
		_panel(Rect2(size.x * 0.5 - w * 0.5 - 12, 60, w + 24, 36))
		_text(Vector2(size.x * 0.5 - w * 0.5, 86), s, GOOD if sim.fight.state == "won" else Color(1, 0.5, 0.5), 22)

func _screen(p: Vector3) -> Variant:
	var cam: Camera3D = lab.cam
	if cam == null or cam.is_position_behind(p):
		return null
	return cam.unproject_position(p)

func _blob_labels() -> void:
	var sim = lab.sim
	for b in sim.blobs:
		var top := Vector3(b.draw_pos.x, b.ground_y + 1.9 * b.r / 0.6 + 0.45, b.draw_pos.y)
		var sp = _screen(top)
		if sp == null:
			continue
		var w := 70.0
		var bar := Rect2(sp.x - w * 0.5, sp.y - 12, w, 7)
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
		if b.burn > 0.0:
			tag += "  burning"
		if b.bleed > 0.0:
			tag += "  bleeding"
		if b.slow > 0.0:
			tag += "  slowed"
		var tw := _text_w(tag, FS_SMALL)
		_text(Vector2(sp.x - tw * 0.5, sp.y - 18), tag, WHITE, FS_SMALL)
		if b.msg_t > 0.0 and b.msg != "":
			var mw := _text_w(b.msg, FS_SMALL + 1)
			_text(Vector2(sp.x - mw * 0.5, sp.y - 34), b.msg, WARN, FS_SMALL + 1)

func _popups() -> void:
	for p in lab.popups:
		var sp = _screen(Vector3(p.pos.x, 2.2 + p.age * 1.2, p.pos.y))
		if sp == null:
			continue
		var col: Color = p.color
		col.a = clampf(1.0 - p.age / 0.9, 0.0, 1.0)
		_text(sp + Vector2(-10, -30), p.text, col, 18)

func _help_page() -> void:
	var r := Rect2(size.x * 0.5 - 430, 70, 860, size.y - 160)
	_panel(Rect2(r.position, r.size))
	draw_rect(r, Color(0.05, 0.06, 0.1, 0.9))
	var y := r.position.y + 28.0
	var x := r.position.x + 18.0
	var lines: Array = ["BLOB LAB - keys", "",
		"Move: WASD (camera relative)  Shift/Ctrl sprint  Alt walk   Mouse: right-drag orbit, wheel zoom, middle or Home camera behind",
		"Style: F1 duel  F2 melee  F3 target  F4 softlock  Tab next    Kit: K next, Shift+K foe kit, U custom picker",
		"Attacks: 1 2 3 4 (the four slots)   Q / E dodge in duel   Space dash (melee, softlock)   T target (cycle)   F hold lock (softlock)",
		"Foes: O brain  P add  Shift+P remove  I add friend  Z foe size  M mode  C counters on/off  R restart the fight",
		"Numbers: [ ] (or PageUp/PageDown) pick one,  - = (or keypad - +) change,  0 reset it,  F5 save a pick,  F9 load the newest pick",
		"Bonding: N cycles the bond style (off, song, mirror, gift, playfight)  J starts / stops a bond with the nearest wild blob  1 2 3 Q E L are the style's keys while it runs",
		"Marks: G good  B off (then 1..6 reasons, Enter)  V cannot tell  Y a few words (Enter)",
		"Other: ? or H this page   Esc closes it (or quits the lab)", "",
		"What you see: a blob swells and the shape of its attack is drawn on the ground in yellow while it winds up, fills when it can hit,",
		"greys when it recovers. Projectiles are balls that can be sidestepped. Red = foe, blue = you, green = friend.", "",
		"The numbers are the game's move table (core/src/combat.c) as starting values; styles add their own (data/tunables/*.json).",
		"Marks go to user://blob_lab/marks.jsonl, picks to user://blob_lab/picks/. python3 tools/lab/blob_marks.py stats prints the table."]
	for i in lines.size():
		_text(Vector2(x, y), str(lines[i]), WHITE if i == 0 else DIM, FS + 2 if i == 0 else FS_SMALL + 1)
		y += 21.0

func _picker() -> void:
	var r := Rect2(size.x * 0.5 - 300, 90, 600, 470)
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
	var r := Rect2(size.x * 0.5 - 330, size.y * 0.5 - 70, 660, 130)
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
	var r := Rect2(size.x * 0.5 - 330, size.y * 0.5 - 50, 660, 90)
	draw_rect(r, Color(0.05, 0.06, 0.1, 0.92))
	_text(r.position + Vector2(14, 26), "A FEW WORDS (Enter saves, Esc cancels):", WHITE)
	_text(r.position + Vector2(14, 58), lab.text_buf + "_", WARN, FS + 2)
