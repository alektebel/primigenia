extends VBoxContainer
## One editable value of the look tuner: name, a one-line explanation, the control (slider, whole-number slider, dropdown, colour, switch),
## the default as a tick on the slider, a reset button, and a mark when the value is not the default. No animation (keyboard and drag feedback is immediate).
signal edited(value)          ## the value changed (while dragging too)
signal released               ## the drag ended / a discrete change was made: one undo step
signal reset_pressed

var key := ""
var kind := "f"
var default_v = 0.0
var _title: Label
var _mark: Label
var _val: Label
var _reset: Button
var _slider: HSlider
var _tick: Control
var _opt: OptionButton
var _col: ColorPickerButton
var _check: CheckBox
var _clear: Button
var _dragging := false
var _decimals := 2

## o: label, hint, kind ("f" "i" "enum" "col" "bool" "skull"), min, max, step, value, default, items (enum), note
func setup(o: Dictionary) -> void:
	key = str(o.get("key", ""))
	kind = str(o.get("kind", "f"))
	default_v = o.get("default", 0.0)
	add_theme_constant_override("separation", 1)
	var head := HBoxContainer.new()
	add_child(head)
	_title = Label.new()
	_title.text = str(o.label)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	_mark = Label.new()
	_mark.text = "●"
	_mark.add_theme_color_override("font_color", Color("#ffb347"))
	_mark.tooltip_text = "Valor distinto del de fábrica"
	_mark.visible = false
	head.add_child(_mark)
	_val = Label.new()
	_val.custom_minimum_size.x = 52
	_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_val)
	_reset = Button.new()
	_reset.text = "↺"
	_reset.tooltip_text = "Volver al valor de fábrica"
	_reset.focus_mode = Control.FOCUS_NONE
	_reset.custom_minimum_size.x = 28
	_reset.pressed.connect(func(): reset_pressed.emit())
	head.add_child(_reset)
	if str(o.get("hint", "")) != "":
		var h := Label.new()
		h.text = str(o.hint)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_theme_font_size_override("font_size", 11)
		h.add_theme_color_override("font_color", Color(1, 1, 1, .55))
		h.custom_minimum_size.x = 100
		add_child(h)
	var step: float = float(o.get("step", .01))
	_decimals = 0 if step >= 1.0 else (3 if step < .01 else 2)
	match kind:
		"f", "i":
			var holder := Control.new()
			holder.custom_minimum_size.y = 22
			holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			add_child(holder)
			_slider = HSlider.new()
			_slider.set_anchors_preset(Control.PRESET_FULL_RECT)
			_slider.min_value = float(o.min)
			_slider.max_value = float(o.max)
			_slider.step = step
			_slider.allow_greater = false
			_slider.focus_mode = Control.FOCUS_NONE
			_slider.drag_started.connect(func(): _dragging = true)
			_slider.drag_ended.connect(func(_c): _dragging = false; released.emit())
			_slider.value_changed.connect(func(v): _show(v); edited.emit(v); if not _dragging: released.emit())
			holder.add_child(_slider)
			_tick = Control.new()
			_tick.set_anchors_preset(Control.PRESET_FULL_RECT)
			_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tick.draw.connect(_draw_tick)
			holder.add_child(_tick)
		"enum", "skull", "nose":
			_opt = OptionButton.new()
			for it in o.items:
				_opt.add_item(str(it))
			_opt.focus_mode = Control.FOCUS_NONE
			var items: Array = o.items
			_opt.item_selected.connect(func(i): edited.emit(i if kind == "enum" else (str(items[i]) if kind == "nose" else ("" if i == 0 else "dog"))); released.emit())
			add_child(_opt)
		"col":
			var hb := HBoxContainer.new()
			add_child(hb)
			_col = ColorPickerButton.new()
			_col.custom_minimum_size = Vector2(90, 24)
			_col.edit_alpha = false
			_col.focus_mode = Control.FOCUS_NONE
			_col.color_changed.connect(func(c): edited.emit(c.to_html(false)))
			_col.popup_closed.connect(func(): released.emit())
			hb.add_child(_col)
			if bool(o.get("clearable", false)):
				_clear = Button.new()
				_clear.text = str(o.get("clear_text", "común"))
				_clear.focus_mode = Control.FOCUS_NONE
				_clear.pressed.connect(func(): edited.emit(""); released.emit())
				hb.add_child(_clear)
		"bool":
			_check = CheckBox.new()
			_check.text = "sí"
			_check.focus_mode = Control.FOCUS_NONE
			_check.toggled.connect(func(b): edited.emit(1.0 if b else 0.0); released.emit())
			add_child(_check)
	set_value(o.get("value", 0.0))

func _show(v) -> void:
	_val.text = ("%d" if _decimals == 0 else "%." + str(_decimals) + "f") % (int(v) if _decimals == 0 else float(v))

func set_value(v) -> void:
	match kind:
		"f", "i":
			_slider.set_value_no_signal(float(v))
			_show(v)
			_tick.queue_redraw()
		"enum":
			_opt.select(int(v))
			_val.text = ""
		"skull":
			_opt.select(0 if str(v) == "" else 1)
			_val.text = ""
		"nose":
			for i in _opt.item_count:
				if _opt.get_item_text(i) == str(v):
					_opt.select(i)
			_val.text = ""
		"col":
			if str(v) == "":
				_col.color = Color("#f3ecd8")
				_val.text = "común"
			else:
				_col.color = Color(str(v))
				_val.text = ""
		"bool":
			_check.set_pressed_no_signal(float(v) >= .5)
			_val.text = ""

func set_edited(b: bool) -> void:
	_mark.visible = b
	_reset.disabled = not b
	_title.add_theme_color_override("font_color", Color("#ffb347") if b else Color.WHITE)

func set_enabled(b: bool) -> void:
	for n in [_slider, _opt, _col, _check, _clear, _reset]:
		if n != null:
			if n is BaseButton:
				if n != _reset:
					n.disabled = not b
			elif n is HSlider:
				n.editable = b

func _draw_tick() -> void:
	if _slider == null:
		return
	var w := _slider.size.x
	var gw := float(_slider.get_theme_icon("grabber").get_width())
	var span := _slider.max_value - _slider.min_value
	if span <= 0.0:
		return
	var r := clampf((float(default_v) - _slider.min_value) / span, 0.0, 1.0)
	var x := gw * .5 + r * (w - gw)
	_tick.draw_line(Vector2(x, 1), Vector2(x, _slider.size.y - 1), Color("#7fd1ff"), 2.0)
