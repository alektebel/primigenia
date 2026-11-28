extends "res://devtools/ring/ring_scene.gd"
## The loop lab (docs/briefs/loop-lab-1.md, docs/plans/loop-lab.md): the fight arena and the song arena. Both are the fight ring's session on the real C world
## (presets `lab_fight` and `lab_song`), so a session replays bit for bit with the labels, slow motion and the checklist on or off. This node only draws and
## maps keys; the rules are C.
##
## Reached from F10 > World > loop lab, or `-- --arena=fight|song`. Esc returns.
## Both arenas: R restart, T speed, P pause, N step, L labels, K checklist, F eat, Esc back.
## Song arena: Tab song mode (you stand planted), 1-3 the lanes, Shift or Ctrl leaves song mode and runs (that scares the Rondo), U recruit, S (in song mode) 3 or 2 siblings.

const SongVoice := preload("res://audio/song_voice.gd")
const Checks := preload("res://devtools/arena/arena_checks.gd")
const Hud := preload("res://devtools/arena/arena_hud.gd")
const ArenaForest := preload("res://devtools/arena/arena_forest.gd")
const PackSlots := preload("res://ui/pack_slots.gd")
const V_WAIT_ := 1
const V_EAT := 15
const V_RECRUIT := 22
const V_NOTE := 23
const EV_BOND_MADE := 12
const EV_FRIEND_JOINED := 32
const EV_FRIEND_LEFT := 33
const EV_SONG := 39
const ERR_PACK_FULL := -29
const LANE_NAMES := ["do", "mi", "sol"]

var mode := "fight"                  # "fight" | "song"
var labels_on := false
var checks := Checks.new()
var hud: Control
var pack_slots
var note_log := SongVoice.NoteLog.new()
var song_want := false               # song mode as the player asked for it (instant; C confirms with the next tick)
var hint := ""
var caption := ""                    # a line over the picture (evidence stills name their beat with it)
var hint_until := 0
var pops: Array = []                 # judgement pops: {t, j, lane}
var lane_flash := [0, 0, 0]          # ms of the last press per lane
var checks_open := false
var checks_row := 0
var checks_panel: Control
var bodies_voice := {}               # entity id -> AudioStreamPlayer3D
var _sung_phrase := -1
var _sung_k := 0
var _labels := {}
var _u_tick := -1
var _noticed := {}
var _fam_hosts := {}
var _stage_hooked = null
var _eat_tick := 0
var _eating := false                 # F was pressed: the meal plays on the player's body while C runs its eat order
var _gen_played := 0                 # samples pushed by play(), for the tests

func _ready() -> void:
	if not auto_build:
		return
	var m := "song" if scene_file_path.contains("song") else mode
	if "arena_args" in Game and not (Game.arena_args as Dictionary).is_empty():
		m = str(Game.arena_args.get("mode", m))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena="):
			m = a.substr(8)
	mode = "song" if m == "song" else "fight"
	build("lab_song" if mode == "song" else "lab_fight")

func build(preset_id: String, genome := {}) -> String:
	for p in Session.PRESETS:
		if p.id == preset_id:
			mode = "song" if str(p.get("lab", "")) == "song" else "fight"
	var err := super.build(preset_id, genome)
	if err != "":
		return err
	checks.mode = mode
	session.move_input = Callable(self, "_arena_move")
	if with_visuals:
		_build_arena_ui()
		_build_forest()
	return ""

## The approved painted trees (style C, A189) stand outside the arena floor, on a wide meadow, never in the fight or song space.
func _build_forest() -> void:
	if get_node_or_null("PaintForest") != null:
		return
	var meadow := MeshInstance3D.new()
	meadow.name = "ArenaMeadow"
	var pm := PlaneMesh.new()
	pm.size = Vector2(260.0, 260.0)
	meadow.mesh = pm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.30, 0.38, 0.22)
	mm.roughness = 1.0
	meadow.material_override = mm
	meadow.position.y = -0.03
	add_child(meadow)
	add_child(ArenaForest.make(int(session.genome.get("seed", 7)) if session != null else 7))

# --- the scene --------------------------------------------------------------------------------------------------------

func _attach() -> void:
	super._attach()
	song_want = false
	mode_ctx = {}
	_sung_phrase = -1
	_sung_k = 0
	_noticed = {}
	_u_tick = -1
	if with_visuals:
		_fam_hosts.clear()
		for id in session.family_ids():
			var h := ActorHost.new()
			h.name = "Sibling%d" % int(id)
			add_child(h)
			h.setup(session.genome, int(id), session.player_profile, func(_x: float, _z: float) -> float: return 0.0)
			hosts[int(id)] = h
			_fam_hosts[int(id)] = h
		for l in _labels.values():
			if is_instance_valid(l):
				l.queue_free()
		_labels.clear()
		for v in bodies_voice.values():
			if is_instance_valid(v):
				v.queue_free()
		bodies_voice.clear()
		if mode == "song":
			_add_nest_stone()
	if _stage_hooked != session.stage:
		_stage_hooked = session.stage
		session.stage.ticked.connect(_on_tick)

func _add_nest_stone() -> void:
	var n: Vector2 = session.extra.get("nest", Vector2(-12.0, -10.0))
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.2
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.42, 0.38)
	m.material_override = mat
	m.position = Vector3(n.x, 0.4, n.y)
	m.name = "NestStone"
	add_child(m)
	var lab := Label3D.new()
	lab.text = "HOME"
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.pixel_size = 0.01
	lab.position = Vector3(n.x, 1.8, n.y)
	lab.modulate = Color(0.95, 0.9, 0.6)
	lab.name = "NestLabel"
	add_child(lab)

func _build_arena_ui() -> void:
	hud = Hud.new()
	hud.scene = self
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(hud)
	help_node.text = arena_help()
	if mode == "song":
		pack_slots = PackSlots.new()
		_layer.add_child(pack_slots)
		pack_slots.recruit.connect(func(id: int): _recruit(id))
	checks_panel = _make_checks_panel()
	checks_panel.visible = false
	_layer.add_child(checks_panel)

func arena_help() -> String:
	if mode == "song":
		return "\n".join(PackedStringArray([
			"SONG ARENA   walk up to the Rondo (you walk; Shift runs and scares it)",
			"Tab song mode (planted)   1 2 3 lanes   U recruit   S (song mode) 3 or 2 siblings",
			"R restart   T speed   P pause   N step   L labels   K checklist   Esc back"]))
	return "\n".join(PackedStringArray([
		"FIGHT ARENA   the raider scout; your siblings join",
		"WASD move   1-4 attack   Tab target   Q/E dodge   F eat   X stop",
		"R restart   T speed   P pause   N step   L labels   K checklist   [ ] foe kind   Esc back"]))

# --- movement: the arena walks, the song mode plants ----------------------------------------------------------------

func _run_held() -> bool:
	return Input.is_action_pressed("sprint") or Input.is_action_pressed("run")

func _arena_move() -> Dictionary:
	var held := _run_held()
	if mode == "song" and song_want:
		if held:                                      # Shift or Ctrl leaves song mode and runs: one tick of the note-off order
			song_want = false
			mode_ctx.erase(0)
			return {"verb": V_NOTE, "move": -1, "dir": 0}
		return {"verb": 1, "walk": 1}                 # planted: WASD does nothing in song mode
	var m: Dictionary = player_input.sample()
	if _eating:
		if int(m.get("verb", 1)) != 1:
			_eating = false                           # a move key ends the meal
		elif int(session.stage.cur.get("tick", 0)) - _eat_tick > 3 and int(session.stage.cur.get("order", {}).get("verb", 0)) != V_EAT:
			_eating = false                           # C finished it
		else:
			return {"verb": 0}                        # CONTINUE: the standing eat order goes on (a WAIT would cancel it)
	if not held:
		m["walk"] = 1                                 # the arena walks unless Shift or Ctrl is down: a walker is ignored, a runner scares
	return m

# --- keys ---------------------------------------------------------------------------------------------------------------

func handle_key(k: int) -> bool:
	if session == null or session.stage == null:
		return false
	if checks_open and _checks_key(k):
		return true
	match k:
		KEY_L:
			labels_on = not labels_on
			say("labels %s" % ("on" if labels_on else "off"))
			return true
		KEY_K:
			set_checks_open(not checks_open)
			return true
		KEY_F:
			eat()
			return true
		KEY_TAB:
			if mode == "song":
				toggle_song()
				return true
		KEY_1, KEY_2, KEY_3:
			if mode == "song" and song_want:
				press_lane(k - KEY_1)
				return true
		KEY_U:
			recruit_singer()
			return true
		KEY_S:
			if mode == "song" and song_want:
				switch_family()
				return true
		KEY_PAGEUP, KEY_PAGEDOWN:
			return true                                # the lab keeps its own preset
	return super.handle_key(k)

func eat() -> void:
	var id := session.selected
	if id < 1 or id >= session.stage.cur.entities.size() or not bool(session.stage.cur.entities[id].dead):
		say("nothing to eat yet: the carcass appears when the foe dies")
		return
	session.stage.queue_order({"verb": V_EAT, "target": id})
	_eating = true
	_eat_tick = int(session.stage.cur.get("tick", 0))
	say("eating")

func toggle_song() -> void:
	song_want = not song_want
	session.stage.queue_order({"verb": V_NOTE, "move": -1, "dir": 1 if song_want else 0})
	if song_want:
		mode_ctx[0] = "sing"
	else:
		mode_ctx.erase(0)
	checks.mark_seen("song_mode")

## The millisecond inside the current tick, in sim time (so slow motion scales it): 0..99.
func stamp_ms() -> int:
	return clampi(int(session.stage.acc / 0.1 * 100.0), 0, 99)

func press_lane(lane: int) -> void:
	var stamp := stamp_ms()
	session.stage.queue_order({"verb": V_NOTE, "move": lane, "dir": stamp})
	lane_flash[clampi(lane, 0, 2)] = Time.get_ticks_msec()
	_voice_note(0, lane, 260, "press")

func _singer_id() -> int:
	return int(session.stage.cur.get("song", {}).get("singer", 0))

## U (DESIGN A136/A174): the nearest recruitable creature that is not in the pack. Own species first (a sibling that was sent home, or kin waiting at the
## nest: they join on U alone, no song), then the bonded singer. A full pack is C's refusal ("send one home first").
func recruit_singer() -> void:
	var id := recruit_candidate()
	if id <= 0:
		say("nobody to recruit: sing to the Rondo first" if mode == "song" else "nobody to recruit")
		return
	if _pack_count() >= 3:
		say("the pack is full: send one home first (the button on its card)")
	_recruit(id)

func _pack_count() -> int:
	return (session.stage.cur.get("pack", []) as Array).size()

func _in_pack(id: int) -> bool:
	for m in session.stage.cur.get("pack", []):
		if int(m.id) == id:
			return true
	return false

func recruit_candidate() -> int:
	var ents: Array = session.stage.cur.entities
	var me: Dictionary = ents[0]
	var nest: Vector2 = session.extra.get("nest", Vector2(-12.0, -10.0))
	var p := Vector2(float(me.x), float(me.z))
	var best := -1
	var best_d := 1e9
	for id in range(1, ents.size()):
		var e: Dictionary = ents[id]
		if bool(e.get("dead", false)) or _in_pack(id):
			continue
		var kin := bool(e.get("family", false))
		if not kin and not (bool(e.get("bonded", false)) or id == _singer_id()):
			continue
		var q := Vector2(float(e.x), float(e.z))
		var near := p.distance_to(q) <= 15.0 or (kin and p.distance_to(nest) <= 12.0 and q.distance_to(nest) <= 12.0)
		if not near:
			continue
		var d := p.distance_to(q) - (100.0 if kin else 0.0) - (100.0 if kin and not bool(e.get("bonded", false)) else 0.0)    # own species before the singer; unbonded kin before a sibling sent home
		if d < best_d:
			best_d = d
			best = id
	return best

func _recruit(id: int) -> void:
	_u_tick = int(session.stage.cur.tick)
	session.stage.queue_order({"verb": V_RECRUIT, "target": id})

func switch_family() -> void:
	var n := 2 if int(session.extra.get("family", 3)) == 3 else 3
	var ex: Dictionary = session.extra.duplicate()
	ex["family"] = n
	ex["kin"] = 1 if n == 3 else 0      # the unbonded kin stands in the arena only while the slots are full
	session.start(session.genome, session.foe_specs, 7, ex)
	_attach()
	say("%d siblings%s: %s" % [n, " + 1 kin" if n == 3 else "", "slots full" if n == 3 else "one free slot"])

func _restart() -> void:
	session.start(session.genome, session.foe_specs, 7, session.extra)
	_attach()
	say("restart")

func _spawn_kind(kind: String) -> void:
	if mode == "song":
		return
	var err := session.start(session.genome, [{"kind": kind, "x": 0.0, "z": 14.0}], 7, session.extra)
	if err != "":
		say(err)
		return
	_attach()
	say("foe: %s" % kind)

# --- per tick: events -> animations, log, checklist -------------------------------------------------------------------

func _on_tick(st: Dictionary) -> void:
	for ev in st.get("social_events", []):
		var t := int(ev.type)
		var target := int(ev.target)
		if t == EV_SONG:
			_on_song_event(ev, st)
		elif t == EV_BOND_MADE:
			_trigger(target, "bond_hop", {})
			checks.mark_seen("bond")
			say("it bonds")
		elif t == EV_FRIEND_JOINED:
			if mode == "song":
				_trigger(int(ev.by), "recruit_trot", {})
				checks.mark_seen("recruit")
				say("it joins your pack")
		elif t == EV_FRIEND_LEFT:
			if int(ev.move) == 7:
				_trigger(int(ev.by), "send_home", {})
				checks.mark_seen("send_home")
				say("sent home")
	if int(st.get("error", 0)) == ERR_PACK_FULL and _u_tick >= 0 and int(st.tick) > _u_tick:
		_u_tick = -1
		hint = "slots full: send one home first"
		hint_until = Time.get_ticks_msec() + 4000
		checks.mark_seen("recruit_refused")
		if hud != null:
			hud.pulse_slots()
	_detect_fight_beats(st)

func _on_song_event(ev: Dictionary, st: Dictionary) -> void:
	var singer := int(ev.by)
	match int(ev.move):
		0:
			_sung_phrase = -1       # the frame loop schedules the notes of this phrase
			checks.mark_seen("phrase_heard")
		1:
			var v := int(ev.value)
			var j := v / 16
			var lane := v % 16
			var voice := _voice_of(singer)
			note_log.add({"tick": int(ev.tick), "ms": int(ev.tick) * 100, "who": 0, "kind": "judged", "lane": lane,
				"hz": SongVoice.lane_hz(3, lane, SongVoice.tonic_hz(float(voice.mass), float(voice.seed_pct))), "judge": ["", "perfect", "good", "miss"][clampi(j, 0, 3)]})
			pops.append({"t": Time.get_ticks_msec(), "j": j, "lane": lane})
			checks.mark_seen("answer_judged")
			checks.mark_seen("trust_fills")
			if j == 1:
				_trigger(singer, "mirror", {})
		2:
			hint = "it walked off: three misses"
			hint_until = Time.get_ticks_msec() + 4000
		3:
			hint = "you scared it"
			hint_until = Time.get_ticks_msec() + 4000

func _trigger(id: int, action: String, args: Dictionary) -> void:
	var h = hosts.get(id)
	if h == null or not is_instance_valid(h):
		return
	var layer = h.layer()
	if layer != null:
		layer.trigger(action, args)

func _voice_of(id: int) -> Dictionary:
	var prof: Dictionary = session.player_profile
	if id > 0:
		for f in session.foes:
			if int(f.id) == id:
				prof = f.profile
	return {"voice_n": 3, "mass": SongVoice.mass_of(prof), "seed_pct": float((id * 37) % 13 - 6) / 6.0}

## One note: the audio at the mouth, the throat pulse (a higher lane lifts the head higher), the log line.
func _voice_note(id: int, lane: int, ms: int, kind: String) -> void:
	var voice := _voice_of(id)
	var hz := SongVoice.lane_hz(3, lane, SongVoice.tonic_hz(float(voice.mass), float(voice.seed_pct)))
	var tick := int(session.stage.cur.tick)
	note_log.add({"tick": tick, "ms": tick * 100, "who": id, "kind": kind, "lane": lane, "hz": hz, "judge": ""})
	if with_visuals:
		_trigger(id, "throat_pulse", {"amp": SongVoice.pulse_amp(3, lane)})
		var p = _voice_player(id)
		if p != null:
			_gen_played += SongVoice.play(p, voice, lane, ms)

func _voice_player(id: int):
	if bodies_voice.has(id) and is_instance_valid(bodies_voice[id]):
		return bodies_voice[id]
	var h = hosts.get(id)
	if h == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.position = Vector3(0, h.height() * 0.7, 0.5)
	p.unit_size = 6.0
	h.add_child(p)
	bodies_voice[id] = p
	return p

# --- per frame ----------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	if session == null or session.stage == null or not with_visuals:
		return
	if mode == "song":
		_schedule_sung_notes()
		_song_ctx()
		if pack_slots != null:
			var vis: bool = int(session.stage.cur.get("tick", 0)) > 0
			pack_slots.visible = vis
			if vis:
				pack_slots.refresh(session.stage.cur, session.genome, 7)
		_check_approach()
	_update_labels()
	if hud != null:
		hud.queue_redraw()

## What the player's layer reads while C runs the eat action (the island's _eat_ctx): {mode: "act", t, target, pos (the food), kind}.
func extra_ctx(id: int) -> Dictionary:
	if id != 0 or session == null or session.stage == null or session.stage.cur.is_empty():
		return {}
	var act = session.stage.cur.get("social", {}).get("action", null)
	if typeof(act) != TYPE_DICTIONARY or int(act.get("verb", 0)) != V_EAT:
		return {}
	var tid := int(act.get("target", -1))
	if tid < 0 or tid >= session.stage.cur.entities.size() or not hosts.has(tid):
		return {}
	var food: Vector3 = session.stage.sample(tid).pos
	var pp: Vector3 = session.stage.sample(0).pos
	var toward := Vector3(pp.x - food.x, 0.0, pp.z - food.z).normalized()
	var r := 0.35 * 0.6 * float(hosts[tid].get_meta("base_scale", 1.0))
	return {"eat": {"mode": "act", "t": int(act.get("t", 0)), "target": tid, "kind": "carcass", "pos": food + toward * r + Vector3.UP * r * 0.8}}

func _song_ctx() -> void:
	var s: Dictionary = session.stage.cur.get("song", {})
	var singer := int(s.get("singer", 0))
	if singer > 0:
		var ph := str(s.get("phase", "idle"))
		if ph in ["sing", "countin", "answer", "rest"] and not bool(s.get("fleeing", 0)):
			mode_ctx[singer] = "sing"
		else:
			mode_ctx.erase(singer)

func _check_approach() -> void:
	var cur: Dictionary = session.stage.cur
	if session.foes.is_empty():
		return
	if session.gap(int(session.foes[0].id)) < 11.0:
		checks.mark_seen("approach")

## The sung notes of the current phrase: each at its sim time, a glyph, the throat pulse and the audio at the singer's mouth.
func _schedule_sung_notes() -> void:
	var s: Dictionary = session.stage.cur.get("song", {})
	if s.is_empty() or str(s.get("phase", "idle")) == "idle":
		return
	var phrase := int(s.phrase)
	if phrase != _sung_phrase:
		_sung_phrase = phrase
		_sung_k = 0
	var now_ms: float = float(s.now_ms) + float(session.stage.alpha()) * 100.0
	var lanes: Array = s.lanes
	var at: Array = s.at_ms
	var start := float(s.start_ms)
	while _sung_k < lanes.size() and now_ms >= start + float(_sung_k) * 600.0 and now_ms < float(at[0]) - 1200.0:
		var lane := int(lanes[_sung_k])
		_voice_note(int(s.singer), lane, 420, "sung")
		_spawn_glyph(int(s.singer), lane)
		_sung_k += 1
	if now_ms >= float(at[0]) - 1200.0:
		_sung_k = lanes.size()

func _spawn_glyph(id: int, lane: int) -> void:
	var h = hosts.get(id)
	if h == null or not is_instance_valid(h):
		return
	var g := Label3D.new()
	g.text = "♪"
	g.font_size = 96
	g.pixel_size = 0.006
	g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	g.modulate = Hud.LANE_COLORS[clampi(lane, 0, 2)]
	g.outline_size = 12
	g.no_depth_test = true
	g.position = Vector3(0, h.height() * 0.9 + 0.3 * float(lane), 0.4)
	h.add_child(g)
	var tw := g.create_tween().set_parallel(true)
	tw.tween_property(g, "position:y", g.position.y + 1.4, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(g, "modulate:a", 0.0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_callback(g.queue_free)

# --- labels: the action names over each body --------------------------------------------------------------------------

func action_names(id: int) -> Array:
	var out: Array = []
	var h = hosts.get(id)
	if h == null or not is_instance_valid(h) or h.layer() == null:
		return out
	for a in h.layer().current_ids():
		var n := str(a)
		if n == "idle_base" or n.begins_with("fidget"):
			continue
		if h.layer().weight_of(n) > 0.05:
			out.append(n)
	return out

func _label_text(id: int) -> String:
	var names := action_names(id)
	var mode_txt := ""
	for f in session.stage.cur.get("combat", {}).get("fighters", []):
		if int(f.get("world_id", -1)) == id and bool(f.get("fo_on", false)) and id > 0:
			mode_txt = Tracker.fo_mode_name(f)
	if mode_txt != "" and not names.has(mode_txt):
		names.append("(" + mode_txt + ")")
	return " + ".join(PackedStringArray(names))

func _update_labels() -> void:
	for id in hosts:
		var h = hosts[id]
		if not is_instance_valid(h):
			continue
		var l: Label3D = _labels.get(id)
		if not labels_on:
			if l != null:
				l.visible = false
			continue
		if l == null or not is_instance_valid(l):
			l = Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.font_size = 48
			l.pixel_size = 0.0055
			l.outline_size = 10
			l.modulate = Color(1.0, 0.95, 0.6) if id == 0 else Color(0.8, 0.95, 1.0)
			h.add_child(l)
			_labels[id] = l
		l.visible = true
		l.position = Vector3(0, h.height() + 0.55, 0)
		l.text = _label_text(int(id))

## Reads the layers of every body and ticks the checklist beats that showed (presentation only; nothing here reaches C).
func _detect_fight_beats(st: Dictionary) -> void:
	if mode != "fight" or not with_visuals:
		return
	var all_names: Array = []
	for id in hosts:
		var n := action_names(int(id))
		for a in n:
			if not all_names.has(a):
				all_names.append(a)
	for a in all_names:
		match str(a):
			"windup":
				checks.mark_seen("windup")
			"bite", "pounce", "charge", "spit", "bite_gallop", "pounce_gallop":
				checks.mark_seen("lunge")
			"dodge":
				checks.mark_seen("dodge")
			"hit", "stagger":
				checks.mark_seen("punish")
			"flee_cue", "death":
				checks.mark_seen("flee_kill")
			"eat":
				checks.mark_seen("eat")
	if PlayerInput.lock_target(st) != null:
		checks.mark_seen("lockon")
	for p in st.get("pack", []):
		if bool(p.get("fighting", false)):
			checks.mark_seen("siblings_join")
	# the foe notices you the first time it is inside its sight: the `notice` pose, once
	for f in session.foes:
		var id := int(f.id)
		if _noticed.has(id) or id >= st.entities.size() or bool(st.entities[id].dead):
			continue
		var sight := 24.0
		if session.gap(id) < sight:
			_noticed[id] = true
			_trigger(id, "notice", {})
			checks.mark_seen("notice")

# --- the checklist --------------------------------------------------------------------------------------------------------

func set_checks_open(on: bool) -> void:
	checks_open = on
	if checks_panel != null:
		checks_panel.visible = on
		if on:
			_fill_checks()
	if on:
		say("checklist: Up/Down, Y read, N didn't read, K closes")

func _make_checks_panel() -> Control:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	p.position = Vector2(-520, -200)
	p.custom_minimum_size = Vector2(500, 0)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.04, 0.05, 0.05, 0.86)
	back.set_corner_radius_all(6)
	back.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", back)
	var col := VBoxContainer.new()
	col.name = "Rows"
	p.add_child(col)
	return p

func _fill_checks() -> void:
	var col: VBoxContainer = checks_panel.get_node("Rows")
	for c in col.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Did it read?  (%s arena)" % mode
	col.add_child(title)
	var beats: Array = checks.beats()
	for i in beats.size():
		var b: Array = beats[i]
		var row := HBoxContainer.new()
		var l := Label.new()
		var mark := str(checks.marks.get(b[0], ""))
		l.text = "%s%s %s" % [">" if i == checks_row else " ", "*" if checks.seen.has(b[0]) else " ", b[1]]
		l.custom_minimum_size.x = 340
		l.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if mark == "read" else Color(1.0, 0.55, 0.5) if mark == "no" else Color(0.92, 0.92, 0.88))
		row.add_child(l)
		for pair in [["read", "read"], ["no", "didn't read"]]:
			var bt := Button.new()
			bt.text = pair[1]
			bt.toggle_mode = false
			var bid := str(b[0])
			var val := str(pair[0])
			bt.pressed.connect(func():
				checks.mark(bid, val)
				say("%s: %s" % [bid, val])
				_fill_checks())
			row.add_child(bt)
		col.add_child(row)
	var foot := Label.new()
	foot.text = "* = it happened on screen.  Saved to user://loop_lab_checks.json"
	col.add_child(foot)

func _checks_key(k: int) -> bool:
	var beats: Array = checks.beats()
	match k:
		KEY_UP:
			checks_row = posmod(checks_row - 1, beats.size())
		KEY_DOWN:
			checks_row = posmod(checks_row + 1, beats.size())
		KEY_Y:
			checks.mark(str(beats[checks_row][0]), "read")
			checks_row = mini(checks_row + 1, beats.size() - 1)
		KEY_N:
			checks.mark(str(beats[checks_row][0]), "no")
			checks_row = mini(checks_row + 1, beats.size() - 1)
		_:
			return false
	_fill_checks()
	return true

func _update_hud() -> void:
	super._update_hud()
	var extra := "\nLOOP LAB %s ARENA   labels %s   checklist %s" % [mode.to_upper(), "on" if labels_on else "off", "open" if checks_open else "K"]
	if mode == "song":
		var s: Dictionary = session.stage.cur.get("song", {})
		extra += "   song mode %s   help %d" % ["ON" if song_want else "off", int(s.get("help", 0))]
	if Time.get_ticks_msec() < hint_until:
		extra += "\n>> " + hint
	hud_text_node.text += extra
