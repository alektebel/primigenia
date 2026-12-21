extends Control
## The start screen (docs/briefs/start-screen.md, start-page.md, start-page-spec.md s4-5): one planet seen in six epochs, text straight on the dark
## space, a thin ruler of six marks, and the galaxy opening. A child of main_menu.gd, which keeps every launch path (play_creature, play_plain,
## continue_game, _play_cell, Game.goto_studio, Game.enter_island("menu")); this node only builds the picture and calls them.
## Layout numbers are the 1280x720 design, the canvas stretch scales them to 1080p. Taller or wider windows (expand) keep the text column on the
## left, the ruler and Quit on the bottom edge, and push the planet right until its disc clears the column.
const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")
const PLANET_PATH := "res://game/planet/planet.tscn"
const GalaxyLayer := preload("res://game/menu/galaxy_layer.gd")

const SPACE := Color("05080B")
const COL_X := 64.0
const COL_W := 360.0
const CLEAR := 16.0                       # the disc stays this far from the text column and the ruler
const OPENING_END := 4.2
const INPUT_LIVE := 3.5
const KEYS := ["stage_cell", "stage_creature", "stage_band", "stage_realm", "stage_industry", "stage_space"]
const PLAYABLE := [0, 1]

static var _opening_played := false         # once per game launch, not when the menu is reopened from a stage
static var last_epoch := 1                  # the epoch the player last used (Cell or Creature)

signal epoch_selected(index: int)

var host: Control                            # main_menu.gd
var epoch_index := 1
var planet: Control = null                   # game/planet/planet.tscn once loaded; null in headless runs
var galaxy: Control = null
var play_opening := false
var opening_t := 0.0                         # seconds into the opening; evidence and tests set freeze_opening and seek
var freeze_opening := false
var opening_active := false
var reduced := false
var low_quality := false
var planet_rect := Rect2()
var ruler: Control
var cell_button: Button
var play_button: Button                      # Start (play_creature)
var continue_button: Button
var creator_button: Button
var plain_button: Button
var quit_button: Button
var enter_button: Button                     # Cell: Enter
var name_label: Label
var line_label: Label
var genome_label: Label
var legacy_label: Label
var soon_label: Label
var title_label: Label
var tagline_label: Label

var _holder: Control
var _ui: Control
var _g_title: Control
var _g_block: Control
var _g_ruler: Control
var _block: VBoxContainer
var _planet_loading := false
var _skip := -1.0                            # >= 0: blending to the end state (0.2 s)
var _skip_from := Vector3.ZERO               # alpha of planet, text groups at the press
var _text_a := [1.0, 1.0, 1.0]
var _planet_a := 1.0
var _still_idle := 0
var _has_save := false
var _legacy: Dictionary = {}
var _ticks: Dictionary = {}

# --- build -------------------------------------------------------------------------------------------------------

func setup(h: Control) -> void:
	host = h
	reduced = Style.reduced_motion()
	low_quality = str(Style.setting("quality", "auto")) == "low"
	_has_save = host._save_exists()
	_legacy = Game.cell_legacy()
	epoch_index = last_epoch
	if epoch_index == 0 and not host.cell_available:
		epoch_index = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = SPACE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.clip_contents = true
	add_child(_holder)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ui)
	_build_ui()
	var force: bool = bool(Style.setting("force_opening", false))
	var headless := DisplayServer.get_name() == "headless"
	play_opening = force or (not _opening_played and not reduced and not headless and not bool(Style.setting("skip_opening", false)))
	_opening_played = true
	if headless and not force:
		planet = null
	else:
		_planet_loading = true
		ResourceLoader.load_threaded_request(PLANET_PATH)
	if play_opening:
		_begin_opening()
	resized.connect(_layout)
	_layout()
	_refresh()
	_focus_primary.call_deferred()

func _label(text: String, size: int, color: Color, medium := false, italic := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Style.font_italic() if italic else Style.font_sans(medium))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(COL_W, 0)
	return l

func _button(text: String, size: int, color: Color, medium: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Style.font_sans(medium))
	b.add_theme_font_size_override("font_size", size)
	for n in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, color)
	var e := StyleBoxEmpty.new()
	e.content_margin_top = 2
	e.content_margin_bottom = 2
	for n in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(n, e)
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void:
		if host != null and not host.fading and not _input_blocked():
			b.grab_focus())
	# the focus tick: a short copper line left of the focused item (no box, no outline, no glow)
	var tick := ColorRect.new()
	tick.color = Palette.COPPER
	tick.size = Vector2(14, 2)
	tick.position = Vector2(-22, 0)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.visible = false
	b.add_child(tick)
	b.focus_entered.connect(func() -> void:
		tick.position.y = b.size.y * 0.5 - 1.0
		tick.visible = true)
	b.focus_exited.connect(func() -> void: tick.visible = false)
	b.resized.connect(func() -> void: tick.position.y = b.size.y * 0.5 - 1.0)
	_ticks[b] = tick
	return b

func _build_ui() -> void:
	_g_title = Control.new()
	_g_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_g_title)
	title_label = _label("Primigenia", 56, Palette.BONE, true)
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_g_title.add_child(title_label)
	tagline_label = _label(Strings.t("tagline"), 18, Palette.FOG, false, true)
	tagline_label.max_lines_visible = 2
	_g_title.add_child(tagline_label)

	_g_block = Control.new()
	_g_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_g_block)
	_block = VBoxContainer.new()
	_block.add_theme_constant_override("separation", 4)
	_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_g_block.add_child(_block)
	name_label = _label("", 28, Palette.BONE, true)
	_block.add_child(name_label)
	line_label = _label("", 18, Palette.FOG)
	_block.add_child(line_label)
	var gname := str(Game.player_genome().get("name", "Merodeador"))
	genome_label = _label(Strings.t("your_creature", [gname]), 18, Palette.FOG)
	_block.add_child(genome_label)
	if not _legacy.is_empty():
		legacy_label = _label(Strings.t("cell_legacy", [" · ".join([Strings.t("leg_diet_" + str(_legacy.diet)), Strings.t("leg_def_" + str(_legacy.defense)), Strings.t("leg_size_" + str(_legacy.size_class))])]), 18, Palette.FOG)
		_block.add_child(legacy_label)
	soon_label = _label(Strings.t("coming_soon_cap"), 18, Palette.FOG)
	_block.add_child(soon_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.name = "Gap"
	_block.add_child(gap)
	enter_button = _button(Strings.t("start_enter") if host.cell_available else Strings.t("under_construction"), 28, Palette.COPPER, true, host._play_cell)
	enter_button.disabled = not host.cell_available
	_block.add_child(enter_button)
	if _has_save:
		continue_button = _button(Strings.t("continue"), 28, Palette.COPPER, true, host.continue_game)
		_block.add_child(continue_button)
	play_button = _button(Strings.t("start_new"), 28, Palette.COPPER, true, host.play_creature)
	_block.add_child(play_button)
	creator_button = _button(Strings.t("creator"), 18, Palette.FOG, false, func() -> void: host._leave(Game.goto_studio))
	_block.add_child(creator_button)
	if not _legacy.is_empty():
		plain_button = _button(Strings.t("no_legacy"), 18, Palette.FOG, false, host.play_plain)
		_block.add_child(plain_button)

	_g_ruler = Control.new()
	_g_ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_g_ruler)
	ruler = Ruler.new()
	ruler.screen = self
	_g_ruler.add_child(ruler)
	quit_button = _button(Strings.t("quit"), 18, Palette.FOG, false, func() -> void: get_tree().quit())
	_g_ruler.add_child(quit_button)
	cell_button = enter_button

# --- layout ------------------------------------------------------------------------------------------------------

func _layout() -> void:
	var w := size.x
	var h := size.y
	var wp := h * 16.0 / 9.0
	var cxf := 0.8
	var rf := 0.74
	if planet != null and planet.has_method("disc"):
		var d: Dictionary = planet.disc()
		var vp: Vector2 = planet.get_node("View").size
		cxf = d.center.x / vp.x
		rf = d.radius / vp.y
	if w >= wp - 0.5:
		planet_rect = Rect2(0, 0, w, h)
	else:
		var edge := w - wp * (1.0 - cxf) - rf * h
		planet_rect = Rect2(w - wp + maxf(0.0, COL_X + COL_W + CLEAR - edge), 0, wp, h)
	_holder.position = Vector2.ZERO
	_holder.size = Vector2(w, h)
	if planet != null:
		planet.position = planet_rect.position
		planet.size = planet_rect.size
	if galaxy != null:
		galaxy.size = size
	title_label.position = Vector2(COL_X, 50)
	title_label.size = Vector2(COL_W, 70)
	tagline_label.position = Vector2(COL_X, 118)
	tagline_label.size = Vector2(300, 48)
	_block.position = Vector2(COL_X, 250)
	_block.size = Vector2(COL_W, 10)
	var line_y := h - 92.0
	var rw := 448.0
	if true:
		var c := Vector2(planet_rect.position.x + cxf * planet_rect.size.x, planet_rect.position.y + 0.6 * planet_rect.size.y)
		if planet != null:
			var d2: Dictionary = planet.disc()
			var vp2: Vector2 = planet.get_node("View").size
			c = planet_rect.position + Vector2(d2.center.x / vp2.x * planet_rect.size.x, d2.center.y / vp2.y * planet_rect.size.y)
		var rad := rf * h
		var dy := line_y - c.y
		var cap := 480.0
		if absf(dy) < rad:
			cap = c.x - sqrt(rad * rad - dy * dy) - CLEAR - COL_X
		cap = maxf(cap, 320.0)
		rw = minf(448.0, cap)
		if Ruler.min_gap(rw) < 8.0:
			rw = minf(rw + 32.0, minf(480.0, cap))     # spec s5: widen to 480 when the labels touch, but never under the lit disc: the disc wins
	ruler.font_px = Ruler.fit_px(rw)                   # A120: where the disc still caps the width, the labels shrink (18 down to 14 px) until 8 px apart
	ruler.position = Vector2(COL_X - 10, line_y - Ruler.TOP)
	ruler.size = Vector2(rw + 20, Ruler.TOP + 14 + 40)
	ruler.ruler_w = rw
	ruler.queue_redraw()
	quit_button.position = Vector2(COL_X, h - 44)
	quit_button.size = quit_button.get_minimum_size()
	if planet != null and low_quality:
		_apply_quality()

func ruler_rect() -> Rect2:
	return Rect2(ruler.global_position, ruler.size) if ruler != null else Rect2()

# --- epochs ------------------------------------------------------------------------------------------------------

func is_playable(i: int) -> bool:
	return i == 1 or (i == 0 and host.cell_available)

func primary() -> Button:
	match epoch_index:
		0:
			return enter_button if host.cell_available else null
		1:
			return continue_button if continue_button != null else play_button
	return null

func select(i: int) -> void:
	i = clampi(i, 0, 5)
	if i == epoch_index:
		return
	epoch_index = i
	if PLAYABLE.has(i):
		last_epoch = i
	if planet != null:
		_wake()
		planet.go_to(float(i))
	_refresh()
	_focus_primary()
	epoch_selected.emit(i)

func step(d: int) -> void:
	select(epoch_index + d)

func _refresh() -> void:
	var i := epoch_index
	name_label.text = Strings.t(KEYS[i])
	var is_cell := i == 0
	var is_cre := i == 1
	var locked := not (is_cell or is_cre)
	line_label.visible = is_cell or is_cre
	if is_cell:
		line_label.text = Strings.t("stage_cell_line") if host.cell_available else Strings.t("under_construction")
	elif is_cre:
		line_label.text = Strings.t("stage_creature_line")
	genome_label.visible = is_cre
	if legacy_label != null:
		legacy_label.visible = is_cre
	soon_label.visible = locked
	enter_button.visible = is_cell
	if continue_button != null:
		continue_button.visible = is_cre
	play_button.visible = is_cre
	creator_button.visible = is_cre
	if plain_button != null:
		plain_button.visible = is_cre
	_block.get_node("Gap").visible = not locked
	# primary: copper 28 Medium; the others plain text 18
	var prim := primary()
	for b in [enter_button, continue_button, play_button]:
		if b == null:
			continue
		_style_button(b, b == prim)
	_chain()
	_block.size = Vector2(COL_W, 10)
	if ruler != null:
		ruler.queue_redraw()

func _style_button(b: Button, primary_: bool) -> void:
	var size_ := 28 if primary_ else 18
	var col := Palette.COPPER if primary_ else Palette.FOG
	b.add_theme_font_size_override("font_size", size_)
	b.add_theme_font_override("font", Style.font_sans(primary_))
	for n in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, col)

## Up and down walk the visible actions and then Quit; left and right belong to the epochs, so they never move focus.
func _chain() -> void:
	var items: Array[Control] = []
	for b in [enter_button, continue_button, play_button, creator_button, plain_button]:
		if b != null and b.visible and not b.disabled:
			items.append(b)
	if items.is_empty():
		items.append(ruler)
	items.append(quit_button)
	for k in items.size():
		var c: Control = items[k]
		c.focus_neighbor_top = items[maxi(k - 1, 0)].get_path()
		c.focus_neighbor_bottom = items[mini(k + 1, items.size() - 1)].get_path()
		c.focus_neighbor_left = c.get_path()
		c.focus_neighbor_right = c.get_path()
		c.focus_next = items[(k + 1) % items.size()].get_path()
		c.focus_previous = items[(k - 1 + items.size()) % items.size()].get_path()

func _focus_primary() -> void:
	if not is_inside_tree():
		return
	var p := primary()
	if p != null:
		p.grab_focus()
	else:
		ruler.grab_focus()

# --- input -------------------------------------------------------------------------------------------------------

func _input_blocked() -> bool:
	return opening_active and opening_t < INPUT_LIVE

var gate = preload("res://ui/skip_gate.gd").new()
var _skip_hint: Label

func _input(event: InputEvent) -> void:
	if host != null and host.fading:
		return
	if opening_active and _skip < 0.0 and gate.wants_skip(event) and not _input_blocked():
		skip_opening()       # after the buttons go live (3.5 s) a press still ends the last 0.7 s of the opening; the press also reaches the focused button
	if _input_blocked() and _skip < 0.0:
		var press: bool = gate.wants_skip(event)
		if press:
			skip_opening()
			get_viewport().set_input_as_handled()    # the skipping press does nothing else
		return
	if event.is_action_pressed("ui_left"):
		step(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		step(1)
		get_viewport().set_input_as_handled()

# --- the opening -------------------------------------------------------------------------------------------------

func _begin_opening() -> void:
	opening_active = true
	opening_t = 0.0
	gate.begin()
	_skip_hint = Label.new()                  # the way out, in words, from the first frame (ES / EN by the setting)
	_skip_hint.text = preload("res://ui/skip_gate.gd").hint()
	_skip_hint.add_theme_font_size_override("font_size", 15)
	_skip_hint.add_theme_color_override("font_color", Color(0.93, 0.89, 0.78, 0.7))
	_skip_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_skip_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_skip_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_hint.offset_bottom = -22
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_skip_hint)
	galaxy = GalaxyLayer.new()
	add_child(galaxy)
	move_child(galaxy, _ui.get_index())      # above the planet, under the text
	_text_a = [0.0, 0.0, 0.0]
	_planet_a = 0.0
	_apply_alphas()

func skip_opening() -> void:
	if not opening_active or _skip >= 0.0:
		return
	_skip = 0.0
	_skip_from = Vector3(_planet_a, _text_a[0], _text_a[1])
	_skip_text2 = _text_a[2]

var _skip_text2 := 0.0

func _end_opening() -> void:
	opening_active = false
	if _skip_hint != null:
		_skip_hint.queue_free()
		_skip_hint = null
	_skip = -1.0
	if galaxy != null:
		galaxy.release()
		galaxy = null
	_text_a = [1.0, 1.0, 1.0]
	_planet_a = 1.0
	_reset_planet_framing()
	_apply_alphas()

func _apply_alphas() -> void:
	_g_title.modulate.a = _text_a[0]
	_g_block.modulate.a = _text_a[1]
	_g_ruler.modulate.a = _text_a[2]
	if planet != null:
		planet.modulate.a = _planet_a
		planet.visible = _planet_a > 0.001

func _reset_planet_framing() -> void:
	if planet != null:
		planet.debug_center_frac = Vector2(-1, -1)
		planet.debug_radius_frac = -1.0

static func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

## Draw the opening at time t. Deterministic, so the evidence frames and the tests can seek.
func apply_opening(t: float) -> void:
	var w := size.x
	var h := size.y
	if galaxy != null:
		galaxy.star_alpha = 1.0 - smoothstep(2.4, 3.0, t)
		galaxy.set_time(minf(t, 2.9))
		# the warm star: a 2 px point from 1.6 s, a 60 px glare at 2.35 s, then it shrinks and slides out up and right along the planet's sun
		var d := 0.0
		if t >= 1.6:
			d = lerpf(2.0, 60.0, GalaxyLayer.ease_in_cubic((t - 1.6) / 0.75)) if t < 2.35 else lerpf(60.0, 3.0, clampf((t - 2.35) / 0.4, 0.0, 1.0))
		var amount := 1.0 if t < 2.35 else lerpf(1.0, 0.55, clampf((t - 2.35) / 0.4, 0.0, 1.0))
		var dir := Vector2(0.84, -0.54)
		var slide := pow(clampf((t - 2.5) / 0.9, 0.0, 1.0), 2.0) * (w * 0.9)
		var centre := Vector2(w * 0.45, h * 0.52) + dir * slide
		galaxy.place_glare(centre, d * 2.4, amount)
	# the planet: appears at screen centre 8 px, already lit, and eases out to its place between 2.6 and 4.2 s
	if planet != null:
		var show := t >= 2.5
		_planet_a = smoothstep(2.5, 2.9, t)
		if show:
			var k := _ease_out((t - 2.6) / 1.6)
			var fin: Dictionary = planet.disc()
			var vp: Vector2 = planet.get_node("View").size
			var fc := Vector2(fin.center.x / vp.x, fin.center.y / vp.y)
			var fr: float = fin.radius / vp.y
			var sc := Vector2((w * 0.5 - planet_rect.position.x) / planet_rect.size.x, 0.5 * h / planet_rect.size.y)
			planet.debug_center_frac = sc.lerp(fc, k)
			planet.debug_radius_frac = lerpf(8.0 / planet_rect.size.y, fr, k)
	_text_a = [smoothstep(3.5, 3.9, t), smoothstep(3.58, 3.98, t), smoothstep(3.66, 4.06, t)]
	_apply_alphas()

func _process(delta: float) -> void:
	if _planet_loading:
		_poll_planet()
	if opening_active:
		if _skip >= 0.0:
			_skip += delta / 0.2
			var k := clampf(_skip, 0.0, 1.0)
			_planet_a = lerpf(_skip_from.x, 1.0, k)
			_text_a = [lerpf(_skip_from.y, 1.0, k), lerpf(_skip_from.z, 1.0, k), lerpf(_skip_text2, 1.0, k)]
			_reset_planet_framing()
			if galaxy != null:
				galaxy.modulate.a = 1.0 - k
			_apply_alphas()
			if _skip >= 1.0:
				_end_opening()
		else:
			if not freeze_opening:
				opening_t += delta
			apply_opening(opening_t)
			if opening_t >= OPENING_END and not freeze_opening:
				_end_opening()
	if planet != null and low_quality:
		_still_idle += 1
		if _still_idle > 4 and not opening_active:
			planet.get_node("View").render_target_update_mode = SubViewport.UPDATE_DISABLED

# --- the planet --------------------------------------------------------------------------------------------------

func _poll_planet() -> void:
	var st := ResourceLoader.load_threaded_get_status(PLANET_PATH)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_planet_loading = false
	if st != ResourceLoader.THREAD_LOAD_LOADED:
		push_warning("start screen: the planet did not load")
		return
	attach_planet((ResourceLoader.load_threaded_get(PLANET_PATH) as PackedScene).instantiate())

func attach_planet(p: Control) -> void:
	planet = p
	planet.reduced_motion = reduced
	planet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	planet.set_anchors_preset(Control.PRESET_TOP_LEFT, false)   # the rect is ours: the planet scene is anchored full rect by default
	_holder.add_child(planet)
	planet.epoch = float(epoch_index)
	if low_quality:
		planet.spin = false
		planet.frozen_clock = 20.0
		planet.epoch_changed.connect(func(_v: float) -> void: _wake())
	_layout()
	if opening_active:
		apply_opening(opening_t)
	else:
		_planet_a = 1.0
		_apply_alphas()
		if not reduced:
			_planet_fade_in()

func _planet_fade_in() -> void:
	if planet == null:
		return
	planet.modulate.a = 0.0
	planet.visible = true
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void:
		_planet_a = a
		if planet != null:
			planet.modulate.a = a, 0.0, 1.0, 0.2).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

func _apply_quality() -> void:
	var sc := get_global_transform_with_canvas().get_scale()
	planet.render_size = Vector2i(maxi(2, int(planet_rect.size.x * sc.x * 0.5)), maxi(2, int(planet_rect.size.y * sc.y * 0.5)))
	_wake()

func _wake() -> void:
	_still_idle = 0
	if planet != null:
		planet.get_node("View").render_target_update_mode = SubViewport.UPDATE_ALWAYS

## Leaving for a stage: stop rendering and free the planet and the galaxy at once (the scene change follows).
func release() -> void:
	set_process(false)
	if galaxy != null:
		galaxy.release()
		galaxy = null
	if planet != null:
		planet.get_node("View").render_target_update_mode = SubViewport.UPDATE_DISABLED
		planet.queue_free()
		planet = null

func _exit_tree() -> void:
	if planet != null and is_instance_valid(planet):
		planet.get_node("View").render_target_update_mode = SubViewport.UPDATE_DISABLED

# --- the ruler ---------------------------------------------------------------------------------------------------

class Ruler extends Control:
	const TOP := 28.0                     # line y inside the control
	var screen
	var ruler_w := 448.0
	var font_px := 18
	var _drag := false

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func mark_x(i: int) -> float:
		return 10.0 + ruler_w * float(i) / 5.0

	## Smallest gap between two neighbouring labels at ruler width w (first label left-aligned, last right-aligned, the rest centred, size 18).
	static func min_gap(w: float, px := 18) -> float:
		var f: Font = Style.font_sans(true)
		var ws := []
		for k in KEYS:
			ws.append(f.get_string_size(Strings.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var step := w / 5.0
		var worst := 1e9
		for i in 5:
			var right: float = (step * i + ws[i]) if i == 0 else (step * i + ws[i] * 0.5)
			var left: float = (step * 5 - ws[5]) if i == 4 else (step * (i + 1) - ws[i + 1] * 0.5)
			worst = minf(worst, left - right)
		return worst

	## Largest label size, 18 down to 14, that keeps 8 px between neighbours at ruler width w (14 if none does).
	static func fit_px(w: float) -> int:
		for px in range(18, 13, -1):
			if min_gap(w, px) >= 8.0:
				return px
		return 14

	func nearest(x: float) -> int:
		return clampi(roundi((x - 10.0) / ruler_w * 5.0), 0, 5)

	func _gui_input(event: InputEvent) -> void:
		if screen._input_blocked():
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			if event.pressed:
				screen.select(nearest(event.position.x))
				accept_event()
		elif event is InputEventMouseMotion and _drag:
			screen.select(nearest(event.position.x))
			accept_event()

	func _draw() -> void:
		var f: Font = Style.font_sans(false)
		var fm: Font = Style.font_sans(true)
		var fog := Palette.FOG
		var dim := Color(fog, 0.70)
		draw_line(Vector2(10, TOP + 0.5), Vector2(10 + ruler_w, TOP + 0.5), Color(fog, 0.5), 1.0)
		for i in 6:
			var x := mark_x(i)
			var on: bool = i == screen.epoch_index
			if on:
				draw_rect(Rect2(x - 1.5, TOP - 21.0, 3.0, 21.0), Palette.COPPER)
			else:
				draw_rect(Rect2(x - 0.5, TOP - 13.0, 1.0, 13.0), dim)
			var txt: String = Strings.t(KEYS[i])
			var font: Font = fm if on else f
			var col: Color = Palette.COPPER if on else dim
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
			var lx := x - tw * 0.5
			if i == 0:
				lx = x
			elif i == 5:
				lx = x - tw
			draw_string(font, Vector2(lx, TOP + 14.0 + font.get_ascent(font_px)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, col)
