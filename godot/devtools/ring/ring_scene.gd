extends Node3D
## The fight ring scene (docs/briefs/fight-ring.md): a flat grey 80 x 80 m plane (checker 1 m, distance rings every 5 m), the player's body, the
## foes, the counters on screen and the overlays. All rules are ring_session.gd and the C stage; this node only draws them and maps keys.
##
## Reached from F10 > World > fight ring (devtools/tuning/option_defs.gd) or `--ring=<preset>` after "--". Esc returns to the island.
## Keys (also listed on screen): WASD move, 1-4 attack slot, Tab target, X stop attacking, R reset, C clear counters, T speed 0.25/0.5/1x,
## P pause, N frame step, O overlays, I infinite stamina, E export CSV, PageUp / PageDown preset, [ ] foe kind, Enter spawn that kind.
## Overlays only read the C state, so a session replays bit for bit with them on or off (test_ring_scene.gd).

const Session := preload("res://devtools/ring/ring_session.gd")
const Foes := preload("res://devtools/ring/ring_foes.gd")
const Tracker := preload("res://devtools/ring/ring_tracker.gd")
const Bars := preload("res://devtools/ring/ring_bars.gd")
const ActorHost := preload("res://game/actors/actor_host.gd")
const ActionFeed := preload("res://actions/action_feed.gd")
const PlayerInput := preload("res://game/player/player_input.gd")
const EnvFactory := preload("res://game/island/environment.gd")
const Petals := preload("res://ui/petals.gd")
const Modes := preload("res://ui/modes.gd")
const Style := preload("res://ui/style.gd")

const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float chk = mod(floor(wp.x) + floor(wp.z), 2.0);
	vec3 col = mix(vec3(0.34), vec3(0.40), chk);
	float d = length(wp.xz);
	float rr = abs(fract(d / 5.0 + 0.5) - 0.5) * 5.0;
	float w = max(fwidth(d) * 1.2, 0.05);
	float ring = 1.0 - smoothstep(w * 0.5, w, rr);
	col = mix(col, vec3(0.92, 0.86, 0.55), ring * 0.85);
	float ax = 1.0 - smoothstep(w * 0.5, w, abs(wp.x));
	float az = 1.0 - smoothstep(w * 0.5, w, abs(wp.z));
	col = mix(col, vec3(0.55, 0.7, 0.9), max(ax, az) * 0.5);
	float edge = max(abs(wp.x), abs(wp.z));
	col = mix(col, vec3(0.8, 0.25, 0.2), 1.0 - smoothstep(0.0, 0.25, 40.0 - edge));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""

var auto_build := true           # tests build by hand
var with_visuals := true         # tests turn the meshes, rigs and HUD off
var session: Session
var preset := "dummy"
var kind_index := 0
var overlays_on := false
var camera: Camera3D
var cam_yaw := PI                # the camera looks along +z: the foes start ahead of the player
var cam_pitch := 0.62
var cam_dist := 11.0
var hosts := {}                  # entity id -> ActorHost
var mode_ctx := {}               # entity id -> action-layer mode ("sing" in the song arena); read-only presentation
var player_input := PlayerInput.new()
var action_feed := ActionFeed.new()
var message := ""
var message_until := 0
var hud_text_node: Label
var help_node: Label
var petals
var bars
var _ov: MeshInstance3D
var _ov_mesh: ImmediateMesh
var _layer: CanvasLayer
var _target := Vector3.ZERO
var _drag := false
var _built_ms := 0
var key_shift := false           # Shift was down for the key handle_key is handling (Shift+Tab goes back in the fight matrix)

func _ready() -> void:
	if not auto_build:
		return
	var p := preset
	if "ring_args" in Game and not (Game.ring_args as Dictionary).is_empty():
		p = str(Game.ring_args.get("preset", p))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ring="):
			p = a.substr(7)
	build(p)

## Builds the world and the scene for a preset id ("" = the dummy). Returns "" or the error.
func build(preset_id: String, genome := {}) -> String:
	var t0 := Time.get_ticks_msec()
	session = Session.new()
	player_input.view_yaw = cam_yaw          # the chase camera's convention: the camera sits at +(sin yaw, cos yaw) of the look-at point, so W goes along -(sin yaw, cos yaw)
	session.move_input = Callable(player_input, "sample")
	player_input.lock_frame_fn = func() -> Variant: return PlayerInput.lock_bearing(session.stage.cur) if session != null and session.stage != null else null
	var g: Dictionary = genome
	if g.is_empty():
		g = Game.player_genome() if Game != null and Game.has_method("player_genome") else {}
	if g.is_empty():
		g = preload("res://game/stage/profile.gd").load_json("res://game/data/starters/b_runner.json")
	session.genome = g
	preset = preset_id if preset_id != "" else "dummy"
	var err := session.load_preset(preset)
	if err != "":
		message = err
		return err
	if with_visuals:
		_build_scene()
	_attach()
	_built_ms = Time.get_ticks_msec() - t0
	return ""

## Puts the (new) stage into the tree and builds the bodies. Called after every start of the session.
func _attach() -> void:
	for id in hosts:
		if is_instance_valid(hosts[id]):
			hosts[id].queue_free()
	hosts.clear()
	action_feed.reset()
	if session.stage.get_parent() == null:
		session.stage.process_priority = -10
		add_child(session.stage)
	session.stage.timescale = Session.SPEEDS[session.speed_index]
	if with_visuals:
		var ground := func(_x: float, _z: float) -> float: return 0.0
		var h := ActorHost.new()
		h.name = "Player"
		add_child(h)
		h.setup(session.genome, 0, session.player_profile, ground)
		hosts[0] = h
		for f in session.foes:
			var hf := ActorHost.new()
			hf.name = "Foe%d" % int(f.id)
			add_child(hf)
			hf.setup(Foes.load_body(str(f.body)), int(f.id), f.profile, ground)
			hf.set_meta("base_scale", float(f.scale))
			hosts[int(f.id)] = hf
		_target = Vector3.ZERO
		if bars != null:
			bars.session = session

func _build_scene() -> void:
	if camera != null:
		return
	var env := WorldEnvironment.new()
	env.environment = EnvFactory.make_environment()
	add_child(env)
	var sun := EnvFactory.make_sun()
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80.0, 80.0)
	plane.mesh = pm
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	plane.material_override = mat
	add_child(plane)
	for r in range(5, 40, 5):
		var lab := Label3D.new()
		lab.text = "%d m" % r
		lab.rotation_degrees = Vector3(-90, 180, 0)
		lab.pixel_size = 0.012
		lab.font_size = 36
		lab.outline_size = 8
		lab.modulate = Color(0.95, 0.9, 0.6)
		lab.position = Vector3(0.9, 0.03, float(r))
		add_child(lab)
	_ov_mesh = ImmediateMesh.new()
	_ov = MeshInstance3D.new()
	_ov.mesh = _ov_mesh
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.vertex_color_use_as_albedo = true
	om.no_depth_test = true
	om.render_priority = 5
	_ov.material_override = om
	_ov.visible = false
	add_child(_ov)
	camera = Camera3D.new()
	camera.fov = 48.0
	camera.near = 0.2
	camera.far = 400.0
	add_child(camera)
	camera.current = true
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["monospace"])
	hud_text_node = _label(font, 13, Vector2(10, 8))
	help_node = _label(font, 12, Vector2(10, 8))
	help_node.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help_node.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help_node.offset_left = 10.0
	help_node.offset_bottom = -8.0
	help_node.text = help_text()
	bars = Bars.new()
	bars.session = session
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(bars)
	petals = Petals.new()
	_layer.add_child(petals)
	petals.visible = true

func _label(font: Font, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(l)
	return l

# --- keys (pure on the session, so tests drive them) --------------------------------------------------------

static func help_text() -> String:
	return "\n".join(PackedStringArray([
		"WASD move   1-4 attack   Tab target   X stop attack",
		"R reset   C clear counters   E export CSV",
		"T speed 0.25/0.5/1x   P pause   N step   I inf. stamina",
		"O overlays   PgUp/PgDn preset   [ ] foe kind   Enter spawn",
		"drag: orbit   wheel: zoom   Esc: back"]))

## One key. Returns true when it was used.
func handle_key(k: int) -> bool:
	if session == null or session.stage == null:
		return false
	match k:
		KEY_1, KEY_2, KEY_3, KEY_4:
			var why := session.press_slot(k - KEY_1)
			if why != "":
				say(why)
		KEY_TAB:
			session.select_next()
		KEY_X:
			session.cancel_attack()
		KEY_R:
			_restart()
		KEY_C:
			session.clear_counters()
			say("counters cleared")
		KEY_T:
			session.cycle_speed()
			say("speed %sx" % str(Session.SPEEDS[session.speed_index]))
		KEY_P:
			session.toggle_pause()
		KEY_N:
			if session.stage.paused:
				session.frame_step()
		KEY_O:
			set_overlays(not overlays_on)
		KEY_I:
			session.set_infinite_stamina(not session.infinite_stamina)
			say("infinite stamina %s" % ("on" if session.infinite_stamina else "off"))
		KEY_E:
			var path := session.export_csv()
			say(("exported %s" % ProjectSettings.globalize_path(path)) if path != "" else "the export failed")
			print("fight ring: ", session.summary_line())
		KEY_PAGEUP, KEY_PAGEDOWN:
			_cycle_preset(1 if k == KEY_PAGEDOWN else -1)
		KEY_BRACKETRIGHT, KEY_BRACKETLEFT:
			var n := Foes.kinds().size()
			kind_index = posmod(kind_index + (1 if k == KEY_BRACKETRIGHT else -1), n)
			say("foe kind: %s (Enter spawns it)" % Foes.kinds()[kind_index])
		KEY_ENTER, KEY_KP_ENTER:
			_spawn_kind(str(Foes.kinds()[kind_index]))
		KEY_ESCAPE:
			exit()
		_:
			return false
	return true

func say(text: String) -> void:
	message = text
	message_until = Time.get_ticks_msec() + 4000

func set_overlays(on: bool) -> void:
	overlays_on = on
	if _ov != null:
		_ov.visible = on
	if bars != null:
		bars.shown = on

func _restart() -> void:
	session.reset()
	_attach()
	say("reset")

func _cycle_preset(dir: int) -> void:
	var ids: Array = []
	for p in Session.PRESETS:
		ids.append(str(p.id))
	var i := posmod(ids.find(preset) + dir, ids.size())
	for step in ids.size():
		var id: String = ids[i]
		if Session.preset_available(id):
			var err := session.load_preset(id)
			if err == "":
				preset = id
				_attach()
				say("preset: %s" % _preset_row(id))
				return
		i = posmod(i + dir, ids.size())

static func _preset_row(id: String) -> String:
	for p in Session.PRESETS:
		if p.id == id:
			return "%s - %s" % [p.label, p.how]
	return id

func _spawn_kind(kind: String) -> void:
	session.preset_id = ""
	var err := session.start(session.genome, [{"kind": kind, "x": 0.0, "z": 9.0}])
	if err != "":
		say(err)
		return
	preset = ""
	_attach()
	say("spawned %s" % kind)

# --- per frame ------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if session == null or session.stage == null:
		return
	player_input.view_yaw = cam_yaw          # the chase camera's convention: the camera sits at +(sin yaw, cos yaw) of the look-at point, so W goes along -(sin yaw, cos yaw)
	if with_visuals:
		_update_actors(delta)
		_update_camera(delta)
		_update_hud()
		if overlays_on:
			_draw_overlays()

## Extra action-layer context for entity `id` (the arenas add the eat context here); the ring adds none.
func extra_ctx(_id: int) -> Dictionary:
	return {}

func _update_actors(dt: float) -> void:
	var st = session.stage
	if st.cur.is_empty():
		return
	var sigs: Dictionary = action_feed.read(st.prev, st.cur, st.alpha())
	var tick: int = int(st.cur.combat.tick)
	var alpha: float = st.alpha()
	var p0: Vector3 = st.sample(0).pos
	for id in hosts:
		if not is_instance_valid(hosts[id]) or id >= st.cur.entities.size():
			continue
		var sm: Dictionary = st.sample(id)
		if id == 0:
			sm["falling"] = false
			sm["jumping"] = false
			sm["intent"] = player_input.intent_yaw()
		var sig: Dictionary = sigs.get(id, {})
		var ctx := {"sig": sig, "tick": tick, "alpha": alpha, "beat_phase": (7 * id) % 12, "lod": 0, "mode": str(mode_ctx.get(id, "")), "attend": false}
		ctx.merge(extra_ctx(id), true)
		var tid: int = int(sig.get("target_id", -1))
		if tid >= 0 and hosts.has(tid) and tid != id:
			var ts: Dictionary = st.sample(tid)
			ctx["target"] = {"id": tid, "pos": ts.pos, "radius": float(st.cur.entities[tid].get("radius_cm", 60)) * 0.01,
				"height": hosts[tid].height(), "spheres": hosts[tid].occluders() if is_inside_tree() else []}
		hosts[id].update_visual(dt, sm, ctx, 1, Engine.get_process_frames())
		if id > 0:
			hosts[id].scale = Vector3.ONE * float(hosts[id].get_meta("base_scale", 1.0))
	_target = p0 if _target == Vector3.ZERO else _target.lerp(p0, 1.0 - exp(-dt * 6.0))

const LOCK_SIDE := 0.4363           # as ChaseCamera.LOCK_SIDE: behind the player on the foe line, 25 degrees to the side
const LOCK_TAU := 0.08
var _lock_k := 0.0
var _lock_dist := 11.0
var _lock_pitch := 0.62
var _lock_off := 0.0                # the player's drag around the locked view
var _lock_side := 1.0
var lock_camera := true             # the ring follows the face-off lock like the game (faceoff-4); off: the free orbit camera of before

func _update_camera(dt: float) -> void:
	if camera == null:
		return
	var lt = PlayerInput.lock_target(session.stage.cur) if lock_camera else null
	if lt != null:
		var st = session.stage
		var p: Dictionary = st.cur.entities[0]
		var e: Dictionary = st.cur.entities[int(lt)]
		var line := atan2(float(p.x) - float(e.x), float(p.z) - float(e.z))
		if _lock_k < 0.01:
			_lock_side = 1.0 if wrapf(cam_yaw - line, -PI, PI) >= 0.0 else -1.0
			_lock_off = 0.0
		_lock_k = 1.0
		_lock_pitch = lerpf(_lock_pitch, minf(cam_pitch, 0.4), 1.0 - exp(-dt / 0.15) if dt > 0.0 else 1.0)      # a lower view in a lock, so the foe is not hidden behind the player
		var goal := line + _lock_side * LOCK_SIDE + _lock_off
		cam_yaw += wrapf(goal - cam_yaw, -PI, PI) * (1.0 - exp(-dt / LOCK_TAU) if dt > 0.0 else 1.0)      # ease-out, 95 % in 0.24 s
		# keep both fighters in the frame: the foe sits on the far side of the player, so the distance grows with the gap
		var sep := Vector2(float(p.x) - float(e.x), float(p.z) - float(e.z)).length()
		_lock_dist = lerpf(_lock_dist, maxf(cam_dist * 0.5, sep * 0.8 + 4.5), 1.0 - exp(-dt / 0.1) if dt > 0.0 else 1.0)
		var mid := Vector3((float(p.x) + float(e.x)) * 0.5, 0.8, (float(p.z) + float(e.z)) * 0.5)
		_target = _target.lerp(mid - Vector3(0, 0.8, 0), 1.0 - exp(-dt * 8.0) if dt > 0.0 else 1.0)
	else:
		_lock_k = 0.0
		_lock_dist = cam_dist
		_lock_pitch = cam_pitch
	var look := _target + Vector3(0, 0.8, 0)
	var pit := _lock_pitch if _lock_k > 0.01 else cam_pitch
	var dir := Vector3(sin(cam_yaw) * cos(pit), sin(pit), cos(cam_yaw) * cos(pit))
	camera.look_at_from_position(look + dir * (_lock_dist if _lock_k > 0.01 else cam_dist), look)

func hud_text() -> String:
	var st = session.stage
	var lines := PackedStringArray()
	var preset_text := _preset_row(preset) if preset != "" else "single foe"
	lines.append("FIGHT RING  %s  x%s%s  tick %d  overlays %s%s" % [preset_text, str(Session.SPEEDS[session.speed_index]),
		" PAUSED" if st.paused else "", int(st.cur.tick), "on" if overlays_on else "off", "  inf. stamina" if session.infinite_stamina else ""])
	lines.append("target: %s" % _target_text())
	for l in session.tracker.lines():
		lines.append(l)
	if Time.get_ticks_msec() < message_until:
		lines.append(">> " + message)
	return "\n".join(lines)

func _target_text() -> String:
	var st = session.stage
	if session.selected < 1 or session.selected >= st.cur.entities.size():
		return "none"
	var e: Dictionary = st.cur.entities[session.selected]
	var kind := str(session.tracker.kinds.get(session.selected, "foe"))
	if bool(e.dead):
		return "%s #%d dead" % [kind, session.selected]
	return "%s #%d  gap %.1f m  hp %.0f/%.0f" % [kind, session.selected, session.gap(session.selected), float(e.hp), float(e.hp_max)]

func _update_hud() -> void:
	hud_text_node.text = hud_text()
	var st = session.stage
	var abilities := slot_items()
	petals.set_items(abilities, Modes.ATTACK)
	petals.set_cooldowns(cooldown_fractions(abilities))
	petals.set_conditions(conditions(abilities))
	petals.shown = true
	if bars != null:
		bars.queue_redraw()

## The attack bar's four slots from the C loadout (as stage_ui builds them).
func slot_items() -> Array:
	var out: Array = []
	var lo: Dictionary = session.stage.cur.loadout
	var mv: Array = CporeWorld.moves()
	for i in 4:
		var id := int(lo.slots[i])
		if id < 0 or id >= mv.size():
			out.append({"id": "", "name": "-", "empty": true, "enabled": false, "move": -1})
			continue
		var m: Dictionary = mv[id]
		out.append({"id": str(m.name), "name": Tracker.move_name(id).capitalize(), "move": id, "role": str(m.role_name), "stamina": int(m.stamina),
			"cooldown": int(m.cooldown)})
	return out

func cooldown_fractions(abilities: Array) -> Array:
	var fr := []
	var left: Array = session.stage.cur.loadout.get("cooldowns", [])
	for f in session.stage.cur.combat.fighters:
		if int(f.world_id) == 0:
			left = f.get("cooldowns", [])
	for a in abilities:
		var mv := int(a.get("move", -1))
		var total := int(a.get("cooldown", 0))
		fr.append(0.0 if mv < 0 or total <= 0 or mv >= left.size() else clampf(float(left[mv]) / float(total), 0.0, 1.0))
	return fr

func conditions(abilities: Array) -> Array:
	var out := []
	var cur: Dictionary = session.stage.cur
	var have := float(cur.entities[0].stamina)
	var sel := session.selected
	for a in abilities:
		var cost := float(a.get("stamina", 0))
		var cond := ""
		if not bool(a.get("empty", false)):
			if cost > 0.0 and have < cost:
				cond = "stamina"
			elif sel >= 1 and sel < cur.entities.size() and not bool(cur.entities[sel].dead):
				var reach := float(session.tracker.move_reach.get(int(a.move), 0.0))
				if reach > 0.0 and session.gap(sel) > reach and int(a.move) != 1:
					cond = "range"
		out.append(cond)
	return out

# --- overlays ---------------------------------------------------------------------------------------------------

const COL_REACH := [Color(0.4, 0.9, 1.0), Color(1.0, 0.8, 0.3), Color(0.8, 0.5, 1.0), Color(0.5, 1.0, 0.5)]

func _seg(a: Vector3, b: Vector3, col: Color) -> void:
	_ov_mesh.surface_set_color(col)
	_ov_mesh.surface_add_vertex(a)
	_ov_mesh.surface_set_color(col)
	_ov_mesh.surface_add_vertex(b)

func _draw_overlays() -> void:
	_ov_mesh.clear_surfaces()
	var cur: Dictionary = session.stage.cur
	if cur.is_empty():
		return
	_ov_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var pp := session.player_pos()
	var p3 := Vector3(pp.x, 0.06, pp.y)
	# attack reach circles: centre distance at which the move reaches the selected target (reach + its body radius)
	var rad := 0.6
	if session.selected >= 1 and session.selected < cur.entities.size():
		rad = Tracker.radius_of(cur.entities[session.selected])
	var slots: Array = cur.loadout.slots
	for i in slots.size():
		var m := int(slots[i])
		if m < 0 or m == 1:
			continue
		var r := float(session.tracker.move_reach.get(m, 0.0)) + rad
		if r > 0.0:
			_ring(p3, r, COL_REACH[i % 4])
	# the path: the player's goal, and the line to the selected target
	var e0: Dictionary = cur.entities[0]
	if int(cur.order.get("verb", 0)) == 2:
		_seg(p3, Vector3(float(e0.goal_x), 0.06, float(e0.goal_z)), Color(1, 0.9, 0.2))
	if session.selected >= 1 and session.selected < cur.entities.size():
		var fp := session.foe_pos(session.selected)
		_seg(p3, Vector3(fp.x, 0.06, fp.y), Color(1, 1, 1, 0.6))
	# every foe's flee line: where it is heading (its goal) when it is moving away from the player
	for f in session.foes:
		var id := int(f.id)
		if id >= cur.entities.size() or bool(cur.entities[id].dead):
			continue
		var e: Dictionary = cur.entities[id]
		var here := Vector3(float(e.x), 0.06, float(e.z))
		var away := (Vector2(float(e.x), float(e.z)) - pp)
		var goal := Vector2(float(e.goal_x), float(e.goal_z)) - Vector2(float(e.x), float(e.z))
		if float(e.speed) > 0.3 and goal.length() > 0.5 and away.dot(goal) > 0.0:
			_seg(here, Vector3(float(e.goal_x), 0.06, float(e.goal_z)), Color(1.0, 0.35, 0.2))
	_draw_faceoff(cur, p3)
	_ov_mesh.surface_end()

const COL_BAND := [Color(1.0, 0.3, 0.3, 0.9), Color(1.0, 0.7, 0.2, 0.9), Color(0.5, 0.9, 0.5, 0.8), Color(0.5, 0.6, 0.9, 0.5)]
const COL_MODE := {"stalk": Color(1.0, 0.9, 0.2), "attack": Color(1.0, 0.2, 0.2), "flee": Color(0.3, 0.7, 1.0), "hold": Color(0.9, 0.9, 0.9)}

## A164 face-off (faceoff-3): the three spacing bands around the player (grapple, strike, circle; the run-in is the last, faint ring at the lock range), each at
## the centre distance where the surface gap to the selected foe equals its edge, and every wild fighter's ring coloured by its mode with a facing tick.
## Reads the state only; nothing here reaches C.
func _draw_faceoff(cur: Dictionary, p3: Vector3) -> void:
	var fighters: Array = cur.get("combat", {}).get("fighters", [])
	if fighters.is_empty():
		return
	var foe_rad := 0.6
	var foe_id := session.selected
	if foe_id < 1 or foe_id >= cur.entities.size():
		foe_id = int(cur.get("active", -1)) + 1
	if foe_id >= 1 and foe_id < cur.entities.size():
		foe_rad = Tracker.radius_of(cur.entities[foe_id])
	var base := Tracker.radius_of(cur.entities[0]) + foe_rad
	var strike := float(session.tracker.move_reach.get(0, 1.8)) * 1.1
	var edges := [0.5, strike, 6.0, 24.0]
	for i in 4:
		_ring(p3, base + float(edges[i]), COL_BAND[i])
	for f in fighters:
		if int(f.get("world_id", -1)) <= 0 or not bool(f.get("alive", false)) or not bool(f.get("fo_on", false)):
			continue
		var c := Vector3(float(f.x), 0.08, float(f.z))
		var col: Color = COL_MODE[Tracker.fo_mode_name(f)]
		_ring(c, 0.9, col)
		_seg(c, c + Vector3(float(f.fx), 0, float(f.fz)) * 1.4, col)

func _ring(c: Vector3, r: float, col: Color) -> void:
	var n := 48
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		_seg(c + Vector3(sin(a0), 0, cos(a0)) * r, c + Vector3(sin(a1), 0, cos(a1)) * r, col)

# --- input -------------------------------------------------------------------------------------------------------

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_dist = maxf(4.0, cam_dist * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_dist = minf(70.0, cam_dist * 1.1)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_drag = mb.pressed
	elif ev is InputEventMouseMotion and _drag:
		var mm := ev as InputEventMouseMotion
		if _lock_k > 0.5:
			_lock_off -= mm.relative.x * 0.006       # a locked view orbits around the foe line
		else:
			cam_yaw -= mm.relative.x * 0.006
		cam_pitch = clampf(cam_pitch + mm.relative.y * 0.004, 0.08, 1.45)
	elif ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		if Game.options_open:
			return
		key_shift = (ev as InputEventKey).shift_pressed
		if handle_key((ev as InputEventKey).keycode):
			get_viewport().set_input_as_handled()

## Back to the island (or the menu when there is none).
func exit() -> void:
	if session != null:
		session.free_all()
	if Game.data != null:
		Game.goto_island()
	else:
		Game.goto_menu()
