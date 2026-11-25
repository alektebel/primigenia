extends PanelContainer
## The live stats tile of the creator (A115): what the game really does with this body, read from the C core.
##
## The numbers come from stats_probe.gd (a scratch CporeWorld; no formula here). While the player edits, the tile shows the
## number, a delta (a triangle and a sign, so colour is never the only cue) against the state when the edit began, and a
## preview while a palette part is hovered. Spanish and English; no pips.
##
## Cost: the probe runs on a worker thread (about 30 ms per genome, `last_ms`), started at most every REFRESH_MS and only
## for the newest document, so a drag never waits for it; the main thread only writes labels (`apply_us`).

const Probe := preload("../stats_probe.gd")
const ThemeFactory := preload("theme_factory.gd")

signal toggled(open: bool)

const REFRESH_MS := 100          # the brief: compute at most every 100 ms while dragging
const SESSION_GAP_MS := 1500     # edits closer than this belong to one session; its start is the delta reference
const WIDTH := 340.0
const NAMES := {
	"bite": ["Mordisco", "Bite"], "charge": ["Embestida", "Charge"], "spit": ["Escupitajo", "Spit"], "tail_strike": ["Coletazo", "Tail strike"],
	"claw_swipe": ["Zarpazo", "Claw swipe"], "peck": ["Picotazo", "Peck"], "pounce": ["Salto sobre la presa", "Pounce"],
	"quill_volley": ["Lluvia de púas", "Quill volley"], "roar": ["Rugido", "Roar"], "stomp": ["Pisotón", "Stomp"],
	"curl_up": ["Enroscarse", "Curl up"], "spine_volley": ["Lluvia de espinas", "Spine volley"], "flame": ["Llamarada", "Flame"],
}
## id, ES, EN, unit, decimals. Every id is a key of Probe.measure(), nothing else is shown.
const GROUPS := [
	["Movimiento", "Movement", [
		["walk", "Velocidad al paso", "Walking speed", "m/s", 2],
		["run", "Velocidad máxima", "Top speed (running)", "m/s", 2],
		["grip_deg", "Pendiente máxima", "Steepest slope", "°", 1],
		["jump", "Altura de salto", "Jump height", "m", 2]]],
	["Cuerpo", "Body", [
		["hp", "Salud", "Health", "pts", 0],
		["radius", "Radio del cuerpo", "Body radius", "m", 2]]],
	["Aguante", "Stamina", [
		["stamina", "Aguante", "Stamina", "pts", 0],
		["run_s", "Carrera sostenida", "Sustained run", "s", 1],
		["jump_cost", "Coste de un salto", "Cost of a jump", "cost", 1]]],
]
## Unit words for the two game-specific units (the game calls the resource "aguante" / "stamina").
const UNIT_WORDS := {"pts": ["puntos", "points"], "cost": ["de aguante", "stamina"]}
const STRIKES_TITLE := ["Ataques · coste de aguante", "Strikes · stamina cost"]
const TXT := {
	"title": ["Estadísticas", "Stats"], "hint": ["Valores del núcleo del juego", "Values from the game core"],
	"preview": ["Con esta pieza", "With this part"], "refused": ["El núcleo no acepta este diseño", "The core rejects this design"],
	"waiting": ["Calculando…", "Working it out…"], "none": ["Sin ataques todavía", "No strikes yet"],
	"close": ["Cerrar · I", "Close · I"],
}

var lang := "es"
var probe := Probe.new()
var open_state := false
var last_ms := 0.0               # worker time of the last probe
var apply_us := 0                # main-thread time of the last label update
var computes := 0
var current: Dictionary = {}     # the last result for the document on screen
var reference: Dictionary = {}   # the result when the current edit session began
var preview_part := ""
var preview_result: Dictionary = {}

var _want = null                 # newest document waiting to be measured ({doc, preview}); only the last one matters
var _task := -1
var _running_doc: Dictionary = {}
var _running_preview := ""
var _result: Dictionary = {}
var _last_start := -100000
var _last_change := -100000
var _rows := {}                  # id -> {value, delta}
var _strike_box: VBoxContainer
var _strike_names: Array = []
var _body: VBoxContainer
var _scroll: ScrollContainer
var _status: Label
var _preview_tag: Label
var _tween: Tween

func _ready() -> void:
	name = "StatsTile"
	custom_minimum_size = Vector2(WIDTH, 0)
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -14 - WIDTH
	offset_right = -14
	offset_top = 82
	grow_vertical = Control.GROW_DIRECTION_END
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = open_state
	_build()
	set_process(open_state)

func _exit_tree() -> void:
	_join()

func _t(k: String) -> String:
	return TXT[k][0 if lang == "es" else 1]

func _label(text: String, size := 14, col := ThemeFactory.PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _row(parent: Control, id: String, text: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.name = "Row_" + id
	var l := _label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.tooltip_text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(l)
	var v := _label("—")
	v.name = "Value"
	v.custom_minimum_size.x = 96
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	var d := _label("", 13, ThemeFactory.AMBER)
	d.name = "Delta"
	d.custom_minimum_size.x = 64
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(d)
	parent.add_child(h)
	_rows[id] = {"value": v, "delta": d}

func _build() -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	_strike_names = []
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	add_child(col)
	var head := HBoxContainer.new()
	var title := _label(_t("title").to_upper(), 14, ThemeFactory.AMBER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_preview_tag = _label("", 13, ThemeFactory.SKY)
	_preview_tag.name = "PreviewTag"
	head.add_child(_preview_tag)
	var close := Button.new()
	close.name = "CloseButton"
	close.text = "×"
	close.flat = true
	close.tooltip_text = _t("close")
	close.custom_minimum_size = Vector2(28, 24)
	close.pressed.connect(func() -> void: set_open(false, true))
	head.add_child(close)
	col.add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 3)
	_scroll.add_child(_body)
	var li := 0 if lang == "es" else 1
	for g in GROUPS:
		_body.add_child(_label(String(g[li]).to_upper(), 13, ThemeFactory.MUTED))
		for r in g[2]:
			_row(_body, r[0], r[1 + li])
	var st := _label(STRIKES_TITLE[li].to_upper(), 13, ThemeFactory.MUTED)
	_body.add_child(st)
	_strike_box = VBoxContainer.new()
	_strike_box.name = "Strikes"
	_strike_box.add_theme_constant_override("separation", 3)
	_body.add_child(_strike_box)
	_status = _label("", 13, ThemeFactory.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = WIDTH - 26
	col.add_child(_status)
	if not current.is_empty():
		_show()
	else:
		_status.text = _t("waiting") if open_state else _t("hint")

# ---------------------------------------------------------------- open / close
## `animate` is only for the mouse; keyboard toggles are instant (the Emil rules), and reduced motion is always instant.
func set_open(on: bool, animate := false) -> void:
	if on == open_state and visible == on:
		return
	open_state = on
	set_process(on)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if on:
		visible = true
		if animate and not _reduced():
			modulate.a = 0.0
			position.x += 16
			_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_parallel(true)
			_tween.tween_property(self, "modulate:a", 1.0, .18)
			_tween.tween_property(self, "position:x", position.x - 16, .18)
		else:
			modulate.a = 1.0
	elif animate and not _reduced():
		_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 0.0, .12)
		_tween.tween_callback(func() -> void: visible = false; modulate.a = 1.0)
	else:
		visible = false
		modulate.a = 1.0
	toggled.emit(on)

func _reduced() -> bool:
	var game := get_node_or_null("/root/Game")
	return game != null and "settings" in game and bool(game.settings.get("reduced_motion", false))

func set_lang(l: String) -> void:
	lang = l
	_build()

# ---------------------------------------------------------------- requests
## A new document to show. Cheap: it only stores the document; the worker starts it on the next refresh slot.
func request(doc: Dictionary, part_preview := "") -> void:
	_want = {"doc": doc.duplicate(true), "preview": part_preview}

## The model changed: starts or continues an edit session (its start is the delta reference), then asks for new numbers.
func note_change(doc: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_change > SESSION_GAP_MS and not current.is_empty():
		reference = current.duplicate(true)
	_last_change = now
	if preview_part != "":
		set_preview("")
	request(doc)

## Hover in the palette: numbers with this part added; "" ends the preview. `with_part` is the document including the part.
func set_preview(type_id: String, doc_with_part := {}) -> void:
	preview_part = type_id
	if type_id == "":
		preview_result = {}
		if _preview_tag != null:
			_preview_tag.text = ""
		_show()
		return
	request(doc_with_part, type_id)

func _process(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_collect()
	if _task < 0 and _want != null and Time.get_ticks_msec() - _last_start >= REFRESH_MS:
		_start()

func _start() -> void:
	_running_doc = _want.doc
	_running_preview = _want.preview
	_want = null
	_last_start = Time.get_ticks_msec()
	_task = WorkerThreadPool.add_task(_work)

func _work() -> void:
	_result = probe.measure(_running_doc)

func _join() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _collect() -> void:
	_join()
	computes += 1
	last_ms = float(_result.get("ms", 0.0))
	var t0 := Time.get_ticks_usec()
	if _running_preview != "":
		if _running_preview == preview_part:
			preview_result = _result
	else:
		current = _result
		if reference.is_empty() and _result.get("ok", false):
			reference = _result.duplicate(true)
	_show()
	apply_us = Time.get_ticks_usec() - t0

## For tests and evidence: measure the newest request now, on this thread.
func flush() -> void:
	_join()
	if _want != null:
		_running_doc = _want.doc
		_running_preview = _want.preview
		_want = null
		_work()
		_collect()
	elif _task < 0:
		_show()

# ---------------------------------------------------------------- showing numbers
func fmt(v: float, decimals: int) -> String:
	var s := "%.*f" % [decimals, v]
	return s.replace(".", ",") if lang == "es" else s

func _delta_text(d: float, decimals: int) -> String:
	var mag := fmt(absf(d), decimals)
	return ("▲ +" if d > 0 else "▼ −") + mag

func _set_row(id: String, value, ref, unit: String, decimals: int) -> void:
	var r: Dictionary = _rows.get(id, {})
	if r.is_empty():
		return
	var shown: Dictionary = r
	if value == null:
		shown.value.text = "—"
		shown.delta.text = ""
		return
	var word: String = UNIT_WORDS[unit][0 if lang == "es" else 1] if UNIT_WORDS.has(unit) else unit
	var tag := "" if word == "" else " " + word
	shown.value.text = fmt(float(value), decimals) + tag
	var text := ""
	if ref != null:
		var a := snappedf(float(value), pow(10.0, -decimals))
		var b := snappedf(float(ref), pow(10.0, -decimals))
		if absf(a - b) > pow(10.0, -decimals) * .5:
			text = _delta_text(a - b, decimals)
	shown.delta.text = text

func _show() -> void:
	if _rows.is_empty():
		return
	var previewing := preview_part != "" and not preview_result.is_empty()
	var src: Dictionary = preview_result if previewing else current
	var base: Dictionary = current if previewing else reference     # a preview is read against what is on the creature now
	if src.is_empty():
		_status.text = _t("waiting")
		return
	if not src.get("ok", false):
		_status.text = _t("refused")
		for id in _rows:
			_rows[id].delta.text = ""
		return
	_status.text = _t("hint")
	_preview_tag.text = ("+ " + _t("preview")) if previewing else ""
	for g in GROUPS:
		for r in g[2]:
			var id: String = r[0]
			var v = src.get(id)
			if id == "jump_cost" and float(src.get(id, -1)) < 0:
				v = null
			_set_row(id, v, base.get(id) if not base.is_empty() and base.get("ok", false) else null, r[3], r[4])
	_show_strikes(src, base)
	_fit.call_deferred()

func _move_name(id: String) -> String:
	return NAMES[id][0 if lang == "es" else 1] if NAMES.has(id) else id.replace("_", " ")

func _show_strikes(src: Dictionary, base: Dictionary) -> void:
	var names: Array = []
	for m in src.get("moves", []):
		names.append(str(m.name))
	if names != _strike_names:
		for c in _strike_box.get_children():
			_strike_box.remove_child(c)
			c.queue_free()
		for k in _rows.keys():
			if String(k).begins_with("strike:"):
				_rows.erase(k)
		_strike_names = names
		if names.is_empty():
			_strike_box.add_child(_label(_t("none"), 13, ThemeFactory.MUTED))
		for m in src.get("moves", []):
			_row(_strike_box, "strike:" + str(m.name), "%s · %s m" % [_move_name(str(m.name)), fmt(float(m.reach), 1)])
	var bm := {}
	for m in base.get("moves", []):
		bm[str(m.name)] = m
	for m in src.get("moves", []):
		var b = bm.get(str(m.name))
		_set_row("strike:" + str(m.name), float(m.stamina), float(b.stamina) if b != null else null, "cost", 1)
		if b == null and not bm.is_empty():
			_rows["strike:" + str(m.name)].delta.text = "▲ " + ("nuevo" if lang == "es" else "new")     # a strike the body did not have before

## The tile is as tall as its rows, never over the Done bar.
func _fit() -> void:
	if not is_inside_tree() or _body == null:
		return
	var room: float = get_parent_area_size().y - offset_top - 92.0
	var want: float = _body.get_combined_minimum_size().y + 86.0
	custom_minimum_size.y = clampf(want, 120.0, maxf(room, 120.0))
	size.y = custom_minimum_size.y
