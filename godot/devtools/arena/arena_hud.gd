extends Control
## The song arena's screen layer (loop lab): the lane bar and the Guitar-Hero track drawn from the C observation's `song` block, the Perfect / Good / Miss
## pops at the hit line, and the trust bar over the Rondo. It only reads state; every number it shows is the world's.
## Motion (AGENTS.md): ease-out and under 250 ms for the pulse, nothing moves on a keyboard action, nothing grows from scale 0.

const LANE_COLORS := [Color(0.96, 0.46, 0.36), Color(0.96, 0.86, 0.36), Color(0.42, 0.82, 0.96)]
const LANE_KEYS := ["1", "2", "3"]
const LANE_W := 84.0
const PX_PER_MS := 0.12
const WINDOW_MS := 2400.0
const BOND_TRUST := 60.0
const POP_MS := 450
const J_TEXT := ["", "Perfect", "Good", "Miss"]
const J_COLOR := [Color.WHITE, Color(0.55, 1.0, 0.6), Color(0.95, 0.9, 0.45), Color(1.0, 0.45, 0.4)]

var scene                                  # the ArenaScene

func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func hit_y() -> float:
	return size.y - 150.0

func lane_x(lane: int) -> float:
	return size.x * 0.17 + (float(lane) - 1.0) * LANE_W      # the track sits at the left, so the Rondo and your body stay in view

func _draw() -> void:
	if scene != null and scene.caption != "":
		_text(Vector2(size.x * 0.5, 40.0), scene.caption, 26, Color(1, 1, 0.7))
	if scene == null or scene.session == null or scene.session.stage == null or scene.mode != "song":
		return
	var cur: Dictionary = scene.session.stage.cur
	if cur.is_empty():
		return
	var s: Dictionary = cur.get("song", {})
	if scene.song_want or str(s.get("phase", "idle")) != "idle":
		_draw_track(s, cur)
	_draw_pops()
	_draw_trust(s, cur)

func _font() -> Font:
	return ThemeDB.fallback_font

func _text(p: Vector2, t: String, sz: int, col: Color, center := true) -> void:
	var f := _font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(f, p - Vector2(w * 0.5 if center else 0.0, 0.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, Color(0, 0, 0, 0.9))
	draw_string(f, p - Vector2(w * 0.5 if center else 0.0, 0.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw_track(s: Dictionary, cur: Dictionary) -> void:
	var hy := hit_y()
	var top := hy - WINDOW_MS * PX_PER_MS
	var left := lane_x(0) - LANE_W * 0.5
	draw_rect(Rect2(left, top, LANE_W * 3.0, hy - top + 52.0), Color(0.03, 0.04, 0.05, 0.55))
	for lane in 3:
		var x := lane_x(lane)
		draw_line(Vector2(x, top), Vector2(x, hy), Color(1, 1, 1, 0.12), 2.0)
		var flash := 1.0 - clampf(float(Time.get_ticks_msec() - int(scene.lane_flash[lane])) / 160.0, 0.0, 1.0)
		var col: Color = LANE_COLORS[lane]
		draw_rect(Rect2(x - LANE_W * 0.5 + 6.0, hy + 4.0, LANE_W - 12.0, 40.0), Color(col.r, col.g, col.b, 0.35 + 0.5 * flash))
		_text(Vector2(x, hy + 32.0), "%s  %s" % [LANE_KEYS[lane], scene.LANE_NAMES[lane]], 18, Color.WHITE)
	draw_line(Vector2(left, hy), Vector2(left + LANE_W * 3.0, hy), Color(1.0, 1.0, 1.0, 0.85), 3.0)
	var now: float = float(s.get("now_ms", 0)) + float(scene.session.stage.alpha()) * 100.0
	var phase := str(s.get("phase", "idle"))
	var lanes: Array = s.get("lanes", [])
	var at: Array = s.get("at_ms", [])
	var judge: Array = s.get("judge", [])
	for k in lanes.size():
		var dt: float = float(at[k]) - now
		if dt > WINDOW_MS or dt < -400.0:
			continue
		var y: float = hy - dt * PX_PER_MS
		var col: Color = LANE_COLORS[int(lanes[k])]
		var j := int(judge[k])
		if j == 3:
			col = Color(0.45, 0.45, 0.45)
		elif j > 0:
			col.a = 0.35
		draw_circle(Vector2(lane_x(int(lanes[k])), y), 17.0, col)
		draw_arc(Vector2(lane_x(int(lanes[k])), y), 17.0, 0.0, TAU, 24, Color(0, 0, 0, 0.8), 2.0)
	var status := ""
	match phase:
		"sing":
			status = "LISTEN"
		"countin":
			status = "COUNT IN  " + ("1" if now < float(s.get("answer_ms", 0)) - 600.0 else "2")
		"answer":
			status = "ANSWER"
		"rest":
			status = "..."
		_:
			status = "walked off" if int(s.get("fleeing", 0)) == 2 else "scared" if int(s.get("fleeing", 0)) == 3 else "come closer (inside 10 m)" if scene.song_want else ""
	if status != "":
		_text(Vector2(lane_x(1), top - 12.0), status, 22, Color(1, 1, 0.8))
	# sung notes light their lane while the creature sings
	if phase == "sing":
		var start := float(s.get("start_ms", 0))
		var k := int((now - start) / 600.0)
		if k >= 0 and k < lanes.size():
			var l := int(lanes[k])
			draw_rect(Rect2(lane_x(l) - LANE_W * 0.5 + 6.0, hy + 4.0, LANE_W - 12.0, 40.0), Color(1, 1, 1, 0.45))

func _draw_pops() -> void:
	var keep: Array = []
	var now := Time.get_ticks_msec()
	for p in scene.pops:
		var t := float(now - int(p.t)) / float(POP_MS)
		if t >= 1.0:
			continue
		keep.append(p)
		var j := clampi(int(p.j), 1, 3)
		var c: Color = J_COLOR[j]
		c.a = 1.0 - _ease_out(t) * 0.0 - t * t
		_text(Vector2(lane_x(clampi(int(p.lane), 0, 2)), hit_y() - 24.0 - 26.0 * _ease_out(t)), J_TEXT[j], 24, c)
	scene.pops = keep

func _draw_trust(s: Dictionary, cur: Dictionary) -> void:
	var singer := int(s.get("singer", 0))
	if singer <= 0 or scene.camera == null or singer >= cur.entities.size():
		return
	var e: Dictionary = cur.entities[singer]
	if bool(e.dead):
		return
	var h = scene.hosts.get(singer)
	var top := Vector3(float(e.x), (h.height() if h != null else 1.0) + 1.6, float(e.z))
	if scene.camera.is_position_behind(top):
		return
	var sp: Vector2 = scene.camera.unproject_position(top)
	var trust := float(s.get("trust", 0))
	var w := 120.0
	draw_rect(Rect2(sp.x - w * 0.5, sp.y, w, 10.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(sp.x - w * 0.5, sp.y, w * clampf(trust / BOND_TRUST, 0.0, 1.0), 10.0), Color(0.55, 0.9, 0.5))
	draw_rect(Rect2(sp.x - w * 0.5, sp.y, w, 10.0), Color(1, 1, 1, 0.8), false, 1.5)
	var bonded := false
	for p in cur.get("pack", []):
		if int(p.id) == singer:
			bonded = true
	var label := "trust %d / 60" % int(trust)
	if int(s.get("fleeing", 0)) > 0:
		label = "walked off" if int(s.fleeing) == 2 else "scared"
	elif trust >= BOND_TRUST:
		label = "bonded: press U"
	if bonded:
		label = "in your pack"
	_text(Vector2(sp.x, sp.y - 6.0), label, 15, Color(1, 1, 0.9))

## The slots panel pulses once when U is refused (ease-out, 250 ms, no scale).
func pulse_slots() -> void:
	var ps = scene.pack_slots
	if ps == null:
		return
	ps.modulate = Color(1.7, 1.45, 1.2)
	ps.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(ps, "modulate", Color.WHITE, 0.25)
