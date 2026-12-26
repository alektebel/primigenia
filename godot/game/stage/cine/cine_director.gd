extends Node
## Plays the prologue's cinematics (docs/briefs/cinematics.md; the shots are data in cine_shots.gd). Presentation only: it reads the states the world publishes and moves the
## camera. While one plays the stage is paused (the same pause the editor and the hatch use), so no tick runs and nobody can be hurt. What it shows is the recorded past, or
## the future of a COPY of the world, put in `stage.prev / cur` for the actors to draw and taken out again at the end: the world itself gets no tick, no order, no random number.

const Shots := preload("res://game/stage/cine/cine_shots.gd")
const Bars := preload("res://game/stage/cine/cine_bars.gd")
const Giant := preload("res://game/stage/cine/cine_giant.gd")
const Scene := preload("res://game/stage/cine/cine_scene.gd")
const Pose := preload("res://game/stage/cine/cine_pose.gd")
const EggTask := preload("res://game/stage/egg_task.gd")
const Puppet := preload("res://game/stage/cine/cine_puppet.gd")
const Hints := preload("res://game/stage/cine/pass_hints.gd")
const SkipGate := preload("res://ui/skip_gate.gd")
const TestIsolation := preload("res://devtools/test_isolation.gd")

const DT := 0.1                      # one world tick (stage_world.gd)
const TAPE := 45                     # states kept: the longest clip goes 19 ticks back, plus what a fast bot steps in one frame
# STARTING VALUES
const LID_SHUT := 0.16               # s: UI motion, ease-out, under 250 ms
const LID_OPEN := 0.22
const DARK := 0.25                   # s the eyelid stays shut at the end while the camera of play settles. STARTING VALUE
const LETTER_IN := 0.25
const SKIP_AFTER := 0.5              # s, owner brief
const EASE_OUT := 1.0                # s the camera takes back to the player when it does not leave behind the eyelid
const GIANT_M := 45.0                # the giant is "seen" from here
const BITE_M := 2.5                  # m between the two when the teeth close
const BITES_WAIT := 3                # the third bite is shown wherever it lands: learning to bite must not go by unseen
const CROWD := 3                     # creatures within 4 m of a bite that is still a clear picture
const GROUND_CLEAR := 0.35           # m the lens stays over the ground
const CENTRE_RATE := 9.0             # 1/s: the camera's centre follows its actor softly
const SINK_T := 8.0                 # ticks the mound takes to sink
const EGG_H := Scene.EGG_H
const LENS_MIN := 12.0               # degrees
const PAIR_ROOM := 1.2               # air around two actors in one picture
const NEST_R := 2.6                  # m: the mound and the reed nest (nest_markers.gd geometry)
const LENS_CLIP := 0.3               # what is nearer than this share of the distance is not drawn: blades of grass against the lens
const HIDE_LAYER := 1 << 19          # names and bars in the world are put on this render layer while a cinematic plays

## The alpha has three cinematics: the egg, the giant, the first evolution (owner 2026-12-23). A bite, a friend and the fall of the mound are a nudge of the player's own camera
## (`_accent`): no bars, no pause, no control taken. true brings their long versions back.
const LONG := false
const ACCENTS := {"bite": [0.7, 0.13, 0.0], "mound": [0.9, -0.09, 0.03]}      # seconds, how much closer the lens comes, tilt (rad). STARTING VALUES
## The first evolution has its cinematic in the place of the 3.6 s hatch (hatch_sequence.gd); the next ones hatch as before (decided for the owner, waits for their word).
const EVOLVE_FIRST := true

signal started(id: String)
signal finished(id: String, skipped: bool)

var island: Node3D
var stage: Node
var camera: Camera3D
var bars: CanvasLayer
var giant: Node3D
var hints: Node3D                    # pass_hints.gd: the birds over the pass, and hooks for a far call and a glance
var seen := {}                       # id -> true, in the save
var curtain = null                   # the loading screen: the first film waits behind it with the eyelid shut
var log: Array = []                  # [{id, tick, seconds, skipped}] for tests
var playing := ""
var phase := ""                      # "shut" | "play" | "leave" | "shut_out" | "open"
var t := 0.0                         # seconds since it began
var speed := 1.0                     # tests only: the clock of the pictures

var _tape: Array = []
var _next := {}                      # {id, tick, ids}
var _ids := {}
var _future: Array = []
var _t0 := 0                         # world tick of the event
var _real := {}
var _shot := -1
var _st := 0.0                       # seconds in the shot
var _pt := 0.0                       # seconds in the phase
var _rel := 0.0                      # the tick shown, relative to the event
var _shown_now := false              # the tape reached the present
var _still := {}
var _still_t := 0.0
var _az0 := 0.0
var _side := 1.0
var _turn := 0.0
var _bites := 0
var long := LONG                     # tests may ask for the long versions
var accents: Array = []              # [{id, tick}] for tests
var _acc := {}                       # the nudge under way: {id, t, fov}
var by_sight := true                 # the giant's cinematic starts when the player first comes near it; a quest step turns this off and calls play()
var _from := []                      # orbit the shot blends from
var _orbit := []                     # [centre, azimuth, elevation, distance, fov]
var _centre := Vector3.INF
var _fired := {}
var _shake := 0.0
var _gate = SkipGate.new()
var _skipped := false
var _carried: MeshInstance3D
var _carrier                         # cine_puppet.gd of who has it
var _spots := {}
var _labels: Array = []
var _sunk := false
var scene: Node3D                    # the staged scene of the cinematic that plays, when it has one (cine_scene.gd)
var _poses := {}                     # host id -> cine_pose.gd
var _settling := false
var _trod := -1.0                    # when the last foot was heard
const HEAVY_S := 0.35                # s between two blows of the giant's feet. STARTING VALUE, judged on the track
var _lid := false                    # it ended with the eyelid shut
var _tread := 0                      # which of the three step sounds
var _haze := {}                      # the fog of the world as it was, while a shot has its own

func setup(isl: Node3D) -> void:
	island = isl
	stage = isl.stage
	camera = isl.camera
	process_priority = 5             # after the island: it draws the world, this moves the camera
	bars = Bars.new()
	add_child(bars)
	stage.ticked.connect(_on_tick)
	_carried = _egg_mesh(EGG_H)
	_carried.name = "CarriedEgg"
	if allowed() and island.valley_props != null and not island._bare_view():
		var guard: Node3D = island.valley_props.guard
		giant = Giant.new()
		island.add_child(giant)
		giant.setup(guard.position, island._nest)
		giant.footfall.connect(_on_giant_step)
		guard.visible = false
		hints = Hints.new()
		island.add_child(hints)
		hints.setup(island, guard.position)

## Off under a test harness unless the test asks for it, as the tutorial (first_steps.gd).
func allowed() -> bool:
	return not TestIsolation.active() or bool(Game.settings.get("cinematics_in_tests", false))

func enabled() -> bool:                 # not in the bench: it measures fixed views
	return allowed() and Game.bench == null and bool(Game.settings.get("cinematics", true)) and bool(Game.settings.get("first_loop", false))

## A film plays or is about to, or its eyelid is still opening: nothing is saved meanwhile (autosave.gd).
func busy() -> bool:
	return playing != "" or not _next.is_empty() or phase != ""

func to_list() -> Array:
	return seen.keys()

## A loaded game: what it saw stays seen, what was recorded belongs to another moment.
func from_list(list: Array) -> void:
	seen.clear()
	for id in list:
		seen[String(id)] = true
	_tape.clear()
	_next = {}

# --- the events ------------------------------------------------------------------------------------------------------------------

func _on_tick(state: Dictionary) -> void:
	if not enabled() or playing != "":
		return
	if seen.size() < Shots.LIST.size():
		_tape.append(state)
		if _tape.size() > TAPE:
			_tape.pop_front()
	if not _next.is_empty():
		return
	for ev in state.get("social_events", []):
		match [int(ev.type), int(ev.move)]:
			[35, 1]: _ask("egg", state, {"scout": int(ev.by)})
			[36, 6]: _ask("first_friend", state, {"friend": int(ev.value)})
			[34, 1]: _ask("mound", state, {})
	for ev in state.get("combat", {}).get("events", []):
		if int(ev.type) == 1 and int(ev.a) == 0:
			var foe := island.action_feed.fighter_entity(state, int(ev.b)) as int
			if foe > 0 and int(ev.move) >= 0 and _gap(state, foe) < BITE_M and not seen.has("bite"):     # a mouth on a body; a dash (move -1) hits in passing
				_bites += 1
				if _bites >= BITES_WAIT or _in_the_open(state):
					_ask("bite", state, {"foe": foe})
	if by_sight and giant != null and not seen.has("giant") and int(state.active) < 0 and _sees_giant(state):
		_ask("giant", state, {})

## THE HOOK for a quest step: `if island.cine.play("giant"): await island.cine.finished`, then the end card. False when it will not play (seen
## already, cinematics off, a menu open, no giant in this view): go on without it. A step that calls this sets `by_sight = false` first.
func play(id: String, ids := {}) -> bool:
	if id == "beyond" and stage != null and int(stage.cur.get("active", -1)) >= 0:      # never over a fight (A265.4); the caller waits, or goes on without it
		return false
	if not enabled() or playing != "" or seen.has(id) or not Shots.LIST.has(id) or (id in ["giant", "opening", "beyond"] and giant == null) or stage == null:
		return false
	_ask(id, stage.cur, ids)
	return String(_next.get("id", "")) == id

static func _gap(state: Dictionary, id: int) -> float:
	var a: Dictionary = state.entities[0]
	var b: Dictionary = state.entities[id]
	return Vector2(float(a.x) - float(b.x), float(a.z) - float(b.z)).length()

## Against the mound, or in a crowd, there is no picture of one creature biting another: the first bite with room around it is the one that is shown.
func _in_the_open(state: Dictionary) -> bool:
	var me := Vector2(float(state.entities[0].x), float(state.entities[0].z))
	for kind in ["grazer", "raider"]:
		if island.first_loop_sites.has(kind) and me.distance_to(island.first_loop_sites[kind].pos) < NEST_R + 1.0:
			return false
	var near := 0
	for i in range(1, state.entities.size()):
		var e: Dictionary = state.entities[i]
		if not bool(e.get("dead", false)) and me.distance_to(Vector2(float(e.x), float(e.z))) < 4.0:
			near += 1
	return near <= CROWD

func _sees_giant(state: Dictionary) -> bool:
	var me := Vector3(float(state.entities[0].x), 0.0, float(state.entities[0].z))
	var at: Vector3 = giant.get_meta("at")
	if Vector2(me.x - at.x, me.z - at.z).length() > GIANT_M:
		return false
	me.y = Game.visual_ground(me.x, me.z) + 1.0
	return _clear_of_ground(me, at + Vector3.UP * 3.0)

func _ask(id: String, state: Dictionary, ids: Dictionary) -> void:
	if seen.has(id) or not _next.is_empty() or not _free():
		return
	if ACCENTS.has(id) and not long:
		seen[id] = true
		accents.append({"id": id, "tick": int(state.tick)})
		if not bool(Game.settings.get("reduced_motion", false)):
			_acc = {"id": id, "t": 0.0}
		return
	_next = {"id": id, "tick": int(state.tick), "ids": ids}
	stage.paused = true              # no further tick; it begins with the next frame

## The first evolution: `old` is the body it leaves behind. True when it takes the place of the hatch; `finished` comes at the end (stage_ui.gd play_hatch).
func evolve(old: Dictionary) -> bool:
	if not EVOLVE_FIRST or not enabled() or playing != "" or seen.has("evolve") or old.is_empty():
		return false
	_next = {"id": "evolve", "tick": int(stage.cur.tick), "ids": {"old": old}}
	stage.paused = true
	return true

## The island has placed the camera already this frame: a push in (or out) and a tilt on top of it, soft both ways, gone by itself.
func _accent(dt: float) -> void:
	_acc.t += dt
	var a: Array = ACCENTS[_acc.id]
	var u := clampf(float(_acc.t) / float(a[0]), 0.0, 1.0)
	var k := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.4, 1.0, u))
	camera.fov *= 1.0 - float(a[1]) * k      # island.gd sets it again every frame
	camera.rotate_object_local(Vector3.RIGHT, float(a[2]) * k)
	if u >= 1.0:
		_acc = {}

## Nothing else has the screen: no menu, editor, hatch, journal, death or end card.
func _free() -> bool:
	var sui = island.stage_ui
	var ui = sui.ui
	var p: Dictionary = stage.cur.entities[0]
	return not stage.paused and not ui.paused and not ui.dying and not ui.journal.open and not ui.end_card.open and not island.editor_open and sui.hatch == null \
		and not bool(p.get("dead", false)) and int(stage.cur.get("respawn_ticks", 0)) <= 0 and not bool(stage.cur.get("parts", {}).get("lost", false))

# --- begin and end -----------------------------------------------------------------------------------------------------------------

func _begin() -> void:
	playing = String(_next.id)
	_ids = _next.ids
	_t0 = int(_next.tick)
	_next = {}
	island.pointer_restore()             # the slow motion of a kill does not run into it
	seen[playing] = true
	t = 0.0
	_pt = 0.0
	_shot = -1
	_rel = 0.0
	_skipped = false
	_shown_now = false
	heard = []
	_trod = -1.0
	_still = {}
	_centre = Vector3.INF
	_shake = 0.0
	_future = []
	var ui = island.stage_ui.ui
	_real = {"cur": stage.cur, "prev": stage.prev, "pprev": stage.pprev, "acc": stage.acc, "cam": camera.global_transform, "fov": camera.fov, "near": camera.near,
		"mask": camera.cull_mask, "chase": island.chase_enabled, "ui": ui.visible, "ui_mode": ui.process_mode, "sui_mode": island.stage_ui.process_mode,
		"marks": island.ground_marks.visible, "pips": island.pointer_fx != null and island.pointer_fx._hud.visible, "icons": island.icons.visible, "shake": island._shake_amp}
	island.chase_enabled = false
	island.set_process(false)        # the director draws the actors, on the clock of the pictures
	ui.visible = false
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	island.stage_ui.process_mode = Node.PROCESS_MODE_DISABLED
	island.ground_marks.visible = false
	_dev_chip(false)
	if island.pointer_fx != null:
		island.pointer_fx.visible = false
		island.pointer_fx._hud.visible = false
	island.icons.visible = false
	_drop_presses()
	var words = ui.get("words")
	if words != null:                 # what it said before belongs to before: "a scout comes for your egg" when the egg is gone
		words.whisper_text = ""
		words._w_t = 0.0
		if playing == "egg":
			words.moment_text = ""
			words._m_t = 0.0
	if hints != null:                    # its birds are drawn for an eye at the nest
		hints.visible = playing != "beyond"
	_gate.begin()
	started.emit(playing)
	if String(Shots.LIST[playing].enter) == "lid":
		phase = "shut"
		if is_instance_valid(curtain) or bars.open <= 0.001:      # shut already: behind the loading screen, or one film after another
			bars.open = 0.0
			_pt = LID_SHUT
	else:
		_set_stage()
		phase = "play"

## A button held when it began is let go: its release belongs to the cinematic, and must not click the ground somewhere at the end.
func _drop_presses() -> void:
	island.gesture = island.Gesture.new()
	island._orbit_btn = 0
	island._mouse_held = false
	island.chase.orbit_active = false
	if island.stage_ui.pf.enabled and (island.stage_ui.pf.left_pending() or island.stage_ui.pf.right_pending()):
		island.stage_ui.pf.cancel()

## In the dark (or before the camera leaves): the props of the scene, the names out of the picture, the copied future.
func _set_stage() -> void:
	_spots.clear()
	var nest := Vector3(island._nest.x, 0.0, island._nest.y)
	nest.y = Game.visual_ground(nest.x, nest.z)
	_spots["egg"] = nest
	if island.first_loop_sites.has("raider"):
		var m: Vector2 = island.first_loop_sites.raider.pos
		_spots["mound"] = Vector3(m.x, Game.visual_ground(m.x, m.y), m.y)
	_labels.clear()
	var flat: Array = island.find_children("*", "Label3D", true, false) + island.find_children("HpBar", "MeshInstance3D", true, false)
	for k in ["bars", "tracks"]:         # of the mound (nest_markers.gd)
		var some = island.first_loop_markers.get(k) if island.first_loop_markers != null else null
		if some is Dictionary:
			flat.append_array(some.values().filter(func(b): return b is GeometryInstance3D))
	for n in flat:
		_labels.append([n, n.layers])
		n.layers = HIDE_LAYER
	camera.cull_mask = int(_real.mask) & ~HIDE_LAYER
	if Shots.LIST[playing].has("scene"):
		scene = Scene.new()
		island.add_child(scene)
		scene.setup(island, String(Shots.LIST[playing].scene), _ids)
	if Shots.LIST[playing].shots.any(func(s): return s.has("haze")):
		_haze_begin()
	var ahead := Shots.future(playing) - (int(stage.cur.tick) - _t0)
	if ahead > 0:
		_future = _copy_ahead(ahead)
	if playing == "mound":
		_mound_stands(true)

## The next `n` states of a copy of the world in which the player gives no order.
func _copy_ahead(n: int) -> Array:
	var copy := CporeWorld.new()
	if copy.set_field(Game.terrain) != 0 or copy.restore(stage.world.snapshot()) != 0:
		return []
	var out: Array = []
	for i in n:
		copy.step({})
		out.append(copy.state())
	return out

## Distance haze for one shot (`haze` [from m, all of it at m, how thick 0..1, curve, colour]): the fog of the environment, that play does not use. Every material takes it, the giant's skin too, on
## both renderers. It is switched on with nothing in it behind the eyelid, and put back at the end.
func _haze_begin() -> void:
	var env: Environment = island.world_env.environment if island.get("world_env") != null else null
	if env == null:
		return
	for k in ["fog_enabled", "fog_mode", "fog_density", "fog_depth_begin", "fog_depth_end", "fog_depth_curve", "fog_light_color", "fog_light_energy", "fog_sky_affect", "fog_sun_scatter", "fog_aerial_perspective"]:
		_haze[k] = env.get(k)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.0
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.0
	env.fog_light_energy = 1.0

func _haze_shot(shot: Dictionary) -> void:
	if _haze.is_empty():
		return
	var env: Environment = island.world_env.environment
	var h: Array = shot.get("haze", [100.0, 200.0, 0.0])
	env.fog_depth_begin = h[0]
	env.fog_depth_end = h[1]
	env.fog_density = h[2]
	env.fog_light_color = h[4] if h.size() > 4 else HAZE
	env.fog_depth_curve = h[3] if h.size() > 3 else 1.0

func _haze_end() -> void:
	for k in _haze:
		island.world_env.environment.set(k, _haze[k])
	_haze.clear()

const HAZE := Color(0.62, 0.68, 0.74)      # STARTING VALUE, judged on the stills of the pass

func _finish() -> void:
	_haze_end()
	if hints != null:
		hints.visible = true
	stage.cur = _real.cur
	stage.prev = _real.prev
	stage.pprev = _real.pprev
	stage.acc = DT * 0.999 if _shown_now else float(_real.acc)      # the picture stands at the last tick already: do not go back a tenth of a second
	var travelled := String(Shots.LIST[playing].leave) == "lid" or _skipped
	island.action_feed.reset()
	if _shown_now:
		island.action_feed._last_tick = int(stage.cur.combat.tick)    # its blows were shown: not twice
	if scene != null:
		travelled = travelled or playing != "opening"      # the opening gives back a player that stands as the scene left it
		scene.drop()
		scene = null
		island._carry_egg()              # in this frame, not the next: the stolen egg blinked where the opening gives the thief back
	for id in _poses:
		if island.hosts.has(id):
			island.hosts[id].remove_meta(&"hatch_pose")
	_poses.clear()
	if travelled:
		for h in island.hosts.values():
			if h.layer() != null:
				h.layer().clear()
			h.driver.rebase()
	for l in _labels:
		if is_instance_valid(l[0]):
			l[0].layers = l[1]
	_labels.clear()
	if playing == "mound":
		_mound_stands(false)
	if playing == "bite":
		_dropped_egg(false)
	camera.global_transform = _real.cam
	camera.fov = _real.fov
	camera.near = _real.near
	camera.cull_mask = _real.mask
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	var sui = island.stage_ui
	sui.process_mode = _real.sui_mode
	sui.ui.process_mode = _real.ui_mode
	sui.ui.visible = _real.ui
	island.ground_marks.visible = _real.marks
	_dev_chip(true)
	if island.pointer_fx != null:
		island.pointer_fx.visible = true
		island.pointer_fx._hud.visible = _real.pips
	island.icons.visible = _real.icons
	island._shake_amp = _real.shake
	island.chase_enabled = _real.chase
	island.set_process(true)
	stage.paused = false
	log.append({"id": playing, "tick": _t0, "seconds": t, "skipped": _skipped})
	var id := playing
	playing = ""
	_tape.clear()
	_future = []
	phase = "open" if bars.open < 0.999 else ""
	_lid = bars.open <= 0.001
	_pt = 0.0
	finished.emit(id, _skipped)

func _input(e: InputEvent) -> void:
	if playing == "" and _next.is_empty():
		return
	get_viewport().set_input_as_handled()
	if playing == "" or phase == "shut_out" or phase == "leave" and _skipped:
		_gate.wants_skip(e)
		return
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return
	if _gate.wants_skip(e) and t >= SKIP_AFTER:
		skip()

func skip() -> void:
	if playing == "" or phase == "shut_out":
		return
	_skipped = true
	phase = "shut_out"
	_pt = 0.0

# --- every frame ----------------------------------------------------------------------------------------------------------------------

static func _out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05) * speed          # a slow frame does not eat the shot
	if playing == "" and not _next.is_empty():
		_begin()
	if playing == "":
		if phase == "open":              # first the camera of play finds its place in the dark: what hides the player has to fade, or it opens inside a tree
			_pt += dt
			bars.open = lerpf(bars.open, 1.0, _out((_pt - DARK) / LID_OPEN)) if _pt > DARK or not _lid else 0.0
			if _pt >= LID_OPEN + DARK:
				bars.open = 1.0
				phase = ""
		_carry(stage.cur)
		if not _acc.is_empty() and not stage.paused and island.chase_enabled:
			_accent(dt)
		if giant != null:
			giant.step(delta, camera, island.hosts.get(0))
		return
	t += dt
	_pt += dt
	match phase:
		"shut":
			bars.open = 1.0 - _out(_pt / LID_SHUT)
			if _pt >= LID_SHUT and not is_instance_valid(curtain):
				bars.open = 0.0
				_set_stage()
				phase = "play"
				_pt = 0.0
		"play":
			_play(dt)
		"leave":
			_leave(dt)
		"shut_out":
			bars.open = minf(bars.open, Bars.LETTER * (1.0 - _out(_pt / LID_SHUT)))
			if _pt >= LID_SHUT:
				bars.open = 0.0
				_finish()

func _play(dt: float) -> void:
	var cine: Dictionary = Shots.LIST[playing]
	var lid := String(cine.enter) == "lid"
	bars.open = lerpf(0.0 if lid else 1.0, Bars.LETTER, _out(_pt / (LID_OPEN if lid else LETTER_IN)))
	if _shot < 0 or _st + dt >= float(cine.shots[_shot].dur):
		if _shot + 1 >= cine.shots.size():
			_pt = 0.0
			if String(cine.leave) == "lid":
				phase = "shut_out"
			else:
				phase = "leave"
				_from = _orbit
			return
		_shot += 1
		_st = 0.0
		_fired.clear()
		if scene != null:
			_settle(cine.shots[_shot])
		_draw(cine.shots[_shot], 0.0)
		_enter_shot(cine.shots[_shot])
	else:
		_st += dt
		_draw(cine.shots[_shot], dt)
	_cues(cine.shots[_shot])
	_look(cine.shots[_shot], dt)

## The first picture of a shot: who is in it has been there for a while.
func _settle(shot: Dictionary) -> void:
	var due := {}
	for i in shot.get("cues", []).size():
		var c: Dictionary = shot.cues[i]
		if float(c.t) <= 0.0 and (c.has("do") or c.has("pose")):
			_fired[i] = true
			var who := String(c.do[0] if c.has("do") else c.pose[0])
			due[who] = due.get(who, []) + [c]
	_settling = true                     # its steps make no sound and no dust
	scene.settle(shot, due)
	_settling = false

func _leave(dt: float) -> void:
	var ease_t := float(Shots.LIST[playing].get("ease", EASE_OUT))
	var k := smoothstep(0.0, 1.0, _pt / ease_t)
	bars.open = lerpf(Bars.LETTER, 1.0, _out(_pt / ease_t))
	_st += dt
	_draw(Shots.LIST[playing].shots[-1] if scene != null else {}, dt)      # in a staged scene they go on with what they do
	if scene != null:
		_cues(Shots.LIST[playing].shots[-1])
	_place(_mix(_from, _orbit_of(_real.cam, float(_real.fov), _from), k))
	if _pt >= ease_t:
		_finish()

# --- the world as it is shown -----------------------------------------------------------------------------------------------------------

## The published state at tick `_t0 + rel`; the nearest one there is at the ends.
func _state_at(rel: int) -> Dictionary:
	var now := int(_real.cur.tick) - _t0
	if rel > now:
		return _future[mini(rel - now, _future.size()) - 1] if not _future.is_empty() else _real.cur
	if _tape.is_empty():
		return _real.cur
	return _tape[clampi(_tape.size() - 1 - (now - rel), 0, _tape.size() - 1)]

func _draw(shot: Dictionary, dt: float) -> void:
	_haze_shot(shot)
	var pace := 1.0
	if shot.has("clip"):
		var a := float(shot.clip[0])
		var b := float(shot.clip[1])
		var was := _rel
		_rel = lerpf(a, b, pow(clampf(_st / float(shot.dur), 0.0, 1.0), float(shot.get("curve", 1.0))))
		pace = (_rel - was) * DT / dt if dt > 0.0 and _st > 0.0 else 0.0
		_still = {}
		var i := ceili(_rel) - 1
		stage.pprev = _state_at(i - 1)
		stage.prev = _state_at(i)
		stage.cur = _state_at(i + 1)
		stage.acc = clampf(_rel - i, 0.0, 1.0) * DT
		if _rel >= 0.0:
			_shown_now = true
	else:
		if _still.is_empty():
			_still = _still_of(_state_at(maxi(int(_rel), 0)) if _shown_now or not _uses_clips() else stage.cur)
			_still_t = 0.0
		_still_t += dt
		var n := int(_still_t / DT)
		if int(_still.combat.tick) != int(_still.tick0) + n:
			_still = _still.duplicate()
			_still.combat = _still.combat.duplicate()
			_still.combat.tick = int(_still.tick0) + n
		stage.pprev = _still
		stage.prev = _still
		stage.cur = _still
		stage.acc = fposmod(_still_t, DT)
	if island.first_loop_markers != null:
		island.first_loop_markers.apply_state(stage.cur.get("nests", []))
	island._update_actors(dt * pace)
	island._apply_zoom_budget(0.0)
	if playing == "mound":
		_sink_mound()
	_carry(stage.cur)
	if playing == "bite":
		_dropped_egg(true)
	if scene != null:
		scene.step(dt, shot, _st)
		if shot.has("keep") and _st >= float(shot.keep) and _st - dt < float(shot.keep):
			_keep()
	if giant != null and (dt > 0.0 or scene == null):
		giant.step(dt, camera, island.hosts.get(0))

func _uses_clips() -> bool:
	return Shots.LIST[playing].shots.any(func(s): return s.has("clip"))

## The same moment with nobody going anywhere: no speed, no blow under way. Its clock runs, so gestures start and creatures breathe.
func _still_of(s: Dictionary) -> Dictionary:
	var out := s.duplicate()
	out.entities = []
	for e in s.entities:
		var c: Dictionary = e.duplicate()
		c.speed = 0.0
		out.entities.append(c)
	out.active = -1
	out.combat = s.combat.duplicate()
	out.combat.fighters = []
	out.combat.events = []
	out.combat.projectiles = []
	out.tick0 = int(s.combat.tick) + 1
	out.combat.tick = out.tick0
	return out

## The bite may be what makes the scout let go: the egg on the ground is not there before, and is the one it carried (the pick-up is drawn 0.84 m tall
## to be found in the grass, which fills the picture this near).
func _dropped_egg(on: bool) -> void:
	var egg = island.first_loop_markers.reeds.get(EggTask.EGG_ID)
	if egg == null:
		return
	egg.scale = Vector3.ONE * (EGG_H / 0.84 if on else 1.0)
	egg.visible = int(EggTask.mound(_real.cur if not on else stage.cur).get("food_left", 0)) > 0

## The egg the scout walks away with is in its mouth. The core only says who has it: until now it was nowhere to be seen.
func _carry(state: Dictionary) -> void:
	var id := -1
	if enabled():
		for n in state.get("nests", []):
			if str(n.get("kind", "")) == "raider":
				id = EggTask.carrier(state, n)
	_carried.visible = scene == null and not "_carried" in island and id > 0 and island.hosts.has(id) and island.hosts[id].visible and island.hosts[id].body.get("skeleton") != null
	var who: Node3D = island.hosts[id] if _carried.visible else null
	if _carrier != null and _carrier.host != who:
		if is_instance_valid(_carrier.host):
			_carrier.host.remove_meta(&"hatch_pose")
		_carrier = null
	if who != null:
		if _carrier == null:             # its jaws stay open round it, as in the cinematic
			_carrier = Puppet.new(who, func(_n): return Vector3.ZERO)
			_carrier.pose.to({"jaw.open": 0.9})
		_carried.global_transform = _carrier.hold(0.36 * EGG_H) * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO)

func _egg_mesh(h: float) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.36 * h                    # the shape and colour of the egg of the hatch (hatch_sequence.gd)
	ball.height = h
	ball.radial_segments = 24
	ball.rings = 14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.93, 0.86, 0.70)
	mat.roughness = 0.72
	mat.emission_enabled = true               # it stays the brightest thing in the picture, in shade and at night
	mat.emission = Color(1.0, 0.86, 0.6)
	mat.emission_energy_multiplier = 0.18
	var m := MeshInstance3D.new()
	m.mesh = ball
	m.material_override = mat
	island.add_child(m)
	return m

## The mound was broken before its cinematic began: it stands again for the part that happened before, and sinks when it breaks.
func _mound_stands(on: bool) -> void:
	var fm = island.first_loop_markers
	var m: MeshInstance3D = fm.markers.raider
	m.scale = Vector3.ONE
	if on:
		fm.broken["raider"] = true           # nest_markers.gd leaves the mesh alone: this file sinks it
		m.mesh = fm.geometry("raider")
		_sunk = false
	else:
		fm.broken.erase("raider")
		fm.apply_state(stage.cur.get("nests", []))

func _sink_mound() -> void:
	var m: MeshInstance3D = island.first_loop_markers.markers.raider
	var k := clampf((_rel + 0.5) / SINK_T, 0.0, 1.0)
	if k < 1.0:
		m.scale = Vector3(1.0 + 0.25 * k, maxf(0.12, 1.0 - k * k), 1.0 + 0.25 * k)
	elif not _sunk:
		_sunk = true
		m.scale = Vector3.ONE
		m.mesh = island.first_loop_markers.remains_geometry("raider")

## A cloud of dust as wide as a mound (the puffs of impact_fx.gd are made for a creature's foot): soft round puffs, no edges.
func _cloud(at: Vector3, r: float, n := 70, size := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = 1.4
	p.one_shot = true
	p.explosiveness = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r
	p.emission_ring_inner_radius = r * 0.6
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.3
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.gravity = Vector3(0, 0.1, 0)
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 1.4 * size
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.35, Color(1, 1, 1, 0.55))
	var puff := GradientTexture2D.new()
	puff.gradient = fade
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.98, 0.5)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.9
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = puff
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	p.mesh = quad
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(0.62, 0.53, 0.4, 0.0), Color(0.62, 0.53, 0.4, 0.4), Color(0.62, 0.53, 0.4, 0.0)])
	p.color_ramp = g
	island.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)

# --- actors and cues --------------------------------------------------------------------------------------------------------------------

## {pos (ground), h (height), yaw} of a name used by the shots.
func actor(name: String) -> Dictionary:
	if name == "giant" and giant != null:
		return {"pos": giant.at(), "h": float(giant.host.height()), "yaw": giant.yaw()}
	if name.ends_with("_head") and scene != null:
		return {"pos": scene.mark(name), "h": 0.0, "yaw": 0.0}
	if name == "shell" and scene != null:
		return {"pos": scene.mark("shell"), "h": 0.0, "yaw": 0.0}
	if name == "egg" and scene != null:
		return {"pos": scene.mark("egg"), "h": 0.0, "yaw": 0.0}
	if scene != null and scene.cast.has(name):
		var c: Node3D = scene.cast[name].host
		return {"pos": c.global_position, "h": float(c.height()) * c.scale.y, "yaw": c.rotation.y}
	if name in ["egg", "mound"]:
		return {"pos": _spots.get(name, Vector3.ZERO), "h": 0.5 if name == "egg" else 2.5, "yaw": 0.0}
	var h: Node3D = island.hosts[_id_of(name)]
	return {"pos": h.position, "h": float(h.height()) * h.scale.y, "yaw": h.rotation.y}

func _id_of(name: String) -> int:
	if name == "herd":
		var ids := _herd()
		return ids[0] if not ids.is_empty() else 0
	return int(_ids.get(name, 0))

func _herd() -> Array:
	var out: Array = []
	for n in _real.cur.get("nests", []):
		if str(n.get("kind", "")) == "grazer":
			for id in n.get("members", []):
				if int(id) != int(_ids.get("friend", -1)) and island.hosts.has(int(id)) and not bool(_real.cur.entities[int(id)].get("dead", false)):
					out.append(int(id))
	return out

func _cues(shot: Dictionary) -> void:
	for i in shot.get("cues", []).size():
		var c: Dictionary = shot.cues[i]
		if _fired.has(i) or _st < float(c.t):
			continue
		_fired[i] = true
		if c.has("act"):
			for id in _herd() if String(c.act[0]) == "herd" else [_id_of(c.act[0])]:
				var h = scene.cast[c.act[0]].host if scene != null else island.hosts[id]
				if h != null and h.layer() != null:
					h.layer().trigger(String(c.act[1]))
		if c.has("pose"):
			_pose_of(String(c.pose[0])).to(c.pose[1])
			if c.pose.size() > 2:
				scene.cast[c.pose[0]].look = c.pose[2]
		if c.has("do"):
			scene.cast[c.do[0]].play(c.do[1], float(c.do[2]) if c.do.size() > 2 else 0.0)
		if c.has("glide"):
			for k in c.glide[1]:
				_pose_of(String(c.glide[0])).glide(k, float(c.glide[1][k][0]), float(c.glide[1][k][1]))
		if c.has("kick"):
			_pose_of(String(c.kick[0])).kick(c.kick[1])
		if c.has("sfx"):
			var a := actor(c.sfx[1])
			_sound(c.sfx[0], a.pos + Vector3.UP * float(a.h) * 0.6, float(c.sfx[2]), float(c.sfx[3]))
		if c.has("shake") and _shakes():
			_shake = float(c.shake)
		if c.has("dust"):
			var a2 := actor(c.dust)
			_cloud(a2.pos + Vector3.UP * 0.3, 2.0 if String(c.dust) == "mound" else 1.2)

## The acting of a name used by the shots (cine_pose.gd).
func _pose_of(name: String):
	if scene != null:
		return scene.cast[name].pose
	var id := _id_of(name)
	if not _poses.has(id):
		_poses[id] = Pose.new()
		island.hosts[id].set_meta(&"hatch_pose", _poses[id])
	return _poses[id]

## The giant puts a foot down: a thud, a tremor, dust, pebbles, and the creature that hides feels it. `quake` of the shot says how near it is.
func _on_giant_step(p: Vector3) -> void:
	if scene == null or phase != "play" or _shot < 0 or _settling:
		return
	var shot: Dictionary = Shots.LIST[playing].shots[_shot]
	var q: Array = shot.get("quake", [0.0, 0.0])
	var k := lerpf(q[0], q[1], clampf(_st / float(shot.dur), 0.0, 1.0))
	if k <= 0.0:
		return
	_cloud(p + Vector3.UP * 0.1, 0.7, 14, 0.7)
	if t - _trod < HEAVY_S:              # four feet at once would rattle: one blow, then the next
		return
	_trod = t
	_sound("step-%d" % (_tread % 3), p, k, 0.5)
	_tread += 1
	if _shakes():
		_shake = maxf(_shake, 0.035 * k)
	scene.thump(k)
	if shot.has("flinch"):
		scene.cast.player.pose.kick({"root.lift": -0.35 * k * float(shot.flinch), "head.pitch": -0.5 * k * float(shot.flinch), "lids": 1.2 * k * float(shot.flinch)})

const STEPS_M := 12.0                # m. STARTING VALUE
## A foot of somebody made for the scene: the scout running off through the grass.
func _on_small_step(_id: int, p: Vector3, speed: float) -> void:
	if scene == null or phase != "play" or _settling or speed < 0.3 or t - _trod < 0.09:
		return
	if p.distance_to(island.camera.global_position) > STEPS_M:      # seen through a long lens: no feet at the ear
		return
	_trod = t
	_sound("grass-rustle", p, 0.5, 0.9 + 0.1 * (_tread % 3))
	_sound("step-%d" % (_tread % 3), p, 0.35, 1.1)
	_tread += 1

## The files of the game are recorded at very different levels (peaks from -35 dB, the bite and the grass, to -1 dB, the steps): in a cinematic, where one sound is heard alone,
## each is brought to about the same peak first, and `volume` is then how loud it is in the scene. Measured with ffmpeg volumedetect.
const LEVEL := {"hit": 28.0, "grass-rustle": 28.0, "idle": 4.0, "aggro": 1.8, "death": 0.7, "step-0": 0.6, "step-1": 0.6, "step-2": 0.6}
var heard: Array = []                # [seconds, sound, volume, pitch] of the one that plays: tools/media/cine_cues.py makes a WAV of it

func _sound(snd: String, p: Vector3, volume: float, pitch: float) -> void:
	heard.append([t, snd, volume * float(LEVEL.get(snd, 1.0)), pitch])
	var audio = get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_at(snd, p, volume * float(LEVEL.get(snd, 1.0)), pitch)

## The last picture of a film whose shot says `keep`: for what comes after it to stand on (the end card). null when it was skipped before, or nothing is drawn.
var kept: ImageTexture
func _keep() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var pic := get_viewport().get_texture().get_image()
	if pic != null and not pic.is_empty():
		var cut := int(pic.get_height() * 0.1)      # without the bars
		kept = ImageTexture.create_from_image(pic.get_region(Rect2i(0, cut, pic.get_width(), pic.get_height() - 2 * cut)))

func _shakes() -> bool:
	return Game.settings.get("camera/shake", true) != false and not bool(Game.settings.get("reduced_motion", false))

# --- the camera ----------------------------------------------------------------------------------------------------------------------------

func _enter_shot(shot: Dictionary) -> void:
	var cut := _shot == 0 and String(Shots.LIST[playing].enter) == "lid" or _shot > 0 and float(shot.get("blend", 0.0)) <= 0.0
	if not shot.has("lens") and not shot.has("backlit"):
		_az0 = _azimuth0(shot)
		if _shot == 0 or cut:
			_best_view(shot)
	_centre = Vector3.INF
	if _shot == 0 and not cut:
		_from = _orbit_of(_real.cam, float(_real.fov), _aim(shot, 0.0))
	else:
		_from = [] if cut else _orbit
	if cut and _shot > 0 and (scene == null or bool(shot.get("blink", false))):      # a staged scene is cut like a film, without a blink
		bars.open = 0.0
		_pt = 0.0                    # the eyelid opens again on the new place

func _azimuth0(shot: Dictionary) -> float:
	var a := actor(shot.on)
	var from := String(shot.from)
	if from == "face":
		return float(a.yaw)
	var away := from.ends_with("_away")
	var o := actor(from.trim_suffix("_away"))
	var d: Vector3 = o.pos - a.pos
	if away:
		d = -d
	return atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.05 else float(a.yaw)

func _height(shot: Dictionary, a: Dictionary) -> float:
	return 1.0 if bool(shot.get("m", false)) else float(a.h)

func _aim(shot: Dictionary, k: float) -> Array:
	var a := actor(shot.on)
	var h := _height(shot, a)
	var c: Vector3 = a.pos
	if shot.has("with"):
		c = c.lerp(actor(shot["with"]).pos, float(shot.get("mix", 0.5)))
	var far := lerpf(shot.dist[0], shot.dist[1], k) * h
	if shot.has("back"):                 # further back the further the other is: a longer lens then draws the two nearer in size
		far = maxf(far, a.pos.distance_to(actor(shot.pair).pos) * float(shot.back))
	if shot.has("fit"):                  # both actors in the picture, however far apart they stand
		far = maxf(far, a.pos.distance_to(actor(shot["with"]).pos) * float(shot.fit))
	c += Vector3.UP * lerpf(shot.up[0], shot.up[1], k) * h
	var out := [c, _az0 + _turn + deg_to_rad(lerpf(shot.az[0], shot.az[1], k)) * _side, deg_to_rad(lerpf(shot.el[0], shot.el[1], k)), far, float(shot.fov)]
	return _pair(out, a, actor(shot.pair)) if shot.has("pair") else out

## The same camera, turned to look between its actor and a far one, with the longest lens that holds both: true at 30 m and at 80 (the overlook, A257).
func _pair(o: Array, a: Dictionary, b: Dictionary) -> Array:
	var p := _pos_of(o)
	var u: Vector3 = (a.pos + Vector3.UP * float(a.h) * 0.5 - p)
	var v: Vector3 = (b.pos + Vector3.UP * float(b.h) * 0.5 - p)
	var ra := atan(float(a.h) * 0.7 / u.length())         # half of each body, with room; bodies are longer than tall
	var rb := atan(float(b.h) * 0.7 / v.length())
	var up := absf(asin(u.normalized().y) - asin(v.normalized().y)) + ra + rb
	var wide := absf(angle_difference(atan2(u.x, u.z), atan2(v.x, v.z))) + ra + rb
	var fov := rad_to_deg(maxf(up / Bars.LETTER, wide / 1.78)) * PAIR_ROOM
	var m := (u.normalized() + v.normalized()).normalized()
	return [p + m * float(o[3]), atan2(-m.x, -m.z), asin(-m.y), o[3], clampf(fov, LENS_MIN, float(o[4]))]

## Where the camera stands: the side (left or right of the actor) and the turn from the shot as written with the clearest view all along the move.
func _best_view(shot: Dictionary) -> void:
	var best := [1.0, 0.0]
	var score := INF
	for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 90.0, -90.0]:
		for side: float in [1.0, -1.0]:
			_side = side
			_turn = deg_to_rad(turn)
			var s := absf(turn) * 0.012
			for k: float in [0.0, 0.5, 1.0]:
				s += _blocked(shot, _aim(shot, k))
			if s < score - 0.01:
				score = s
				best = [side, _turn]
	_side = best[0]
	_turn = best[1]

## How much stands between the lens and the actor: ground, trunks and rocks, the two nests, other creatures.
func _blocked(shot: Dictionary, o: Array) -> float:
	var p := _pos_of(o)
	var c: Vector3 = o[0]
	var s := 0.0
	if not _clear_of_ground(c, p):
		s += 2.0
	if shot.has("with"):                  # both of a pair have to be seen, not only the point between them
		for who in [shot.on, shot["with"]]:
			if String(who) in ["mound", "nest"]:
				continue
			var w: Vector3 = actor(who).pos + Vector3.UP * 0.4
			for kind in ["grazer", "raider"]:
				if island.first_loop_sites.has(kind):
					var n2: Vector2 = island.first_loop_sites[kind].pos
					if Geometry2D.get_closest_point_to_segment(n2, Vector2(w.x, w.z), Vector2(p.x, p.z)).distance_to(n2) < NEST_R * 0.8:
						s += 1.5
	if island.chase.occluders != null:
		s += 1.5 * (1.0 - float(island.chase.occluders.cast(c, p, 0.25)))
	for kind in ["grazer", "raider"]:
		if island.first_loop_sites.has(kind) and String(shot.on) != "mound":
			var n: Vector2 = island.first_loop_sites[kind].pos
			var at := Geometry2D.get_closest_point_to_segment(n, Vector2(c.x, c.z), Vector2(p.x, p.z))
			if at.distance_to(n) < NEST_R:
				s += 1.5
			if Vector2(p.x, p.z).distance_to(n) < NEST_R + 0.6:
				s += 2.0
	var lost := EggTask.mound(_real.cur)
	if int(lost.get("food_left", 0)) == 1:               # the dropped egg is as big as a creature
		var e := Vector2(float(lost.food_x), float(lost.food_z))
		if Geometry2D.get_closest_point_to_segment(e, Vector2(c.x, c.z), Vector2(p.x, p.z)).distance_to(e) < 0.9:
			s += 2.5
	var mine := [_id_of(shot.on), _id_of(shot.get("with", shot.on))]
	for id in island.hosts:
		var h: Node3D = island.hosts[id]
		if not h.visible or id in mine and not String(shot.on) in ["egg", "mound", "giant"]:
			continue
		var q := h.global_position + Vector3.UP * 0.4
		var near := Geometry3D.get_closest_point_to_segment(q, c, p)
		if near.distance_to(q) < 0.7 and near.distance_to(c) > 0.8:
			s += 0.8
		if q.distance_to(p) < 1.6:
			s += 1.0
	return s

static func _pos_of(o: Array) -> Vector3:
	return o[0] + Vector3(sin(o[1]) * cos(o[2]), sin(o[2]), cos(o[1]) * cos(o[2])) * float(o[3])

func _clear_of_ground(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 10):
		var p := a.lerp(b, i / 9.0)
		if p.y < Game.visual_ground(p.x, p.z) + 0.1:
			return false
	return true

func _orbit_from(p: Vector3, c: Vector3, fov: float) -> Array:
	var v := p - c
	return [c, atan2(v.x, v.z), asin(clampf(v.y / v.length(), -1.0, 1.0)), v.length(), fov]

## A camera pose as an orbit about a point ahead of it, as far as `like` is from the lens.
func _orbit_of(xf: Transform3D, fov: float, like: Array) -> Array:
	var f := -xf.basis.z
	var d := maxf(1.0, (like[0] - xf.origin).dot(f))
	var c := xf.origin + f * d
	var v := xf.origin - c
	return [c, atan2(v.x, v.z), asin(clampf(v.y / v.length(), -1.0, 1.0)), v.length(), fov]

static func _mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), lerp_angle(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k), lerpf(a[4], b[4], k)]

func _look(shot: Dictionary, dt: float) -> void:
	_shake *= exp(-6.0 * dt)
	if shot.has("backlit"):
		if _st <= 0.0 or _centre == Vector3.INF:
			_centre = scene.mark(shot.backlit[0])
		var sun: Vector3 = island.sun.global_basis.z
		var away := -Vector3(sun.x, 0.0, sun.z).normalized().rotated(Vector3.UP, 0.35)
		_orbit = _orbit_from(_centre + away * float(shot.backlit[1]) + Vector3.UP * float(shot.backlit[2]), _centre, float(shot.fov))
		_place(_orbit)
		return
	if shot.has("lens"):
		var way := Callable(scene, "on_flow" if bool(shot.get("flow", false)) else "on_keys")
		var c: Vector3 = way.call(shot.at, _st)
		if shot.has("track"):            # the look point goes with someone: `at` is then only how far beside them: right, up, ahead
			var a: Array = shot.at[0]
			c = scene.mark(shot.track[0]) + Basis(Vector3.UP, scene.yaw) * Vector3(-a[1], a[2], a[3])
			_centre = c if _centre == Vector3.INF else _centre.lerp(c, 1.0 - exp(-float(shot.track[1]) * dt))
			c = _centre
		var fov := float(shot.fov) if not shot.fov is Array else float(shot.fov[0][1])
		if shot.fov is Array:            # keys [t, degrees]
			for i in range(1, shot.fov.size()):
				fov = lerpf(fov, shot.fov[i][1], smoothstep(shot.fov[i - 1][0], shot.fov[i][0], _st))
		_orbit = _orbit_from(way.call(shot.lens, _st), c, fov)
		_place(_orbit)
		return
	var o := _aim(shot, smoothstep(0.0, 1.0, _st / float(shot.dur)))
	_centre = o[0] if _centre == Vector3.INF else _centre.lerp(o[0], 1.0 - exp(-CENTRE_RATE * dt))
	o[0] = _centre
	var blend := float(shot.get("blend", 0.0))
	_orbit = o if _from.is_empty() or blend <= 0.0 else _mix(_from, o, smoothstep(0.0, blend, _st))
	_place(_orbit)

## The developer's "PAUSED" label has nothing to say here.
func _dev_chip(on: bool) -> void:
	var dev := get_node_or_null("/root/Dev")
	if dev != null and dev.get("time_control") != null:
		dev.time_control.visible = on

## How far ahead of the lens the ground first shows at the edges of the picture: cutting nearer things away must never cut a hole in the hill.
func _ground_ahead(fov: float) -> float:
	var v := tan(deg_to_rad(fov) * 0.5)
	var b := camera.global_transform.basis
	var p := camera.global_position
	for i in range(1, 25):
		var d := i * 0.25
		for x: float in [-1.78, 0.0, 1.78]:
			for y: float in [-1.0, 0.0]:
				var q := p + (-b.z + b.x * x * v + b.y * y * v) * d
				if q.y < Game.visual_ground(q.x, q.z) + 0.05:
					return d - 0.2
	return 12.0

func _place(o: Array) -> void:
	var p := _pos_of(o)
	p.y = maxf(p.y, Game.visual_ground(p.x, p.z) + GROUND_CLEAR)
	camera.global_transform = Transform3D(Basis(), p).looking_at(o[0], Vector3.UP)
	camera.fov = o[4]
	camera.near = clampf(float(o[3]) * LENS_CLIP * minf(1.0, _st * 4.0 + (1.0 if _shot > 0 else 0.0)) if phase == "play" else float(_real.near), 0.05, 12.0)
	if scene != null:
		camera.near = 0.1                # its grass is cut short instead
	camera.near = clampf(minf(camera.near, _ground_ahead(float(o[4])) * 0.7), 0.05, 12.0)
	camera.h_offset = sin(t * 61.0) * _shake
	camera.v_offset = cos(t * 47.0) * _shake
	var c: Vector3 = o[0] if _shot < 0 else actor(Shots.LIST[playing].shots[_shot].on).pos + Vector3.UP * 0.5
	RenderingServer.global_shader_parameter_set("foliage_focus", Color(c.x, c.y, c.z, 0.0 if playing == "egg" or playing == "mound" else 1.0))        # leaves between the lens and the actor fade, as they do for the player
	if scene != null and scene.kind in ["opening", "beyond"]:      # long looks over the valley: the grass is where the lens looks, and no tree fades
		c = p.lerp(o[0], minf(0.5, 14.0 / maxf(1.0, p.distance_to(o[0]))))
		RenderingServer.global_shader_parameter_set("foliage_focus", Color(0, -100000, 0, 0))
	if island.grass != null:
		island.grass.set_center(c)
