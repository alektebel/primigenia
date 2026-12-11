extends Node3D
# A232 pointer fight feedback (pointer-3 / T3, naive A229: function first). Visual only, reads the C state and the pointer gesture:
#   - a ring under the kept target (fighters[0].kept_target; the locked foe when the core gives none),
#   - a charge ring that grows on the foe while the left button is held (heavy bite), brighter at level 6,
#   - two dash pips as two arcs on the ground ring around the player (they read at the low camera) that fill with `charges`, the next one growing with `refill` (ticks to the next charge),
#   - a faint line from the player toward the cursor's ground point while the right button is down, cut at the dash length of the current level.
# pointer-5 (the fight reads): a wedge on the ground for every foe in a bite wind-up (reach and arc from the move table, filling over the wind-up, bright for the last tick, red
# when the player is the one inside it) and a gold ring that shrinks over the 12 ticks of an opening.
# Everything fades with ease-out in 0.15 s and never starts from scale 0 (UI motion rules); nothing animates on a keyboard action.

const PointerFight := preload("res://game/player/pointer_fight.gd")
const PointerFeel := preload("res://game/player/pointer_feel.gd")

const REFILL_TICKS := 16.0           # one dash charge returns every 16 ticks (pointer-2 starting value)
const FADE_S := 0.15
const COPPER := Color(0.93, 0.62, 0.30)
const HOT := Color(1.0, 0.86, 0.45)
const EMPTY := Color(0.30, 0.26, 0.24)
const RING_SEGS := 40
const STREAK_FADE_S := 0.25         # the dash streak fades out ease-out in this long once the dash ends
const SHAKE_AMP := 0.12             # rad, the pips' sideways shake (along the ring) at its start
const PIP_GAP := 0.85               # m between the body and the pips' ring (starting value; PF-2 checks it at the low camera)
const PIP_SPAN := 1.15              # rad (66 deg) of one full pip arc
const PIP_SIDE := 1.05              # rad (60 deg): each arc is centred this far to either side of the direction toward the camera

var _target_ring: MeshInstance3D
var _charge_ring: MeshInstance3D
var _line: MeshInstance3D
var _streak: MeshInstance3D
var _streak_from := Vector2.ZERO     # the dash's path so far (world x, z), from the core's dash_from / dash_to of every tick that moved it
var _streak_to := Vector2.ZERO
var _streak_a := 0.0
var _streak_live := false
var _shake := 0.0                    # seconds left of the pips' shake (refused dash)
var _pips: Array = []
var _target_a := 0.0
var _charge_a := 0.0
var _line_a := 0.0
var _pips_a := 0.0
var _ground := Callable(Game, "visual_ground")
var _moves: Array = []
var _wedges: Dictionary = {}          # foe world id -> {fill: MeshInstance3D, edge: MeshInstance3D, a: float, ring: MeshInstance3D, ring_a: float, life: float, open: int}
const WEDGE_SEGS := 14
const DANGER := Color(0.94, 0.50, 0.30)
const INSIDE := Color(1.0, 0.22, 0.16)

func _ready() -> void:
	_target_ring = _make_mesh(COPPER)
	_charge_ring = _make_mesh(HOT)
	_line = _make_mesh(COPPER)
	_streak = _make_mesh(HOT)
	for i in 2:
		_pips.append(_make_mesh(EMPTY))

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

func _ring(centre: Vector3, r: float) -> Array:
	var pts: Array = []
	for i in RING_SEGS + 1:
		var a := float(i) / RING_SEGS * TAU
		pts.append(Vector3(centre.x + sin(a) * r, 0.0, centre.z + cos(a) * r))
	return pts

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
	if st.is_empty() or _target_ring == null:
		return
	var pf = ui.pf
	var fight: bool = int(st.active) >= 0
	var fighter: Dictionary = {}
	for f in st.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0:
			fighter = f
			break
	var kept: int = int(fighter.get("kept_target", 0)) if fight else 0
	if kept <= 0 and fight:
		kept = int(st.active) + 1
	# target ring
	var kp = _foe_pos(island, st, kept) if fight else null
	_target_a = approach(_target_a, 0.85 if kp != null else 0.0, dt)
	if kp != null:
		_strip(_target_ring, _ring(kp, _radius(st, kept) + 0.55), 0.09)
	_set_alpha(_target_ring, _target_a, COPPER)
	_update_foes(dt, island, st, fighter, fight)
	_update_friends(dt, island, st, fight)
	# charge ring on the foe under the held left button: from half the target ring's size up to a little past it
	# the ring is on while the core says it is holding the bite (`charging`, pointer-4), else while the held press is past a tap (a press on a foe that was not the kept one)
	var cf: int = pf.foe_id
	var core_charging: bool = fight and bool(fighter.get("charging", false)) and kept > 0
	var charging: bool = core_charging or (cf > 0 and pf.left_held >= PointerFight.HOLD_TAP)
	if cf <= 0 and core_charging:
		cf = kept                                  # the button went up this frame but the core has not released yet: the ring stays one more tick
	_charge_a = approach(_charge_a, 0.95 if charging else 0.0, dt)
	if cf > 0:
		var fp = _foe_pos(island, st, cf)
		if fp != null:
			var k := clampf(pf.left_held / PointerFight.HOLD_MAX, 0.0, 1.0)
			_strip(_charge_ring, _ring(fp, (_radius(st, cf) + 0.55) * (0.5 + 0.75 * k)), 0.12)
			_set_alpha(_charge_ring, _charge_a, HOT if PointerFight.level_of(pf.left_held) >= PointerFight.MAX_LEVEL else COPPER)
	elif _charge_a <= 0.01:
		_charge_ring.visible = false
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
		_shake = ui.refusal_shake
		ui.refusal_shake = 0.0
	_shake = maxf(_shake - dt, 0.0)
	# dash pips: two arcs on the ground ring around the player, either side of the direction toward the camera
	var charges: int = int(fighter.get("charges", 0))
	var refill: int = int(fighter.get("refill", 0))
	_pips_a = approach(_pips_a, 1.0 if fight else 0.0, dt)
	var cam: Camera3D = Game.camera
	var back := cam.global_transform.basis.z if cam != null else Vector3.BACK
	var base_a := atan2(back.x, back.z)
	var me3: Vector3 = island.player_pos
	var ring_r := maxf(_radius(st, 0), 0.5) + PIP_GAP
	for i in 2:
		var pip: MeshInstance3D = _pips[i]
		var full := charges > i
		var growing := charges == i and charges < 2
		var prog := 1.0 if full else (0.3 + 0.7 * clampf(1.0 - float(refill) / REFILL_TICKS, 0.0, 1.0) if growing else 0.3)
		var wob: float = sin(_shake / ui.REFUSAL_SHAKE_S * TAU * 2.0) * SHAKE_AMP * (_shake / ui.REFUSAL_SHAKE_S) if _shake > 0.0 else 0.0     # a short damped side-to-side, ease-out, <= 150 ms
		var c_a := base_a + (PIP_SIDE if i == 1 else -PIP_SIDE) + wob
		var half := PIP_SPAN * 0.5 * (prog if (full or growing) else 0.4)
		_strip(pip, arc_points(me3, ring_r, c_a, half, 14), 0.16 if full else (0.12 if growing else 0.05), 0.1)
		var col := COPPER if full else (Color(COPPER.r, COPPER.g, COPPER.b, 0.7) if growing else EMPTY)
		_set_alpha(pip, col.a * _pips_a, col)

## Points of an arc of the ground ring around `centre` (x, z): radius `r`, from `mid - half` to `mid + half` (ring angle: x = sin, z = cos).
static func arc_points(centre: Vector3, r: float, mid: float, half: float, n: int) -> Array:
	var pts: Array = []
	for k in n + 1:
		var a := mid - half + 2.0 * half * float(k) / float(n)
		pts.append(Vector3(centre.x + sin(a) * r, 0.0, centre.z + cos(a) * r))
	return pts


## A triangle fan on the ground: the wedge's filled part (origin + the arc points, `lift` m over the terrain).
func _fan(mesh: MeshInstance3D, pts: PackedVector2Array, lift: float, full: bool) -> void:
	var im: ImmediateMesh = mesh.mesh
	im.clear_surfaces()
	if pts.size() < 3:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := pts[0] if not full else Vector2.ZERO
	if full:
		for q in pts:
			c += q
		c /= float(pts.size())
	var first := 0 if full else 1
	for i in range(first, pts.size() - 1):
		for v in [c, pts[i], pts[i + 1]]:
			im.surface_add_vertex(Vector3(v.x, float(_ground.call(v.x, v.y)) + lift, v.y))
	im.surface_end()

func _foe_slot(id: int) -> Dictionary:
	if not _wedges.has(id):
		_wedges[id] = {"fill": _make_mesh(DANGER), "edge": _make_mesh(DANGER), "ring": _make_mesh(PointerFeel.OPEN_GOLD), "a": 0.0, "ring_a": 0.0, "life": 0.0, "open": 0}
	return _wedges[id]

## Per foe: the wind-up wedge and the opening ring. All numbers come from the bridge's fighter dictionary (phase, phase_tick, phase_length, move, in_wedge, open_ticks).
func _update_foes(dt: float, island: Node3D, st: Dictionary, _player_fighter: Dictionary, fight: bool) -> void:
	if _moves.is_empty():
		_moves = CporeWorld.moves()
	var target_r := maxf(_radius(st, 0), 0.5)           # the core measures reach to the target's surface; the bridge gives radius_cm 0 for a default body, so 0.5 m (starting value)
	var seen := {}
	if fight:
		for f in st.get("combat", {}).get("fighters", []):
			var id := int(f.world_id)
			if int(f.get("team", 0)) != 1 or id <= 0 or id >= st.entities.size():
				continue
			seen[id] = true
			var slot := _foe_slot(id)
			# wedge
			var w := PointerFeel.wedge_of(f, _moves, target_r)
			var edge: MeshInstance3D = slot.edge
			var fill: MeshInstance3D = slot.fill
			slot.a = approach(float(slot.a), 1.0 if not w.is_empty() else 0.0, dt)
			if not w.is_empty():
				var o: Vector2 = w.origin
				var hp = _foe_pos(island, st, id)
				if hp != null:
					o = Vector2((hp as Vector3).x, (hp as Vector3).z)
				var inside: bool = w.inside
				var bright: bool = w.bright
				var base: Color = INSIDE if inside else DANGER
				var full: bool = float(w.arc) >= TAU - 0.01
				_strip(edge, _closed(PointerFeel.wedge_points(o, w.face, float(w.reach), float(w.arc), WEDGE_SEGS), full), 0.08, 0.08)
				_fan(fill, PointerFeel.wedge_points(o, w.face, float(w.reach) * float(w.progress), float(w.arc), WEDGE_SEGS), 0.07, full)
				_set_alpha(edge, 0.85 * float(slot.a), base)
				_set_alpha(fill, (0.62 if bright else 0.30) * float(slot.a), base.lerp(Color.WHITE, 0.35) if bright else base)
			else:
				if slot.a <= 0.01:
					edge.visible = false
					fill.visible = false
				else:
					_set_alpha(edge, 0.85 * float(slot.a), DANGER)
					_set_alpha(fill, 0.30 * float(slot.a), DANGER)
			# opening ring: life counts down from open_ticks x 0.1 s, never above it and never below the previous tick's value
			var open_ticks := int(f.get("open_ticks", 0))
			if open_ticks > int(slot.open):
				slot.life = PointerFeel.open_life(open_ticks)
			slot.open = open_ticks
			slot.life = clampf(float(slot.life) - dt, PointerFeel.open_life(open_ticks - 1), PointerFeel.open_life(open_ticks)) if open_ticks > 0 else 0.0
			var ring: MeshInstance3D = slot.ring
			slot.ring_a = approach(float(slot.ring_a), 1.0 if open_ticks > 0 else 0.0, dt)
			if open_ticks > 0 or slot.ring_a > 0.01:
				var hp2 = _foe_pos(island, st, id)
				if hp2 != null:
					_strip(ring, _ring(hp2, (maxf(_radius(st, id), 0.6) + 0.95) * PointerFeel.open_shrink(float(slot.life))), 0.16, 0.14)
				_set_alpha(ring, 0.95 * float(slot.ring_a), PointerFeel.OPEN_GOLD)
			else:
				ring.visible = false
	for id in _wedges.keys():
		if not seen.has(id):
			var slot2: Dictionary = _wedges[id]
			slot2.a = approach(float(slot2.a), 0.0, dt)
			slot2.ring_a = approach(float(slot2.ring_a), 0.0, dt)
			slot2.open = 0
			slot2.life = 0.0
			if slot2.a <= 0.01 and slot2.ring_a <= 0.01:
				for k in ["fill", "edge", "ring"]:
					(slot2[k] as MeshInstance3D).visible = false

# --- pointer-6b: friends (the pack that fights with you). Bridge keys per fighter: `friend_target` (world id of the foe it is ordered onto, -1 when it is not on one) and `resting`.
const FRIEND := Color("86D9B0")                  # Palette.LICHEN, the social colour: lines, rest mark
const WARN := Color(1.0, 0.78, 0.30)
const FRIEND_LINE_W := 0.07                      # m, thin on purpose: the foe's wedge and the target ring must stay the loudest things on the ground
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
		_friends[id] = {"line": _make_mesh(FRIEND), "line_a": 0.0, "end": Vector2.ZERO, "mark": mark, "mark_a": 0.0, "warn_t": 0.0, "target": -1}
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
				slot.end = (slot.end as Vector2).lerp(tv, 1.0 - exp(-FRIEND_SWING * dt))
				var a := Vector2((fp as Vector3).x, (fp as Vector3).z)
				var pts: Array = []
				for k in 9:
					var q := a.lerp(slot.end as Vector2, float(k) / 8.0)
					pts.append(Vector3(q.x, 0.0, q.y))
				_strip(slot.line, pts, FRIEND_LINE_W, 0.12)
			slot.line_a = approach(float(slot.line_a), 0.7 if tp != null else 0.0, dt)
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
			s2.warn_t = 0.0
			s2.low = false
			_set_alpha(s2.line, float(s2.line_a), FRIEND)
			(s2.mark as Label3D).modulate.a = float(s2.mark_a)
			(s2.mark as Label3D).visible = float(s2.mark_a) > 0.01

## The outline of a wedge as a strip's points (Vector3, y filled in by _strip): closed back to the first vertex.
func _closed(pts: PackedVector2Array, full: bool) -> Array:
	var out: Array = []
	for q in pts:
		out.append(Vector3(q.x, 0.0, q.y))
	if pts.size() > 0:
		out.append(Vector3(pts[0].x, 0.0, pts[0].y))
	return out
