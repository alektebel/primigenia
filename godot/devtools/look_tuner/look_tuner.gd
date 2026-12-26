extends Control
## Taller de aspecto (look tuner): the owner's tool to adjust the creatures' looks without touching code.
## Launch: tools/look-tuner.sh (owner, GPU)  or  make look-tuner (agents, software GL). Guide: docs/guides/taller-de-aspecto.md
## It never rewrites code: edits go to godot/data/looks/overrides.json (creature/look_overrides.gd reads it in the game and every render tool).
## Look only: the sim never reads any of it.
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Looks := preload("res://creature/mouth_looks.gd")
const PP := preload("res://creature/part_proportions.gd")
const Over := preload("res://creature/look_overrides.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const I18n := preload("res://studio/i18n.gd")
const Schema := preload("res://devtools/look_tuner/look_schema.gd")
const State := preload("res://devtools/look_tuner/look_state.gd")
const Row := preload("res://devtools/look_tuner/look_row.gd")
const Build := preload("res://devtools/look_tuner/look_build.gd")

const OPEN := .8                 ## ActionRig jaw value for "open"
const GAME_FOV := 48.0           ## the chase camera's vertical fov (chase_camera.gd fov_base)
const GAME_DIST := 11.8          ## metres: the distance the review shots use for "as the game shows it"
const GAME_PITCH := .38
const THUMB := Vector2i(360, 240)
const THUMB_SCALE_INV := 2.0     ## the thumbnail shows a 1080p game window at half scale (so a whole creature fits)
const DEBOUNCE := .12
const HEAD_PARTS := ["fauces", "pico", "romo", "jaw_nipper", "ojo", "cuerno", "asta", "pinzas", "trompa", "oreja", "tallo", "eye_stalk", "antena"]
const HILITE := Color(.2, .85, 1.0, .5)

var state: State
var i18n := I18n.new()
var stage: CreaturePreview
var thumb_vp: SubViewport
var thumb_cam: Camera3D
var c: Creature
var cur := 0
var yaw := 0.0
var pitch := .22
var dist := 3.0
var fov := 30.0
var target := Vector3.ZERO
var fr: Dictionary = {}
var jaw_open := false
var walking := false
var new_mouth := true
var sel_part := -1                ## index in c.parts of the clicked part, -1 none
var sel_body := false
var comparing := false
var _keep: Dictionary = {}
var _rebuilds := 0
var _last_build_ms := 0.0
var _pending := false
var _timer: Timer
var _hit_cache := {}
var _walk := {}
var _t := 0.0
var _hilite_mat: StandardMaterial3D
var _drag := {}                   ## {"btn": int, "pos": Vector2, "moved": bool}
var _suppress_panel := false

# ui
var view: TextureRect
var thumb_rect: TextureRect
var thumb_label: Label
var list: ItemList
var panel_box: VBoxContainer
var status: Label
var title: Label
var busy: Label
var btn_undo: Button
var btn_redo: Button
var btn_save: Button
var chk_jaw: CheckButton
var chk_walk: CheckButton
var chk_new: CheckButton
var rows: Array = []              ## [{row, refresh: Callable}]
var _fold := {}

func tr_(s: String) -> String:
	return i18n.tr_(s)

# ================================================================ setup

func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED   # pixels are pixels: the preview is not stretched
	var args := OS.get_cmdline_user_args()
	if "--en" in args:
		i18n.lang = "en"
	var path := Over.file_path()
	Over.reload()
	state = State.new(State.load_file(path) if path != "none" else {})
	state.begin()
	_build_stage()
	_build_ui()
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_rebuild_now)
	add_child(_timer)
	var start := 0
	for a in args:
		if a.begins_with("--creature="):
			for i in Schema.ROSTER.size():
				if Schema.ROSTER[i]["id"].ends_with(a.substr(11)):
					start = i
	select_creature(start)

func _build_stage() -> void:
	stage = CreaturePreview.new(get_tree(), Vector2i(1280, 800))
	_hilite_mat = StandardMaterial3D.new()
	_hilite_mat.albedo_color = HILITE
	_hilite_mat.emission_enabled = true
	_hilite_mat.emission = Color(.1, .6, .8)
	_hilite_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hilite_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hilite_mat.no_depth_test = false
	_hilite_mat.render_priority = 5
	# the game-distance thumbnail: same world, the game's camera at its distance, cropped (not scaled) from a 1080p window
	thumb_vp = SubViewport.new()
	thumb_vp.size = THUMB
	thumb_vp.world_3d = stage.viewport.find_world_3d()
	thumb_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	thumb_vp.msaa_3d = Viewport.MSAA_4X
	add_child(thumb_vp)
	thumb_cam = Camera3D.new()
	thumb_cam.near = .1
	thumb_cam.far = 500
	thumb_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(GAME_FOV) * .5) * THUMB.y * THUMB_SCALE_INV / 1080.0))
	thumb_vp.add_child(thumb_cam)
	thumb_cam.current = true

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#1b1d22")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	# left: the creatures
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 210
	root.add_child(left)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 16)
	left.add_child(title)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.focus_mode = Control.FOCUS_NONE
	list.item_selected.connect(select_creature)
	left.add_child(list)
	var langb := Button.new()
	langb.text = "ES / EN"
	langb.focus_mode = Control.FOCUS_NONE
	langb.pressed.connect(func():
		i18n.lang = "en" if i18n.lang == "es" else "es"
		_refresh_texts())
	left.add_child(langb)
	# centre
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(mid)
	var bar := HFlowContainer.new()
	mid.add_child(bar)
	for v in [["Frente", "front"], ["Lado", "side"], ["Arriba", "top"], ["Cabeza", "head"]]:
		var b := Button.new()
		b.text = tr_(v[0])
		b.set_meta("es", v[0])
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(set_view.bind(v[1]))
		bar.add_child(b)
	chk_jaw = _toggle(bar, "Mandíbula abierta", func(on): jaw_open = on; _apply_jaw())
	chk_walk = _toggle(bar, "Caminar", func(on): set_walking(on))
	chk_new = _toggle(bar, "Boca nueva", func(on): new_mouth = on; _rebuild_now(); _build_panel())
	chk_new.set_pressed_no_signal(true)
	btn_undo = _button(bar, "Deshacer", _undo)
	btn_redo = _button(bar, "Rehacer", _redo)
	var cmp := Button.new()
	cmp.text = tr_("Comparar (mantén pulsado)")
	cmp.set_meta("es", "Comparar (mantén pulsado)")
	cmp.focus_mode = Control.FOCUS_NONE
	cmp.button_down.connect(func(): set_comparing(true))
	cmp.button_up.connect(func(): set_comparing(false))
	bar.add_child(cmp)
	btn_save = _button(bar, "Guardar", save)
	_button(bar, "Guardar como nuevo aspecto", _ask_new_look)
	_button(bar, "Exportar nota", export_note)
	busy = Label.new()
	busy.text = ""
	bar.add_child(busy)
	view = TextureRect.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture = stage.viewport.get_texture()
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_view_input)
	view.resized.connect(_on_view_resized)
	view.clip_contents = true
	mid.add_child(view)
	thumb_rect = TextureRect.new()
	thumb_rect.texture = thumb_vp.get_texture()
	thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb_rect.stretch_mode = TextureRect.STRETCH_SCALE
	thumb_rect.custom_minimum_size = Vector2(THUMB)
	thumb_rect.size = Vector2(THUMB)
	thumb_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	thumb_rect.offset_left = -THUMB.x - 8
	thumb_rect.offset_top = -THUMB.y - 8
	thumb_rect.offset_right = -8
	thumb_rect.offset_bottom = -8
	thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(thumb_rect)
	thumb_label = Label.new()
	thumb_label.add_theme_font_size_override("font_size", 11)
	thumb_label.add_theme_color_override("font_color", Color(1, 1, 1, .85))
	thumb_label.add_theme_color_override("font_outline_color", Color.BLACK)
	thumb_label.add_theme_constant_override("outline_size", 4)
	thumb_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	thumb_label.offset_left = -THUMB.x - 8
	thumb_label.offset_top = -THUMB.y - 28
	thumb_label.offset_right = -8
	thumb_label.offset_bottom = -THUMB.y - 8
	view.add_child(thumb_label)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 12)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(status)
	# right: the sliders
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.x = 400
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	panel_box = VBoxContainer.new()
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box.add_theme_constant_override("separation", 6)
	sc.add_child(panel_box)
	for r in Schema.ROSTER:
		list.add_item(r["name"])
	_refresh_texts()

func _toggle(parent: Control, text: String, cb: Callable) -> CheckButton:
	var t := CheckButton.new()
	t.text = tr_(text)
	t.set_meta("es", text)
	t.focus_mode = Control.FOCUS_NONE
	t.toggled.connect(cb)
	parent.add_child(t)
	return t

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = tr_(text)
	b.set_meta("es", text)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _refresh_texts() -> void:
	if thumb_label != null:
		thumb_label.text = tr_("Así se ve en el juego (1080p, a mitad de escala)")
	for n in find_children("*", "BaseButton", true, false):
		if n.has_meta("es"):
			n.text = tr_(n.get_meta("es"))
	_update_title()
	_build_panel()
	_update_status()

func _on_view_resized() -> void:
	var s := Vector2i(maxi(int(view.size.x), 64), maxi(int(view.size.y), 64))
	if stage != null and stage.viewport.size != s:
		stage.viewport.size = s
		_apply_camera()

# ================================================================ the creature

func _rec() -> Dictionary:
	return Schema.ROSTER[cur]

func select_creature(i: int) -> void:
	cur = i
	list.select(i)
	sel_part = -1
	sel_body = false
	walking = false
	chk_walk.set_pressed_no_signal(false)
	_rebuild_now()
	set_view("front")
	_build_panel()
	_update_title()

## Builds the creature exactly like tools/media/criaturas.py's renders do: `Exemplars.NEW_MOUTH` on or off for this run, and for a creature whose own
## mouth is a pico / romo / jaw_nipper the skull preview replaces it (a preview only: no data file is touched).
func _build_creature() -> void:
	if c != null:
		c.get_parent().remove_child(c)
		c.free()
	_hit_cache.clear()
	c = Build.build(stage.world_root, _rec(), new_mouth)
	_walk = {}
	if walking:
		_start_walk()
	_apply_jaw()
	_highlight()

func _rebuild_now() -> void:
	_pending = false
	busy.text = ""
	var t0 := Time.get_ticks_usec()
	_build_creature()
	_last_build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_rebuilds += 1
	fr = _framing()
	_update_status()

## Debounced: a drag asks many times, the creature is rebuilt once the pointer rests for a moment.
func request_rebuild() -> void:
	_pending = true
	busy.text = "…"
	if _timer.is_stopped():   # not restarted by the next tick of a drag: the creature follows the slider about every 120 ms + a rebuild
		_timer.start(DEBOUNCE)

func _apply_jaw() -> void:
	if c == null:
		return
	var open := OPEN if jaw_open else 0.0
	ActionRig.apply_parts(c, {"parts": {"jaw": open, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})

# ---------------------------------------------------------------- walking in place
func set_walking(on: bool) -> void:
	walking = on
	chk_walk.set_pressed_no_signal(on)
	if on:
		_start_walk()
	else:
		_walk = {}
		if c != null and c.has_method("pose_legs_rest"):
			c.pose_legs_rest()
		_apply_jaw()

func _start_walk() -> void:
	var desc = Adapter.loco_describe(c, 1.0)
	if not desc.get("problems", []).is_empty():
		walking = false
		chk_walk.set_pressed_no_signal(false)
		return
	var morph = Morph.analyse(desc)
	var ctl = Ctl.new(morph, func(_x, _z): return 0.0)
	ctl.reset(Vector3.ZERO, 0.0)
	_walk = {"desc": desc, "ctl": ctl, "pos": Vector3.ZERO, "speed": sqrt(.22 * 9.81 * maxf(morph.hip_height, .1)), "s": 0}

func _process(dt: float) -> void:
	if c == null or not is_instance_valid(c):
		return
	if not _walk.is_empty():
		var s: int = _walk["s"]
		var v := Vector3(0, 0, float(_walk["speed"]) * minf(1.0, float(s) / 45.0))
		_walk["pos"] += v * (1.0 / 60.0)
		_walk["ctl"].step(1.0 / 60.0, Vector3(_walk["pos"].x, 0.0, _walk["pos"].z), 0.0, v)
		Adapter.loco_apply(c, _walk["ctl"].pose, _walk["desc"])
		_walk["s"] = s + 1
		if jaw_open:
			_apply_jaw()
	_update_thumb()
	btn_undo.disabled = not state.can_undo()
	btn_redo.disabled = not state.can_redo()

# ================================================================ camera

func _framing() -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			lo = lo.min(box.get_endpoint(k))
			hi = hi.max(box.get_endpoint(k))
	if lo.x == INF:
		lo = Vector3(-1, 0, -1)
		hi = Vector3(1, 1, 1)
	var px := (lo.x + hi.x) * .5
	var pz := (lo.z + hi.z) * .5
	var r := .1
	for k in 8:
		var p := Vector3(lo.x if k & 1 == 0 else hi.x, 0, lo.z if k & 2 == 0 else hi.z)
		r = maxf(r, Vector2(p.x - px, p.z - pz).length())
	var hv := (hi.y - lo.y) * .5
	var t := tan(deg_to_rad(30.0) * .5)
	var aspect := maxf(float(stage.viewport.size.x) / stage.viewport.size.y, .5)
	var d := maxf(r / (t * aspect) * 1.18, r * .9 + hv * 1.3 / t)
	var mid := Vector3(px, (lo.y + hi.y) * .5, pz)
	var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
	var hr := .15
	if c.rad.size() > Creature.NS - 1 - Creature.NC:
		hr = c.rad[Creature.NS - 1 - Creature.NC]
	var hlo := Vector3(INF, INF, INF)
	var hhi := -hlo
	for e in c.parts:
		if str(e.type) in HEAD_PARTS and float(e.t) >= .75:
			for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
				if mi.mesh == null:
					continue
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				for k in 8:
					hlo = hlo.min(box.get_endpoint(k))
					hhi = hhi.max(box.get_endpoint(k))
	var hctr := head + Vector3(0, hr * .5, hr * 1.2)
	var hrad := hr * 3.0
	if hlo.x < INF:
		hctr = (hlo + hhi) * .5
		var ext := hhi - hlo
		hrad = maxf(maxf(ext.x, ext.y), ext.z) * .5
		hrad = maxf(hrad, hr * 1.6)
		hctr.y -= hrad * .14
	var hd := hrad / tan(deg_to_rad(34.0) * .5) * 1.5 / minf(1.0, aspect)
	var hpitch := .2
	if c.plan_kind == "radial":
		hctr = Vector3(px, lo.y + hv * .9, pz)
		hd = r * 1.5
		hpitch = .6
	return {"mid": mid, "dist": d, "hctr": hctr, "hd": hd, "hpitch": hpitch, "lo": lo, "hi": hi, "head": head}

func set_view(name: String) -> void:
	if fr.is_empty():
		return
	match name:
		"front":
			target = fr.mid; yaw = 0.0; pitch = .22; dist = fr.dist * .8; fov = 30.0
		"side":
			target = fr.mid; yaw = PI * .5; pitch = .08; dist = fr.dist * .8; fov = 30.0
		"top":
			target = fr.mid; yaw = PI * .5; pitch = 1.35; dist = fr.dist * .8; fov = 30.0
		"head":
			target = fr.hctr; yaw = PI * .28; pitch = fr.hpitch; dist = fr.hd; fov = 34.0
	_apply_camera()

func _apply_camera() -> void:
	if stage != null:
		stage.orbit(target, yaw, pitch, dist, fov)

func _update_thumb() -> void:
	if fr.is_empty():
		return
	var m: Vector3 = fr.mid
	var cp := cos(GAME_PITCH)
	var pos := Vector3(m.x + sin(PI) * cp * GAME_DIST, m.y + sin(GAME_PITCH) * GAME_DIST, m.z + cos(PI) * cp * GAME_DIST)
	thumb_cam.look_at_from_position(pos, m)
	if OS.get_environment("LOOK_TUNER_DEBUG") != "":
		print("thumb cam ", thumb_cam.global_position, " -> ", m, " fov ", thumb_cam.fov, " fwd ", -thumb_cam.global_transform.basis.z, " scen ", thumb_vp.find_world_3d().scenario == stage.viewport.find_world_3d().scenario, " cur ", thumb_cam.current, " vis ", thumb_vp.get_camera_3d() == thumb_cam)

# ================================================================ mouse: orbit, zoom, pan, pick, centre

func _view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				dist = maxf(dist * .9, .15)
				_apply_camera()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				dist = minf(dist * 1.1, 60.0)
				_apply_camera()
			elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
					centre_on(mb.position)
					_drag = {}
				else:
					_drag = {"btn": mb.button_index, "pos": mb.position, "moved": false, "shift": mb.shift_pressed}
		else:
			if not _drag.is_empty() and _drag["btn"] == mb.button_index:
				if mb.button_index == MOUSE_BUTTON_LEFT and not _drag["moved"]:
					pick_at(mb.position)
				_drag = {}
	elif ev is InputEventMouseMotion and not _drag.is_empty():
		var mm := ev as InputEventMouseMotion
		if (mm.position - _drag["pos"]).length() > 4.0:
			_drag["moved"] = true
		if _drag["moved"]:
			var pan: bool = _drag["btn"] != MOUSE_BUTTON_LEFT or mm.shift_pressed
			if pan:
				var cam := stage.camera
				var k := dist * tan(deg_to_rad(fov) * .5) * 2.0 / maxf(view.size.y, 1.0)
				target += (-cam.global_transform.basis.x * mm.relative.x + cam.global_transform.basis.y * mm.relative.y) * k
			else:
				yaw -= mm.relative.x * .008
				pitch = clampf(pitch + mm.relative.y * .008, -.2, 1.5)
			_apply_camera()

func centre_on(pos: Vector2) -> void:
	var hit := _raycast(pos)
	if not hit.is_empty():
		target = hit["point"]
		_apply_camera()

func pick_at(pos: Vector2) -> void:
	var hit := _raycast(pos)
	sel_part = -1
	sel_body = false
	if not hit.is_empty():
		var idx := _part_of(hit["mesh"])
		if idx >= 0:
			sel_part = idx
		else:
			sel_body = true
	_highlight()
	_build_panel()
	(panel_box.get_parent() as ScrollContainer).scroll_vertical = 0
	_update_status()

func _raycast(pos: Vector2) -> Dictionary:
	if c == null:
		return {}
	var cam := stage.camera
	var sz := Vector2(stage.viewport.size)
	var p := pos * sz / maxf(view.size.x, 1.0) if false else Vector2(pos.x * sz.x / maxf(view.size.x, 1.0), pos.y * sz.y / maxf(view.size.y, 1.0))
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var best := {}
	var best_t := INF
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var inv := m.global_transform.affine_inverse()
		var lo := inv * o
		var ld := (inv.basis * d)
		if m.mesh.get_aabb().grow(.01).intersects_ray(lo, ld) == null:
			continue
		var faces := _faces(m)
		var found := INF
		var xf := m.global_transform
		var i := 0
		while i + 2 < faces.size():
			var h = Geometry3D.ray_intersects_triangle(o, d, xf * faces[i], xf * faces[i + 1], xf * faces[i + 2])
			if h != null:
				found = minf(found, o.distance_to(h))
			i += 3
		if found < best_t:
			best_t = found
			best = {"mesh": m, "point": o + d * found}
	return best

func _faces(m: MeshInstance3D) -> PackedVector3Array:
	var id := m.get_instance_id()
	if not _hit_cache.has(id):
		_hit_cache[id] = m.mesh.get_faces()
	return _hit_cache[id]

func _part_of(n: Node) -> int:
	var cur_n := n
	while cur_n != null and cur_n != c:
		for i in c.parts.size():
			if c.parts[i].node == cur_n:
				return i
		cur_n = cur_n.get_parent()
	return -1

func _highlight() -> void:
	if c == null:
		return
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = null
	if sel_part >= 0 and sel_part < c.parts.size():
		for mi in (c.parts[sel_part].node as Node3D).find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = _hilite_mat

# ================================================================ undo, compare, save

func _undo() -> void:
	if state.undo():
		_after_state_jump()

func _redo() -> void:
	if state.redo():
		_after_state_jump()

func _after_state_jump() -> void:
	_rebuild_now()
	_build_panel()
	_update_title()

func set_comparing(on: bool) -> void:
	if on == comparing:
		return
	comparing = on
	if on:
		_keep = state.show_saved()
	else:
		state.restore(_keep)
	_rebuild_now()
	_update_status()

func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.ctrl_pressed and k.keycode == KEY_Z:
		if k.shift_pressed:
			_redo()
		else:
			_undo()
		get_viewport().set_input_as_handled()
	elif k.ctrl_pressed and k.keycode == KEY_Y:
		_redo()
		get_viewport().set_input_as_handled()
	elif k.ctrl_pressed and k.keycode == KEY_S:
		save()
		get_viewport().set_input_as_handled()

func save() -> void:
	var path := Over.file_path()
	if path == "none":
		return
	var ok := state.save_file(path)
	_update_title()
	_status_msg((tr_("Guardado en %s") % path) if ok else tr_("No se pudo guardar"))

func export_note() -> void:
	var text := state.note()
	DisplayServer.clipboard_set(text)
	var p := Over.file_path().get_base_dir() + "/nota-cambios.txt"
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	_status_msg(tr_("Nota escrita en %s y copiada al portapapeles") % p)

func _ask_new_look() -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = tr_("Guardar como nuevo aspecto")
	var vb := VBoxContainer.new()
	var l := Label.new()
	l.text = tr_("Nombre del nuevo aspecto (sin espacios):")
	vb.add_child(l)
	var le := LineEdit.new()
	le.placeholder_text = "mi_aspecto"
	vb.add_child(le)
	dlg.add_child(vb)
	dlg.confirmed.connect(func(): new_look(le.text); dlg.queue_free())
	dlg.canceled.connect(func(): dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered(Vector2i(380, 140))

func new_look(nm: String) -> bool:
	var gname: String = _rec()["gname"]
	var look := state.wears(gname, Schema.default_wear(gname))
	if not state.save_new_look(look, nm, gname):
		_status_msg(tr_("Ese nombre no vale (vacío o ya existe)"))
		return false
	state.commit()
	_rebuild_now()
	_build_panel()
	_update_title()
	_status_msg(tr_("Aspecto nuevo creado; pulsa Guardar para conservarlo"))
	return true

func _update_title() -> void:
	var dirty := state != null and state.dirty()
	title.text = tr_("Taller de aspecto") + ("  ●" if dirty else "")
	if btn_save != null:
		btn_save.text = tr_("Guardar") + (" *" if dirty else "")
	get_window().title = "Taller de aspecto" + (" *" if dirty else "")

func _status_msg(s: String) -> void:
	status.text = s

func _update_status() -> void:
	if status == null or c == null:
		return
	var t := ""
	if comparing:
		t = tr_("Mostrando lo GUARDADO (suelta el botón para volver a tus cambios)")
	elif sel_part >= 0:
		t = tr_("Pieza seleccionada: %s") % str(c.parts[sel_part].type)
	elif sel_body:
		t = tr_("Cuerpo (no es una pieza con reglas propias)")
	else:
		t = tr_("Clic en una pieza para ver su regla de proporciones")
	status.text = "%s    [%s %.0f ms · %d]" % [t, tr_("reconstrucción"), _last_build_ms, _rebuilds]

# ================================================================ the right panel

func _clear_panel() -> void:
	for ch in panel_box.get_children():
		panel_box.remove_child(ch)
		ch.queue_free()
	rows.clear()

func _header(text: String, key: String, parent: Control) -> VBoxContainer:
	var b := Button.new()
	b.text = ("▾ " if not _fold.get(key, false) else "▸ ") + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	body.visible = not _fold.get(key, false)
	parent.add_child(body)
	b.pressed.connect(func():
		_fold[key] = not _fold.get(key, false)
		body.visible = not _fold[key]
		b.text = ("▾ " if body.visible else "▸ ") + text)
	return body

func _section_title(text: String, parent: Control, color := Color("#9ad7ff")) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

func _note(text: String, parent: Control, color := Color(1, 1, 1, .7)) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", color)
	l.custom_minimum_size.x = 100
	parent.add_child(l)

func _build_panel() -> void:
	if panel_box == null or c == null:
		return
	_clear_panel()
	var rec := _rec()
	var gname: String = rec["gname"]
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 14)
	panel_box.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	pad.add_child(col)
	if sel_part >= 0:
		_part_section(col)   # the clicked part first: no scrolling to find its rule
		col.add_child(HSeparator.new())
	# ---- (a) the mouth look this creature wears
	_section_title(tr_("Boca de esta criatura"), col)
	var radial: bool = rec.get("radial", false)
	if radial:
		_note(tr_("Esta criatura no tiene cabeza ni boca de cráneo: no hay nada que ajustar aquí."), col)
	else:
		var look := state.wears(gname, Schema.default_wear(gname))
		if rec["swap"] != "":
			_note(tr_("En el juego esta criatura lleva su propia pieza de boca; la vista previa le pone un cráneo («Boca nueva») para que puedas ajustarlo."), col)
		if not new_mouth:
			_note(tr_("«Boca nueva» está apagada: estos números no se ven hasta encenderla."), col, Color("#ffb347"))
		var hb := HBoxContainer.new()
		col.add_child(hb)
		var lb := Label.new()
		lb.text = tr_("Aspecto que lleva")
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lb)
		var opt := OptionButton.new()
		var names := Looks.names()
		for n in names:
			opt.add_item(tr_(str(Schema.LOOK_ES.get(n, n))))
		opt.select(maxi(names.find(look), 0))
		opt.focus_mode = Control.FOCUS_NONE
		opt.item_selected.connect(func(i):
			state.set_wears(gname, names[i], Schema.default_wear(gname))
			state.commit()
			_rebuild_now()
			_build_panel()
			_update_title())
		hb.add_child(opt)
		for grp in Schema.MOUTH_GROUPS:
			var body := _header(tr_(grp["title"]), "m:" + grp["title"], col)
			for f in grp["fields"]:
				_add_mouth_row(body, look, f)
	# ---- (b) species multipliers
	col.add_child(HSeparator.new())
	_section_title(tr_("Esta especie: multiplicadores de aspecto"), col)
	_note(tr_("Solo cambian a %s. Actúan dentro de los límites de la regla de proporciones.") % rec["name"], col)
	var types := {}
	for e in c.parts:
		types[str(e.type)] = true
	var shown := 0
	var body_s := _header(tr_("Multiplicadores"), "species", col)
	for f in Schema.SPECIES_FIELDS:
		var has: bool = types.has(f[0]) or (f[0] == "jaw_nipper" and types.has("fauces") and false)
		if has or Exemplars.SPECIES_LOOK.get(gname, {}).has(f[0]):
			_add_species_row(body_s, gname, f)
			shown += 1
	if shown == 0:
		_note(tr_("Esta criatura no lleva piezas con multiplicador."), body_s)
	if sel_part < 0:
		_part_section(col)
	_update_title()

func _part_section(col: VBoxContainer) -> void:
	col.add_child(HSeparator.new())
	_section_title(tr_("Pieza elegida"), col)
	if sel_part < 0:
		_note(tr_("Haz clic en una pieza de la criatura (se ilumina) para ver la regla de proporciones de su familia."), col)
	else:
		var e: Dictionary = c.parts[sel_part]
		var fam := Schema.family_of(str(e.type), str(e.get("category", "")))
		var lt := Label.new()
		lt.text = "%s  (%s)" % [str(e.type), _fam_title(fam) if fam != "" else tr_("sin regla de proporciones")]
		col.add_child(lt)
		_note(tr_("Esto cambia a TODAS las criaturas, no solo a esta."), col, Color("#ff7b6b"))
		var items := Schema.family_items(fam) if fam != "" else []
		if items.is_empty():
			_note(tr_("Esta familia no tiene una regla de proporciones que ajustar."), col)
		for it in items:
			_add_prop_rows(col, it)
	if sel_body:
		_note(tr_("Cuerpo: su forma se edita en el editor del nido."), col)

func _fam_title(fam: String) -> String:
	if fam.begins_with("size:") or fam.begins_with("fit:"):
		return tr_("Familia «%s»") % fam.substr(fam.find(":") + 1)
	return tr_(Schema.family_title(fam))

func _after_edit(rebuild := true) -> void:
	_update_title()
	if rebuild:
		request_rebuild()

func _release() -> void:
	state.commit()
	_update_title()

func _add_mouth_row(parent: Control, look: String, f: Array) -> void:
	var key: String = f[0]
	var kind: String = f[3]
	var o := {"key": key, "label": tr_(f[1]), "hint": tr_(f[2]), "kind": kind}
	var def = state.mouth_default(look, key)
	o["default"] = def
	var val = state.mouth_value(look, key)
	match kind:
		"f", "i":
			var r := Schema.mouth_range(key)
			# a look may sit outside the documented safe range (cat length .5): the slider then reaches it, the range itself stays the documented one
			o["min"] = minf(r.x, minf(float(def), float(val)))
			o["max"] = maxf(r.y, maxf(float(def), float(val)))
			o["step"] = Schema.mouth_step(key, kind)
			o["value"] = val
		"enum":
			o["items"] = Schema.CHEEK_KINDS.map(func(s): return tr_(s))
			o["value"] = int(val)
		"skull":
			o["items"] = [tr_("mandril"), tr_("perro")]
			o["value"] = val
		"nose":
			o["items"] = Looks.NOSE_KINDS
			o["value"] = val
		"col":
			o["value"] = val
			o["clearable"] = key == "tooth_col"
			o["clear_text"] = tr_("común")
	var row := Row.new()
	row.setup(o)
	parent.add_child(row)
	var refresh := func():
		row.set_edited(state.mouth_edited(look, key))
	refresh.call()
	row.edited.connect(func(v):
		state.set_mouth(look, key, v)
		if kind == "col" or kind == "enum" or kind == "skull" or kind == "nose":
			row.set_value(v)
		refresh.call()
		_after_edit())
	row.released.connect(_release)
	row.reset_pressed.connect(func():
		state.reset_mouth(look, key)
		row.set_value(state.mouth_value(look, key))
		refresh.call()
		_release()
		_after_edit())
	rows.append({"row": row, "key": "mouth:" + key})
	if not new_mouth or _rec().get("radial", false):
		row.set_enabled(false)

func _add_species_row(parent: Control, gname: String, f: Array) -> void:
	var type: String = f[0]
	var key: String = f[1]
	var o := {"key": key, "label": tr_(f[2]), "hint": tr_(f[3]), "kind": f[8] if f[8] == "b" else "f", "min": f[4], "max": f[5], "step": f[6],
		"default": state.species_default(gname, type, key), "value": state.species_value(gname, type, key)}
	if o["kind"] == "b":
		o["kind"] = "bool"
	var row := Row.new()
	row.setup(o)
	parent.add_child(row)
	var refresh := func(): row.set_edited(state.species_edited(gname, type, key))
	refresh.call()
	row.edited.connect(func(v):
		state.set_species(gname, type, key, float(v))
		refresh.call()
		_after_edit())
	row.released.connect(_release)
	row.reset_pressed.connect(func():
		state.reset_species(gname, type, key)
		row.set_value(state.species_value(gname, type, key))
		refresh.call()
		_release()
		_after_edit())
	rows.append({"row": row, "key": "species:%s.%s" % [type, key]})

func _add_prop_rows(parent: Control, it: Array) -> void:
	var name: String = it[0]
	var kind: String = it[6]
	var def = Schema.prop_default(name)
	var cur_v = state.prop_value(name)
	if kind == "s":
		var row := _prop_row(parent, name, tr_(it[1]), tr_(it[2]), it, float(def), float(cur_v))
		row.edited.connect(func(v):
			state.set_prop(name, float(v))
			row.set_edited(state.prop_edited(name))
			_after_edit())
		row.released.connect(_release)
		row.reset_pressed.connect(func():
			state.reset_prop(name)
			row.set_value(state.prop_value(name))
			row.set_edited(false)
			_release()
			_after_edit())
	else:
		var lo := _prop_row(parent, name + ":min", tr_(it[1]) + " · " + tr_("mín."), tr_(it[2]), it, def.x, cur_v.x)
		var hi := _prop_row(parent, name + ":max", tr_(it[1]) + " · " + tr_("máx."), "", it, def.y, cur_v.y)
		var upd := func(src: String):
			var v: Vector2 = state.prop_value(name)
			var a := float(lo.get_meta("v", v.x))
			var b := float(hi.get_meta("v", v.y))
			if src == "lo":
				b = maxf(a, b)
			else:
				a = minf(a, b)
			state.set_prop(name, Vector2(a, b))
			lo.set_value(a)
			hi.set_value(b)
			lo.set_edited(not is_equal_approx(a, def.x))
			hi.set_edited(not is_equal_approx(b, def.y))
			_after_edit()
		lo.edited.connect(func(v): lo.set_meta("v", v); hi.set_meta("v", state.prop_value(name).y); upd.call("lo"))
		hi.edited.connect(func(v): hi.set_meta("v", v); lo.set_meta("v", state.prop_value(name).x); upd.call("hi"))
		lo.released.connect(_release)
		hi.released.connect(_release)
		var rst := func():
			state.reset_prop(name)
			var v: Vector2 = state.prop_value(name)
			lo.set_value(v.x); hi.set_value(v.y)
			lo.set_edited(false); hi.set_edited(false)
			_release()
			_after_edit()
		lo.reset_pressed.connect(rst)
		hi.reset_pressed.connect(rst)

func _prop_row(parent: Control, key: String, label: String, hint: String, it: Array, def: float, val: float) -> Row:
	var row := Row.new()
	row.setup({"key": key, "label": label, "hint": hint, "kind": "f", "min": minf(float(it[3]), minf(def, val)), "max": maxf(float(it[4]), maxf(def, val)),
		"step": it[5], "default": def, "value": val})
	row.set_edited(not is_equal_approx(def, val))
	parent.add_child(row)
	rows.append({"row": row, "key": "prop:" + key})
	return row

# ================================================================ automation helpers (tests and evidence)

func row_for(key: String) -> Row:
	for r in rows:
		if r["key"] == key:
			return r["row"]
	return null

## Sets a slider as a hand would (through the row, so every handler runs); returns false when the row does not exist on the screen now.
func drag_slider(key: String, v: float, final := true) -> bool:
	var row := row_for(key)
	if row == null:
		return false
	row._slider.value = v
	if final:
		row.released.emit()
	return true
