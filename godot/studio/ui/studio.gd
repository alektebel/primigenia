extends Control
## The creature studio shell (G42-G45, G48): Build / Paint / Test over a creature view.
## `view` is any node implementing creature_view.gd; the placeholder is used until the real builder lands.

const Model := preload("../model.gd")
const PartsDB := preload("../parts_db.gd")
const I18n := preload("../i18n.gd")
const Storage := preload("../storage.gd")
const Genome := preload("../genome.gd")
const WingPanel := preload("wing_panel.gd")
const Thumbs := preload("../thumbnails.gd")
const Session := preload("res://game/stage/lineage_session.gd")
const ThemeFactory := preload("theme_factory.gd")
const PlaceholderView := preload("../placeholder/placeholder_view.gd")
const RealView := preload("../creature_view_real.gd")
const Env := preload("../studio_env.gd")
const Baker := preload("../thumb_baker.gd")
const FlowIcons := preload("flow_icons.gd")
const Ring := preload("actuator_ring.gd")
const StatsTile := preload("stats_tile.gd")
const CarryPart := preload("../carry_part.gd")

signal creature_saved(path: String)
signal nest_confirmed(genome: Dictionary)
signal nest_applied(genome: Dictionary)
var applied_genome: Dictionary = {}
var _baseline := ""                  # canonical doc at open (A73): leaving with the doc equal to it is "no changes"
var stats_tile: PanelContainer       # live stats tile (A115), right of the stage; its open state is remembered in user://studio/ui.cfg
var stats_button: Button
var stats_open := false
var done_button: Button              # primary "Done / Back to the nest" (A73), bottom right
var cancel_button: Button
var _confirm: Control                # in-game confirm panel, never a browser or OS dialog
var nest_plan: Dictionary = {}
var nest_tiers_on := false
var nest_cost: Label
var nest_apply_button: Button
var play_creature_btn: Button
var nest_evolve_button: Button
signal exit_requested
## Test hook for the creator scorecard (tools/creator, studio/tests/creator_replay.gd): the editor reports what the player can see.
## Names: part_placed, drop_ring, handle_shown {kind}, puff_spawned, cost_popup_shown, cost_popup_hidden, head_target_changed.
## Only part_placed, drop_ring and handle_shown (spine arrows) exist today; the creator-flow branch emits the rest through creator_ev().
signal creator_event(ev_name: String, data: Dictionary)
func creator_ev(ev_name: String, data := {}) -> void:
	creator_event.emit(ev_name, data)

## What the player can see this frame (scorecard probe).
func creator_probe() -> Dictionary:
	return {"vertebra_spheres": view.sphere_count() if view.has_method("sphere_count") else 0,
		"part_ring": view.ring_visible() if view.has_method("ring_visible") else false, "popup": _popup != null}

# ---- drop feedback state (C4): puff, floating +N cost, counter tick, can't-fit shake
const PUFF_LEN := .35
const POPUP_DELAY := .3
const POPUP_LIFE := .45
const POPUP_RISE := 34.0
var _puff_fx := {}
var _popup_wait := {}
var _popup: Label
var _popup_t := 0.0
var _popup_point := Vector3.ZERO
var _dna_ref := 0
var _fx_tween: Tween

var nest_world: RefCounted
var nest_genome: Dictionary = {}
var nest_line: Dictionary = {}             # the first body of the line, in the alpha world: the handles stop where a body made from it stops working (A261.1)
var nest_rows: Array = []
var nest_status: Label
var nest_panel: PanelContainer
var right_card: PanelContainer        # hidden Details drawer; nest controls stack above its stats
var nest_choice: OptionButton
var nest_actions: Array = []

var model: RefCounted
var parts_db: RefCounted
var i18n: RefCounted
var storage: RefCounted
var view: Node3D                      # creature_view.gd interface
var camera: Camera3D
var env_node: Node3D
var baker: Node
var cat_title: Label
var cat_info: Label
var part_thumbs := {}                 # part id -> TextureRect
var _hover_part_id := ""
var _click_sound: AudioStreamPlayer
var viewport: SubViewport
var stage: SubViewportContainer
var overlay: Control
var hud: Control
var hint_label: Label
var drawer_content: VBoxContainer
var panel_box: VBoxContainer
var name_edit: LineEdit
var undo_btn: Button
var top_bar: HBoxContainer
var redo_btn: Button
var mode_buttons := {}
var category_tabs := {}
var category_grids := {}
var palette_buttons := {}             # part id -> Button
var thumbnails := {}                  # part id -> Texture2D
var current_category := "mouths"
var lang := "es"

var _yaw := .785                      # front three-quarter: head toward the camera, 135 deg between camera and creature forward
var _pitch := .21
var _dist := 13.0
var _dist_goal := 13.0
var _target := Vector3(0, 2.0, 0)     # smoothed camera target
var _target_goal := Vector3(0, 2.0, 0)
var _framed_bounds := AABB()
var _zoom := 1.0                 # what the wheel did to the framed distance
var _frame_pending := false
var _spine_mid := Vector3(0, 2.0, 0)
var _theta := 0.0                     # heading of the creature on the Test path (camera follows)
var _idle := 0.0                      # seconds since the last user input
const IDLE_ROTATE_AFTER := 6.0
const IDLE_ROTATE_SPEED := .18
const DIST_MIN := .6
const CLEAR_M := .15             # starting value: camera to skin at the closest zoom (creator_solid_test zoom_inside)
const DIST_MAX := 60.0
var _drag := {}
var _pending_type := ""
var _hover_node := -1
var _mouse := Vector2.ZERO
var _flash_timer := 0.0
var _wheel_open := false
var _wheel_timer: Timer
var _rebuild_queued := false
var _slider_tx := false
var _file_dialog: FileDialog
var _file_menu: PopupMenu
var _load_menu: PopupMenu
var _file_mode := ""
var _ghost: TextureRect              # the picture of a part while it is still over the palette
var _hand: Node3D                    # the part itself once it is out in the scene (carry_part.gd); null with the placeholder view
var _spine_hover := false
var _hover_leg := -1                  # limb under the cursor: its joint handles show and can be grabbed
var _arrow_hot := ""                  # "head" | "tail" | "": spine arrow handle under the cursor
var _scale_fx := {}                   # wheel readout: {pos: Vector2 (stage), text, limit, t}
var _ring: Control
var _ring_part := -1
const CLICK_PX := 4.0
const CLICK_MS := 200
const HANDLE_PX := 14.0
const ARROW_PX := 18.0
const ARROW_NEAR_PX := 56.0
var _drop_fx := {}                    # {point: Vector3 (view space), t: seconds}
var _flash_dna := 0.0
var palette_card: PanelContainer
var palette_body: VBoxContainer
var palette_open := false
var details_open := false
var details_button: Button
var _drawer_tween: Tween
var _paint_more := false
var _palette_timer: Timer
var dna_label: Label
var dna_fill: ColorRect
var dna_track: Control
const DNA_BUDGET := 320                # rig.js BUDGET

func _init(db: RefCounted = null, view_node: Node3D = null) -> void:
	parts_db = db if db else PartsDB.new()
	view = view_node

## The seed of the starter body: Game.STARTER (one line to switch), "Hatchling" without the autoload.
func _starter_seed() -> String:
	var game := get_node_or_null("/root/Game")
	var key: String = (str(game.STARTER) if bool(game.settings.get("first_loop", false)) else "b_runner") if game != null and "STARTER" in game else "hatchling"
	return Model.STARTER_SEEDS.get(key, "Hatchling")

## The release that ends a drag never comes when the window loses the focus: whatever is in the hand goes back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not _drag.is_empty():
		_cancel_drag()

## Our own tools in the creator: whole other bodies, "Al azar", "Copiar genoma", files in and out. Only with the game's dev tools on (devtools/dev.gd: never in a
## release export, nor with --no-dev). Without them the nest has no file menu at all; the creator of the start screen keeps the player's own New, Save and Load.
var dev_tools: bool = _dev_on()
static func _dev_on() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var dev := tree.root.get_node_or_null("Dev") if tree != null else null
	return bool(dev.enabled) if dev != null and "enabled" in dev else OS.is_debug_build()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = ThemeFactory.make()
	i18n = I18n.new()
	i18n.parts = parts_db
	var game := get_node_or_null("/root/Game")
	storage = Storage.new(str(game.studio_dir) if game != null and "studio_dir" in game else "user://studio")
	stats_open = _stats_flag(null)
	model = Model.new(parts_db)
	model.new_from_seed(_starter_seed(), false)       # the starter body (A29); Merodeador stays a seed in the list
	model.budget_check = Callable(self, "_body_over_budget")
	model.cost_fn = Callable(self, "_body_cost")
	model.changed.connect(_on_model_changed)
	model.selection_changed.connect(_on_selection_changed)
	model.history_changed.connect(_sync_history)
	_build_stage()
	_build_baker()
	_build_hud()
	_wheel_timer = Timer.new()
	_wheel_timer.one_shot = true
	_wheel_timer.wait_time = .4
	_wheel_timer.timeout.connect(_close_wheel_tx)
	add_child(_wheel_timer)
	_apply_model()
	frame_creature()
	if nest_world != null:
		model.import_doc(nest_genome)
		model.set_line(nest_line)
		view.fixed_legs = model.limited()
		if model.limited():               # legs do not come or go (A261.1): the shelf does not offer what would be refused
			category_tabs["legs"].visible = false
		frame_creature()
		model.clear_history()             # the body it opens with is where undo ends: one step further brought back the starter
		model.dirty = false
		_build_nest_shop()
	_baseline = model.snapshot()

func _process(dt: float) -> void:
	if _drag.get("kind") == "end" and _drag.has("goal"):
		_follow_end()
	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _flash_timer <= 0.0:
			_set_hint("")
	if _dna_due:
		_update_dna()
	_idle += dt
	_tick_drop_fx(dt)
	_tick_shiver(dt)
	_tick_arc(dt)
	if _drag.get("kind", "") != "new":
		_dna_ref = _body_cost(model.doc)
	if not _drop_fx.is_empty():
		_drop_fx["t"] += dt
		if _drop_fx["t"] > .5:
			_drop_fx = {}
	if not _scale_fx.is_empty():
		_scale_fx["t"] -= dt
		if _scale_fx["t"] <= 0.0:
			_scale_fx = {}
	if view.is_playing() if view.has_method("is_playing") else false:
		var bp: Vector3 = view.body_position()
		_theta = atan2(bp.z, bp.x - Env.PATH_CENTER.x)
		_target_goal = _spine_mid + Vector3(bp.x, 0, bp.z)
	else:
		_theta = 0.0
		_target_goal = _spine_mid
	if _idle > IDLE_ROTATE_AFTER and _drag.is_empty() and model.mode != "test":
		_yaw += IDLE_ROTATE_SPEED * dt
	var k := 1.0 - pow(.002, dt)
	_target = _target.lerp(_target_goal, k)      # one pace for both, or the point under the pointer would drift while the camera travels
	_dist = lerpf(_dist, _dist_goal, k)
	_place_camera()
	if env_node != null and env_node.has_method("set_floor"):
		env_node.set_floor(view.floor_y())
	if overlay:
		overlay.queue_redraw()

# =================================================================== stage
func _build_stage() -> void:
	stage = SubViewportContainer.new()
	stage.stretch = true
	stage.resized.connect(_schedule_frame)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(_stage_input)
	stage.mouse_exited.connect(func(): _set_hover(-1))
	add_child(stage)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	stage.add_child(viewport)
	env_node = Env.new()
	viewport.add_child(env_node)
	camera = Camera3D.new()
	camera.fov = 42
	camera.current = true
	viewport.add_child(camera)
	if view == null:
		view = RealView.make_default(parts_db)
	viewport.add_child(view)
	if view.has_signal("handle_shown"):
		view.handle_shown.connect(func(kind: String, fade_ms: float): creator_ev("handle_shown", {"kind": kind, "fade_ms": fade_ms}))
	if view.has_signal("head_target_changed"):
		view.head_target_changed.connect(func(part: int): creator_ev("head_target_changed", {"part": part}))
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_ghost = TextureRect.new()             # thumbnail that follows the cursor until the part touches the body
	_ghost.visible = false
	_ghost.custom_minimum_size = Vector2(104, 104)
	_ghost.size = Vector2(104, 104)
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.z_index = 50
	add_child(_ghost)
	if ResourceLoader.exists(CarryPart.PROPORTIONS) and "creature" in view and view.creature != null:
		_hide_old_handles()
		_hand = CarryPart.new(view.creature)
		viewport.add_child(_hand)
	_click_sound = AudioStreamPlayer.new()
	_click_sound.volume_db = -8.0
	if ResourceLoader.exists("res://audio/sounds/click.ogg"):
		_click_sound.stream = load("res://audio/sounds/click.ogg")
	add_child(_click_sound)
	_hand_sound = AudioStreamPlayer.new()
	_hand_sound.volume_db = -8.0
	add_child(_hand_sound)

func _build_baker() -> void:
	var cr = view.get("creature") if view != null else null
	baker = Baker.new(cr)
	baker.baked.connect(_on_thumb_baked)
	add_child(baker)

## Save the creature and drop into the island with it (the island takes the newest saved genome).
func play_with_creature() -> void:
	if preload("res://game/stage/save_slot.gd").exists():      # it is a new game: the start screen's question, once
		_show_confirm("", [[T("Seguir editando"), Callable(), true], [preload("res://ui/strings.gd").t("start_over"), _play_it, false]], true)
	else:
		_play_it()

func _play_it() -> void:
	var path := save_current()
	if path == "":
		_flash(T("No se pudo guardar"))
		return
	var game := get_node_or_null("/root/Game")
	if game != null and game.has_method("enter_island_now"):
		if "explicit_creature" in game:
			game.explicit_creature = true       # "Jugar con esta criatura" plays the body it shows, whatever its size
		exit_requested.emit()
		game.enter_island_now("studio")

# =================================================================== A73: the way back
## Anything to lose by leaving: in the nest, the doc differs from the one the editor opened with or a level plan is pending;
## standalone, the doc is unsaved.
func has_changes() -> bool:
	if nest_world != null:
		return model.snapshot() != _baseline or nest_pending_cost() > 0
	return model.dirty

func _exit_label() -> String:
	return T("Hecho")

func _build_exit_bar() -> void:
	var bar := HBoxContainer.new()
	bar.name = "ExitBar"
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -14; bar.offset_bottom = -14
	bar.add_theme_constant_override("separation", 10)
	hud.add_child(bar)
	cancel_button = Button.new()
	cancel_button.name = "CancelButton"
	cancel_button.text = T("Cancelar")
	cancel_button.tooltip_text = "Esc"
	cancel_button.custom_minimum_size = Vector2(112, 52)
	cancel_button.add_theme_font_size_override("font_size", 16)
	cancel_button.pressed.connect(func() -> void: request_cancel(true))
	bar.add_child(cancel_button)
	done_button = Button.new()
	done_button.name = "DoneButton"
	done_button.text = _exit_label()
	done_button.tooltip_text = "Enter"
	done_button.custom_minimum_size = Vector2(0, 52)
	done_button.add_theme_font_size_override("font_size", 19)
	_style_primary(done_button)
	done_button.pressed.connect(func() -> void: request_done(true))
	bar.add_child(done_button)

static func _style_primary(b: Button) -> void:
	var base := ThemeFactory.AMBER
	for st in [["normal", base], ["hover", base.lightened(.18)], ["pressed", base.darkened(.12)], ["hover_pressed", base.darkened(.12)]]:
		var box := ThemeFactory.box(st[1], Color(0, 0, 0, 0), 12)
		box.content_margin_left = 22; box.content_margin_right = 22
		b.add_theme_stylebox_override(st[0], box)
	var dis := ThemeFactory.box(Color(base, .3), Color(0, 0, 0, 0), 12)
	b.add_theme_stylebox_override("disabled", dis)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, ThemeFactory.INK)

## Done: accept the edit and go back. At the nest the free changes (paint, layout) are applied; changes that need Evolve ask first.
## Standalone it saves and goes to the menu.
func request_done(from_mouse := false) -> void:
	if _confirm != null:
		return
	creator_ev("exit", {"kind": "done", "changes": has_changes()})
	_cancel_drag()
	_pending_type = ""
	if nest_world == null:
		if model.dirty:
			if save_current() == "":
				_flash(T("No se pudo guardar"))
				return
		_on_exit()
		return
	if not has_changes():
		_on_exit()
		return
	if _done_evolves():
		_nest_confirm()
		return
	var rc := _nest_apply()
	if rc == 0:
		_on_exit()                       # applied_genome is set: the world reloads it and plays the hatch
		return
	if rc != -23:
		_flash(nest_status.text)
		return
	var cost := nest_pending_cost()
	var have := int(nest_world.state().social.dna_balance)
	if _nest_growth_gap() > 0:
		_show_confirm(_nest_refusal_text(-24), [[T("Seguir editando"), Callable(), true], [T("Descartar y salir"), _discard_and_leave, false]], from_mouse)
	elif cost > have:
		_show_confirm(T("Evolucionar cuesta %d ADN y tienes %d.") % [cost, have], [[T("Seguir editando"), Callable(), true], [T("Descartar y salir"), _discard_and_leave, false]], from_mouse)
	else:
		_show_confirm("", [[T("Evolucionar") + " · %d ADN" % cost, _nest_confirm, true], [T("Seguir editando"), Callable(), false], [T("Descartar y salir"), _discard_and_leave, false]], from_mouse)

## review-feel F3: a priced change you can pay is evolved by Done itself. The button already says "Evolucionar · N ADN" by then, so a panel with the same words asked twice.
func _done_evolves() -> bool:
	return nest_world != null and nest_pending_cost() > 0 and not nest_evolve_button.disabled

func _done_label() -> void:
	if done_button != null:
		done_button.text = nest_evolve_button.text if _done_evolves() else _exit_label()

## Opens on one part: its tab, the palette out, and an amber edge on it until the player reaches for a part.
var shown_part := ""
func show_part(id: String) -> void:
	if not palette_buttons.has(id) or not palette_buttons[id].visible:
		return
	shown_part = id
	select_category(String(parts_db.by_id[id].category))
	set_palette_open(true)
	var b: Button = palette_buttons[id]
	b.add_theme_stylebox_override("normal", ThemeFactory.box(Color(ThemeFactory.AMBER, .22), ThemeFactory.AMBER, 16, 3))
	b.button_down.connect(_unmark_part, CONNECT_ONE_SHOT)
	b.mouse_exited.connect(_unmark_part, CONNECT_ONE_SHOT)

func _unmark_part() -> void:
	if palette_buttons.has(shown_part):
		palette_buttons[shown_part].add_theme_stylebox_override("normal", ThemeFactory.box(Color(.44, .83, 1.0, .08), Color(0, 0, 0, 0), 16, 2))
	shown_part = ""

## Cancel / Esc: leave without changes; with unsaved changes an in-game panel asks first.
func request_cancel(from_mouse := false) -> void:
	if _confirm != null:
		return
	creator_ev("exit", {"kind": "cancel", "changes": has_changes()})
	_cancel_drag()
	_pending_type = ""                   # ED-2: as Done does; found by the never-stuck tie (a clicked palette part stayed armed behind the panel)
	# At the nest leaving without evolving simply drops the sketch: no DNA was spent, nothing to ask (A260.7).
	if nest_world != null or not has_changes():
		_on_exit()
		return
	# EV-3 part 0 (owner: "no me dejaba salir del editor"): Esc, Esc must always get out. The first Esc asks, the second one discards and leaves.
	var hint := "Esc otra vez descarta y sale." if lang == "es" else "Esc again discards and leaves."
	_show_confirm(T("¿Descartar los cambios?") + "\n" + hint, [[T("Seguir editando"), Callable(), true], [T("Descartar y salir"), _discard_and_leave, false]], from_mouse, _discard_and_leave)

func _discard_and_leave() -> void:
	_on_exit()

## rows: [label, callable (empty = just close), is_default]. Enter presses the default row; Esc means "keep editing" unless `on_esc` is given (the cancel panel: Esc leaves).
func _show_confirm(text: String, rows: Array, animate: bool, on_esc := Callable()) -> void:
	_close_confirm()
	_confirm_esc = on_esc
	var root := Control.new()
	root.name = "ConfirmPanel"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 80
	var dim := ColorRect.new()
	dim.color = Color(ThemeFactory.INK, .55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 380
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 18)
	l.visible = text != ""               # the buttons say it
	col.add_child(l)
	var first_default: Button = null
	for r in rows:
		var b := Button.new()
		b.text = r[0]
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 16)
		if r[2]:
			_style_primary(b)
			if first_default == null:
				first_default = b
			b.name = "ConfirmPrimary"
		else:
			b.name = "ConfirmSecondary"
		var fn: Callable = r[1]
		b.pressed.connect(func() -> void:
			_close_confirm()
			if fn.is_valid():
				fn.call())
		col.add_child(b)
	add_child(root)
	_confirm = root
	_wire_presses(root)
	if first_default != null:
		first_default.call_deferred("grab_focus")
	if animate:                          # keyboard actions never animate; a click fades the veil in (opacity only, no scale)
		root.modulate.a = 0.0
		var tw := root.create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(root, "modulate:a", 1.0, .15)

var _confirm_esc := Callable()

func _close_confirm() -> void:
	_confirm_esc = Callable()
	if _confirm != null and is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null

func confirm_open() -> bool:
	return _confirm != null

func _on_exit() -> void:
	if nest_world != null:
		exit_requested.emit()
		return
	exit_requested.emit()
	var game := get_node_or_null("/root/Game")
	if game != null and game.has_method("goto_menu"):
		game.goto_menu()

## The stage available around the collapsed palette and the optional Details drawer.
func free_viewport() -> Rect2:
	var left_edge := 322.0 if palette_open else 88.0
	var right_edge: float = stage.size.x - (300.0 if details_open else 24.0)
	if stats_open:
		right_edge -= StatsTile.WIDTH + 14.0
	return Rect2(left_edge, 78.0, maxf(right_edge - left_edge, 200.0), maxf(stage.size.y - 110.0, 200.0))

## Rest bounds include legs, wings and placed parts, rather than spine length alone.
func creature_bounds() -> AABB:
	if "creature" in view and view.creature != null:
		return view.creature.transform * view.creature.rest_aabb()
	var box := AABB()
	var first := true
	for n in model.doc.nodes:
		var r := Vector3.ONE * float(n.r)
		var p := Vector3(0, n.y, n.z)
		var nb := AABB(p - r, r * 2)
		box = nb if first else box.merge(nb)
		first = false
	return box

func _schedule_frame() -> void:
	if _frame_pending:
		return
	_frame_pending = true
	_auto_frame.call_deferred()

func _auto_frame() -> void:
	_frame_pending = false
	if not is_inside_tree() or camera == null or not camera.is_inside_tree():
		return          # the deferred reframe outlived the editor (left the tree): nothing to frame
	if view == null or model == null or not _drag.is_empty() or _wheel_open:
		return
	frame_creature(not _framed)            # the first one, when the stage gets its size, does not travel

var _framed := false
var _seen := PackedVector3Array()    # points of the body as it was at the last edit

## Points all over the body, tight enough to tell whether it is in the picture: the spine's skin, knees and feet, the box of every part.
func _body_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	var pts: PackedVector3Array = view.spine_node_positions()
	for i in mini(pts.size(), model.doc.nodes.size()):
		for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			out.append(pts[i] + d * float(model.doc.nodes[i].r))
	if "creature" in view and view.creature != null:
		for i in model.doc.parts.size():
			for h in view.leg_handles(i):
				out.append(h.pos)
		for e in view.creature.parts:
			for mi in e.node.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh != null:
					for k in 8:
						out.append(mi.global_transform * mi.mesh.get_aabb().get_endpoint(k))
	return out

## How far those points stick out of the picture, in pixels (0: all of them are in it).
func _out_of_view(pts: PackedVector3Array) -> float:
	var most := 0.0
	for p in pts:
		if camera.is_position_behind(p):
			return INF
		var s := camera.unproject_position(p)
		most = maxf(most, maxf(maxf(-s.x, s.x - stage.size.x), maxf(-s.y, s.y - stage.size.y)))
	return most

## After an edit the camera stays where the player left it (A260.11). It backs off only when the edit itself pushed the body out of the picture;
## a player who came close on purpose, with the body already cut by the edge, is left alone.
const OUT_PX := 8.0              # starting value (test_camera_keep)
func _keep_in_view() -> void:
	if camera == null or not camera.is_inside_tree() or stage.size.y < 1 or view == null:
		return
	_framed_bounds = creature_bounds()
	if env_node.has_method("set_extent"):
		env_node.set_extent(_framed_bounds)
	var was := _out_of_view(_seen)
	_seen = _body_points()
	var now := _out_of_view(_seen)
	if now > OUT_PX and (was <= OUT_PX or (now > was + OUT_PX and _zoom >= .999)):
		_zoom = maxf(_zoom, 1.0)
		_schedule_frame()

func frame_creature(snap := true) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	if stage.size.y < 1 or stage.size.x < 1:
		return
	var box := creature_bounds()
	_framed_bounds = box
	_framed = true
	_seen = _body_points()
	_spine_mid = box.get_center() - Vector3(0, box.size.y * .19, 0)   # creature sits in the upper-middle, like the reference
	_target_goal = _spine_mid
	var old_target := _target
	var old_dist := _dist
	_target = _target_goal
	_dist = maxf(.6, box.size.y / (2.0 * tan(deg_to_rad(camera.fov) / 2.0) * .8))
	# Perspective depth changes apparent size: solve from all eight rest-bound corners.
	for i in 8:
		_place_camera()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for j in 8:
			var p := camera.unproject_position(box.get_endpoint(j))
			lo = lo.min(p)
			hi = hi.max(p)
		var ratio := maxf((hi.y - lo.y) / ((free_viewport().size.y * .84) if stats_open else (stage.size.y * .8)), (hi.x - lo.x) / (free_viewport().size.x * (.94 if stats_open else 1.12)))
		_dist = clampf(_dist * ratio, DIST_MIN, DIST_MAX)
		if stats_open:
			# With the stats tile open the creature is centred in the free stage (between palette and tile/drawer), not just scaled to it.
			var cx := (lo.x + hi.x) * .5
			var want := free_viewport().get_center().x
			var px_per_m: float = stage.size.y / (2.0 * tan(deg_to_rad(camera.fov) / 2.0) * _dist)
			var cy := (lo.y + hi.y) * .5
			var want_y := free_viewport().get_center().y
			var shift: Vector3 = -camera.global_transform.basis.x * ((want - cx) / px_per_m) + camera.global_transform.basis.y * ((want_y - cy) / px_per_m)
			_target += shift
			_target_goal += shift
			_spine_mid += shift
	_zoom = 1.0 if snap else _zoom
	_pan = Vector3.ZERO if snap else _pan
	_spine_mid += _pan
	_target_goal = _spine_mid
	_dist_goal = clampf(_dist * _zoom, DIST_MIN, DIST_MAX)      # the player's own zoom outlives a reframe
	if env_node.has_method("set_extent"):
		env_node.set_extent(box)
	if not snap:
		_target = old_target
		_dist = old_dist
	_place_camera()

func _place_camera() -> void:
	var cp := cos(_pitch)
	var a := _yaw - _theta
	var floor_y: float = view.floor_y()
	# The reference keeps the creature right of centre (its parts shelf is on the left): slide the view target sideways.
	var d := maxf(_dist, _clear_dist())
	var look := _target - Vector3(cos(a), 0, -sin(a)) * d * .17
	camera.position = look + Vector3(sin(a) * cp, sin(_pitch), cos(a) * cp) * d
	camera.position.y = maxf(camera.position.y, floor_y + minf(.3, d * .15))      # .3 m above the ground, less from close by: it lifted the view off a foot
	camera.look_at(look, Vector3.UP)
	if overlay:
		overlay.queue_redraw()

## The nearest the camera may stand on its line of view without entering a big body (each vertebra as a ball, and its skin; CLEAR_M beyond).
func _clear_dist() -> float:
	if _dist > _framed_bounds.size.length() and _dist_goal > _framed_bounds.size.length():
		return 0.0                         # far outside
	var cp := cos(_pitch)
	var a := _yaw - _theta
	var way := Vector3(sin(a) * cp, sin(_pitch), cos(a) * cp) - Vector3(cos(a), 0, -sin(a)) * .17
	var most := 0.0
	var pts: PackedVector3Array = view.spine_node_positions()
	var body = view.creature.get("body_root") if "creature" in view and view.creature != null else null
	if body != null:
		pts = body.global_transform * pts
	for i in mini(pts.size(), model.doc.nodes.size()):
		var to := pts[i] - _target
		var along := to.dot(way) / way.length_squared()
		var r := float(model.doc.nodes[i].r) + CLEAR_M
		var off := (to - way * along).length()
		if off < r:
			most = maxf(most, along + sqrt(r * r - off * off) / way.length())
	var skin := _target + way * 80.0       # and the skin itself, for a snout beyond the last ball
	var hit: Dictionary = view.hit_body(skin, -way.normalized())
	if not hit.is_empty():
		most = maxf(most, ((hit.point as Vector3) - _target).dot(way) / way.length_squared() + CLEAR_M)
	return most

func _stage_ray(pos: Vector2) -> Array:
	return [camera.project_ray_origin(pos), camera.project_ray_normal(pos)]

func _hit_body(pos: Vector2) -> Dictionary:
	var r := _stage_ray(pos)
	return view.hit_body(r[0], r[1])

## Where a placed part is held: the pointer took it somewhere on its surface, its base is elsewhere. `off` (px) is kept for the whole drag; what is left
## between the base and the skin found under it (a base on the far flank or on the edge of the back) fades over GRIP_PX, so nothing jumps at the first step.
const GRIP_PX := 96.0            # starting value (test_hand grip)
func _grip(i: int, pos: Vector2) -> Dictionary:
	var p: Dictionary = model.doc["parts"][i]
	var out := {"off": Vector2.ZERO, "dt": 0.0, "da": 0.0}
	var best := INF
	for sg in ([1.0] if absf(sin(float(p.ang))) < Model.MID_MIN_SIN else [1.0, -1.0]):
		var a: Vector3 = view.part_anchor_at(float(p.t), sg * float(p.ang))
		if camera.is_position_behind(a):
			continue
		var s := camera.unproject_position(a)
		if s.distance_to(pos) < best:
			best = s.distance_to(pos)
			var h := _nearest_body(s)
			out = {"off": s - pos, "dt": 0.0 if h.is_empty() else float(p.t) - float(h.t), "da": 0.0 if h.is_empty() else wrapf(sg * float(p.ang) - float(h.ang), -PI, PI)}
	return out

## The skin nearest to a place on the screen: {t, ang, point, px (0 on the body)}. Off the body it walks to the spine and stops at the first skin.
func _nearest_body(pos: Vector2) -> Dictionary:
	var h := _hit_body(pos)
	if not h.is_empty():
		h["px"] = 0.0
		return h
	var pts: PackedVector3Array = view.spine_node_positions()
	var to_c := pos
	var bd := INF
	for i in pts.size() - 1:
		if camera.is_position_behind(pts[i]) or camera.is_position_behind(pts[i + 1]):
			continue
		var c := Geometry2D.get_closest_point_to_segment(pos, camera.unproject_position(pts[i]), camera.unproject_position(pts[i + 1]))
		if c.distance_to(pos) < bd:
			bd = c.distance_to(pos)
			to_c = c
	h = _hit_body(to_c)
	if h.is_empty():
		return {}
	var out_k := 0.0
	var in_k := 1.0
	while (in_k - out_k) * bd > 1.0:
		var k := (in_k + out_k) * .5
		var g := _hit_body(pos.lerp(to_c, k))
		if g.is_empty():
			out_k = k
		else:
			in_k = k
			h = g
	h["px"] = bd * in_k
	return h

## A forgiving hand: a part beside the body goes to the nearest skin, and once on it lets go a little later than it took hold, so the edge never flickers.
const SNAP_PX := 48.0            # starting values (test_hand snap); the reference's feet jump from an estimated 40 to 60 px
const SNAP_OFF_PX := 64.0
func _aim_body(pos: Vector2, on_body: bool) -> Dictionary:
	var h := _nearest_body(pos)
	return h if not h.is_empty() and float(h.px) <= (SNAP_OFF_PX if on_body else SNAP_PX) else {}

func _apply_model() -> void:
	view.set_genome(model.doc)
	view.set_selection(model.selected)
	view.set_spine_visible(model.mode == "build" and _spine_hover)
	view.set_playing(model.playing)

# =================================================================== model events
func _on_model_changed(live: bool) -> void:
	_apply_model()
	_dna_due = true                        # once a frame, however many mouse events it brought (2.7 ms each time)
	if stats_tile != null and stats_open:
		stats_tile.note_change(model.doc)
	if nest_world != null and nest_cost != null:
		_nest_labels()
	if name_edit and not name_edit.has_focus():
		name_edit.text = _own_name()
	if not live:
		_queue_rebuild()
		_keep_in_view()

func _on_selection_changed() -> void:
	if overlay:
		overlay.queue_redraw()
	view.set_selection(model.selected)
	_queue_rebuild()

func _sync_history() -> void:
	if undo_btn:
		undo_btn.disabled = not model.can_undo()
		redo_btn.disabled = not model.can_redo()

func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild_panel.call_deferred()

# =================================================================== HUD
func _build_hud() -> void:
	if _drawer_tween != null and _drawer_tween.is_valid(): _drawer_tween.kill()
	nest_panel = null
	if hud:
		hud.queue_free()
		hud = null
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	_build_top_bar()
	_build_palette()
	_build_right_panel()
	_build_stats_tile()
	_build_exit_bar()
	_wire_presses(hud)
	hint_label = Label.new()
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)   # contextual feedback only; persistent instructions live on Help
	hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_label.offset_left = 420; hint_label.offset_right = -400      # clear of the open palette card (ends at x = 403)
	hint_label.offset_bottom = -16
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_color_override("font_color", ThemeFactory.MUTED)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.add_theme_color_override("font_outline_color", Color(.05, .09, .12, .9))
	hint_label.add_theme_constant_override("outline_size", 5)
	hud.add_child(hint_label)
	_set_hint("")
	_rebuild_panel()
	_sync_history()

func T(s: String) -> String:
	return i18n.tr_(s)

## Compact mode and utility icons; names, language and stats live in Details.
func _icon_button(id: String, label: String) -> Button:
	var b := Button.new()
	b.icon = FlowIcons.make(id)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = label
	b.custom_minimum_size = Vector2(40, 40)
	return b

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "TopModes"
	bar.position = Vector2(14, 14)
	hud.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	bar.add_child(row)
	top_bar = row
	var back := _icon_button("back", T("Menú"))
	back.pressed.connect(func() -> void: request_cancel(true))
	row.add_child(back)
	mode_buttons.clear()
	var group := ButtonGroup.new()
	for m in [["build", "Construir"], ["paint", "Pintar"], ["test", "Probar"]]:
		var b := _icon_button(m[0], T(m[1]))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = model.mode == m[0]
		b.pressed.connect(set_mode.bind(m[0]))
		row.add_child(b)
		mode_buttons[m[0]] = b
	row.add_child(VSeparator.new())
	undo_btn = _icon_button("undo", T("Deshacer") + " · Ctrl+Z")
	undo_btn.name = "UndoButton"
	undo_btn.pressed.connect(on_undo)
	row.add_child(undo_btn)
	redo_btn = _icon_button("redo", T("Rehacer") + " · Ctrl+Y")
	redo_btn.name = "RedoButton"
	redo_btn.pressed.connect(on_redo)
	row.add_child(redo_btn)
	var file_btn := MenuButton.new()
	file_btn.icon = FlowIcons.make("file")
	file_btn.tooltip_text = T("Archivo")
	file_btn.custom_minimum_size = Vector2(40, 40)
	_file_menu = file_btn.get_popup()
	_file_menu.add_item(T("Nueva"), 0)
	_file_menu.add_item(T("Guardar") + "  Ctrl+S", 1)
	_load_menu = PopupMenu.new()
	_load_menu.name = "loadmenu"
	_load_menu.about_to_popup.connect(_fill_load_menu)
	_load_menu.index_pressed.connect(func(i): load_saved(_load_menu.get_item_text(i)))
	_file_menu.add_child(_load_menu)
	_file_menu.add_submenu_node_item(T("Cargar"), _load_menu)
	if dev_tools:
		_file_menu.add_item(T("Importar JSON"), 3)
		_file_menu.add_item(T("Exportar JSON"), 4)
	_file_menu.id_pressed.connect(_on_file_menu)
	file_btn.name = "FileButton"
	file_btn.visible = _files_on()
	row.add_child(file_btn)
	var help := _icon_button("help", T("Rueda sobre una pieza para escalarla · arrastra una articulación o las flechas de la columna · clic en una pata para elegir su actuador"))
	help.tooltip_text += "\n" + ("Botón derecho: orbitar · rueda en vacío: zoom" if lang == "es" else "Right-drag: orbit · wheel on empty space: zoom")
	if _files_on():
		help.tooltip_text += " · Ctrl+S: guardar" if lang == "es" else " · Ctrl+S: save"
	help.pressed.connect(func(): _flash(help.tooltip_text))
	row.add_child(help)
	help.visible = nest_world == null         # in the game nothing is explained here (A260.18)
	stats_button = _icon_button("stats", T("Estadísticas") + " · I")
	stats_button.name = "StatsButton"
	stats_button.toggle_mode = true
	stats_button.button_pressed = stats_open
	stats_button.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			stats_button.set_meta("mouse", true))
	stats_button.pressed.connect(func():
		set_stats_open(not stats_open, bool(stats_button.get_meta("mouse", false)))
		stats_button.set_meta("mouse", false))
	row.add_child(stats_button)
	if nest_world == null:
		play_creature_btn = _icon_button("test", T("Jugar con esta criatura"))
		play_creature_btn.name = "PlayCreatureButton"
		play_creature_btn.pressed.connect(play_with_creature)
		row.add_child(play_creature_btn)

## Mouse presses only: keyboard activation never scales or slides a control.
func _wire_presses(node: Node) -> void:
	if node is Button and not node.has_meta("flow_press"):
		node.set_meta("flow_press", true)
		node.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
				node.pivot_offset = node.size / 2
				var prev = node.get_meta("flow_tween") if node.has_meta("flow_tween") else null      # a null default still logs an error
				if prev is Tween and prev.is_valid(): prev.kill()
				var tw := node.create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				node.set_meta("flow_tween", tw)
				tw.tween_property(node, "scale", Vector2.ONE * (.97 if e.pressed else 1.0), .12))
	for child in node.get_children():
		_wire_presses(child)

func set_details_open(on: bool, animate := false) -> void:
	details_open = on
	if details_button != null: details_button.set_pressed_no_signal(on)
	if _drawer_tween != null and _drawer_tween.is_valid(): _drawer_tween.kill()
	var right := -14.0 if on else 286.0
	_place_stats_tile(animate)
	if stats_open:
		_schedule_frame()
	if on: right_card.show()
	if animate:
		_drawer_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_drawer_tween.set_parallel(true)
		_drawer_tween.tween_property(right_card, "offset_left", right - 268, .2)
		_drawer_tween.tween_property(right_card, "offset_right", right, .2)
		if not on: _drawer_tween.chain().tween_callback(right_card.hide)
	else:
		right_card.offset_left = right - 268
		right_card.offset_right = right
		right_card.visible = on

# ---- live stats tile (A115): numbers read from the C core by stats_probe.gd, on a worker thread

func _stats_cfg_path() -> String:
	return storage.dir.path_join("ui.cfg")

## Remembered open/closed. `set_to` null reads it, a bool writes it (a failed read or write is just "closed" / not remembered).
func _stats_flag(set_to) -> bool:
	if storage == null:
		return false
	var cfg := ConfigFile.new()
	cfg.load(_stats_cfg_path())
	if set_to == null:
		return bool(cfg.get_value("studio", "stats_open", false))
	cfg.set_value("studio", "stats_open", bool(set_to))
	cfg.save(_stats_cfg_path())
	return bool(set_to)

func _build_stats_tile() -> void:
	stats_tile = StatsTile.new()
	stats_tile.lang = lang
	stats_tile.open_state = stats_open
	hud.add_child(stats_tile)
	_place_stats_tile(false)
	stats_tile.request(model.doc)

## Right of the stage; left of the Details drawer while that is open, so neither covers the other.
func _place_stats_tile(animate: bool) -> void:
	if stats_tile == null:
		return
	var right := (-306.0 if details_open else -14.0)
	if animate and stats_tile.visible and not _reduced_motion():
		var tw := create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_parallel(true)
		tw.tween_property(stats_tile, "offset_left", right - StatsTile.WIDTH, .2)
		tw.tween_property(stats_tile, "offset_right", right, .2)
	else:
		stats_tile.offset_left = right - StatsTile.WIDTH
		stats_tile.offset_right = right

func _reduced_motion() -> bool:
	var game := get_node_or_null("/root/Game")
	return game != null and "settings" in game and bool(game.settings.get("reduced_motion", false))

func set_stats_open(on: bool, animate := false) -> void:
	stats_open = on
	_stats_flag(on)
	if stats_button != null:
		stats_button.set_pressed_no_signal(on)
	if stats_tile != null:
		if on:
			stats_tile.request(model.doc)
		stats_tile.set_open(on, animate)
	_schedule_frame()

## Hover over a palette part: the tile shows the numbers the creature would have with that part added.
func _stats_preview(id: String, on: bool) -> void:
	if stats_tile == null or not stats_open or model.mode != "build":
		return
	if not on:
		if stats_tile.preview_part == id:
			stats_tile.set_preview("")
		return
	var scratch := Model.new(parts_db)
	scratch.import_doc(model.get_doc())
	if scratch.add_part(id) < 0:
		return
	stats_tile.set_preview(id, scratch.doc)

const PALETTE_TABS_W := 124
const PALETTE_TAB_H := 34
const CAT_GLYPH := {"mouths": "bite", "senses": "observe", "legs": "cat_legs", "arms": "cat_arms", "weapons": "cat_weapons",
	"wings": "cat_wings", "fins": "cat_fins", "digging_claws": "dig", "details": "cat_details"}

## Glyph for a part category from the in-house set (godot/ui/glyphs); null when this project has no `res://ui/glyphs`.
func category_glyph(c: String) -> Texture2D:
	var path := "res://ui/glyphs/%s.svg" % CAT_GLYPH.get(c, "pose")
	return load(path) if ResourceLoader.exists(path) else null

func set_palette_open(on: bool) -> void:
	palette_open = on
	palette_body.visible = on
	palette_card.offset_right = (PALETTE_TABS_W + 14 + 6 + 240 + 20) if on else (PALETTE_TABS_W + 14 + 20)
	# Collapsed, the card is only as tall as the category list (keeps the closed HUD small); open, it runs down the screen.
	palette_card.anchor_bottom = 1.0 if on else 0.0
	palette_card.offset_bottom = -16 if on else (palette_card.offset_top + parts_db.categories.size() * (PALETTE_TAB_H + 3) + 24)
	if on and _palette_timer != null: _palette_timer.stop()

## A mouse press leaves no keyboard focus behind on the palette, which stays on the screen: Enter would press the tab again instead of Done, the arrows would change tab.
func _let_go_focus(e: InputEvent, b: Button) -> void:
	if e is InputEventMouseButton and not e.pressed:
		b.release_focus.call_deferred()

## The palette stays open after a drop, for the next part, until the hand goes to work on the body itself (A260.12): half a second after it takes hold there.
const PALETTE_AWAY_S := .5       # starting value (test_hand palette_stays)
func _work_on_body() -> void:
	if palette_open and _palette_timer.is_inside_tree() and _palette_timer.is_stopped():
		_palette_timer.start()

func _maybe_close_palette() -> void:
	if not is_instance_valid(palette_card) or _drag.get("kind", "") == "new" or _pending_type != "": return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and palette_card.is_ancestor_of(focus): return
	if not palette_card.get_global_rect().has_point(get_viewport().get_mouse_position()):
		set_palette_open(false)

func _build_palette() -> void:
	var card := PanelContainer.new()
	card.offset_left = 14; card.offset_top = 82
	card.offset_right = 76
	card.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	card.offset_bottom = -16
	card.name = "PaletteCard"
	palette_card = card
	hud.add_child(card)
	_build_dna_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var tab_scroll := ScrollContainer.new()
	tab_scroll.custom_minimum_size.x = PALETTE_TABS_W
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(tab_scroll)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	tab_scroll.add_child(tabs)
	var col := VBoxContainer.new()
	palette_body = col
	col.custom_minimum_size.x = 224
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	cat_title = Label.new()
	cat_title.name = "CategoryTitle"
	cat_title.add_theme_font_size_override("font_size", 20)
	col.add_child(cat_title)
	cat_info = Label.new()
	cat_info.name = "CategoryInfo"
	cat_info.add_theme_font_size_override("font_size", 14)
	cat_info.add_theme_color_override("font_color", Color(.78, .84, .82))
	cat_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(cat_info)
	_palette_timer = Timer.new()
	_palette_timer.one_shot = true
	_palette_timer.wait_time = PALETTE_AWAY_S
	_palette_timer.timeout.connect(_maybe_close_palette)
	card.add_child(_palette_timer)


	category_tabs.clear()
	category_grids.clear()
	palette_buttons.clear()
	part_thumbs.clear()
	var group := ButtonGroup.new()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(holder)
	for c in parts_db.categories:
		var tb := Button.new()
		tb.name = "Tab_" + c
		tb.toggle_mode = true
		tb.button_group = group
		tb.button_pressed = c == current_category
		tb.text = i18n.category(c)
		tb.custom_minimum_size = Vector2(PALETTE_TABS_W - 4, PALETTE_TAB_H)
		tb.icon = category_glyph(c)
		if tb.icon == null:
			tb.icon = _thumb_tex(parts_db.ids_in(c)[0], c)
		tb.expand_icon = true
		tb.add_theme_constant_override("icon_max_width", 22)
		tb.add_theme_constant_override("h_separation", 8)
		tb.add_theme_font_size_override("font_size", 14)
		tb.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.clip_text = true
		tb.add_theme_stylebox_override("normal", ThemeFactory.box(Color(1, 1, 1, .07), Color(0, 0, 0, 0), 12))
		tb.add_theme_stylebox_override("hover", ThemeFactory.box(Color(1, 1, 1, .16), Color(0, 0, 0, 0), 12))
		tb.add_theme_stylebox_override("pressed", ThemeFactory.box(Color(ThemeFactory.AMBER, .22), ThemeFactory.AMBER, 12, 2))
		tb.add_theme_stylebox_override("hover_pressed", ThemeFactory.box(Color(ThemeFactory.AMBER, .3), ThemeFactory.AMBER, 12, 2))
		# A tab opens on a click (A260.13): the pointer crosses other tabs on its way to a tile, and each one it crossed changed the panel.
		tb.pressed.connect(func(): select_category(c); set_palette_open(true))
		tb.focus_entered.connect(func(): if model.mode == "build": select_category(c); set_palette_open(true))
		tb.gui_input.connect(_let_go_focus.bind(tb))
		tabs.add_child(tb)
		category_tabs[c] = tb
		var grid := GridContainer.new()
		grid.columns = 2
		grid.visible = c == current_category
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		holder.add_child(grid)
		category_grids[c] = grid
		for id in parts_db.ids_in(c):
			grid.add_child(_make_part_button(id, c))
	cat_title.text = i18n.category(current_category)
	_request_category(current_category)
	update_category_info()
	set_palette_open(false)

## Compact top-right DNA budget: "129 / 320" and a bar that flashes red when over budget.
func _build_dna_card() -> void:
	var card := PanelContainer.new()
	card.name = "DnaCard"
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -224; card.offset_right = -14
	card.offset_top = 14; card.offset_bottom = 68
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var t := _h2("ADN")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	dna_label = Label.new()
	dna_label.name = "DnaLabel"
	dna_label.add_theme_font_size_override("font_size", 17)
	row.add_child(dna_label)
	details_button = _icon_button("details", "Detalles" if lang == "es" else "Details")
	details_button.toggle_mode = true
	details_button.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			details_button.set_meta("mouse", true)
		elif e is InputEventKey:
			details_button.set_meta("mouse", false))
	details_button.pressed.connect(func():
		set_details_open(not details_open, bool(details_button.get_meta("mouse", false)))
		details_button.set_meta("mouse", false))
	row.add_child(details_button)
	dna_track = Control.new()
	dna_track.custom_minimum_size = Vector2(0, 3)
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, .12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dna_track.add_child(bg)
	dna_fill = ColorRect.new()
	dna_fill.name = "DnaFill"
	dna_fill.color = ThemeFactory.AMBER
	dna_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	dna_fill.anchor_right = 0.0
	dna_track.add_child(dna_fill)
	col.add_child(dna_track)
	_update_dna()

# ---- ED-2 budget. One place says what a body costs and what is left; the model refuses every add that would pass it.
## Cost of a whole body in the DNA the player spends: in the nest the pending cost of the changes (owned parts are free), else the sum of the parts.
## The DNA card and its bar name themselves on hover, in words and numbers (ED-2 item 5).
func dna_tip_text() -> String:
	if nest_world != null:
		var bal := int(nest_world.state().social.dna_balance)
		var pend := nest_pending_cost()
		return ("ADN: lo que tienes para gastar en el nido. Tienes %d y este cambio cuesta %d." % [bal, pend]) if lang == "es" else ("DNA: what you have to spend at the nest. You have %d and this change costs %d." % [bal, pend])
	var v := dna_value()
	return ("ADN del cuerpo: %d de %d. Cada pieza y cada vértebra de más cuesta ADN; con la barra llena no cabe nada más." % [v, DNA_BUDGET]) if lang == "es" else ("Body DNA: %d of %d. Every part and every extra vertebra costs DNA; when the bar is full nothing more fits." % [v, DNA_BUDGET])

func _dna_tip() -> void:
	var tip := dna_tip_text()
	var card := _dna_panel()
	if card != null:
		card.tooltip_text = tip
	if dna_track != null:
		dna_track.tooltip_text = tip
		dna_track.mouse_filter = Control.MOUSE_FILTER_PASS
	if dna_label != null:
		dna_label.tooltip_text = tip
		dna_label.mouse_filter = Control.MOUSE_FILTER_PASS

## The body as it would be if the hand let go now: a placed part held off the body is still in the document (Esc puts it back), but no longer counts.
func _sketch() -> Dictionary:
	if _drag.get("kind", "") != "part" or not _drag.get("moved", false) or _drag.get("over", true) or int(_drag["part"]) >= model.doc["parts"].size():
		return model.doc
	var d: Dictionary = model.doc.duplicate()
	d["parts"] = (model.doc["parts"] as Array).duplicate()
	d["parts"].remove_at(_drag["part"])
	return d

func _body_cost(d: Dictionary) -> int:
	return nest_pending_cost(d) if nest_world != null else model.standalone_cost(d)

## DNA available for this body: the nest balance, or the standalone budget.
func dna_available() -> int:
	return int(nest_world.state().social.dna_balance) if nest_world != null else DNA_BUDGET

func _body_over_budget(d: Dictionary) -> bool:
	# refused only when the candidate costs more than there is AND more than the body already does (a free add is never refused, even when the
	# pending change already costs more than the balance: the player must still be able to fix that by editing)
	var c := _body_cost(d)
	return c > dna_available() and c > _body_cost(model.doc)

func dna_left() -> int:
	return dna_available() - _body_cost(_sketch())

## What adding one more `id` would cost now (0 when the nest already owns or already counts that part).
func part_add_cost(id: String) -> int:
	if nest_world == null:
		return int(parts_db.by_id[id].get("dna_cost", 0))
	var now := _sketch()
	var cand: Dictionary = now.duplicate(true)
	cand["parts"].append(parts_db.defaults(id))
	return _body_cost(cand) - _body_cost(now)

func can_afford(id: String) -> bool:
	var c := part_add_cost(id)
	return c <= 0 or c <= dna_left()



## Dim the palette entries that no longer fit, with the cost in the warning colour (they still answer a press, with the reason in words).
func _refresh_budget() -> void:
	if model == null or palette_buttons.is_empty():
		return
	for id in palette_buttons:
		var b: Button = palette_buttons[id]
		var cost_lbl: Label = b.get_node_or_null("Cost")
		var fits := can_afford(id)
		b.modulate = Color.WHITE if fits else Color(1, 1, 1, .5)
		b.set_meta("fits", fits)
		if cost_lbl != null:
			cost_lbl.text = str(part_add_cost(id)) if nest_world != null else cost_lbl.text
			cost_lbl.add_theme_stylebox_override("normal", ThemeFactory.box(ThemeFactory.AMBER if fits else Color("e0533d"), Color(0, 0, 0, 0), 9))
			cost_lbl.add_theme_color_override("font_color", ThemeFactory.INK if fits else Color.WHITE)


## A part that costs more than what is left: it stays in its place and shakes its head; its price is already red (A260.14). No sentence.
func _refuse_add(id: String) -> void:
	_shake_tile(palette_buttons.get(id))
	creator_ev("add_refused", {"part": id})

var _tile_tween: Tween
func _shake_tile(b: Button) -> void:
	if b == null or _reduced_motion():
		return
	if _tile_tween != null and _tile_tween.is_valid():
		_tile_tween.custom_step(1.0)           # the one before ends upright
	b.pivot_offset = b.size * .5
	_tile_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	for a in [3.0, -2.25, 1.5, 0.0]:           # as the DNA card's shake: 4 x 0.05 s
		_tile_tween.tween_property(b, "rotation_degrees", a, .05)

func dna_value() -> int:
	var st: Dictionary = view.stats() if view != null and view.has_method("stats") else {}
	return int(st.get("dna", 0))

var _dna_due := false
func _update_dna() -> void:
	_dna_due = false
	_refresh_budget()
	if dna_label == null:
		return
	if nest_world != null:
		var pend := nest_pending_cost()        # what will be left if the body is taken as it is: it runs down in the hand, on the first touch of the body
		dna_label.text = "%d" % (dna_available() - pend)
		dna_label.add_theme_color_override("font_color", ThemeFactory.AMBER if pend > 0 else ThemeFactory.PAPER)
		_dna_tip()
		return
	var v := dna_value()
	dna_label.text = "%d / %d" % [v, DNA_BUDGET]
	_dna_tip()
	dna_fill.anchor_right = clampf(float(v) / DNA_BUDGET, 0.0, 1.0)
	dna_fill.color = ThemeFactory.AMBER if v <= DNA_BUDGET else Color("e0533d")

func _thumb_tex(id: String, category: String) -> Texture2D:
	if baker != null and baker.has_texture(id):
		return baker.textures[id]
	if not thumbnails.has(id):
		var glyph := category_glyph(category)
		thumbnails[id] = glyph if glyph != null else Thumbs.make(id, category)
	return thumbnails[id]

## The picture of a tile. Until it is taken (some frames after each opening) the sign of its kind, faint: the balls of colour that stood there looked like parts.
const WAITING_A := .22              # starting value (creator_solid_test no_balls checks it is faint; looked at in the stills)
func _show_thumb(id: String) -> void:
	var tex: TextureRect = part_thumbs[id]
	tex.texture = _thumb_tex(id, parts_db.by_id[id]["category"])
	tex.self_modulate.a = WAITING_A if tex.texture == category_glyph(parts_db.by_id[id]["category"]) else 1.0

## The name, only when the tile cuts it short: name and price are already on the tile (A260.8).
func _part_tooltip(id: String) -> String:
	var lab: Label = palette_buttons[id].find_child("PartName", true, false) if palette_buttons.has(id) else null
	if lab == null or lab.size.x < 1.0:
		return ""
	return lab.text if lab.get_theme_font("font").get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lab.get_theme_font_size("font_size")).x > lab.size.x else ""

## The move each part gives, as the glyph the rest of the game uses for it (ui/glyphs.gd). From the core's own tables, CP_STAGE_PARTS first and
## CP_STAGE_PART_MOVES for the parts that give nothing there (core/src/stage_parts.c; test_hand move_icons reads them and compares).
const MOVE_GLYPH := {"fauces": "bite", "pico": "bite", "jaw_nipper": "bite", "beak_crusher": "bite", "mandible_shear": "bite", "snout_trumpet": "bite", "romo": "spit",
	"asta": "charge", "cuerno": "charge", "pua": "charge", "horn_crown": "charge", "tail_spike": "tail", "tail_hammer": "tail", "placa": "guard", "shell_plate": "guard",
	"pinzas": "fang", "excavadora": "fang", "arm_grasper": "fang", "zanca": "pounce", "leg_sprinter": "pounce", "foot_spring": "pounce", "aguijon": "quill",
	"cresta": "roar", "frill_fan": "roar", "pezuna": "stomp", "foot_hoof": "stomp", "espinas_dorsales": "bone", "fire_gland": "flame"}

func _move_icon(id: String) -> TextureRect:
	var path := "res://ui/glyphs/%s.svg" % MOVE_GLYPH.get(id, "")
	if not MOVE_GLYPH.has(id) or not ResourceLoader.exists(path):
		return null
	var t := TextureRect.new()
	t.name = "Move"
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = ThemeFactory.AMBER
	t.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	t.offset_left = -56.0; t.offset_right = -36.0      # just left of the price
	t.offset_top = 4.0; t.offset_bottom = 24.0
	return t

func _make_part_button(id: String, category: String) -> Button:
	var b := Button.new()
	b.name = "Part_" + id
	b.custom_minimum_size = Vector2(104, 112)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggle_mode = false
	b.add_theme_stylebox_override("normal", ThemeFactory.box(Color(.44, .83, 1.0, .08), Color(0, 0, 0, 0), 16, 2))
	b.add_theme_stylebox_override("hover", ThemeFactory.box(Color(.44, .83, 1.0, .16), ThemeFactory.AMBER, 16, 2))
	b.add_theme_stylebox_override("pressed", ThemeFactory.box(Color(1, 1, 1, .12), ThemeFactory.AMBER, 16, 2))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var tex := TextureRect.new()          # thumbnail slot
	tex.name = "Thumb"
	tex.custom_minimum_size = Vector2(80, 80)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	part_thumbs[id] = tex
	_show_thumb(id)
	v.add_child(tex)
	var lab := Label.new()
	lab.name = "PartName"
	lab.text = i18n.part_name(id)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.add_theme_font_size_override("font_size", 11)
	lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lab)
	var badge := Label.new()               # DNA cost pill
	badge.name = "Cost"
	badge.text = str(int(parts_db.by_id[id].get("dna_cost", 0)))
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", ThemeFactory.INK)
	badge.add_theme_stylebox_override("normal", ThemeFactory.box(ThemeFactory.AMBER, Color(0, 0, 0, 0), 9))
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.offset_left = -5.0               # from its own tile's right edge: a tile is wider than its minimum, and x = 70 before layout landed on the next one
	badge.offset_right = -5.0
	badge.offset_top = 5.0
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(badge)
	var icon := _move_icon(id)
	if icon != null:
		b.add_child(icon)
	b.gui_input.connect(_palette_input.bind(id))
	b.mouse_entered.connect(_palette_hover.bind(id, true))
	b.mouse_exited.connect(_palette_hover.bind(id, false))
	palette_buttons[id] = b
	return b

## Hover: the thumbnail turns live (spinning). Press feedback is shared by all buttons.
func _palette_hover(id: String, on: bool) -> void:
	var b: Button = palette_buttons.get(id)
	if b == null:
		return
	_stats_preview(id, on)
	if on:
		b.tooltip_text = _part_tooltip(id)
		if _hand != null:
			_hand.warm(_fitted(id))          # built before it is taken: the first frame of the drag shows it
		_hover_part_id = id
		if baker != null:
			baker.start_hover(id)
			if baker.enabled:
				part_thumbs[id].texture = baker.hover_texture
				part_thumbs[id].self_modulate.a = 1.0
	elif _hover_part_id == id:
		_hover_part_id = ""
		if baker != null:
			baker.stop_hover()
		_show_thumb(id)

func _request_category(c: String) -> void:
	if baker != null and baker.enabled:
		baker.request_front(parts_db.ids_in(c))
		for k in parts_db.categories:
			for id in parts_db.ids_in(k):
				baker.request(id)

func _on_thumb_baked(id: String) -> void:
	var cat: String = parts_db.by_id[id]["category"]
	if part_thumbs.has(id) and _hover_part_id != id:
		_show_thumb(id)
	if category_tabs.has(cat) and parts_db.ids_in(cat)[0] == id:
		if category_glyph(cat) == null:
			category_tabs[cat].icon = baker.textures[id]

## Integration hook: replace a placeholder thumbnail with a real render.
func set_thumbnail(id: String, tex: Texture2D) -> void:
	thumbnails[id] = tex
	if part_thumbs.has(id):
		_show_thumb(id)

## Parts the player can place in a category now, and how many the category has in all.
func category_parts(c: String) -> Dictionary:
	var have := 0
	var ids: Array = parts_db.ids_in(c)
	for id in ids:
		if not palette_buttons.has(id) or palette_buttons[id].visible:
			have += 1
	return {"have": have, "total": ids.size()}

## The line under the category title: how many parts, and what unlocks the rest (so a one-part or empty category does not look broken).
func category_info_text(c: String) -> String:
	var n := category_parts(c)
	var have: int = n.have
	var total: int = n.total
	var es: bool = i18n.lang == "es"
	var t: String
	if have == 0:
		t = "Aún no tienes ninguna." if es else "You have no part yet."
	elif have == 1:
		t = "1 / %d" % total
	else:
		t = "%d / %d" % [have, total]
	if have < total and have == 0:
		t += (" %d por descubrir: peleas, amigos, huesos y fósiles." if es else " %d to discover: fights, friends, bones and fossils.") % (total - have)
	return t

func update_category_info() -> void:
	if cat_info != null:
		cat_info.text = category_info_text(current_category)
		var n := category_parts(current_category)
		cat_info.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_info.tooltip_text = "" if int(n.have) >= int(n.total) else ("Gánalas en peleas, con amigos o en huesos y fósiles." if i18n.lang == "es" else "Win them in fights, from friends, or in bones and fossils.")
	for c in category_tabs:
		category_tabs[c].modulate = Color(1, 1, 1, 1.0 if int(category_parts(c).have) > 0 else .55)

func palette_button_count() -> int:
	return palette_buttons.size()

func category_count() -> int:
	return category_tabs.size()

func mode_button_text(m: String) -> String:
	return mode_buttons[m].tooltip_text

func select_category(c: String) -> void:
	current_category = c
	for k in category_grids:
		category_grids[k].visible = k == c
		category_tabs[k].set_pressed_no_signal(k == c)
	if cat_title:
		cat_title.text = i18n.category(c)
	update_category_info()
	_request_category(c)

# =================================================================== right panel
func _build_right_panel() -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	card.offset_left = -282; card.offset_right = -14
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN      # content wider than the card grows inwards, never off the screen
	card.offset_top = 82; card.offset_bottom = -84
	right_card = card
	hud.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var content := VBoxContainer.new()
	drawer_content = content
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = T("Ponle nombre")
	name_edit.text = _own_name()
	name_edit.max_length = 80
	name_edit.text_submitted.connect(func(_t): name_edit.release_focus())
	name_edit.focus_exited.connect(func():
		if name_edit.text != _own_name():
			model.set_name_(name_edit.text)
			name_edit.text = _own_name())
	content.add_child(name_edit)
	var languages := HBoxContainer.new()
	for l in ["es", "en"]:
		var button := Button.new()
		button.text = l.to_upper()
		button.toggle_mode = true
		button.button_pressed = lang == l
		button.pressed.connect(set_lang.bind(l))
		languages.add_child(button)
	content.add_child(languages)
	panel_box = VBoxContainer.new()
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box.add_theme_constant_override("separation", 8)
	content.add_child(panel_box)
	set_details_open(false)

func _h2(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", ThemeFactory.AMBER)
	l.add_theme_font_size_override("font_size", 13)
	return l

func _note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(226, 0)
	l.add_theme_color_override("font_color", ThemeFactory.MUTED)
	l.add_theme_font_size_override("font_size", 12)
	return l

func _slider_row(label: String, value: float, lo: float, hi: float, step: float, on_change: Callable) -> Control:
	var box := VBoxContainer.new()
	var l := Label.new()
	l.text = label
	box.add_child(l)
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = step
	s.set_value_no_signal(value)
	s.custom_minimum_size = Vector2(226, 20)
	s.drag_started.connect(func(): model.begin(); _slider_tx = true)
	s.value_changed.connect(on_change)
	s.drag_ended.connect(func(_c): if _slider_tx: _slider_tx = false; model.end())
	box.add_child(s)
	return box

func _rebuild_panel() -> void:
	_rebuild_queued = false
	if panel_box == null or _slider_tx:
		return
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	match model.mode:
		"build": _panel_build()
		"paint": _panel_paint()
		"test": _panel_test()
	_sync_history()
	_wire_presses(panel_box)
	_fit_drawer.call_deferred()

## Paint mode keeps the drawer only as tall as its compact content; every other mode uses the full-height drawer.
func _fit_drawer() -> void:
	if right_card == null or drawer_content == null:
		return
	var scroll := drawer_content.get_parent() as ScrollContainer
	name_edit.visible = model.mode != "paint"
	drawer_content.get_child(1).visible = model.mode != "paint"
	if model.mode == "paint":
		var h := minf(drawer_content.get_combined_minimum_size().y + 20.0, hud.size.y - 84.0 - right_card.offset_top)      # as tall as its content, never over the Done bar
		scroll.custom_minimum_size.y = 0.0
		right_card.anchor_bottom = 0.0
		right_card.offset_bottom = right_card.offset_top + h
	else:
		scroll.custom_minimum_size.y = 0.0
		right_card.anchor_bottom = 1.0
		right_card.offset_bottom = -84.0          # clear of the Done bar

## A24: skeleton per body, actuation per limb. Readout "Actuación: <class> - <why>" for the body and for every limb,
## the count of actuation types (informational: the cost is a
## later sim rule). Purely visual for now (docs/godot/CREATURE-REALISM.md). Read-only here: a limb's actuation is
## changed only by clicking the limb (the actuator ring); there is no menu in this panel.
func _actuation_section() -> void:
	var bio: Dictionary = view.creature.bio if "creature" in view and view.creature != null else {}
	if bio.is_empty():
		return
	var C = load("res://creature/creature_bio.gd")
	panel_box.add_child(_h2(T("Actuación")))
	var sk := _note(T("Esqueleto") + ": " + T(C.label(bio["skeleton"])) + " - " + T(bio["skel_why"]))
	sk.name = "SkeletonReadout"
	panel_box.add_child(sk)
	# Identical limbs (same part type, actuation and reason) share one row and one choice.
	var groups := {}
	var order: Array = []
	for idx in bio["limbs"]:
		var L: Dictionary = bio["limbs"][idx]
		var key: String = "%s|%s|%s" % [L["type"], L["act"], L["why"]]
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(int(idx))
	for key in order:
		var ids: Array = groups[key]
		var L: Dictionary = bio["limbs"][ids[0]]
		var row := _note(T(parts_db_name(L["type"])) + (" x%d" % ids.size() if ids.size() > 1 else "") + ": " + T("Actuación") + ": " + T(C.label(L["act"])) + " - " + T(L["why"]))
		row.name = "Limb_%d" % ids[0]
		panel_box.add_child(row)
	var n := int(bio["act_types"])
	if n > 0:
		var mix := _note(("%d " % n) + (T("tipo de actuación") if n == 1 else T("tipos de actuación")) + (": +%d " % (n - 1) + T("metabolismo") if n > 1 else ""))
		mix.name = "ActuationMix"
		panel_box.add_child(mix)
	panel_box.add_child(HSeparator.new())

func parts_db_name(type: String) -> String:
	return i18n.part_name(type)

## Capabilities (web #caps): 1..5 pips per stat, plus the warnings from the part set.
func _caps_section() -> void:
	var st: Dictionary = view.stats() if view.has_method("stats") else {}
	if st.is_empty():
		return
	panel_box.add_child(_h2(T("Capacidades")))
	for pair in [["Velocidad", "vel"], ["Mordisco", "bite"], ["Canto", "sing"], ["Salud", "hp"]]:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = T(pair[0])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var pips := HBoxContainer.new()
		pips.name = "Pips_" + pair[1]
		pips.add_theme_constant_override("separation", 3)
		for i in 5:
			var d := ColorRect.new()
			d.custom_minimum_size = Vector2(14, 8)
			d.color = Color("8fd14f") if i < int(st.get(pair[1], 0)) else Color(1, 1, 1, .12)
			d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pips.add_child(d)
		row.add_child(pips)
		panel_box.add_child(row)
	var body: Dictionary = model.doc
	if model.limited():                    # there the shape does not change the grip (A261.3): the first body, with the parts of now
		var kind := func(p: Dictionary) -> bool: return parts_db.is_leg(p.type)
		body = {"nodes": nest_line.nodes, "parts": nest_line.parts.filter(kind) + model.doc.parts.filter(func(p): return not kind.call(p))}
	var grip: Dictionary = CporeWorld.grip_profile(JSON.stringify(body))
	var grip_label := _note(T("Agarre") + ": %d°" % roundi(float(grip.get("grip_deg", 51.6))))
	grip_label.name = "GripLimit"
	panel_box.add_child(grip_label)
	_actuation_section()
	for w in st.get("warn", []):
		var wl := _note(T(String(w)))
		wl.add_theme_color_override("font_color", Color("e8a23a"))
		panel_box.add_child(wl)
	panel_box.add_child(HSeparator.new())

func _panel_build() -> void:
	_caps_section()
	var sel: int = model.selected
	if sel >= 0 and sel < model.doc["parts"].size():
		var p: Dictionary = model.doc["parts"][sel]
		panel_box.add_child(_h2(i18n.part_name(p["type"])))
		var fixed: bool = model.limited() and parts_db.walks(p["type"])      # a leg of the alpha changes only in length, with the wheel
		for k in ([] if fixed else parts_db.param_keys(p["type"])):
			var r: Array = PartsDB.RANGES[k]
			panel_box.add_child(_slider_row(T(PartsDB.LABELS[k]), clampf(p.get(k, 0.0), r[0], r[1]), r[0], r[1], .01,
				func(v): if sel < model.doc["parts"].size(): model.set_param(sel, k, v)))
		var mirrored: bool = absf(sin(p["ang"])) >= .14 or parts_db.is_lateral(p["type"])
		if mirrored:
			panel_box.add_child(_note("⇋ " + T("Piezas en pareja: se reflejan a ambos lados")))
			if not parts_db.is_leg(p["type"]):
				# A24: any mirrored part can be made single (one giant claw, one eye). Which side matters later in the sim.
				var sob := OptionButton.new()
				sob.name = "SideChoice"
				for lbl in ["Pareja (ambos lados)", "Solo derecha", "Solo izquierda"]:
					sob.add_item(T(lbl))
				var cur := int(p.get("single", 0))
				sob.select(0 if cur == 0 else (1 if cur == 1 else 2))
				sob.item_selected.connect(func(i): model.set_part_key(sel, "single", [0, 1, -1][i]))
				panel_box.add_child(sob)
		if p["type"] in ["ojo", "tallo", "eye_triad"]:
			var pob := OptionButton.new()
			pob.name = "PupilChoice"
			var kinds := ["auto", "round", "slit", "bar"]
			for lbl in ["Pupila: según su vida", "Pupila redonda", "Pupila en rendija", "Pupila horizontal"]:
				pob.add_item(T(lbl))
			pob.select(maxi(kinds.find(String(p.get("pupil", "auto"))), 0))
			pob.item_selected.connect(func(i): model.set_part_key(sel, "pupil", kinds[i]))
			panel_box.add_child(pob)
		if WingPanel.is_wing(p):
			WingPanel.build(panel_box, model, view, sel, Callable(self, "T"))
			if nest_world != null:             # at the nest only the kinds already found: the core refuses the others
				var fam := panel_box.find_child("WingFamily", true, false) as OptionButton
				var kinds_: Array = load(WingPanel.WING_PATH).FAMILY_IDS
				for k in kinds_.size():
					fam.set_item_disabled(k, not nest_rows.any(func(r): return r.id == kinds_[k]))
		var del := Button.new()
		del.text = T("Quitar pieza") + "  (Del)"
		del.pressed.connect(func(): on_key_delete(); _shiver_body())
		del.visible = not fixed
		panel_box.add_child(del)
	panel_box.add_child(HSeparator.new())
	panel_box.add_child(_h2(T("Columna")))

	var nrow := VBoxContainer.new()
	var addb := Button.new()
	addb.text = "+ " + T("Añadir vértebra")
	addb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addb.disabled = not model.can_add_vertebra()
	addb.pressed.connect(func(): model.add_vertebra(clampi(_hover_node if _hover_node >= 0 else model.doc["nodes"].size() / 2, 0, model.doc["nodes"].size() - 2)))
	nrow.add_child(addb)
	var remb := Button.new()
	remb.text = "− " + T("Quitar vértebra")
	remb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remb.disabled = not model.can_remove_vertebra()
	remb.pressed.connect(func(): model.remove_vertebra(_hover_node if _hover_node >= 0 else model.doc["nodes"].size() / 2))
	nrow.add_child(remb)
	panel_box.add_child(nrow)
	panel_box.add_child(HSeparator.new())
	if dev_tools:
		_dev_bodies()
	_regions_section()

## New, Save and Load: always for us; for a player only in the creator of the start screen (at the nest the body is kept by the game itself).
func _files_on() -> bool:
	return dev_tools or nest_world == null

func _dev_bodies() -> void:
	panel_box.add_child(_h2(T("Criatura")))
	var chips := HFlowContainer.new()
	for s in Model.SEEDS:
		var b := Button.new()
		b.text = s
		b.pressed.connect(func(): model.new_from_seed(s); frame_creature())
		chips.add_child(b)
	var rb := Button.new()
	rb.text = T("Al azar")
	rb.name = "RandomButton"
	rb.pressed.connect(func(): model.new_random(); frame_creature())
	chips.add_child(rb)
	var cb := Button.new()
	cb.text = T("Copiar genoma")
	cb.name = "CopyButton"
	cb.pressed.connect(copy_genome)
	chips.add_child(cb)
	panel_box.add_child(chips)
	panel_box.add_child(HSeparator.new())

func copy_genome() -> void:
	DisplayServer.clipboard_set(JSON.stringify(model.doc))
	_flash(T("Genoma copiado"))

const REGION_FAMILIES := [["horns", "Cuernos"], ["plates", "Placas"], ["tendrils", "Filamentos"]]
const REGION_SURFACES := [["torso", "Torso"], ["neck", "Cuello"], ["tail", "Cola"]]
const REGION_SLIDERS := [["position", "Posición", 0.0, 1.0, .01], ["coverage", "Cobertura", 0.0, 1.0, .01],
	["angle", "Ángulo", -3.14, 3.14, .01], ["length", "Largo", .2, 2.4, .05], ["count", "Cantidad", 1, 18, 1],
	["curve", "Curvatura", -1.0, 1.0, .05], ["branches", "Ramas", 0, 3, 1]]

## Growth regions (web growthPanel): horns, plates and tendrils laid on the body; cosmetic only.
func _regions_section() -> void:
	panel_box.add_child(_h2(T("Regiones")))
	var regs: Array = model.doc["regions"]
	var chips := HFlowContainer.new()
	for i in regs.size():
		var b := Button.new()
		b.name = "Region_%d" % i
		var fam := "Cuernos"
		for f in REGION_FAMILIES:
			if f[0] == regs[i]["family"]:
				fam = f[1]
		b.text = "%s %d" % [T(fam), i + 1]
		b.toggle_mode = true
		b.button_pressed = i == model.selected_region
		b.pressed.connect(func(): model.selected_region = i; model.selected = -1; model.selection_changed.emit())
		chips.add_child(b)
	panel_box.add_child(chips)
	var acts := HFlowContainer.new()
	var add := Button.new()
	add.name = "AddRegion"
	add.text = T("Añadir región")
	add.disabled = regs.size() >= Model.MAX_REGIONS
	add.pressed.connect(func(): model.add_region(false))
	acts.add_child(add)
	var r_ok: bool = model.selected_region >= 0 and model.selected_region < regs.size()
	if r_ok:
		var dup := Button.new()
		dup.text = T("Duplicar")
		dup.name = "DuplicateRegion"
		dup.disabled = regs.size() >= Model.MAX_REGIONS
		dup.pressed.connect(func(): model.add_region(true))
		acts.add_child(dup)
		var del := Button.new()
		del.text = T("Eliminar")
		del.name = "DeleteRegion"
		del.pressed.connect(func(): model.delete_region())
		acts.add_child(del)
	panel_box.add_child(acts)
	if r_ok:
		var r: Dictionary = regs[model.selected_region]
		for pair in [["family", REGION_FAMILIES, "Forma"], ["surface", REGION_SURFACES, "Superficie"]]:
			var row := HBoxContainer.new()
			var l := Label.new()
			l.text = T(pair[2])
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			var ob := OptionButton.new()
			ob.name = "Opt_" + pair[0]
			var sel_i := 0
			for j in pair[1].size():
				ob.add_item(T(pair[1][j][1]), j)
				if pair[1][j][0] == r[pair[0]]:
					sel_i = j
			ob.select(sel_i)
			var key: String = pair[0]
			var opts: Array = pair[1]
			ob.item_selected.connect(func(j): model.set_region(key, opts[j][0]))
			row.add_child(ob)
			panel_box.add_child(row)
		for sp in REGION_SLIDERS:
			var key: String = sp[0]
			panel_box.add_child(_slider_row(T(sp[1]), float(r[key]), sp[2], sp[3], sp[4], func(v): model.set_region(key, v)))
		var mir := CheckBox.new()
		mir.text = T("Espejo")
		mir.button_pressed = bool(r["mirror"])
		mir.toggled.connect(func(on): model.set_region("mirror", on))
		panel_box.add_child(mir)
		if dev_tools:
			panel_box.add_child(_note("%s: %d" % [T("Semilla"), int(r["seed"])]))
		var vary := Button.new()
		vary.text = T("Nueva variante")
		vary.name = "VaryRegion"
		vary.pressed.connect(func(): model.vary_region())
		panel_box.add_child(vary)
	panel_box.add_child(_note(T("Detalles artísticos; no cambian las capacidades.")))

func _panel_paint() -> void:
	var s: Dictionary = model.doc["skin"]
	panel_box.add_child(_h2(T("Piel")))
	panel_box.add_child(_note(T("Dibujo")))
	var seg := HBoxContainer.new()
	for i in 4:
		var b := Button.new()
		b.text = T(Model.PATTERNS[i])
		b.toggle_mode = true
		b.button_pressed = int(s["pat"]) == i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func(): model.set_skin("pat", i))
		seg.add_child(b)
	panel_box.add_child(seg)
	panel_box.add_child(_note(T("Colores")))
	var cols := HBoxContainer.new()
	var labels := ["Color base", "Color del dibujo", "Color del vientre"]
	var keys := ["cA", "cB", "cC"]
	for i in 3:
		var cb := ColorPickerButton.new()
		cb.color = Color(s[keys[i]])
		cb.edit_alpha = false
		cb.custom_minimum_size = Vector2(70, 32)
		cb.tooltip_text = T(labels[i])
		cb.name = "Color_" + keys[i]
		cb.pressed.connect(func(): if not _slider_tx: model.begin(); _slider_tx = true)
		cb.color_changed.connect(func(c): model.set_skin(keys[i], "#" + c.to_html(false)))
		cb.popup_closed.connect(func(): if _slider_tx: _slider_tx = false; model.end())
		cols.add_child(cb)
	panel_box.add_child(cols)
	var more_btn := Button.new()
	more_btn.name = "PaintMore"
	more_btn.toggle_mode = true
	more_btn.button_pressed = _paint_more
	more_btn.text = T("Más")
	more_btn.pressed.connect(func(): _paint_more = more_btn.button_pressed; _queue_rebuild())
	panel_box.add_child(more_btn)
	var more := VBoxContainer.new()
	more.name = "PaintMoreBox"
	more.visible = _paint_more
	panel_box.add_child(more)
	more.add_child(_slider_row(T("Escama"), s["scale"], 3, 14, .5, func(v): model.set_skin("scale", v)))
	more.add_child(_slider_row(T("Brillo"), s["wet"], 0, 1, .01, func(v): model.set_skin("wet", v)))
	# Realism pilot controls (optional genome keys, previewed live): countershading and pattern tuning.
	more.add_child(_note(T("Biología")))
	more.add_child(_slider_row(T("Contrasombreado"), s.get("cs", .5), 0, 1, .01, func(v): model.set_skin("cs", v)))
	if int(s["pat"]) > 0:
		more.add_child(_slider_row(T("Tamaño del dibujo"), s.get("ps", 1.0), .5, 2, .05, func(v): model.set_skin("ps", v)))
		more.add_child(_slider_row(T("Contraste del dibujo"), s.get("pc", 1.0), 0, 1, .01, func(v): model.set_skin("pc", v)))
	if int(s["pat"]) == 2:
		var ros := CheckBox.new()
		ros.text = T("Rosetas")
		ros.name = "Rosettes"
		ros.button_pressed = int(s.get("ros", 0)) == 1
		ros.toggled.connect(func(on): model.set_skin("ros", 1 if on else 0))
		more.add_child(ros)
	panel_box.add_child(HSeparator.new())
	panel_box.add_child(_h2(T("Combinaciones")))
	var chips := HFlowContainer.new()
	for i in Model.PALETTES.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 26)
		b.icon = _palette_swatch(Model.PALETTES[i])
		b.expand_icon = true
		b.pressed.connect(func(): model.apply_palette(i))
		chips.add_child(b)
	panel_box.add_child(chips)

func _palette_swatch(p: Array) -> ImageTexture:
	var img := Image.create(54, 20, false, Image.FORMAT_RGBA8)
	for x in 54:
		var c := Color(p[0]) if x < 27 else (Color(p[1]) if x < 42 else Color(p[2]))
		for y in 20:
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _panel_test() -> void:
	panel_box.add_child(_h2(T("Animación")))
	var play := Button.new()
	play.name = "PlayButton"
	play.toggle_mode = true
	play.button_pressed = model.playing
	play.text = ("■ " + T("Parar")) if model.playing else ("▶ " + T("Reproducir"))
	play.custom_minimum_size = Vector2(0, 38)
	play.pressed.connect(toggle_play)
	panel_box.add_child(play)
	panel_box.add_child(HSeparator.new())
	_caps_section()
	panel_box.add_child(_h2(T("Acciones")))
	var acts := HFlowContainer.new()
	for a in [["bite", "Morder"], ["sing", "Cantar"]]:
		var ab := Button.new()
		ab.name = "Act_" + a[0]
		ab.text = T(a[1])
		var act: String = a[0]
		ab.pressed.connect(func(): do_action(act))
		acts.add_child(ab)
	var run := Button.new()
	run.name = "Act_run"
	run.toggle_mode = true
	run.button_pressed = _run
	run.text = T("Andar") if _run else T("Correr")
	run.pressed.connect(toggle_run)
	acts.add_child(run)
	panel_box.add_child(acts)
	panel_box.add_child(_note(T("Tu criatura camina sola: nada está animado a mano")))


# =================================================================== actions (shared by UI, keys and tests)
var _run := false

func do_action(a: String) -> void:
	view.trigger(a)

func toggle_run() -> void:
	_run = not _run
	view.set_run(_run)
	_queue_rebuild()

func set_mode(m: String) -> void:
	_cancel_drag()
	_pending_type = ""
	model.set_mode(m)
	if env_node.has_method("set_test_mode"):
		env_node.set_test_mode(m == "test")
	overlay.queue_redraw()
	for k in mode_buttons:
		mode_buttons[k].set_pressed_no_signal(k == m)
	_set_hint("")
	if palette_card != null:               # the palette only works while building
		palette_card.modulate = Color.WHITE if m == "build" else Color(1, 1, 1, 0.0)
		palette_card.mouse_filter = Control.MOUSE_FILTER_STOP if m == "build" else Control.MOUSE_FILTER_IGNORE
	set_palette_open(false)
	set_details_open(m != "build")
	_queue_rebuild()

func set_lang(l: String) -> void:
	lang = l
	i18n.lang = l
	_build_hud()
	_apply_model()
	if nest_world != null:
		_build_nest_shop()

func toggle_play() -> void:
	model.set_playing(not model.playing)
	_queue_rebuild()

func on_undo() -> void:
	_cancel_drag()
	_slider_tx = false                     # a slider in the hand lets go too (the model drops its open edit)
	var was := _nest_levels()
	model.undo()
	_nest_follow(was)

func on_redo() -> void:
	_cancel_drag()
	_slider_tx = false
	var was := _nest_levels()
	model.redo()
	_nest_follow(was)

## Levels planned at the nest are an edit like any other: undo and redo take the plan (and its price) with them.
func _nest_levels() -> Dictionary:
	var out := {}
	if nest_world != null:
		for part in model.doc.parts:
			out[part.type] = [int(part.get("level", 1)), int(part.get("tier", 0))]
	return out

func _nest_follow(was: Dictionary) -> void:
	if nest_world == null:
		return
	var now := _nest_levels()
	for id in now:
		if was.has(id) and was[id] != now[id]:
			nest_plan[id] = {"level": now[id][0], "tier": now[id][1]}
	_nest_refresh()

func on_key_delete() -> void:
	if _drag.get("kind", "") == "new":     # a part still on its way from the palette is let go; the selected one is not touched
		_cancel_drag()
		return
	_cancel_drag()                         # the hand first: a drag left open would go on with whatever part takes the index
	if model.mode == "build" and model.selected >= 0:
		if model.remove_part(model.selected):
			_sound("remove")

## Add a part from the palette at a spine position/angle (what a drop does after hit-testing).
func drop_part_at_t(type: String, t: float, ang: float) -> int:
	return model.add_part(type, t, ang)

func save_current() -> String:
	var path: String = storage.save(model.get_doc())
	if path != "":
		model.dirty = false
		_flash(T("Guardado") + ": " + path.get_file())
		creature_saved.emit(path)
	return path

func load_saved(file: String) -> bool:
	var r: Dictionary = storage.load_named(file, parts_db.by_id)
	return _apply_import(r)

func import_path(path: String) -> bool:
	return _apply_import(storage.import_from(path, parts_db.by_id))

func export_path(path: String) -> bool:
	return storage.export_to(model.get_doc(), path) != ""

func _apply_import(r: Dictionary) -> bool:
	if not r["ok"]:
		_flash(T("Genoma no válido") + ": " + str(r["error"]))
		return false
	var w: Array = r.get("warnings", [])
	if model.import_doc(r["genome"])["ok"]:
		frame_creature()
		_flash(" · ".join(w.map(func(x): return T(x))) if not w.is_empty() else T("Diseño cargado"))
		return true
	return false

func _fill_load_menu() -> void:
	_load_menu.clear()
	for f in storage.list():
		_load_menu.add_item(f)

func _on_file_menu(id: int) -> void:
	match id:
		0: model.new_from_seed(_starter_seed()); frame_creature()
		1: save_current()
		3: _open_dialog("import")
		4: _open_dialog("export")

func _open_dialog(kind: String) -> void:
	_file_mode = kind
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.use_native_dialog = true
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.add_filter("*.json", "cpore.creature JSON")
		_file_dialog.file_selected.connect(func(p): if _file_mode == "import": import_path(p) else: export_path(p))
		add_child(_file_dialog)
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE if kind == "import" else FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.current_file = "primigenia-creature.json"
	_file_dialog.popup_centered(Vector2i(720, 480))

# =================================================================== hints
func _set_hint(t: String) -> void:
	if hint_label == null:
		return
	hint_label.remove_theme_color_override("font_color")
	hint_label.add_theme_color_override("font_color", ThemeFactory.MUTED)
	hint_label.text = T(t)
	hint_label.visible = t != ""

## The name the player gave: a starter still has the name of its file, and that is no name (the empty field says "Ponle nombre").
func _own_name() -> String:
	return Session.shown_name(str(model.doc.get("name", "")))

func _flash(t: String, warn := false) -> void:
	hint_label.add_theme_color_override("font_color", Color("ff8a73") if warn else ThemeFactory.MUTED)
	hint_label.text = t
	hint_label.show()
	_flash_timer = 2.6

# =================================================================== input
func _set_hover(n: int) -> void:
	_hover_node = n
	if n < 0:
		_spine_hover = false
		_arrow_hot = ""
		_hover_leg = -1
		view.set_hover_leg(-1)
		view.set_hover_node(-1)
		view.set_hover_part(-1)
		view.set_bead_hot(false)
		view.set_spine_visible(false)

## Over the world, every key ends here: E opened a second editor, J the journal and B or 1-4 gave orders to the paused world behind.
## Last of the key handlers (after _unhandled_key_input of the tutorial's strip), first of the game's _unhandled_input (last in the tree).
func _unhandled_input(e: InputEvent) -> void:
	if nest_world != null and e is InputEventKey:
		get_viewport().set_input_as_handled()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if (focus is LineEdit and focus.is_editing()) or focus is TextEdit:      # a name field that is no longer being written does not keep Esc for itself
		return
	var ctrl: bool = e.ctrl_pressed or e.meta_pressed
	if _confirm != null:                   # the confirm panel owns the keyboard: Enter = its default, Esc = keep editing
		if e.keycode == KEY_ESCAPE:
			var on_esc := _confirm_esc
			_close_confirm()
			if on_esc.is_valid():
				on_esc.call()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER:
			var d := _confirm.find_child("ConfirmPrimary", true, false) as Button
			if d != null:
				d.pressed.emit()
			get_viewport().set_input_as_handled()
		return
	match e.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not e.echo and _drag.is_empty() and _pending_type == "":
				request_done()
				get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			var busy: bool = not _drag.is_empty() or _pending_type != ""
			_cancel_drag()
			_pending_type = ""
			_set_hint("")
			if nest_world != null:
				get_viewport().set_input_as_handled()      # never reaches the game menu behind the overlay
				if not busy:
					request_cancel()       # in the nest, Esc with nothing in hand cancels the edit and leaves (confirm if there are changes)
		KEY_Z:
			if ctrl:
				if e.shift_pressed: on_redo()
				else: on_undo()
				get_viewport().set_input_as_handled()
		KEY_Y:
			if ctrl:
				on_redo()
				get_viewport().set_input_as_handled()
		KEY_S:
			if ctrl and _files_on():
				save_current()
				get_viewport().set_input_as_handled()
		KEY_O:
			if ctrl and dev_tools:
				_open_dialog("import")
		KEY_I:
			if not ctrl and not e.echo:
				set_stats_open(not stats_open)
				get_viewport().set_input_as_handled()
		KEY_DELETE, KEY_BACKSPACE:
			if model.mode == "build" and model.selected >= 0:
				on_key_delete()
				get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			if model.mode == "build" and model.selected >= 0:
				var dt := .02 * (1 if e.keycode == KEY_RIGHT else (-1 if e.keycode == KEY_LEFT else 0))
				var da := .05 * (1 if e.keycode == KEY_DOWN else (-1 if e.keycode == KEY_UP else 0))
				model.nudge_part(model.selected, dt, da)
				get_viewport().set_input_as_handled()



func _input(e: InputEvent) -> void:

	if e is InputEventMouseButton or e is InputEventKey:
		_idle = 0.0
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and not _drag.is_empty() and not _drag.has("by"):
		_cancel_drag()                     # pressed again and the release never came: over a panel that panel gets the next one, and the drag stayed for ever
	# palette drags end anywhere on screen
	if _drag.get("kind", "") == "new":
		if e is InputEventMouseMotion:
			_mouse = e.position
			if _drag["moved"]:
				_update_new_drag(e.position)
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_finish_new_drag(e.position)

func _palette_input(e: InputEvent, id: String) -> void:
	if model.mode != "build":
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_cancel_drag()
		if not can_afford(id):               # ED-2: a part that costs more than the DNA left does not start a drag
			_pending_type = ""
			_click()
			_refuse_add(id)
			return
		_drag = {"kind": "new", "type": id, "start": get_viewport().get_mouse_position(), "moved": false, "idx": -1, "tx": false, "over": false}
		_pending_type = ""
		_carry(_fitted(id), get_viewport().get_mouse_position(), Vector2.ZERO, false)
		_sound("take")
	elif e is InputEventMouseMotion and _drag.get("kind", "") == "new":
		if not _drag["moved"] and (get_viewport().get_mouse_position() - _drag["start"]).length() > 6.0:
			_drag["moved"] = true
			_update_new_drag(get_viewport().get_mouse_position())

## While a palette part is dragged: over the body the real part is in the document and follows the cursor
## (snapped, real orientation, mirrored); off the body only the thumbnail ghost follows.
func _in_scene(gpos: Vector2) -> bool:
	return Rect2(stage.global_position, stage.size).has_point(gpos) and not _over_hud(gpos)

## A part off the body: over the palette its picture, anywhere else the part itself, at the depth of the body, turned as it would land there.
## `at` is where its base goes on the stage; `on` lays it on the skin (a part still waiting for the click that places it).
func _carry(p: Dictionary, gpos: Vector2, at: Vector2, wrong: bool, on := {}) -> void:
	var scene := _hand != null and _in_scene(gpos)
	_ghost.visible = not scene and not _drag.is_empty()
	if _ghost.visible:
		_ghost.texture = _thumb_tex(p["type"], parts_db.by_id[p["type"]]["category"])
		_ghost.modulate = Color.WHITE
		_ghost.position = gpos - Vector2(52, 52)
	if not scene:
		if _hand != null:
			_hand.let_go()
		return
	var near := on if not on.is_empty() else _nearest_body(at)
	var t: float = near.get("t", p["t"])
	var ang: float = near.get("ang", p["ang"])
	if _drag.get("kind", "") == "new" or _pending_type != "":
		p = _fitted(p["type"], t)
	var r := _stage_ray(at)
	var face := -camera.global_transform.basis.z
	var deep: Vector3 = near.get("point", _target)
	var pos: Vector3 = on["point"] if not on.is_empty() else r[0] + r[1] * ((deep - r[0]).dot(face) / r[1].dot(face))
	_hand.hold(p, pos, t, ang, wrong, near)

## A part of the palette as it would be on the body at `t`: the size fits the place.
func _fitted(type: String, t := -1.0) -> Dictionary:
	var p: Dictionary = parts_db.defaults(type)
	if t >= 0.0:
		p["t"] = t
	model.fit_default_size(p)
	return p

## Nothing in the hand any more.
func _hand_down() -> void:
	_ghost.visible = false
	if _hand != null:
		_hand.let_go()

func _update_new_drag(gpos: Vector2) -> void:
	var d := _drag
	var local := gpos - stage.global_position
	var inside := _in_scene(gpos)
	var h := _aim_body(local, d["over"]) if inside else {}
	d["over"] = not h.is_empty()
	if d["over"]:
		if d["idx"] < 0:
			if not d["tx"]:                     # once per drag: leaving the body and coming back opened a second edit that nothing closed
				model.begin()
				d["tx"] = true
			d["idx"] = model.add_part(d["type"], h["t"], h["ang"])
			if d["idx"] < 0:
				_refuse_add(d["type"])
		else:
			model.place_part(d["idx"], h["t"], h["ang"], true)      # A73: the part keeps its proportion to the body under the cursor
		d["point"] = h["point"]
	elif d["idx"] >= 0:
		model.remove_part(d["idx"])
		d["idx"] = -1
	if d["over"]:
		_hand_down()
	else:
		_carry(_fitted(d["type"]), gpos, local, true)
	overlay.queue_redraw()

func _finish_new_drag(pos: Vector2) -> void:
	var d := _drag
	_drag = {}
	_hand_down()
	if not d["moved"]:
		_pending_type = d["type"]          # click: the part comes along with the pointer, a second click places it
	else:
		if d["idx"] >= 0:
			model.end()
			_dropped(d["idx"], d.get("point", Vector3.ZERO))
		elif d["tx"]:
			model.cancel()
	overlay.queue_redraw()

## Drop feedback: the part pops, a ring spreads on the surface, a click.
func _dropped(idx: int, point: Vector3) -> void:
	view.pulse_part(idx)
	_drop_fx = {"point": point, "t": 0.0}
	creator_ev("part_placed", {"idx": idx})
	creator_ev("drop_ring", {"idx": idx})
	_sound("place")
	_puff_fx = {"point": point, "t": 0.0}
	creator_ev("puff_spawned", {"idx": idx})
	var cost := maxi(0, _body_cost(model.doc) - _dna_ref)      # what the player pays: at the nest a part already owned is free, and a part that only moved costs nothing
	if cost > 0:
		_popup_wait = {"t": 0.0, "cost": cost, "point": point}
		_tick_counter(false)
	if view.has_method("look_at_part"):
		view.look_at_part(idx)

func _dna_panel() -> Control:
	var n: Node = dna_label
	while n != null and not (n is PanelContainer):
		n = n.get_parent()
	return n as Control

## Counter tick: a short press-style pulse (1 -> 1.06 -> 1, ease-out); a red shake when the part does not fit.
func _tick_counter(over: bool) -> void:
	var panel := _dna_panel()
	if panel == null:
		return
	if _fx_tween != null and _fx_tween.is_valid():
		_fx_tween.kill()
	panel.pivot_offset = panel.size / 2.0
	_fx_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if over:
		panel.modulate = Color(1.0, .55, .5)
		for k in 4:
			_fx_tween.tween_property(panel, "rotation_degrees", (3.0 if k % 2 == 0 else -3.0) * (1.0 - float(k) / 4.0), .045)
		_fx_tween.tween_property(panel, "rotation_degrees", 0.0, .05)
		_fx_tween.tween_property(panel, "modulate", Color.WHITE, .2)
	else:
		_fx_tween.tween_property(panel, "scale", Vector2.ONE * 1.06, .08)
		_fx_tween.tween_property(panel, "scale", Vector2.ONE, .16)

## Floating "+N": appears ~0.3 s after the drop beside the part, rises and fades over 0.45 s (ease-out), then is gone.
func _tick_drop_fx(dt: float) -> void:
	if not _puff_fx.is_empty():
		_puff_fx["t"] += dt
		if _puff_fx["t"] > PUFF_LEN:
			_puff_fx = {}
	if not _popup_wait.is_empty():
		_popup_wait["t"] += dt
		if _popup_wait["t"] >= POPUP_DELAY:
			_popup_point = _popup_wait["point"]
			_popup_t = 0.0
			if _popup != null:
				_popup.queue_free()
			_popup = Label.new()
			_popup.name = "CostPopup"
			_popup.text = "+%d" % int(_popup_wait["cost"])
			_popup.add_theme_font_size_override("font_size", 24)
			_popup.add_theme_color_override("font_color", Color("8fe36a"))
			_popup.add_theme_color_override("font_outline_color", Color(0, 0, 0, .75))
			_popup.add_theme_constant_override("outline_size", 5)
			_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(_popup)
			_popup_wait = {}
			creator_ev("cost_popup_shown", {"cost": int(_popup.text.substr(1))})
	if _popup != null:
		_popup_t += dt
		var k := clampf(_popup_t / POPUP_LIFE, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var off := stage.global_position - overlay.global_position
		if camera != null and not camera.is_position_behind(_popup_point):
			_popup.position = camera.unproject_position(_popup_point) + off + Vector2(10, -18 - POPUP_RISE * e)
		_popup.modulate.a = 1.0 if k < .4 else 1.0 - (k - .4) / .6
		if k >= 1.0:
			var c := int(_popup.text.substr(1))
			_popup.queue_free()
			_popup = null
			creator_ev("cost_popup_hidden", {"cost": c})

func _over_hud(global_pos: Vector2) -> bool:
	for c in hud.get_children():
		if c is PanelContainer and c.is_visible_in_tree() and c.get_global_rect().has_point(global_pos):
			return true
	return false

func _cancel_drag() -> void:
	_close_ring()
	if _drag.get("tx", false):
		model.cancel()
	if _drag.get("kind", "") == "part":
		view.hide_part(-1, false)
	view.set_active_node(-1)
	_drag = {}
	if _ghost:
		_hand_down()
	if _wheel_open:
		_close_wheel_tx()

func _stage_input(e: InputEvent) -> void:
	_idle = 0.0
	if e is InputEventMouseMotion:
		_mouse = e.position
		_stage_motion(e)
	elif e is InputEventMouseButton:
		_mouse = e.position
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _stage_press(e)
			else: _stage_release(e)
		elif e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			# One hand at a time: the camera button does nothing while the left one holds something, and letting it go ends only its own drag.
			if e.pressed and _drag.is_empty(): _drag = {"kind": "cam", "last": e.position, "moved": false, "by": e.button_index}
			elif not e.pressed and _drag.get("by", -1) == e.button_index: _drag = {}
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			_stage_wheel(1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0, e.position)

func _handles() -> Dictionary:
	# The one handle of the selected part (A260.9): {c: its base on the screen, and for the arc that turns it rot: its middle, r: radius, a: angle of its middle, sign}
	if model.mode != "build" or model.selected < 0 or model.selected >= model.doc["parts"].size() or model.playing \
			or (_drag.get("kind", "") != "rot" and view.has_method("held_part") and view.held_part() >= 0):      # held_part also names the part this very arc is turning
		return {}
	var a: Dictionary = view.part_anchor(model.selected)
	if a.is_empty() or camera.is_position_behind(a["pos"]):
		return {}
	var p: Dictionary = model.doc["parts"][model.selected]
	var at: Vector3 = a["pos"]
	var sgn := -1.0                            # screen angles grow clockwise, `rot` the other way round when the skin looks at the camera
	if view.has_method("surface_axes"):
		# of a pair, the copy that looks at the camera; the mirrored one turns the other way
		var best := -INF
		for side in ([1] if absf(sin(float(p["ang"]))) < Model.MID_MIN_SIN else [1, -1]):
			var ax: Dictionary = view.surface_axes(model.selected, side)
			if ax.is_empty() or camera.is_position_behind(ax.p):
				continue
			var f: float = (ax.n as Vector3).dot((camera.global_position - ax.p).normalized())
			if f > best:
				best = f
				at = ax.p
				sgn = -float(side) * (1.0 if f >= 0.0 else -1.0)
	var c := camera.unproject_position(at)
	if not c.is_finite() or c.length() > 1e4:
		return {}                              # beside a close camera, as the arrows of the spine: too far off the screen for the engine to draw (bot, seed 20)
	var out := {"c": c}
	if not parts_db.is_leg(p["type"]):
		var r: float = _drag["r"] if _drag.get("kind", "") == "rot" else _arc_radius(model.selected, c)
		var mid := -PI * .5 + sgn * float(p.get("rot", 0.0))
		out["rot"] = c + Vector2.from_angle(mid) * r
		out["r"] = r
		out["a"] = mid
		out["sign"] = sgn
	return out

const ARC_SPAN := deg_to_rad(110.0)      # starting values of the arc (test_hand arc)
const ARC_MIN_PX := 28.0
const ARC_MAX_PX := 140.0
const ARC_GAP_PX := 10.0                 # between the part and its arc
const ARC_BAND_PX := 12.0                # answers this far to either side of the line: 24 px, the least size of a target in WCAG 2.2 (2.5.8)
const ARC_IN_S := .12
var _arc_a := 0.0

## Just outside the drawing of the part, seen from its base.
func _arc_radius(i: int, c: Vector2) -> float:
	var r := 0.0
	if "creature" in view and view.creature != null and view.has_method("_screen_box"):
		var near := INF
		for e in view.creature.parts:
			if e.index != i:
				continue
			var b: Rect2 = view._screen_box(camera, [e.node])
			if b.size.x <= 0.0 or b.get_center().distance_to(c) >= near:
				continue                         # the other copy of a pair
			near = b.get_center().distance_to(c)
			r = 0.0
			for k in [b.position, b.end, Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y)]:
				r = maxf(r, c.distance_to(k))
	return clampf(r + ARC_GAP_PX, ARC_MIN_PX, ARC_MAX_PX)

## The arc is there only for a hand that holds nothing else.
func _show_arc() -> bool:
	return _pending_type == "" and _drag.get("kind", "rot") in ["rot", "cam"]

func _on_arc(pos: Vector2, hs: Dictionary) -> bool:
	if not hs.has("rot") or not _show_arc():
		return false
	var v: Vector2 = pos - hs.c
	return absf(v.length() - hs.r) <= ARC_BAND_PX and absf(wrapf(v.angle() - hs.a, -PI, PI)) <= ARC_SPAN * .5 + ARC_BAND_PX / hs.r

func _tick_arc(dt: float) -> void:
	_arc_a = (1.0 if _reduced_motion() else minf(1.0, _arc_a + dt / ARC_IN_S)) if model.selected >= 0 and _show_arc() else 0.0

func _draw_arc_handle(off: Vector2, hs: Dictionary) -> void:
	if not hs.has("rot") or not _show_arc() or _arc_a <= 0.0:
		return
	var alpha := 1.0 - pow(1.0 - _arc_a, 3.0)
	var c: Vector2 = hs.c + off
	var hot: bool = _arc_hot or _drag.get("kind", "") == "rot"
	var full: bool = _scale_fx.get("limit", false) and _scale_fx.get("part", -1) == model.selected
	var col := Color(ThemeFactory.DANGER if full else ThemeFactory.AMBER, alpha)      # red: it grows or shrinks no further
	var a0: float = hs.a - ARC_SPAN * .5
	var a1: float = hs.a + ARC_SPAN * .5
	for pass_ in 2:
		var ink := pass_ == 0
		var tint := Color(ThemeFactory.INK, alpha * .7) if ink else col
		var w := (3.5 if hot else 2.5) + (2.5 if ink else 0.0)
		overlay.draw_arc(c, hs.r, a0, a1, 40, tint, w, true)
		for e in [[a0, -1.0], [a1, 1.0]]:
			var p: Vector2 = c + Vector2.from_angle(e[0]) * hs.r
			var t := Vector2.from_angle(e[0] + PI * .5 * e[1])
			var n := t.orthogonal()
			var s := 10.0 if ink else 7.5
			overlay.draw_colored_polygon(PackedVector2Array([p + t * s, p - t * s * .3 + n * s * .7, p - t * s * .3 - n * s * .7]), tint)
var _arc_hot := false

## The view's own marks of a chosen part (two rings, the green bead, the green ring of the limbs) give way to the arc: one handle, not four (A260.9).
func _hide_old_handles() -> void:
	var old: Array = (view.get("_rings") if view.get("_rings") is Array else []) + [view.get("_rot_bead"), view.get("_ring_green")]
	for n in old:
		if n is VisualInstance3D:
			n.layers = 0

## Joint handles of the limb under the cursor, else of the selected leg: always live, no mode switch.
func _joint_handles() -> Array:
	var js := []
	if model.mode != "build" or model.playing:
		return js
	var leg: int = view.handle_leg()
	if leg < 0 or leg >= model.doc["parts"].size() or not model.doc["parts"][leg].has("f"):
		return js                          # sprinter, sucker, spring, hoof and gecko legs take their pose from the body (creature.gd _fitted_pose): no joint to pull
	for h in view.leg_handles(leg):
		if not camera.is_position_behind(h.pos):
			js.append({"joint": h.joint, "side": h.side, "screen": camera.unproject_position(h.pos), "leg": leg})
	return js

func _near_joint(pos: Vector2) -> Dictionary:
	for j in _joint_handles():
		if pos.distance_to(j["screen"]) < HANDLE_PX:
			return j
	return {}

## The two spine arrows: {head|tail: {pos, dir, node, off}} in stage pixels. head = last node (neck and head), tail = node 0.
func spine_arrows() -> Dictionary:
	var out := {}
	if model.mode != "build" or model.playing:
		return out
	var pts: PackedVector3Array = view.spine_node_positions()
	var N: Array = model.doc["nodes"]
	if pts.size() < 4 or pts.size() != N.size():
		return out
	for head in [true, false]:
		var i: int = pts.size() - 1 if head else 0
		var j: int = i - 1 if head else 1
		var d3 := (pts[i] - pts[j]).normalized()
		var pixel_world := 2.0 * _dist * tan(deg_to_rad(camera.fov) / 2.0) / maxf(stage.size.y, 1.0)
		var off3 := d3 * (float(N[i]["r"]) + pixel_world * 34.0)
		if camera.is_position_behind(pts[i] + off3):
			continue
		var sp := camera.unproject_position(pts[i])
		var sa := camera.unproject_position(pts[i] + off3)
		# Keep the glyph clear of a protruding muzzle even in a foreshortened view.
		if head:
			for step in 10:
				if view.hit_part(camera.project_ray_origin(sa), camera.project_ray_normal(sa)) < 0:
					break
				off3 += d3 * pixel_world * 20.0
				sa = camera.unproject_position(pts[i] + off3)
		if camera.is_position_behind(pts[i]) or not sa.is_finite() or sa.length() > 1e4:
			continue                       # that end is beside or behind a close camera: there is no arrow to draw
		var dir := (sa - sp).normalized() if sa.distance_to(sp) > 1.0 else Vector2.RIGHT
		out["head" if head else "tail"] = {"pos": sa, "dir": dir, "node": i, "off": Vector2(off3.y, off3.z)}
	return out

func _arrow_at(pos: Vector2, radius: float) -> String:
	var best := ""
	var bd := radius
	var arr := spine_arrows()
	for k in arr:
		var d: float = pos.distance_to(arr[k]["pos"])
		if d < bd:
			bd = d
			best = k
	return best



const SKIN_M := .01              # a part sunk deeper than this under the skin does not show. Starting value (test_hand rail)
## One order for hover, press and wheel, including where a mouth covers an arrow.
func _pick(pos: Vector2) -> Dictionary:
	var out := {"kind": "none", "part": -1, "arrow": "", "node": -1, "exact": false}
	var pp: Dictionary = view.pick_part(camera, pos)
	var kind: String = parts_db.by_id.get(model.doc["parts"][pp["part"]]["type"], {}).get("category", "") if not pp.is_empty() else ""
	if kind not in ["", "details", "senses"] and view.spine_alpha() > .3:      # an eye is small and lies on the skin: it keeps its reach (test_picking_order)
		# The rail is lit and the pointer is on one of its vertebrae: a part wins only where its own surface shows. From above, the wheel on the
		# back made a leg longer, whose root lies under the skin there.
		var v: int = view.pick_node(camera, pos)
		if v >= 0:
			var skin := _hit_body(pos)
			var under: bool = pp.exact and not skin.is_empty() and camera.global_position.distance_to(skin.point) < pp.t - SKIN_M
			if under:
				# what lies on the skin there and is small (an eye) still comes before the spine (ED-2; test_picking_order, 13 m)
				var small: Dictionary = view.pick_part(camera, pos, view.PICK_MIN_PX, pp["part"])
				if not small.is_empty() and parts_db.by_id.get(model.doc["parts"][small["part"]]["type"], {}).get("category", "") in ["details", "senses"]:
					return {"kind": "part", "part": small["part"], "arrow": "", "node": -1, "exact": small["exact"]}
			if under or (kind == "legs" and not pp.exact and camera.unproject_position(view.column.points[v]).distance_to(pos) < pp.cd):
				out["kind"] = "node"
				out["node"] = v
				return out
	if not pp.is_empty():
		out["kind"] = "part"
		out["part"] = pp["part"]
		out["exact"] = pp["exact"]
		return out
	var arrow := _arrow_at(pos, ARROW_PX) if (_spine_hover or view.spine_alpha() > .3) else ""
	if arrow != "":
		out["kind"] = "arrow"
		out["arrow"] = arrow
		return out
	var n: int = view.pick_node(camera, pos)
	if n >= 0:
		out["kind"] = "node"
		out["node"] = n
	return out

## The three sounds of the hand: "take", "place", "remove" (made by tools/creator/make_sounds.py).
var _hand_sound: AudioStreamPlayer
func _sound(what: String) -> void:
	var path := "res://audio/sounds/creator-%s.ogg" % what
	if _hand_sound == null or not ResourceLoader.exists(path):
		_click()
		return
	_hand_sound.stream = load(path)
	_hand_sound.play()

func _click() -> void:
	if _click_sound != null and _click_sound.stream != null:
		_click_sound.play()

func _stage_press(e: InputEventMouseButton) -> void:
	_cancel_drag()
	var pos: Vector2 = e.position
	if model.mode != "build":
		_drag = {"kind": "cam", "last": pos, "moved": false}
		return
	if _pending_type != "":
		var h := _aim_body(pos, false)
		if not h.is_empty():
			var idx: int = model.add_part(_pending_type, h["t"], h["ang"])
			if idx < 0:
				_refuse_add(_pending_type)
			else:
				_dropped(idx, h["point"])
			_pending_type = ""
			_hand_down()
		return
	_press_body(e, pos)
	if _drag.get("kind", "cam") != "cam":
		_work_on_body()

func _press_body(e: InputEventMouseButton, pos: Vector2) -> void:
	var hs := _handles()
	if not hs.is_empty():
		if _on_arc(pos, hs):
			model.begin()
			_drag = {"kind": "rot", "tx": true, "r": hs.r, "c": hs.c, "sign": hs.sign, "last": (pos - hs.c).angle()}
			return
	var jh := _near_joint(pos)
	if not jh.is_empty():
		if jh["leg"] != model.selected:
			model.select(jh["leg"])
		model.begin()
		_drag = {"kind": "joint", "tx": true, "joint": jh["joint"], "side": jh["side"], "leg": jh["leg"]}
		return
	var pk := _pick(pos)
	match pk["kind"]:
		"part":
			model.select(pk["part"])
			_drag = {"kind": "part", "part": pk["part"], "start": pos, "moved": false, "t0": Time.get_ticks_msec(), "grip": _grip(pk["part"], pos)}
			return
		"arrow":
			var ak: String = pk["arrow"]
			var arr: Dictionary = spine_arrows()[ak]
			model.begin()
			_drag = {"kind": "end", "tx": true, "head": ak == "head", "off": arr["off"]}
			view.growing_tail = ak == "tail"
			view.set_active_node(0 if view.growing_tail else view.column.points.size() - 1)
			return
		"node":
			model.begin()
			var i: int = pk.node
			var p: Vector3 = view.column.points[i]
			var offset := camera.unproject_position(p) - pos
			if i == 0 or i == view.column.points.size() - 1:
				view.growing_tail = i == 0
				_drag = {"kind": "end", "tx": true, "head": i > 0, "off": Vector2.ZERO, "offset": offset}
			else:
				_drag = {"kind": "node", "address": view.column.addresses[i], "offset": offset, "tx": true}
			view.set_active_node(i)
			return
	if e.double_click and _hit_body(pos).is_empty():      # twice on nothing: the whole body again
		_zoom = 1.0
		_pan = Vector3.ZERO
		frame_creature(false)
	_drag = {"kind": "cam", "last": pos, "moved": false}

func _stage_motion(e: InputEventMouseMotion) -> void:
	var pos: Vector2 = e.position
	var k: String = _drag.get("kind", "")
	match k:
		"":
			var over_hud := _over_hud(e.global_position)
			if model.mode == "build" and not over_hud:
				var r := _stage_ray(pos)
				var hs := _handles()
				var bead := _on_arc(pos, hs)
				_arc_hot = bead
				var joint: bool = not _near_joint(pos).is_empty()
				var pk := _pick(pos)
				var raw: int = view.hit_part(r[0], r[1])
				var leg: int = raw if (raw >= 0 and parts_db.is_leg(model.doc["parts"][raw]["type"])) else -1
				if leg < 0 and joint:
					leg = _hover_leg      # the foot handle can sit off the mesh: keep the leg while the pointer is on it
				if leg != _hover_leg:
					_hover_leg = leg
					view.set_hover_leg(leg)
				var n: int = pk["node"] if (pk["kind"] == "node" and not bead and not joint) else -1
				var arrow: String = pk["arrow"] if pk["kind"] == "arrow" else ""
				var pi: int = pk["part"] if (pk["kind"] == "part" and not bead and not joint) else -1
				var over_body: bool = n >= 0 or not view.hit_body(r[0], r[1]).is_empty()
				_hover_node = view.control_for(n)
				view.set_hover_node(n)
				view.set_hover_part(pi)
				view.set_bead_hot(bead)
				_arrow_hot = arrow
				# the arrows sit just beyond the body: stay in "spine hover" while travelling to them
				var was_hover := _spine_hover
				_spine_hover = over_body or arrow != "" or (_spine_hover and _arrow_at(pos, ARROW_NEAR_PX) != "")
				if _spine_hover and not was_hover:
					creator_ev("handle_shown", {"kind": "spine_arrows"})
				view.set_spine_visible(_spine_hover)
				if _pending_type != "":
					_carry(_fitted(_pending_type), e.global_position, pos, false, _aim_body(pos, false))
					stage.mouse_default_cursor_shape = Control.CURSOR_CAN_DROP if not view.hit_body(r[0], r[1]).is_empty() else Control.CURSOR_FORBIDDEN
				else:
					stage.mouse_default_cursor_shape = Control.CURSOR_MOVE if (n >= 0 or bead or joint or arrow != "") else (Control.CURSOR_POINTING_HAND if pi >= 0 else Control.CURSOR_DRAG)
			elif model.mode != "build":
				stage.mouse_default_cursor_shape = Control.CURSOR_DRAG
		"cam":
			_yaw -= e.relative.x * .006
			_pitch = clampf(_pitch + e.relative.y * .004, -.02, 1.2)
			_drag["moved"] = true
		"node":
			var ray := _stage_ray(pos + _drag.offset)
			var o: Vector3 = ray[0]
			var d: Vector3 = ray[1]
			if absf(d.x) > 1e-4 and -o.x / d.x > 0:
				model.pull(_drag.address, o - d * (o.x / d.x))
				view.set_active_node(view.column.closest(_drag.address))
		"part":
			if not _drag["moved"] and pos.distance_to(_drag["start"]) < CLICK_PX:
				return
			if not _drag["moved"]:
				_drag["moved"] = true
				model.begin()
				_drag["tx"] = true
				_sound("take")
			if int(_drag["part"]) < 0 or int(_drag["part"]) >= model.doc["parts"].size():
				_cancel_drag()                  # ED-2 (found by the monkey run): Delete or Undo during the drag removed the part being dragged
				return
			var g: Dictionary = _drag["grip"]
			var h := _aim_body(pos + g.off, _drag.get("over", true)) if not _over_hud(e.global_position) else {}
			if h.is_empty() and model.limited() and parts_db.walks(model.doc.parts[_drag["part"]].type):
				return                          # a leg waits on the body where the pointer left it: it cannot be taken off
			var was: bool = _drag.get("over", true)
			_drag["over"] = not h.is_empty()
			if was != _drag["over"]:
				_dna_due = true                  # its DNA comes back when it leaves the body, not when it is let go, and is spent again on the first touch
				if nest_world != null and nest_cost != null: _nest_labels()
			if _drag["over"]:
				var left := clampf(1.0 - pos.distance_to(_drag["start"]) / GRIP_PX, 0.0, 1.0)
				model.place_part(_drag["part"], h["t"] + g.dt * left, wrapf(h["ang"] + g.da * left, -PI, PI))
				_drag["point"] = h["point"]
			# off the body the part leaves its place and comes along in the hand, red: letting go here takes it off
			view.hide_part(_drag["part"], not _drag["over"])
			if _drag["over"]:
				_hand_down()
			else:
				_carry(model.doc["parts"][_drag["part"]], e.global_position, pos + g.off, true)
		"rot":
			# the part turns as much as the pointer goes round its base, from wherever the arc was taken
			var v: Vector2 = pos - _drag.c
			if v.length() > 4.0 and model.selected >= 0 and model.selected < model.doc["parts"].size():
				var step := wrapf(v.angle() - _drag.last, -PI, PI)
				_drag.last = v.angle()
				model.set_param(model.selected, "rot", wrapf(float(model.doc["parts"][model.selected].get("rot", 0.0)) + step * _drag.sign, -PI, PI))
		"end":
			var re := _stage_ray(pos + _drag.get("offset", Vector2.ZERO))
			if absf(re[1].x) > 1e-4:
				var se: float = -re[0].x / re[1].x
				if se > 0.0:
					_drag.goal = Vector2(re[0].y + re[1].y * se, re[0].z + re[1].z * se) - _drag.off
					_follow_end()
		"joint":
			var r3 := _stage_ray(pos)
			var res: Dictionary = view.leg_drag(_drag["leg"], _drag["joint"], _drag["side"], r3[0], r3[1], -camera.global_transform.basis.z)
			if not res.is_empty():
				model.set_leg_joint(_drag["leg"], res["key"], res["value"])


## Limit a large pointer jump to one local pitch per step. Continue toward
## the latest target on held frames, even if the pointer has stopped moving.
func _follow_end() -> void:
	var idx: int = model.doc.nodes.size() - 1 if _drag.head else 0
	var end: Dictionary = model.doc.nodes[idx]
	var last: Vector2 = _drag.get("last_goal", Vector2(end.y, end.z))
	var next: Vector2 = last.move_toward(_drag.goal, view.Column.pitch(end.r) * .95)
	_drag.last_goal = next
	if next.is_equal_approx(_drag.goal):
		_drag.erase("goal")
	model.bend_end(idx, next.x, next.y)
	view.set_active_node(0 if view.growing_tail else view.column.points.size() - 1)


func _stage_release(_e: InputEventMouseButton) -> void:
	if _drag.has("by"):
		return                               # the camera button is turning the view: not this button's drag
	var d := _drag
	_drag = {}
	_hand_down()
	match d.get("kind", ""):
		"cam":
			if not d["moved"] and model.mode == "build":
				model.select(-1)
		"part":
			if not d["moved"]:
				if Time.get_ticks_msec() - int(d.get("t0", 0)) <= CLICK_MS:
					_open_ring(d["part"])
			if d["moved"]:
				view.hide_part(-1, false)
				if d.get("over", true):
					model.end()
					_dropped(d["part"], d.get("point", Vector3.ZERO))
				else:
					model.remove_part(d["part"])
					model.end()
					_sound("remove")
					_shiver_body()
					_set_hover(-1)                   # the pointer is off the body: the spine it lit before the press does not come back until it returns
		"node", "rot", "joint", "end":
			model.end()
			view.set_active_node(-1)
	overlay.queue_redraw()

## A leg that grows slides from under a pointer that stays: it keeps the wheel until the pointer moves, or the next notch would zoom.
var _wheel_leg := {}
func _stage_wheel(dir: float, pos: Vector2) -> void:
	if model.mode == "build" and not model.playing:
		if not _drag.is_empty():
			return
		if _wheel_leg.has("part") and pos.distance_to(_wheel_leg.pos) < CLICK_PX and int(_wheel_leg.part) < model.doc.parts.size() and parts_db.is_leg(model.doc.parts[_wheel_leg.part].type):
			wheel_scale_part(_wheel_leg.part, dir, pos)
			return
		_wheel_leg = {}
		var pick := _pick(pos)
		# inside its arc the chosen part has the wheel, unless the pointer is on another part itself or on a vertebra
		var hs := _handles()
		if hs.has("r") and pos.distance_to(hs.c) <= hs.r + ARC_BAND_PX and pick.kind != "node" and not (pick.kind == "part" and pick.exact):
			wheel_scale_part(model.selected, dir, pos)
			return
		if pick.kind == "part":
			wheel_scale_part(pick.part, dir, pos)
			if model.limited() and parts_db.is_leg(model.doc.parts[pick.part].type):
				_wheel_leg = {"part": pick.part, "pos": pos}
			return
		if pick.kind == "node":
			_wheel_tx()
			var n: int = view.control_for(pick.node)
			model.set_node_radius(n, model.doc.nodes[n].r * (1.0 + dir * .08))
			view.set_hover_node(view.pick_node(camera, pos))
			return
	var was := _dist_goal
	_dist_goal = clampf(_dist_goal * (ZOOM_STEP if dir > 0.0 else 1.0 / ZOOM_STEP), maxf(DIST_MIN, _clear_dist()), DIST_MAX)
	_zoom *= _dist_goal / was
	if model.mode != "test":                 # there the camera walks with the creature
		var p := _under(pos)
		var mid := p + (_target - p) * (_dist_goal / _dist)
		_pan += mid - _spine_mid
		_spine_mid = mid
		_target_goal = mid

const ZOOM_STEP := .92           # one notch, as before
var _pan := Vector3.ZERO         # what zooming to the pointer moved the camera from the middle of the body

## The place in the scene the zoom goes to: the skin or the part under the pointer; beside the body, the nearest edge of its box, so the body is never left behind.
func _under(pos: Vector2) -> Vector3:
	var r := _stage_ray(pos)
	var pp: Dictionary = view.pick_part(camera, pos)
	var h := _hit_body(pos)
	if not pp.is_empty() and pp.exact and (h.is_empty() or pp.t < r[0].distance_to(h.point)):
		return r[0] + r[1] * pp.t
	if not h.is_empty():
		return h.point
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in 8:
		var c := _framed_bounds.get_endpoint(i)
		if not camera.is_position_behind(c):
			lo = lo.min(camera.unproject_position(c))
			hi = hi.max(camera.unproject_position(c))
	if lo.x <= hi.x:
		r = _stage_ray(pos.clamp(lo, hi))
	var face := -camera.global_transform.basis.z
	return r[0] + r[1] * ((_target - r[0]).dot(face) / r[1].dot(face))

## Wheel over a part scales it (up = in = bigger), clamped to the genome limits, both sides of a pair together.
func wheel_scale_part(pi: int, dir: float, pos := Vector2.ZERO) -> Dictionary:
	_wheel_tx()
	var res: Dictionary = model.scale_part(pi, 1.0 + dir * .06)
	if res.is_empty():
		return res
	var label := T("Largo") if res["kind"] == "reach" else T("Tamaño")
	_scale_fx = {"pos": pos, "text": "%s %.2f" % [label, res["value"]], "limit": res["at_limit"], "t": 1.2, "part": pi}
	return res

func _wheel_tx() -> void:
	_work_on_body()
	if not _wheel_open:
		model.begin()
		_wheel_open = true
	_wheel_timer.start()

func _close_wheel_tx() -> void:
	if _wheel_open:
		_wheel_open = false
		model.end()

# =================================================================== actuator ring
## A click (not a drag) on a limb opens the ring of actuators around it.
func _limb_bio() -> Dictionary:
	if "creature" in view and view.creature != null and view.creature.bio is Dictionary:
		return view.creature.bio
	return {}

func _limb_centre(i: int) -> Vector2:
	var a: Dictionary = view.part_anchor(i)
	if a.is_empty():
		return Vector2.ZERO
	var pts := [camera.unproject_position(a["pos"])]
	var foot: Vector3 = view.leg_foot(i) if view.has_method("leg_foot") else a["pos"]      # any leg, also one without joints to pull; an arm stays at its root
	if not camera.is_position_behind(foot):
		pts.append(camera.unproject_position(foot))
	var c := Vector2.ZERO
	for q in pts:
		c += q
	return c / float(pts.size()) + stage.global_position - global_position

func _open_ring(i: int, animate := true) -> bool:
	if model.mode != "build" or model.playing:
		return false
	var bio := _limb_bio()
	var opts: Array = model.actuation_options(bio, i)
	if opts.is_empty():
		return false
	_close_ring()
	var labels := {"muscle": "Músculo", "hydraulic": "Hidráulico", "exo": "Exoesqueleto", "hydrostat": "Hidrostático"}
	for o in opts:
		o["label"] = T(labels[o["id"]])
		o["why"] = T(ring_why(o))
	_ring = Ring.new()
	_ring.name = "ActuatorRing"
	add_child(_ring)
	_ring_part = i
	_ring.open(_limb_centre(i), opts, animate)
	_ring.picked.connect(_ring_picked)
	_ring.hint.connect(func(t): _set_hint(t))
	_ring.closed.connect(func(): _ring = null; _ring_part = -1)
	return true

## Why a ring choice is dimmed (A31): it needs the body skeleton the body cannot take. Spanish source text, translated by T.
func ring_why(o: Dictionary) -> String:
	if "exo" in o.get("skels", []) and not "endo" in o.get("skels", []):
		return "Necesita exoesqueleto: añade placas"
	if "endo" in o.get("skels", []):
		return "Necesita esqueleto interno: quita las placas"
	return "Este cuerpo no puede llevar esa actuación"

func _ring_picked(id: String) -> void:
	if _ring_part >= 0:
		model.set_limb_actuation(_limb_bio(), _ring_part, id)
		_click()

func _close_ring() -> void:
	if _ring != null and is_instance_valid(_ring):
		_ring.close()
	_ring = null
	_ring_part = -1

func ring_open() -> bool:
	return _ring != null and is_instance_valid(_ring)

## The creature shivers when the hand takes a part off it (A260.17): a quick roll that dies out. The Delete key does it without the show.
const SHIVER_S := .3
const SHIVER_DEG := 3.0          # starting value (creator_hand_shots; test_hand shiver checks the time)
var _shiver := -1.0
func _shiver_body() -> void:
	_shiver = -1.0 if _reduced_motion() else 0.0

func _tick_shiver(dt: float) -> void:
	if _shiver < 0.0:
		return
	_shiver += dt
	var k := _shiver / SHIVER_S
	if k >= 1.0 or not _drag.is_empty():     # a new grip finds the body where it is
		_shiver = -1.0
		k = 1.0
	view.rotation.z = deg_to_rad(SHIVER_DEG) * pow(1.0 - k, 2.0) * sin(k * TAU * 3.0)

# =================================================================== overlay (handles, ghost, placement cursor)
func _draw_overlay() -> void:
	var off := stage.global_position - overlay.global_position
	var hs := _handles()
	_draw_arrows(off)
	_draw_arc_handle(off, hs)
	# placement marker, only where the part itself cannot be shown on the skin (the placeholder view)
	var placing: bool = _hand == null and ((_drag.get("kind", "") == "new" and _drag["moved"]) or _pending_type != "")
	if placing:
		var pos := (_mouse - stage.global_position)
		var h := _aim_body(pos, _drag.get("over", false))
		if not h.is_empty():
			var sp := camera.unproject_position(h["point"]) + off
			overlay.draw_arc(sp, 14, 0, TAU, 32, ThemeFactory.MOSS, 3.0, true)
		elif _pending_type != "":
			overlay.draw_arc(pos + off, 12, 0, TAU, 24, ThemeFactory.DANGER, 2.5, true)
	if not _drop_fx.is_empty():
		var t: float = _drop_fx["t"]
		var p3: Vector3 = _drop_fx["point"]
		if t < .5 and not camera.is_position_behind(p3):
			var sp2 := camera.unproject_position(p3) + off
			overlay.draw_arc(sp2, 10 + t * 70.0, 0, TAU, 40, Color(ThemeFactory.AMBER, 1.0 - t / .5), 3.0, true)
	if not _puff_fx.is_empty() and not camera.is_position_behind(_puff_fx["point"]):
		var pk: float = float(_puff_fx["t"]) / PUFF_LEN
		var pe := 1.0 - pow(1.0 - pk, 3.0)
		var pc := camera.unproject_position(_puff_fx["point"]) + off
		for i in 9:
			var a := float(i) / 9.0 * TAU + .4
			overlay.draw_circle(pc + Vector2(cos(a), sin(a) * .7) * (8.0 + 30.0 * pe), 4.0 + 6.0 * pe, Color(.96, .94, .88, .55 * (1.0 - pk)))



# A25: the world stays paused. Trying parts, levels, paint and layout is free; "Aplicar" (apply) keeps the
# same generation and never spends DNA; "Evolucionar" (Evolve) is the only action that spends DNA and starts
# a new generation, and C prices and validates it atomically.
func _build_nest_shop() -> void:
	nest_actions = []
	var panel := PanelContainer.new()
	nest_panel = panel
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	drawer_content.add_child(panel)
	drawer_content.move_child(panel, panel_box.get_index())
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	nest_status = Label.new()
	nest_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nest_status.custom_minimum_size.x = 232
	rows.add_child(nest_status)
	nest_choice = OptionButton.new()
	nest_choice.custom_minimum_size.y = 44
	rows.add_child(nest_choice)
	for kind in 3:
		var b := Button.new()
		b.custom_minimum_size.y = 44
		b.pressed.connect(_nest_try.bind(kind))
		rows.add_child(b)
		nest_actions.append(b)
	nest_cost = Label.new()
	nest_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(nest_cost)
	nest_apply_button = Button.new()
	nest_apply_button.custom_minimum_size.y = 44
	nest_apply_button.pressed.connect(func() -> void: _nest_apply())
	rows.add_child(nest_apply_button)
	nest_evolve_button = Button.new()
	nest_evolve_button.custom_minimum_size.y = 44
	nest_evolve_button.pressed.connect(_nest_confirm)
	rows.add_child(nest_evolve_button)
	nest_choice.item_selected.connect(func(_i: int) -> void: _nest_labels())
	nest_choice.clip_text = true
	nest_choice.fit_to_longest_item = false      # the longest part name found so far pushed the drawer off the right edge
	for b in [nest_apply_button, nest_evolve_button] + nest_actions:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # long Spanish labels wrap inside the column instead of widening it
	_nest_refresh()
	_wire_presses(nest_panel)


func _nest_row(id: String) -> Dictionary:
	for row in nest_rows:
		if row.id == id:
			return row
	return {}

func _nest_target(id: String) -> Dictionary:
	var row := _nest_row(id)
	var t: Dictionary = nest_plan.get(id, {})
	return {"level": int(t.get("level", row.get("level", 1) if row.get("owned", false) else 1)), "tier": int(t.get("tier", row.get("tier", 0) if row.get("owned", false) else 0))}

## Pending DNA of everything the sketch adds (display only; C prices it again on Evolve).
func nest_pending_cost(d: Dictionary = {}) -> int:
	var seen := {}
	var total := 0
	for part in (d if not d.is_empty() else _sketch()).parts:
		var id: String = part.type
		if seen.has(id):
			continue
		seen[id] = true
		var row := _nest_row(id)
		if row.is_empty():
			continue
		var want := _nest_target(id)
		var owned: bool = row.owned
		var cur: int = row.level if owned else 1
		var ct: int = row.tier if owned else 0
		if not owned:
			total += int(row.cost)
		for l in range(cur, int(want.level)):
			total += int(row.cost) * (1 << l)
		for t in range(ct, int(want.tier)):
			total += 60 if t == 0 else 150
	return total

func _nest_refresh() -> void:
	var state: Dictionary = nest_world.state()
	nest_rows = state.parts.discovered
	nest_tiers_on = bool(state.parts.get("tiers_enabled", false))
	var selected := maxi(0, nest_choice.selected)
	nest_choice.clear()
	var unlocked := {}
	for row in nest_rows:
		unlocked[row.id] = row
		nest_choice.add_item("%s · L%d%s" % [parts_db.display_name(row.id, lang), _nest_target(row.id).level, "" if row.owned else (" (nuevo)" if lang == "es" else " (new)")])
	if not nest_rows.is_empty():
		nest_choice.select(mini(selected, nest_rows.size() - 1))
	for id in palette_buttons:
		palette_buttons[id].visible = unlocked.has(id) and not (model.limited() and parts_db.walks(id))
		palette_buttons[id].disabled = not unlocked.has(id)
	update_category_info()
	for part in model.doc.parts:
		if unlocked.has(part.type):
			var want := _nest_target(part.type)
			part["level"] = want.level
			part["tier"] = want.tier if nest_tiers_on else 0
	_update_dna()
	_nest_labels()

func _nest_labels() -> void:
	nest_apply_button.text = "Aplicar pintura y disposición (gratis)" if lang == "es" else "Apply paint and layout (free)"
	var cost := nest_pending_cost()
	nest_evolve_button.text = ("Evolucionar · %d ADN" if lang == "es" else "Evolve · %d DNA") % cost
	nest_cost.text = ("Pendiente: %d ADN de %d" if lang == "es" else "Pending: %d DNA of %d") % [cost, int(nest_world.state().social.dna_balance)]
	var growth: bool = not nest_world.get_setup().get("family", []).is_empty() and int(nest_world.state().get("ancestry", {}).get("count", 0)) == 1
	var lifetime := int(nest_world.state().social.dna_total)
	nest_evolve_button.disabled = cost > int(nest_world.state().social.dna_balance) or (growth and lifetime < _growth_need())
	if growth and lifetime < _growth_need():
		nest_evolve_button.text = ("Crecer · %d/%d ADN total" if lang == "es" else "Grow · %d/%d lifetime DNA") % [lifetime, _growth_need()]
	_done_label()
	if nest_rows.is_empty():
		return
	var row: Dictionary = nest_rows[nest_choice.selected]
	var want := _nest_target(row.id)
	nest_status.text = ("ADN %d · %s · nivel %d · golpes %d / %d · victorias %d / %d" if lang == "es" else "DNA %d · %s · level %d · hits %d / %d · wins %d / %d") % [nest_world.state().social.dna_balance, parts_db.display_name(row.id, lang), want.level, row.hits, row.need_hits, row.fights, row.need_fights]
	nest_actions[0].text = ("Subir nivel (probar)" if lang == "es" else "Level up (try)")
	nest_actions[0].disabled = want.level >= 5
	nest_actions[1].text = ("Bajar nivel" if lang == "es" else "Level down")
	nest_actions[1].disabled = want.level <= (row.level if row.owned else 1)
	nest_actions[2].text = ("%s (probar)" if lang == "es" else "%s (try)") % row.next_form.capitalize()
	nest_actions[2].visible = nest_tiers_on
	nest_actions[2].disabled = not row.owned or want.tier >= 2 or row.hits < row.need_hits or row.fights < row.need_fights

func _nest_try(kind: int) -> void:
	var row: Dictionary = nest_rows[nest_choice.selected]
	var want := _nest_target(row.id)
	if kind == 0:
		want.level = mini(5, int(want.level) + 1)
	elif kind == 1:
		want.level = maxi(row.level if row.owned else 1, int(want.level) - 1)
	elif nest_tiers_on:
		want.tier = mini(2, int(want.tier) + 1)
	nest_plan[row.id] = want
	model.begin()
	for part in model.doc.parts:
		if part.type == row.id:
			part["level"] = want.level
			part["tier"] = want.tier if nest_tiers_on else 0
	model._touch()
	model.end()
	_nest_refresh()

func _nest_doc() -> Dictionary:
	_nest_refresh()
	var doc: Dictionary = model.get_doc()
	doc.schema = "cpore.creature/5"
	for part in doc.parts:
		var want := _nest_target(part.type)
		part["level"] = want.level
		part["tier"] = want.tier if nest_tiers_on else 0
	return doc

## DNA still missing for the first growth (the first Evolve of a family nest needs the core's social.first_growth_dna lifetime DNA, A242.11); 0 when it is allowed.
func _nest_growth_gap() -> int:
	if nest_world == null or nest_world.get_setup().get("family", []).is_empty():
		return 0
	if int(nest_world.state().get("ancestry", {}).get("count", 0)) != 1:
		return 0
	return maxi(0, _growth_need() - int(nest_world.state().social.dna_total))

## The core's lifetime-DNA threshold of the first growth (CP_STAGE_FIRST_GROWTH_DNA, exported in the state).
func _growth_need() -> int:
	return int(nest_world.state().social.first_growth_dna)

## What a refused nest edit says, in words (alpha note 154752 showed the raw code "-24"). The code only goes to the console.
func _nest_refusal_text(rc: int) -> String:
	var gap := _nest_growth_gap()
	var have := int(nest_world.state().social.dna_balance) if nest_world != null else 0
	match rc:
		-24:
			if gap > 0:
				var total := _growth_need() - gap
				return ("Aún no puedes crecer: hacen falta %d ADN en total y llevas %d. Sigue explorando y vuelve." % [_growth_need(), total]) if lang == "es" else ("You cannot grow yet: it takes %d DNA earned in total and you have %d. Keep exploring and come back." % [_growth_need(), total])
			return ("No tienes ADN suficiente: tienes %d y el cambio cuesta %d." % [have, nest_pending_cost()]) if lang == "es" else ("Not enough DNA: you have %d and the change costs %d." % [have, nest_pending_cost()])
		-23:
			return "Este cambio altera piezas o niveles: usa Evolucionar." if lang == "es" else "This change alters parts or levels: use Evolve."
		-13:
			return "Solo puedes editar tu cuerpo en el nido." if lang == "es" else "You can only edit your body at the nest."
		-11:
			return "Esa pieza aún no la has descubierto." if lang == "es" else "You have not discovered that part yet."
	return "Esa combinación de piezas no encaja. Quita la última pieza o cámbiala de sitio." if lang == "es" else "That combination of parts does not fit. Remove the last part or move it."

func _nest_apply() -> int:
	var doc := _nest_doc()
	var rc: int = nest_world.nest_apply(JSON.stringify(doc))
	if rc == -23:
		nest_status.text = "Este cambio altera piezas o niveles: usa Evolucionar." if lang == "es" else "This change alters parts or levels: use Evolve."
		return rc
	if rc != 0:
		print("nest_apply refused: code %d" % rc)
		nest_status.text = _nest_refusal_text(rc)
		return rc
	applied_genome = doc
	nest_status.text = "Aplicado: misma generación, sin coste." if lang == "es" else "Applied: same generation, no cost."
	nest_applied.emit(doc)
	return 0

func _nest_confirm() -> void:
	var doc := _nest_doc()
	var rc: int = nest_world.nest_edit(JSON.stringify(doc))
	if rc != 0:
		print("nest_edit refused: code %d" % rc)
		nest_status.text = _nest_refusal_text(rc)
		call_deferred("_flash", nest_status.text)
		return
	var loop_game := get_node_or_null("/root/Game")      # not the global: scripts run by --script compile before the autoload exists
	if loop_game != null:
		loop_game.loop_event.emit("evolve", {"parts": doc.get("parts", []).size(), "dna": int(nest_world.state().social.dna_balance)})     # the DNA already paid: the balance after
	nest_confirmed.emit(doc)

func _draw_arrows(off: Vector2) -> void:
	var alpha: float = view.spine_alpha()
	var dragging: bool = _drag.get("kind", "") == "end"
	if alpha < .05 and not dragging:
		return
	var arr := spine_arrows()
	for k in arr:
		var a: Dictionary = arr[k]
		var hot: bool = _arrow_hot == k or (dragging and (_drag["head"] == (k == "head")))
		var col: Color = (ThemeFactory.DANGER if dragging and model.end_capped else ThemeFactory.AMBER) if hot else ThemeFactory.PAPER      # red: that end goes no further
		col.a = clampf(alpha if not dragging else 1.0, 0.0, 1.0) * (1.0 if hot else .8)
		var c: Vector2 = a["pos"] + off
		var d: Vector2 = a["dir"]
		var n := Vector2(-d.y, d.x)
		var sz := 18.0 if hot else 15.0
		var ink := Color(ThemeFactory.INK, col.a * .85)
		overlay.draw_line(c - d * sz * 1.6, c, ink, 7.0, true)
		overlay.draw_colored_polygon(PackedVector2Array([c + d * (sz + 3.0), c - d * sz * .3 + n * (sz * .8 + 3.0), c - d * sz * .3 - n * (sz * .8 + 3.0)]), ink)
		overlay.draw_line(c - d * sz * 1.6, c, Color(col, col.a * .9), 3.5, true)
		overlay.draw_colored_polygon(PackedVector2Array([c + d * sz, c - d * sz * .3 + n * sz * .8, c - d * sz * .3 - n * sz * .8]), col)


