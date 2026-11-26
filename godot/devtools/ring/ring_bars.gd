extends Control
## The ring's bars overlay (docs/briefs/fight-ring.md "stamina and cooldown bars"): the player's hp and stamina, and the cooldown left of each of the
## four loadout moves, as thin bars under the attack bar. Reads the session; draws only while `shown`.

const Style := preload("res://ui/style.gd")

var session
var shown := false

func _draw() -> void:
	if not shown or session == null or session.stage == null or session.stage.cur.is_empty():
		return
	var cur: Dictionary = session.stage.cur
	var e: Dictionary = cur.entities[0]
	var vs := get_viewport_rect().size
	var w := 260.0
	var x := vs.x * 0.5 - w * 0.5
	var y := vs.y - 78.0
	_bar(Rect2(x, y, w, 8.0), float(e.hp) / maxf(float(e.hp_max), 1.0), Color(0.85, 0.3, 0.3), "hp %.0f" % float(e.hp))
	_bar(Rect2(x, y + 14.0, w, 8.0), float(e.stamina) / maxf(float(e.stamina_max), 1.0), Color(0.95, 0.8, 0.25), "stamina %.0f/%.0f" % [float(e.stamina), float(e.stamina_max)])
	var moves: Array = CporeWorld.moves()
	var left: Array = cur.loadout.get("cooldowns", [])
	for f in cur.combat.fighters:
		if int(f.world_id) == 0:
			left = f.get("cooldowns", [])
	var slots: Array = cur.loadout.slots
	for i in 4:
		var m := int(slots[i])
		var frac := 0.0
		var txt := "-"
		if m >= 0 and m < moves.size():
			var total := float(moves[m].cooldown)
			var l := float(left[m]) if m < left.size() else 0.0
			frac = clampf(l / total, 0.0, 1.0) if total > 0.0 else 0.0
			txt = "%d %s %.1fs" % [i + 1, moves[m].name, l * 0.1]
		_bar(Rect2(x + float(i) * (w / 4.0), y + 28.0, w / 4.0 - 4.0, 6.0), frac, Color(0.4, 0.8, 1.0), txt)

func _bar(r: Rect2, frac: float, col: Color, text: String) -> void:
	draw_rect(r, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
	var font := ThemeDB.fallback_font
	draw_string(font, r.position + Vector2(r.size.x + 4.0, r.size.y) if r.size.y > 7.0 else r.position + Vector2(0, r.size.y + 11.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.9))
