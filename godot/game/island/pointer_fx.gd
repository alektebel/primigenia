extends Node3D
# A232 pointer fight feedback (pointer-3 / T3), calmed by A238 (pointer-calm). Visual only, reads the C state and the pointer gesture:
#   - a faint line from the player toward the cursor's ground point while the right button is down (the aim of a dash),
#   - the dash streak (a ribbon at body height) while the dash runs,
#   - two dash pips in the HUD (bottom left, above the stamina line) that fill with `charges`, the next one growing with `refill`,
#   - the foes read from their own bodies: one short warm flash when a wind-up starts, a pale tint held while a foe is open (pointer-calm; nothing on the ground),
#   - A265.1: a ring under a foe that opens: it closes on the foe once and stays until the foe recovers (it took the place of the word "OPEN"),
#   - A265.1: a mouse with its right button lit beside the player while a thief warns, until the player has dodged a bite once (setting dodge_known),
#   - friends: a thin line to the foe a friend was ordered onto, shown for 0.6 s after it takes or changes a target, then faded; "z z" / "!" marks.
# A238: no ground mark shows an attack's range (no foe wedge, no charge ring, no pips on the ground). The ring of an open foe came back with A265.1: it is a moment, not a range.
# Everything fades with ease-out and never starts from scale 0 (UI motion rules); nothing animates on a keyboard action.

const PointerFight := preload("res://game/player/pointer_fight.gd")
const PointerFeel := preload("res://game/player/pointer_feel.gd")
const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")

const REFILL_TICKS := 16.0           # one dash charge returns every 16 ticks (pointer-2 starting value)
const FADE_S := 0.15
const COPPER := Color(0.93, 0.62, 0.30)
const HOT := Color(1.0, 0.86, 0.45)
const EMPTY := Color(0.30, 0.26, 0.24)
const STREAK_FADE_S := 0.25         # the dash streak fades out ease-out in this long once the dash ends
const SHAKE_S := 0.15               # the pips' sideways shake of a refused dash
const GroundMark := preload("res://game/island/ground_mark.gd")
const Strip := preload("res://ui/tutorial_strip.gd")
const OPEN_RING_K := 1.5             # the ring of an open foe, times its hit circle: STARTING VALUE
const OPEN_RING_FROM := 1.5          # it closes from this many times its size (ease-out, 0.2 s)
const DODGE_PIC_K := 2.0             # the dodge picture, times the mouse of the tutorial strip (20 x 29 u): STARTING VALUE
const DODGE_PIC_X := 90.0            # u to the right of the middle of the body
const ImpactFx := preload("res://actions/impact_fx.gd")

var _line: MeshInstance3D
var _streak: MeshInstance3D
var _hud: CanvasLayer
var _pips: DashPips
var _dodge: DodgePicture
var _streak_from := Vector2.ZERO     # the dash's path so far (world x, z), from the core's dash_from / dash_to of every tick that moved it
var _streak_to := Vector2.ZERO
var _streak_a := 0.0
var _streak_live := false
var _shake := 0.0                    # seconds left of the pips' shake (refused dash)
var _line_a := 0.0
var _ground := Callable(Game, "visual_ground")
var _moves: Array = []
var _foes: Dictionary = {}            # foe world id -> {phase: int, flash: float (s left), mat: StandardMaterial3D, meshes: Array, on: bool}

func _ready() -> void:
	_line = _make_mesh(COPPER)
	_streak = _make_mesh(HOT)
	_hud = CanvasLayer.new()
	_hud.layer = 9
	add_child(_hud)
	_pips = DashPips.new()
	_hud.add_child(_pips)
	_dodge = DodgePicture.new()
	_hud.add_child(_dodge)

## The dodge control, drawn: a mouse with its right button lit, beside the player.
class DodgePicture extends Control:
	var alpha := 0.0
	var at := Vector2.ZERO
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false
	func _draw() -> void:
		draw_set_transform(at, 0.0, Vector2.ONE * DODGE_PIC_K)
		Strip.draw_mouse(self, Vector2.ZERO, "right", Style.ease_out(alpha))

func _update_dodge(dt: float, island: Node3D, ui, st: Dictionary, fight: bool) -> void:
	var want: bool = fight and not bool(Game.settings.get("dodge_known", false)) and int(st.get("respawn_ticks", 0)) == 0 \
		and st.combat.fighters.any(func(f): return PointerFeel.warns_player(f, _moves))
	_dodge.alpha = approach(_dodge.alpha, 1.0 if want else 0.0, dt)
	_dodge.visible = _dodge.alpha > 0.01
	var cam: Camera3D = Game.camera
	if not _dodge.visible or cam == null:
		return
	var h = island.hosts.get(0)
	var mid: Vector3 = island.player_pos + Vector3.UP * (h.height() * 0.6 if h != null else 0.8)
	if not cam.is_position_behind(mid):
		_dodge.at = cam.unproject_position(mid) + Vector2(Style.u(DODGE_PIC_X), 0.0)
	_dodge.queue_redraw()

## The two dash pips: small discs in the HUD, bottom left above the stamina line. Full = a charge, the next one fills with the refill; a refused dash shakes them sideways.
class DashPips extends Control:
	var charges := 0
	var refill := 0
	var alpha := 0.0
	var shake := 0.0              # 0..1, ease-out
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false
	func _draw() -> void:
		if alpha <= 0.01:
			return
		var u := Style.u(1.0)
		var base := Vector2(u * 112.0, size.y - u * 76.0)
		var wob := sin(shake * TAU * 2.0) * shake * u * 5.0
		for i in 2:
			var c := base + Vector2(float(i) * u * 22.0 + wob, 0.0)
			var full := charges > i
			var growing := charges == i and charges < 2
			var prog := 1.0 if full else (clampf(1.0 - float(refill) / REFILL_TICKS, 0.0, 1.0) if growing else 0.0)
			draw_circle(c, u * 8.0 + 1.5, Color(Palette.INK, 0.55 * alpha))
			draw_circle(c, u * 8.0, Color(Palette.BONE, 0.14 * alpha))
			if prog > 0.01:
				draw_circle(c, u * 8.0 * (0.35 + 0.65 * prog), Color(COPPER.r, COPPER.g, COPPER.b, (1.0 if full else 0.7) * alpha))

func _material(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.albedo_color = c
	return mat

func _make_mesh(c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ImmediateMesh.new()
	m.material_override = _material(c)
	m.visible = false
	m.top_level = true
	add_child(m)
	return m

static func approach(cur: float, want: float, dt: float) -> float:
	# ease-out fade: reaches the goal in about FADE_S
	return move_toward(cur, want, dt / FADE_S)

## Ring / ribbon geometry draped on the terrain (`ground` Callable (x, z) -> y), one triangle strip of width `w`.
func _strip(mesh: MeshInstance3D, pts: Array, w: float, lift: float = 0.1) -> void:
	var im: ImmediateMesh = mesh.mesh
	im.clear_surfaces()
	if pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var p: Vector3 = pts[i]
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var t := (b - a)
		t.y = 0.0
		var side := Vector3(-t.z, 0.0, t.x).normalized() * (w * 0.5) if t.length() > 1e-6 else Vector3(w * 0.5, 0, 0)
		im.surface_add_vertex(Vector3(p.x, float(_ground.call(p.x, p.z)) + lift, p.z) + side)
		im.surface_add_vertex(Vector3(p.x, float(_ground.call(p.x, p.z)) + lift, p.z) - side)
	im.surface_end()

## A ribbon from `a` to `b` (world x, z) at `lift` m over the ground, its width turned toward the camera: tapering to a point at the start (the streak behind the body).
func _ribbon(mesh: MeshInstance3D, a: Vector2, b: Vector2, w: float, lift: float) -> void:
	var im: ImmediateMesh = mesh.mesh
	im.clear_surfaces()
	var cam: Camera3D = Game.camera
	var pa := Vector3(a.x, float(_ground.call(a.x, a.y)) + lift, a.y)
	var pb := Vector3(b.x, float(_ground.call(b.x, b.y)) + lift, b.y)
	var t := pb - pa
	var view := (cam.global_position - (pa + pb) * 0.5) if cam != null else Vector3.UP
	var side := t.cross(view).normalized() * (w * 0.5) if t.length() > 1e-4 and view.length() > 1e-4 else Vector3(0, w * 0.5, 0)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	im.surface_add_vertex(pa)
	im.surface_add_vertex(pb + side)
	im.surface_add_vertex(pb - side)
	im.surface_end()

func _set_alpha(m: MeshInstance3D, a: float, base: Color) -> void:
	m.visible = a > 0.01
	(m.material_override as StandardMaterial3D).albedo_color = Color(base.r, base.g, base.b, a)

func _foe_pos(island: Node3D, st: Dictionary, id: int) -> Variant:
	if id <= 0 or id >= st.entities.size():
		return null
	if island.hosts.has(id):
		return (island.hosts[id] as Node3D).position
	var e: Dictionary = st.entities[id]
	return Vector3(e.x, 0.0, e.z)

func _radius(st: Dictionary, id: int) -> float:
	return float(st.entities[id].get("radius_cm", 60)) * 0.01

## Per frame: `island` gives hosts / player_pos / camera, `ui` the pointer gesture (ui.pf).
func update(dt: float, island: Node3D, ui) -> void:
	var st: Dictionary = island.stage.cur
	if st.is_empty() or _line == null:
		return
	var pf = ui.pf
	var fight: bool = int(st.active) >= 0
	var fighter: Dictionary = {}
	for f in st.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0:
			fighter = f
			break
	_update_foes(dt, island, st, fight)
	_update_dodge(dt, island, ui, st, fight)
	_update_friends(dt, island, st, fight)
	# dash line
	var down: bool = pf.right_down
	_line_a = approach(_line_a, 0.5 if down else 0.0, dt)
	if down:
		var g = pf.ground_at.call(ui.get_viewport().get_mouse_position())
		if g != null:
			var me := Vector2(island.player_pos.x, island.player_pos.z)
			var d: Vector2 = (g as Vector2) - me
			var level := PointerFight.level_of(pf.right_held)
			var reach := minf(d.length(), PointerFight.dash_length(level))
			if d.length() > 0.05:
				var dir := d.normalized()
				var pts: Array = []
				for i in 13:
					var q := me + dir * reach * float(i) / 12.0
					pts.append(Vector3(q.x, 0.0, q.y))
				_strip(_line, pts, 0.07 + 0.01 * level)
				_set_alpha(_line, _line_a, HOT if level >= PointerFight.MAX_LEVEL else COPPER)
	elif _line_a <= 0.01:
		_line.visible = false
	# dash streak: from the first tick of the dash to where it is now (the core's dash_from / dash_to), then it fades
	if fight and bool(fighter.get("dashing", false)):
		var to := Vector2(float(fighter.dash_to_x), float(fighter.dash_to_z))
		if not _streak_live:
			_streak_from = Vector2(float(fighter.dash_from_x), float(fighter.dash_from_z))
			_streak_live = true
		_streak_to = to
		_streak_a = 0.9
	else:
		_streak_live = false
		_streak_a = approach(_streak_a, 0.0, dt * (FADE_S / STREAK_FADE_S))
	if _streak_a > 0.01 and _streak_from.distance_to(_streak_to) > 0.05:
		_ribbon(_streak, _streak_from, _streak_to, 0.55 * (0.35 + 0.65 * _streak_a), 0.5)      # body height; faces the camera so it reads from any view angle
		_set_alpha(_streak, _streak_a, HOT)
	else:
		_streak.visible = false
	if ui.refusal_shake > 0.0:
		_shake = SHAKE_S
		ui.refusal_shake = 0.0
	_shake = maxf(_shake - dt, 0.0)
	# dash pips (HUD): fill with `charges`, the next one grows with `refill`
	if _pips != null:
		var ch := int(fighter.get("charges", 0))
		var rf := int(fighter.get("refill", 0))
		var al: float = approach(_pips.alpha, 1.0 if fight else 0.0, dt)
		var sh: float = Style.ease_out(_shake / SHAKE_S) if _shake > 0.0 else 0.0
		if ch != _pips.charges or rf != _pips.refill or al != _pips.alpha or sh != _pips.shake:     # redraw only when something changed
			_pips.charges = ch
			_pips.refill = rf
			_pips.alpha = al
			_pips.shake = sh
			_pips.visible = al > 0.01
			_pips.queue_redraw()

## Per foe: its body says what it is about to do. One short warm flash when a wind-up of a move that hurts starts, a pale tint held while the foe is open (A238).
## An overlay material on the foe's meshes; the 80 ms hit flash (action_layer) wins while it runs.
func _update_foes(dt: float, island: Node3D, st: Dictionary, fight: bool) -> void:
	if _moves.is_empty():
		_moves = CporeWorld.moves()
	var seen := {}
	if fight:
		for f in st.get("combat", {}).get("fighters", []):
			var id := int(f.world_id)
			if int(f.get("team", 0)) != 1 or id <= 0 or id >= st.entities.size() or not bool(f.get("alive", true)):
				continue
			seen[id] = true
			var slot := _foe_slot(id)
			var winding := PointerFeel.winding(f, _moves)
			if winding and int(slot.phase) != 1:
				slot.flash = PointerFeel.WIND_FLASH_S
			slot.phase = 1 if winding else 0
			slot.flash = maxf(float(slot.flash) - dt, 0.0)
			var tint := PointerFeel.foe_tint(float(slot.flash), int(f.get("open_ticks", 0)) > 0)
			_apply_tint(island.hosts.get(id), slot, tint)
			_open_ring(island, st, id, slot, int(f.get("open_ticks", 0)) > 0)
	for id in _foes.keys():
		if not seen.has(id):
			var gone: Dictionary = _foes[id]
			_apply_tint(island.hosts.get(id), gone, Color(0, 0, 0, 0))
			if gone.ring != null:
				gone.ring.fade_out(FADE_S, true)
			_foes.erase(id)

func _foe_slot(id: int) -> Dictionary:
	if not _foes.has(id):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1, 1, 1, 0)
		_foes[id] = {"phase": 0, "flash": 0.0, "mat": mat, "meshes": [], "on": false, "ring": null, "open": false}
	return _foes[id]

func _open_ring(island: Node3D, st: Dictionary, id: int, slot: Dictionary, opened: bool) -> void:
	if opened and slot.ring == null:
		var m := GroundMark.new()
		add_child(m)
		m.set_style(0, PointerFeel.OPEN_GOLD)
		m.set_param("frac", 1.0)
		m.width_px = 4.0
		slot.ring = m
	if slot.ring == null:
		return
	var at = _foe_pos(island, st, id)
	if at != null and (opened or slot.ring.alpha > 0.01):
		slot.ring.radius_m = _radius(st, id) * OPEN_RING_K
		slot.ring.place(at, slot.ring.radius_m * OPEN_RING_FROM * 1.15)
	if opened and not bool(slot.open):
		slot.ring.scale_mul = OPEN_RING_FROM
		slot.ring.scale_to(1.0, 0.2)
		slot.ring.fade_in(0.1)
	elif not opened and bool(slot.open):
		slot.ring.fade_out(FADE_S)
	slot.open = opened

func _apply_tint(host: Variant, slot: Dictionary, tint: Color) -> void:
	var mat: StandardMaterial3D = slot.mat
	var layer = host.layer() if host != null and host.has_method("layer") else null
	var hit_flash: bool = layer != null and float(layer.flash) > 0.003
	var want: bool = tint.a > 0.003 and host != null and not hit_flash
	if want:
		mat.albedo_color = tint
		if not bool(slot.on):
			slot.meshes = ImpactFx._meshes(host)
			slot.on = true
		for m in slot.meshes:
			if is_instance_valid(m) and (m as MeshInstance3D).material_overlay != mat:
				(m as MeshInstance3D).material_overlay = mat
	elif bool(slot.on) and not hit_flash:
		for m in slot.meshes:
			if is_instance_valid(m) and (m as MeshInstance3D).material_overlay == mat:
				(m as MeshInstance3D).material_overlay = null
		slot.meshes = []
		slot.on = false

# --- pointer-6b: friends (the pack that fights with you). Bridge keys per fighter: `friend_target` (world id of the foe it is ordered onto, -1 when it is not on one) and `resting`.
const FRIEND := Color("86D9B0")                  # Palette.LICHEN, the social colour: lines, rest mark
const WARN := Color(1.0, 0.78, 0.30)
const FRIEND_LINE_W := 0.07                      # m, thin on purpose
const FRIEND_LINE_S := 0.6                       # s a friend's line shows after it takes or changes a target, then it fades (A238; starting value, PF-2)
const FRIEND_SWING := 20.0                       # 1/s: the line's far end eases onto a new target (exp(-20 t): 95 % in 0.15 s, ease-out)
const FRIEND_WARN_HP := 0.25                     # the core's rest threshold (world.h CP_PT_FRIEND_BACK_OFF): the "!" shows under it
const WARN_HOLD_S := 1.2                         # the "!" stays this long so it can be read before the friend has left the melee (starting value, PF-3)
var _friends: Dictionary = {}                    # friend world id -> {line, line_a, end (Vector2), mark (Label3D), mark_a, warn_t, shown_target}

func _friend_slot(id: int) -> Dictionary:
	if not _friends.has(id):
		var mark := Label3D.new()
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		mark.fixed_size = false
		mark.pixel_size = 0.006
		mark.font_size = 64
		mark.outline_size = 14
		mark.outline_modulate = Color(0, 0, 0, 0.7)
		mark.modulate = Color(1, 1, 1, 0)
		mark.visible = false
		mark.top_level = true
		add_child(mark)
		_friends[id] = {"line": _make_mesh(FRIEND), "line_a": 0.0, "end": Vector2.ZERO, "mark": mark, "mark_a": 0.0, "warn_t": 0.0, "target": -1, "show_t": 0.0}
	return _friends[id]

## What a friend should show now: the line target (a foe id or -1), the mark text ("!" low health, "z z" resting, "" none). Pure, tested.
static func friend_view(f: Dictionary, hp_frac: float, warn_t: float) -> Dictionary:
	var resting := bool(f.get("resting", false))
	var target := int(f.get("friend_target", -1)) if not resting else -1
	var mark := ""
	if warn_t > 0.0:
		mark = "!"
	elif resting:
		mark = "z z"
	return {"target": target, "mark": mark, "low": hp_frac < FRIEND_WARN_HP and bool(f.get("alive", true))}

func _update_friends(dt: float, island: Node3D, st: Dictionary, fight: bool) -> void:
	var seen := {}
	if fight and island.stage_ui.pf.enabled:
		for f in st.get("combat", {}).get("fighters", []):
			var id := int(f.world_id)
			if int(f.get("team", 0)) == 1 or id <= 0 or id >= st.entities.size() or not bool(f.get("alive", true)):
				continue
			var e: Dictionary = st.entities[id]
			var frac := float(e.hp) / maxf(float(e.hp_max), 1.0)
			var slot := _friend_slot(id)
			seen[id] = true
			if frac < FRIEND_WARN_HP and float(slot.warn_t) <= 0.0 and not bool(slot.get("low", false)):
				slot.warn_t = WARN_HOLD_S                  # the first time under the line: show the "!" for a readable moment
			slot.low = frac < FRIEND_WARN_HP
			slot.warn_t = maxf(float(slot.warn_t) - dt, 0.0)
			var view := friend_view(f, frac, float(slot.warn_t))
			var fp = _foe_pos(island, st, id)
			var tp = _foe_pos(island, st, int(view.target)) if int(view.target) > 0 else null
			# the line: from the friend to its foe, in the friend's colour; the far end swings to a new foe
			if tp != null and fp != null:
				var tv := Vector2((tp as Vector3).x, (tp as Vector3).z)
				if int(slot.target) != int(view.target):
					if int(slot.target) <= 0 or float(slot.line_a) <= 0.05:
						slot.end = tv                       # a fresh line starts on its foe (it fades in); a switch swings
					slot.target = int(view.target)
					slot.show_t = FRIEND_LINE_S              # a new or changed target: the line shows for 0.6 s
				slot.end = (slot.end as Vector2).lerp(tv, 1.0 - exp(-FRIEND_SWING * dt))
				if float(slot.show_t) > 0.0 or float(slot.line_a) > 0.01:        # a hidden line is not rebuilt every frame
					var a := Vector2((fp as Vector3).x, (fp as Vector3).z)
					var pts: Array = []
					for k in 9:
						var q := a.lerp(slot.end as Vector2, float(k) / 8.0)
						pts.append(Vector3(q.x, 0.0, q.y))
					_strip(slot.line, pts, FRIEND_LINE_W, 0.12)
			slot.show_t = maxf(float(slot.show_t) - dt, 0.0)
			slot.line_a = approach(float(slot.line_a), 0.7 if tp != null and float(slot.show_t) > 0.0 else 0.0, dt * (FADE_S / 0.2))      # fades out ease-out in 0.2 s (<= 250 ms)
			_set_alpha(slot.line, float(slot.line_a), FRIEND)
			if tp == null and float(slot.line_a) <= 0.01:
				slot.target = -1
			# the mark over its head
			var mark: Label3D = slot.mark
			if view.mark != "":
				mark.text = String(view.mark)
				mark.modulate = Color(WARN.r, WARN.g, WARN.b, mark.modulate.a) if view.mark == "!" else Color(FRIEND.r, FRIEND.g, FRIEND.b, mark.modulate.a)
				mark.font_size = 96 if view.mark == "!" else 64
			slot.mark_a = approach(float(slot.mark_a), 1.0 if view.mark != "" else 0.0, dt * (FADE_S / 0.25))
			if fp != null:
				var h = island.hosts.get(id)
				mark.position = (fp as Vector3) + Vector3(0, (float(h.height()) if h != null else 1.0) * 1.15 + 0.55, 0)
			mark.modulate.a = float(slot.mark_a)
			mark.visible = float(slot.mark_a) > 0.01
	for id in _friends.keys():
		if not seen.has(id):
			var s2: Dictionary = _friends[id]
			s2.line_a = approach(float(s2.line_a), 0.0, dt)
			s2.mark_a = approach(float(s2.mark_a), 0.0, dt)
			s2.target = -1
			s2.show_t = 0.0
			s2.warn_t = 0.0
			s2.low = false
			_set_alpha(s2.line, float(s2.line_a), FRIEND)
			(s2.mark as Label3D).modulate.a = float(s2.mark_a)
			(s2.mark as Label3D).visible = float(s2.mark_a) > 0.01
