extends "res://devtools/ring/ring_scene.gd"
## The loop lab (docs/briefs/loop-lab-1.md, docs/plans/loop-lab.md): the fight arena and the song arena. Both are the fight ring's session on the real C world
## (presets `lab_fight` and `lab_song`), so a session replays bit for bit with the labels, slow motion and the checklist on or off. This node only draws and
## maps keys; the rules are C.
##
## Reached from F10 > World > loop lab, or `-- --arena=fight|song`. Esc returns.
## `-- --arena=matrix` is the fight matrix (docs/briefs/loop-lab-2-matrix.md): the same scene, one scenario at a time from data/fight-matrix/scenarios.json
## (fights on the fight arena's set-up, befriending on the song arena's). Tab next, Shift+Tab previous, Enter the result card, W watch, Y A/B, [ ] seed,
## M song mode (a social scenario), N a note (the in-game note card, with the scenario in its meta), . frame step. See matrix_* below.
## `-- --arena=gallery` is the attack gallery (CR-0, docs/briefs/cr0-gallery.md): one card per attack of the plan's table (ag_<attack>), Tab and Shift+Tab walk them, V switches
## run (a) on a standing dummy and run (b) against the creature the weakness table names, W watch, P play. A card marks BUILT, STAND-IN or NOT BUILT.
## `-- --arena=grid` is the combat grid's cells (25 attacks x 38 creatures, Tab walks them, F jumps to the next flagged one); `-- --arena=grid:ATTACK:CREATURE` opens that cell.
## `-- --arena=rules` is the rule-card deck (docs/briefs/rule-cards.md, rule_cards.gd): one card per decision rule, staged through the lists above; `rules:A211` or `rules:combat` filters.
## G switches between the matrix, the gallery and the grid and the rule cards.
## Both arenas: R restart, T speed, P pause, N step, L labels, K checklist, F eat, Esc back.
## Song arena: Tab song mode (you stand planted), 1-3 the lanes, Shift or Ctrl leaves song mode and runs (that scares the Rondo), U recruit, S (in song mode) 3 or 2 siblings.

const SongVoice := preload("res://audio/song_voice.gd")
const Checks := preload("res://devtools/arena/arena_checks.gd")
const Hud := preload("res://devtools/arena/arena_hud.gd")
const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const MatrixWatch := preload("res://devtools/arena/matrix_watch.gd")
const RuleCards := preload("res://devtools/arena/rule_cards.gd")
const BeatCards := preload("res://devtools/arena/beat_cards.gd")
const BeatGreybox := preload("res://devtools/arena/beat_greybox.gd")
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

var mode := "fight"                  # "fight" | "song" (in the matrix: the kind of the current scenario)
var matrix_on := false               # `--arena=matrix`: the fight matrix
var matrix: Dictionary = {}          # MatrixData.load_all()
var m_list: Array = []               # the scenarios Tab cycles through
var m_i := 0
var m_kind := "matrix"               # "matrix" | "gallery" | "grid": which list m_list is (G switches)
var m_variant := 0                   # gallery: 0 run (a) on the dummy, 1 run (b) against a real foe (V)
var rules_on := false                # `--arena=rules`: the rule-card deck (rule_cards.gd) walks the cards, each staged through one of the three lists
var rules := RuleCards.new()
var r_deck: Array = []
var r_i := 0
var beat_on := false                 # `--arena=beats:bite`: a beat card (beat_cards.gd): the wind-up of the bite, grey-box and looks, a practice loop
var beats = null                     # BeatCards, made when the deck opens
var beat_box = null                  # the grey-box view (beat_greybox.gd)
var beat_page := 0                   # I: which info page the card shows
var beat_panel: PanelContainer
var beat_labels := {}
var _beat_text_at := 0
var m_lists := {}                    # kind -> its scenarios, built once
var m_pos := {}                      # kind -> the index Tab left it at
var grid_data := {}                  # MatrixData.load_grid()
var m_seed := 1
var m_watch := false                 # W: the decent bot plays the player's side
var m_watcher := MatrixWatch.new()
var m_resolved := ""                 # what the scenario came to ("" while it runs)
var m_result := {}                   # social: {act, result} as the events said
var m_prev_active := false
var m_card_open := false
var m_card_kind := "rate"            # "rate" | "ab"
var m_card := {"q": 0, "looks": 0, "feels": 0, "felt": 0, "off": "", "note": "", "answered": 0}
var m_typing := false
var m_card_msg := ""
var m_card_msg_until := 0
var m_ab := ""                       # "" off, "first" the run under the active tuning, "second" under the other one, "pick" asking
var m_ab_first := ""
var m_ab_text := {}
var m_rows_written := 0              # rows this session wrote (the tests count them)
var m_card_panel: PanelContainer
var m_card_label: Label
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
	var parts := m.split(":")
	mode = "song" if m == "song" else "fight"
	matrix_on = ["matrix", "gallery", "grid", "rules", "beats"].has(parts[0])
	if matrix_on:
		matrix_open(parts[0], parts.slice(1))
		return
	build("lab_song" if mode == "song" else "lab_fight")

func build(preset_id: String, genome := {}) -> String:
	for p in Session.PRESETS:
		if p.id == preset_id:
			mode = "song" if str(p.get("lab", "")) == "song" else "fight"
	if matrix_on and not m_list.is_empty():
		mode = "song" if str(m_list[m_i].kind) == "social" else "fight"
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
		for nm in ["NestStone", "NestLabel"]:
			var old := get_node_or_null(nm)
			if old != null:
				remove_child(old)
				old.free()
		if mode == "song":
			_add_nest_stone()
	if _stage_hooked != session.stage:
		_stage_hooked = session.stage
		session.stage.ticked.connect(_on_tick)
	if beat_on:
		_beat_attach()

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
	if mode == "song" or matrix_on:
		pack_slots = PackSlots.new()
		_layer.add_child(pack_slots)
		pack_slots.recruit.connect(func(id: int): _recruit(id))
		pack_slots.visible = false
	if matrix_on:
		_build_matrix_card()
		_build_beat_panel()
		if beat_on:
			_beat_chrome(true)
	checks_panel = _make_checks_panel()
	checks_panel.visible = false
	_layer.add_child(checks_panel)

func arena_help() -> String:
	if beat_on:
		return "BEAT CARD   the keys are on the card (bottom)"
	if matrix_on:
		return "\n".join(PackedStringArray([
			"MATRIX   Tab next scenario   Shift+Tab previous   Enter result card   W play/watch   Y A/B   [ ] seed   R restart   G gallery/grid",
			"gallery: V other run   P play   grid: F next flagged cell   P play",
			"rules deck (G cycles to it, or --arena=rules[:A211|combat]): Tab next card   Y the rule holds   X it does not   N note   Esc back",
			"beat card (G cycles to it, or --arena=beats:bite): the wind-up of the bite; B grey-box   V looks   Y reads   X does not",
			"fight: WASD move  1-4 attack  Q/E dodge  X stop   social: walk up (Shift runs: scares)  M song mode  1-3 lanes  U recruit",
			"N note on this moment   P pause   . frame step   T speed   L labels   K checklist   Esc back"]))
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
	if matrix_on and (m_card_open or m_typing):
		return {"verb": V_WAIT_}                  # the card has the keyboard
	if matrix_on and m_watch:
		var w: Dictionary = m_watcher.think(session)
		w["walk"] = 1
		return w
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
	if not held and not beat_on:
		m["walk"] = 1                                 # the arena walks unless Shift or Ctrl is down: a walker is ignored, a runner scares (a beat card wants the foe to hunt you)
	return m

# --- keys ---------------------------------------------------------------------------------------------------------------

func handle_key(k: int) -> bool:
	if session == null or session.stage == null:
		return false
	if matrix_on:
		var used := _matrix_key(k)
		if used:
			return true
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
			if mode == "song" and not matrix_on:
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
			if mode == "song" and song_want and not matrix_on:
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
	if matrix_on:
		matrix_load(m_i)
		return
	session.start(session.genome, session.foe_specs, 7, session.extra)
	_attach()
	say("restart")

func _spawn_kind(kind: String) -> void:
	if mode == "song" or matrix_on:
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
	if matrix_on and _u_tick >= 0 and int(st.tick) > _u_tick and int(st.get("error", 0)) == -15:
		_u_tick = -1
		m_result["result"] = "refused: not_bonded"
		_matrix_resolve("it is not bonded: U refused")
	if int(st.get("error", 0)) == ERR_PACK_FULL and _u_tick >= 0 and int(st.tick) > _u_tick:
		_u_tick = -1
		if matrix_on:
			m_result["result"] = "refused: slots_full"
			_matrix_resolve("slots full: send one home first")
		hint = "slots full: send one home first"
		hint_until = Time.get_ticks_msec() + 4000
		checks.mark_seen("recruit_refused")
		if hud != null:
			hud.pulse_slots()
	_detect_fight_beats(st)
	if matrix_on and not beat_on:
		_matrix_tick(st)
	if rules_on:
		rules.observe(st)
	if beat_on and beats != null:
		beats.observe(st)
		if beats.practice_step(session, st) == "restart":
			call_deferred("beats_load")
		_beat_dead(st)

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
	elif pack_slots != null:
		pack_slots.visible = false
	_update_labels()
	if beat_on:
		_beat_frame()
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
	if beat_on and beats != null:                         # the card has its own panel: the ring's counters stay off the picture
		hud_text_node.text = "LOOP LAB BEAT CARD   tick %d   x%s%s%s" % [int(session.stage.cur.get("tick", 0)), str(Session.SPEEDS[session.speed_index]), "   PAUSED" if session.stage.paused else "", ("\n>> " + message) if Time.get_ticks_msec() < message_until else ""]
		return
	if matrix_on:
		hud_text_node.text += "\n" + matrix_header()
		if m_card_panel != null:
			m_card_panel.visible = m_card_open
			if m_card_open:
				m_card_label.text = card_text()
	var extra := "\nLOOP LAB %s ARENA   labels %s   checklist %s" % [mode.to_upper(), "on" if labels_on else "off", "open" if checks_open else "K"]
	if mode == "song":
		var s: Dictionary = session.stage.cur.get("song", {})
		extra += "   song mode %s   help %d" % ["ON" if song_want else "off", int(s.get("help", 0))]
	if Time.get_ticks_msec() < hint_until:
		extra += "\n>> " + hint
	hud_text_node.text += extra


# --- the fight matrix (docs/briefs/loop-lab-2-matrix.md) -----------------------------------------------------------------------------------
# The scenarios come from data/fight-matrix/scenarios.json; the C pre-pass (apps/fight_matrix.c) has already dropped the broken ones. Every rule is C: this
# part loads a scenario into the same session the two arenas use, reads what happened, and keeps the owner's labels.

## Opens the matrix (kind "matrix"), the attack gallery ("gallery") or the grid's cells ("grid", `args` = [attack, creature] to start on one cell).
func matrix_open(kind := "matrix", args := []) -> void:
	matrix_on = true
	matrix = MatrixData.load_all()
	if not bool(matrix.ok):
		message = str(matrix.error)
		push_warning(message)
		matrix_on = false
		build("lab_fight")
		return
	grid_data = MatrixData.load_grid()
	m_lists = {"matrix": MatrixData.cycle(matrix)}
	if bool(grid_data.ok):
		m_lists["gallery"] = MatrixData.gallery_cycle(grid_data)
		m_lists["grid"] = MatrixData.grid_cycle(grid_data)
	else:
		push_warning(str(grid_data.error))
	rules.load_marks()
	r_deck = RuleCards.load_deck()
	var want_rules := kind == "rules"
	var want_beats := kind == "beats"
	if want_rules or want_beats or not m_lists.has(kind):
		kind = "matrix"
	m_kind = kind
	m_list = m_lists[kind]
	m_i = 0
	if want_rules:
		rules_begin(str(args[0]) if args.size() > 0 else "")
	if want_beats:
		beats_begin()
	if kind == "grid" and args.size() >= 2:
		var at := MatrixData.grid_index(m_list, str(args[0]), str(args[1]))
		if at >= 0:
			m_i = at
		else:
			push_warning("no grid cell %s:%s" % [str(args[0]), str(args[1])])
	var sc: Dictionary = m_list[m_i]
	mode = "song" if str(sc.kind) == "social" else "fight"
	Session.matrix_start = MatrixData.start_of(sc, matrix.standins, CporeWorld.species(), m_seed, m_variant)
	if beat_on:
		Session.matrix_start = beat_start()
		mode = "fight"
	build("lab_matrix")
	if not MatrixData.labels_in_repo():
		say("labels go to user:// (not a source checkout): %s" % MatrixData.labels_path())

## G: the next list (matrix, gallery, grid). Each list keeps the place Tab left it at.
func matrix_switch_list(kind := "") -> void:
	var order: Array = []
	for k in ["matrix", "gallery", "grid"]:
		if m_lists.has(k):
			order.append(k)
	if not r_deck.is_empty():
		order.append("rules")
	if not BeatCards.load_beats().is_empty():
		order.append("beats")
	var was_rules := rules_on
	var was_beats := beat_on
	if kind == "":
		kind = str(order[(order.find("beats" if beat_on else ("rules" if rules_on else m_kind)) + 1) % order.size()])
	if kind == "beats":
		if not beat_on:
			if not was_rules:
				m_pos[m_kind] = m_i
			rules_on = false
			beats_enter()
		return
	if kind == "rules":
		if not rules_on:
			if not was_beats:
				m_pos[m_kind] = m_i
			beats_leave()
			rules_on = true
			rules_go(r_i)
			say("rules: %d cards" % r_deck.size())
		return
	if not m_lists.has(kind) or (kind == m_kind and not was_rules and not was_beats):
		return
	beats_leave()
	rules_on = false
	if not was_rules and not was_beats:
		m_pos[m_kind] = m_i
	m_kind = kind
	m_list = m_lists[kind]
	m_variant = 0
	m_ab = ""
	matrix_load(int(m_pos.get(kind, 0)))
	say("%s: %d" % [kind, m_list.size()])

func matrix_scenario() -> Dictionary:
	return m_list[m_i] if not m_list.is_empty() else {}

## Loads scenario `i` (wrapping) at the current seed: a fresh world, the same bodies, the card closed.
func matrix_load(i: int) -> void:
	if beat_on:
		beats_load()
		return
	m_i = posmod(i, m_list.size())
	var sc: Dictionary = m_list[m_i]
	mode = "song" if str(sc.kind) == "social" else "fight"
	checks.mode = mode
	var st: Dictionary = MatrixData.start_of(sc, matrix.standins, CporeWorld.species(), m_seed, m_variant)
	Session.matrix_start = st
	session.preset_id = "lab_matrix"
	var err: String = session.start(session.genome, st.foes, int(st.seed), st.extra)
	if err != "":
		say(err)
		return
	_attach()
	if rules_on and not r_deck.is_empty():
		rules.reset_probe(r_deck[r_i])
	m_resolved = ""
	m_result = {}
	m_prev_active = false
	m_card_open = false
	m_typing = false
	song_want = false
	if pack_slots != null:
		pack_slots.visible = false

## Tab (dir 1) and Shift+Tab (dir -1).
func matrix_step(dir: int) -> void:
	if m_list.is_empty():
		return
	m_ab = ""
	matrix_load(m_i + dir)
	say("%s  %s" % [str(m_list[m_i].id), str(m_list[m_i].title)])

func matrix_tuning() -> String:
	var t = Dev.tuning if Dev != null else null
	if t == null:
		return "none"
	var nm: String = str(t.slot_names.get(t.active, ""))
	return "%s%s" % [t.active, (":" + nm) if nm != "" else ""]

## The note card's meta (note_meta.gd merges it): what a note on this moment needs to be turned into a task.
func matrix_meta() -> Dictionary:
	if beat_on and beats != null:
		var bm: Dictionary = beats.meta()
		bm["view"] = "beats"
		bm["tick"] = int(session.stage.cur.get("tick", 0))
		bm["seed"] = BEAT_SEED
		bm["tuning"] = matrix_tuning()
		return bm
	if not matrix_on or m_list.is_empty():
		return {}
	var sc: Dictionary = m_list[m_i]
	var rule_id: String = str(r_deck[r_i].rule) if rules_on and not r_deck.is_empty() else ""
	return {"rule": rule_id, "scenario": str(sc.id), "kind": str(sc.kind), "tier": str(sc.get("tier", "")), "expect": sc.get("expect", {}), "seed": m_seed, "tick": int(session.stage.cur.get("tick", 0)),
		"tuning": matrix_tuning(), "mode": "watch" if m_watch else "play", "standin": MatrixData.is_standin(sc), "resolved": m_resolved, "view": m_kind, "variant": m_variant if m_kind == "gallery" else -1}

func note_stage():
	return session.stage if session != null else null

func scenario_ctx() -> Dictionary:
	return {"genome": session.genome if session != null else {}, "camera": {}, "tuning": {}}

## The header on screen: the id, the STAND-IN mark, the axes, how it is played. The intended tier stays hidden until the owner has rated it.
func matrix_header() -> String:
	if beat_on:
		return ""                                     # the beat card has its own panel (beat_panel)
	var base := _stage_header()
	if rules_on and not r_deck.is_empty():
		var loc := RuleCards.locate(r_deck[r_i], m_lists)
		var head: String = rules.header(r_deck[r_i], r_i, r_deck.size(), loc)
		return head + ("\n\n" + base if str(loc.kind) != "" else "")    # a card with no stage here does not show the last card's scene header
	return base

func _stage_header() -> String:
	if m_list.is_empty():
		return ""
	var sc: Dictionary = m_list[m_i]
	if m_kind == "gallery":
		return _gallery_header(sc)
	if m_kind == "grid":
		return _grid_header(sc)
	var out := PackedStringArray()
	var mark := MatrixData.standin_text(sc)
	out.append("MATRIX %d/%d   %s%s" % [m_i + 1, m_list.size(), str(sc.id), ("   [%s]" % mark) if mark != "" else ""])
	out.append(str(sc.title))
	var axes: Dictionary = sc.axes
	var parts := PackedStringArray()
	for k in axes:
		parts.append(str(axes[k]).replace("_", " "))
	out.append("%s: %s" % [str(sc.kind), ", ".join(parts)])
	if str(sc.kind) == "fight":
		var labels := PackedStringArray()
		for f in sc.foes:
			labels.append("%s%s" % [str(f.label), " (stand-in)" if bool(f.get("standin", false)) else ""])
		out.append("foe: %s   allies: %d%s" % [", ".join(labels), int(sc.allies.siblings), " (a friend stands in as a sibling)" if bool(sc.allies.get("friend_standin", false)) else ""])
	out.append("R restart   Tab next   Enter questions   G gallery and grid\n%s   seed %d   tuning %s%s" % ["WATCH (decent bot)" if m_watch else "PLAY", m_seed, matrix_tuning(), "   A/B: %s" % m_ab if m_ab != "" else ""])
	if str(sc.kind) == "social":
		var ex: Dictionary = sc.expect
		out.append("pass if: %s%s   (now: %s)" % [str(ex.result), (": " + str(ex.reason)) if str(ex.reason) != "" else "", social_state()])
		out.append("do: %s up to it%s, then %s, then U on %s" % [str(axes.approach), " and bite" if str(axes.approach) == "bite" else "", "echo the song (M, then 1-3)" if str(axes.method) == "echo" else "gift (no key yet)", str(axes.recruit).replace("_", " ")])
	if m_resolved != "":
		out.append(">> %s   (Enter: rate)" % m_resolved)
	return "\n".join(out)

func _gallery_header(sc: Dictionary) -> String:
	var out := PackedStringArray()
	var v: Dictionary = sc.variants[clampi(m_variant, 0, sc.variants.size() - 1)]
	out.append("GALLERY %d/%d   %s   [%s]" % [m_i + 1, m_list.size(), str(sc.id), str(sc.status)])
	out.append(str(sc.atk.label))
	out.append_array(MatrixData.gallery_lines(sc))
	out.append("run %s%s" % [str(v.label), "   (a stand-in creature)" if bool(v.get("standin", false)) else ""])
	out.append("Tab next   V other run   W watch   P play   Enter questions   R restart   G grid\n%s   seed %d%s" % ["WATCH (decent bot)" if m_watch else "PLAY", m_seed, "   (spit glob: hold the attack key)" if str(sc.attack) == "spit" else ""])
	if m_resolved != "":
		out.append(">> %s   (Enter: rate)" % m_resolved)
	return "\n".join(out)

func _grid_header(sc: Dictionary) -> String:
	var out := PackedStringArray()
	var flagged := MatrixData.grid_flagged(m_list)
	out.append("GRID %d/%d   %s%s" % [m_i + 1, m_list.size(), str(sc.id), "   [%s]" % MatrixData.standin_text(sc) if MatrixData.is_standin(sc) else "   [real attack, real creature]"])
	out.append("%s   (%d cells flagged)" % [str(sc.title), flagged.size()])
	out.append_array(MatrixData.grid_cell_lines(sc))
	out.append("Tab next   F next flagged   W watch   P play   Enter questions   R restart   G matrix\n%s   seed %d%s" % ["WATCH (decent bot)" if m_watch else "PLAY", m_seed, "   (hold the attack key: the glob)" if bool(sc.atk.get("hold", false)) else ""])
	if m_resolved != "":
		out.append(">> %s   (Enter: rate)" % m_resolved)
	return "\n".join(out)

# --- the rule cards (docs/briefs/rule-cards.md) ---------------------------------------------------------------------------------------------

## `--arena=rules[:filter]`: loads the deck and its marks, and puts the lists on the first card's stage (before the scene is built).
func rules_begin(filter := "") -> void:
	rules.load_marks()
	r_deck = RuleCards.load_deck(filter)
	r_i = 0
	if r_deck.is_empty():
		push_warning("no rule cards for '%s'" % filter)
		return
	rules_on = true
	rules.reset_probe(r_deck[0])
	_rules_place(r_deck[0])

## Points m_kind / m_list / m_i at the card's stage when the arena can show it. True when it did.
func _rules_place(card: Dictionary) -> bool:
	var loc := RuleCards.locate(card, m_lists)
	if str(loc.kind) == "":
		return false
	m_kind = str(loc.kind)
	m_list = m_lists[m_kind]
	m_i = int(loc.index)
	m_variant = 0
	return true

## Shows card `i` (wrapping): loads its stage with the matrix loader, or leaves the scene as it is when the card has none in the arena.
func rules_go(i: int) -> void:
	if r_deck.is_empty():
		return
	r_i = posmod(i, r_deck.size())
	var card: Dictionary = r_deck[r_i]
	m_ab = ""
	if _rules_place(card):
		matrix_load(m_i)
	else:
		rules.reset_probe(card)
	say("%s  %s" % [str(card.rule), str(card.state).replace("_", " ")])

func _rules_key(k: int) -> bool:
	match k:
		KEY_TAB:
			rules_go(r_i + (-1 if key_shift else 1))
		KEY_Y:
			_rules_mark("holds")
		KEY_X:
			_rules_mark("no")
		KEY_ENTER, KEY_KP_ENTER:
			pass                                       # the rating card is the matrix's; a rule card is marked with Y / X
		_:
			return false
	return true

func _rules_mark(value: String) -> void:
	var why := rules.mark(r_deck[r_i], value)
	say(why if why != "" else "%s: %s" % [str(r_deck[r_i].rule), "holds" if value == "holds" else "does not hold"])

# --- the beat cards (docs/briefs/bite-beat-1.md, beat_cards.gd) --------------------------------------------------------------------------------
# `--arena=beats:bite`, or G from the rules deck: the fight arena with one beat open. The foe is a Garfio (the aggressive species of the ring: C starts the fight itself). The card
# measures the wind-up from the C state, draws grey-box or the full look, and keeps the owner's mark. Nothing here reaches C except the dodge order (Q / E); the practice loop
# builds the same world again.

const BEAT_SEED := 7
const BEAT_FOE_GAP := 5.36           # m from the foe's start to the player's surface: 6 m centre to centre at the 64 cm starter the card was set up with (A251: from the body, not a fixed z)
const BeatProfile := preload("res://game/stage/profile.gd")
const BEAT_GRACE := 601               # a Garfio patrols for CP_STAGE_GRACE_TICKS (core/include/cpore/world.h:22, stage_social.c:212) before it hunts: the card steps the world past it, silently, before it shows
const BEAT_VIEW_LIFT := -1.5          # camera v_offset: the fighters sit above the card at the bottom
const BEAT_PANEL_MS := 100

## The foe starts BEAT_FOE_GAP from the player's surface, so its run-in ends at the same surface gap whatever the body: the Garfio picks bite or tail on the
## first tick inside its strike band, and only picks the bite if that tick lands within bite reach of the surface (docs/briefs/rules-espinodo-starter-result.md, round 2).
func beat_start() -> Dictionary:
	var body: Dictionary = session.genome if session != null else Game.player_genome()   # no session yet on the first open: the build takes the same genome
	var cm: int = BeatProfile.body_radius_cm(body.get("nodes"))
	return {"foes": [{"kind": "charger", "x": 0.0, "z": BEAT_FOE_GAP + 0.01 * float(cm if cm > 0 else 60)}], "extra": {"family": 0}, "seed": BEAT_SEED}

## `--arena=beats[:bite]`: the card's data and marks, before the scene is built.
func beats_begin() -> void:
	beats = BeatCards.new()
	if beats.beat.is_empty():
		push_warning("no open beat in data/rule-cards/cards.json")
		return
	beat_on = true
	rules_on = false
	mode = "fight"

func beats_enter() -> void:
	beats_begin()
	if not beat_on:
		return
	beats_load()
	_beat_chrome(true)
	say("beat card: %s" % str(beats.beat.title))

func beats_leave() -> void:
	if not beat_on:
		return
	beat_on = false
	CporeWorld.set_foe_bite_windup(BeatCards.FOE_WINDUPS[BeatCards.FOE_WINDUP_DEFAULT])
	_beat_chrome(false)
	if beat_box != null and is_instance_valid(beat_box):
		beat_box.queue_free()
	beat_box = null
	for id in hosts:
		if is_instance_valid(hosts[id]):
			hosts[id].visible = true
			var lay = hosts[id].layer()
			if lay != null:
				lay.windup_mask = {}

func _beat_chrome(on: bool) -> void:
	if help_node != null:
		help_node.text = arena_help()
		help_node.visible = not on
	if beat_panel != null:
		beat_panel.visible = on
	if camera != null and not on:
		camera.v_offset = 0.0

## A new world for the card: same foe, same seed, the owner's counters stay.
func beats_load() -> void:
	_jaw_scales.clear()
	CporeWorld.set_foe_bite_windup(beats.foe_ticks())   # A222 dev knob: process-wide, outside the snapshot; beats_leave puts the rule back
	Session.matrix_start = beat_start()
	session.preset_id = "lab_matrix"
	var st: Dictionary = Session.matrix_start
	var err: String = session.start(session.genome, st.foes, int(st.seed), st.extra)
	if err != "":
		say(err)
		return
	mode = "fight"
	_attach()
	m_resolved = ""
	m_card_open = false
	m_typing = false
	_beat_chrome(true)

func _beat_attach() -> void:
	if beats == null:
		return
	if int(session.stage.cur.get("tick", 0)) < 5:
		session.stage.step_ticks(BEAT_GRACE)           # past the Garfio's patrol; the world has not been shown yet
	beats.reset_run(false)
	_beat_over_tick = -1
	beats.set_speed_for(Session.SPEEDS[session.speed_index])
	if beat_box != null and is_instance_valid(beat_box):
		beat_box.queue_free()
	beat_box = null
	if with_visuals:
		beat_box = BeatGreybox.new()
		beat_box.name = "BeatGreybox"
		add_child(beat_box)
		var ids: Array = [0]
		for f in session.foes:
			ids.append(int(f.id))
		beat_box.setup(session.stage, ids)
		beat_box.visible = beats.greybox

var _beat_over_tick := -1

## A fight that ended (someone died, or ran out of the lock range) starts again after 1.5 s: the card never leaves the owner with an empty arena.
func _beat_dead(st: Dictionary) -> void:
	var tick := int(st.get("tick", 0))
	if int(st.get("active", -1)) >= 0:
		_beat_over_tick = -2                         # a fight is on
		return
	if _beat_over_tick == -2:
		_beat_over_tick = tick
	elif _beat_over_tick >= 0 and tick >= _beat_over_tick + 15:
		_beat_over_tick = -1
		call_deferred("beats_load")

var _jaw_scales := {}                  # "<host id>:<gape look>" -> the layer's jaw_scale that opens the lips that share of the head length (measured once per body)

## The jaw scale of a host under the current look: 1 (the action data as authored), or the one that gives the look's share of the head length.
func _beat_jaw_scale(id: int, h) -> float:
	var g: float = beats.variant_gape()
	if g < 0.0 or h == null or h.layer() == null:
		return 1.0
	var key := "%d:%s" % [id, beats.variant_id()]
	if not _jaw_scales.has(key):
		var x: float = BeatCards.open_for_share(h, g)
		_jaw_scales[key] = clampf(x / BeatCards.JAW_PEAK, 0.1, 2.5 / BeatCards.JAW_PEAK) if x > 0.0 else 1.0
	return float(_jaw_scales[key])

func _beat_frame() -> void:
	if beats == null or session == null or session.stage == null or session.stage.cur.is_empty():
		return
	var stg = session.stage
	var cur: Dictionary = stg.cur
	var alpha: float = stg.alpha()
	var mask: Dictionary = beats.mask()
	for id in hosts:
		var h = hosts[id]
		if not is_instance_valid(h):
			continue
		h.visible = not beats.greybox
		var lay = h.layer()
		if lay != null and lay.windup_mask != mask:
			lay.windup_mask = mask
		if lay != null:
			lay.jaw_scale = _beat_jaw_scale(int(id), h)
	if beat_box != null and is_instance_valid(beat_box):
		beat_box.visible = beats.greybox
		beat_box.update(stg)
	var tint := 0.0
	var ratio := 0.0
	var w: Dictionary = beats.foe_windup()
	if not w.is_empty():
		tint = BeatCards.grey_tell(beats.elapsed_ms(cur, alpha))
		var fh = hosts.get(int(session.foes[0].id)) if not session.foes.is_empty() else null
		var fl = fh.layer() if fh != null and is_instance_valid(fh) else null
		ratio = float(fl.windup_ratio) if fl != null else 0.0
	beats.observe_frame(cur, alpha, tint, ratio)
	if not w.is_empty() and not session.foes.is_empty():
		var fh2 = hosts.get(int(session.foes[0].id))
		var jp: Dictionary = BeatCards.jaw_part(fh2.body) if fh2 != null and is_instance_valid(fh2) else {}
		if not jp.is_empty():
			beats.observe_jaw(cur, alpha, BeatCards.lip_gap(jp.hooks.jaw), BeatCards.head_len(fh2.layer()))
	if camera != null:
		camera.v_offset = BEAT_VIEW_LIFT
	_beat_panel_update()

func _beat_panel_update() -> void:
	if beat_panel == null or Time.get_ticks_msec() < _beat_text_at:
		return
	_beat_text_at = Time.get_ticks_msec() + BEAT_PANEL_MS
	var sec: Dictionary = beats.sections(beat_page)
	beat_labels.title.text = str(sec.title)
	beat_labels.info.text = str(sec.info)
	beat_labels.live.text = str(sec.live)
	beat_labels.look.text = str(sec.look)

func _build_beat_panel() -> void:
	beat_panel = PanelContainer.new()
	beat_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	beat_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	beat_panel.offset_left = 8.0
	beat_panel.offset_right = -8.0
	beat_panel.offset_bottom = -8.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.04, 0.05, 0.05, 0.88)
	back.set_corner_radius_all(6)
	back.set_content_margin_all(10)
	beat_panel.add_theme_stylebox_override("panel", back)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["monospace"])
	var col := VBoxContainer.new()
	beat_panel.add_child(col)
	var title := Label.new()
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	beat_labels = {"title": title}
	for nm in ["info", "live", "look"]:
		var l := Label.new()
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 12)
		l.custom_minimum_size.x = 420.0 if nm == "info" else 380.0
		row.add_child(l)
		beat_labels[nm] = l
	beat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beat_panel.visible = beat_on
	_layer.add_child(beat_panel)

## The card's keys. True when the key was used. Y reads, X does not, B grey-box, V next look, H speed, Z practice loop, I info page, Q / E dodge; Tab, Enter and W (the matrix's keys) do nothing here.
func _beat_key(k: int) -> bool:
	if beats == null:
		return false
	match k:
		KEY_B:
			beats.greybox = not beats.greybox
			say("grey-box %s" % ("on: capsules, a tint and a lean" if beats.greybox else "off: the full look"))
		KEY_V:
			beats.next_variant(-1 if key_shift else 1)
			say("look: %s" % str(beats.variant().label))
		KEY_H:
			var f: float = beats.next_speed()
			session.set_speed_index(Session.SPEEDS.find(f))
			say("speed %sx" % str(f))
		KEY_T:
			session.cycle_speed()
			beats.set_speed_for(Session.SPEEDS[session.speed_index])
			say("speed %sx" % str(Session.SPEEDS[session.speed_index]))
			return true
		KEY_L:
			beats.next_foe_windup(-1 if key_shift else 1)
			beats_load()                               # the foe's wind-up is read when its bite starts: a new world shows the new length from the first bite
			say("foe wind-up %d ms (%d ticks); the player's own bite stays 300 ms" % [beats.foe_ms(), beats.foe_ticks()])
		KEY_Z:
			beats.practice = not beats.practice
			say("practice loop %s" % ("on: a new approach after every bite" if beats.practice else "off: the foe fights on"))
		KEY_I:
			beat_page = (beat_page + 1) % 2
			_beat_text_at = 0
		KEY_Y:
			var why: String = beats.mark("holds")
			say(why if why != "" else "BITE-1 %s: it reads (%s)" % [str(beats.beat.id), beats.variant_id()])
		KEY_X:
			var why2: String = beats.mark("no")
			say(why2 if why2 != "" else "BITE-1 %s: it does not read (%s)" % [str(beats.beat.id), beats.variant_id()])
		KEY_Q, KEY_E:
			var back := Input.is_action_pressed("move_back") if InputMap.has_action("move_back") else Input.is_key_pressed(KEY_S)
			session.stage.queue_order(BeatCards.dodge_order(-1 if k == KEY_Q else 1, back))
			return true
		KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_W:
			return true                                # the matrix's keys do nothing here (W still walks: movement is polled, not read from this event)
		_:
			return false
	_beat_text_at = 0
	return true

func social_state() -> String:
	return "act %s, end %s" % [str(m_result.get("act", "-")), str(m_result.get("result", "-"))]

# --- what happened ---------------------------------------------------------------------------------------------------------------------

func _matrix_tick(st: Dictionary) -> void:
	if m_list.is_empty() or m_resolved != "":
		m_prev_active = int(st.active) >= 0
		return
	var sc: Dictionary = m_list[m_i]
	var active := int(st.active) >= 0
	if str(sc.kind) == "fight":
		if m_prev_active and not active:
			var down := true
			for f in session.foes:
				if not bool(st.entities[int(f.id)].dead):
					down = false
			var lost := float(st.entities[0].hp) <= 0.0 or int(st.get("outcome", 0)) == 2
			_matrix_resolve("you died" if lost else ("the foe is down" if down else "the fight ended: someone ran off"))
	else:
		for ev in st.get("social_events", []):
			match int(ev.type):
				EV_BOND_MADE:
					m_result["act"] = "bonded"
				EV_FRIEND_JOINED:
					m_result["result"] = "joined"
					_matrix_resolve("it joins your pack")
				EV_SONG:
					if int(ev.move) == 3:
						m_result["act"] = "refused: scared"
					elif int(ev.move) == 2:
						m_result["act"] = "refused: walked off"
		if active and not m_prev_active and not m_result.has("act"):
			m_result["act"] = "refused: fight"
			_matrix_resolve("a fight started")
	m_prev_active = active

func _matrix_resolve(text: String) -> void:
	if m_resolved != "":
		return
	m_resolved = text
	if rules_on:
		return                                         # the rule card has the marks; no rating card
	if m_ab == "first":
		m_ab_text[m_ab_first] = text
		var t = Dev.tuning
		t.swap()
		m_ab = "second"
		matrix_load(m_i)
		say("tuning %s" % matrix_tuning())
	elif m_ab == "second":
		m_ab_text[str(Dev.tuning.active)] = text
		m_ab = "pick"
		m_card_open = true
		m_card_kind = "ab"
	else:
		m_card_open = true
		m_card_kind = "rate"
		m_card = _new_card()

# --- keys ----------------------------------------------------------------------------------------------------------------------------

## The matrix's own keys. True when the key was used.
func _matrix_key(k: int) -> bool:
	if m_card_open:
		return _card_key(k)
	if beat_on and _beat_key(k):
		return true
	if rules_on and _rules_key(k):
		return true
	match k:
		KEY_TAB:
			matrix_step(-1 if key_shift else 1)
		KEY_ENTER, KEY_KP_ENTER:
			m_card_open = true
			m_card_kind = "rate"
			m_card = _new_card()
		KEY_W:
			m_watch = not m_watch
			matrix_load(m_i)
			say("watch: the decent bot plays" if m_watch else "play")
		KEY_G:
			matrix_switch_list()
		KEY_V:
			if m_kind != "gallery":
				return false
			m_variant = 1 - m_variant
			matrix_load(m_i)
			say(str(m_list[m_i].variants[m_variant].label))
		KEY_P:
			if m_kind == "matrix":
				return false                               # P is pause in the matrix
			m_watch = false
			matrix_load(m_i)
			say("play")
		KEY_F:
			if m_kind != "grid":
				return false                               # F is eat elsewhere
			var flagged := MatrixData.grid_flagged(m_list)
			var nxt := -1
			for at in flagged:
				if at > m_i:
					nxt = at
					break
			if nxt < 0 and not flagged.is_empty():
				nxt = flagged[0]
			if nxt >= 0:
				matrix_load(nxt)
				say("%s  %s" % [str(m_list[m_i].id), str(m_list[m_i].title)])
		KEY_Y:
			matrix_ab_start()
		KEY_BRACKETRIGHT, KEY_BRACKETLEFT:
			m_seed = clampi(m_seed + (1 if k == KEY_BRACKETRIGHT else -1), 1, int(m_list[m_i].get("seeds", 40)))
			matrix_load(m_i)
		KEY_PERIOD:
			if session.stage.paused:
				session.frame_step()
		KEY_M:
			if mode == "song":
				toggle_song()
		KEY_N:
			return false                                   # the in-game note card owns N (devtools/notes/note_card.gd); the arena adds the scenario to its meta
		_:
			return false
	return true

func _new_card() -> Dictionary:
	return {"q": 0, "looks": 0, "feels": 0, "felt": 0, "off": "", "note": "", "answered": 0}

const OFF := ["nothing", "movement", "hits", "timing", "camera", "AI", "other"]
const YES := ["no", "so-so", "yes"]

## The questions of one scenario, one at a time (docs/godot/DEVTOOLS.md question cards): {key, text, options}. Social scenarios word the first two their own way.
func matrix_questions() -> Array:
	var social: bool = not m_list.is_empty() and str(m_list[m_i].kind) == "social"
	return [
		{"key": "looks", "text": "Did the befriending read clearly?" if social else "Did it look good?", "options": ["no", "so-so", "yes"]},
		{"key": "feels", "text": "Did the recruit feel right?" if social else "Did it feel good?", "options": ["no", "so-so", "yes"]},
		{"key": "felt", "text": "How hard did it feel?", "options": ["easy", "fair", "hard", "hopeless"]},
		{"key": "off", "text": "What was off?", "options": OFF},
		{"key": "note", "text": "Anything else? (Enter sends, Esc skips)", "options": []}]

## One answer: stored in the card, and appended to the questions system's answers.jsonl so `questions.py pull-answers` sees it.
func _card_answer(q: Dictionary, option: int, text: String) -> void:
	var sc: Dictionary = m_list[m_i]
	if str(q.key) == "looks" or str(q.key) == "feels":
		m_card[q.key] = option                    # no 1, so-so 2, yes 3: the scale of labels.json
	elif str(q.key) == "felt":
		m_card["felt"] = option
	elif str(q.key) == "off":
		m_card["off"] = OFF[option - 1]
	else:
		m_card["note"] = text
	m_card["answered"] = int(m_card.answered) + 1
	var Q = preload("res://devtools/questions/question_store.gd")
	var label: String = str(q.options[option - 1]) if option >= 1 and option <= q.options.size() else ""
	var ans: Dictionary = {"id": "mx-%s-s%d-%s" % [str(sc.id), m_seed, str(q.key)], "option": option, "label": label, "text": text, "answered": Time.get_datetime_string_from_system(false),
		"tick": int(session.stage.cur.get("tick", 0)), "options": {}, "screenshot": "",
		"note": "%s | tier %s | seed %d | tuning %s | %s | Q: %s" % [str(sc.id), str(sc.get("tier", "-")), m_seed, matrix_tuning(), "watch" if m_watch else "play", str(q.text)]}
	Q.append_answer(m_questions_dir if m_questions_dir != "" else Q.questions_dir(), ans)

var m_questions_dir := ""            # tests

## The card, one question at a time: number keys answer, the last one is typed (Enter sends, Esc skips). R restarts the scenario, Esc closes. The A/B prompt: A, B or =.
func _card_key(k: int) -> bool:
	if m_card_kind == "ab":
		match k:
			KEY_A:
				matrix_save_ab("A")
			KEY_B:
				matrix_save_ab("B")
			KEY_EQUAL, KEY_0, KEY_S:
				matrix_save_ab("=")
			KEY_R:
				m_card_open = false
				m_ab = ""
				matrix_load(m_i)
			KEY_ESCAPE:
				m_card_open = false
				m_ab = ""
		return true
	if k == KEY_R:
		if int(m_card.answered) > 0:
			matrix_save_rating()
		m_card_open = false
		m_typing = false
		matrix_load(m_i)
		return true
	var qs := matrix_questions()
	var qi := int(m_card.q)
	if k == KEY_ESCAPE:
		if qi < qs.size() - 1:
			if int(m_card.answered) > 0:
				matrix_save_rating()
			m_card_open = false
		else:
			matrix_save_rating()               # Esc on the free-text question skips it
		return true
	if qi >= qs.size() - 1:
		return true                                   # the free-text question: typing is handled in _unhandled_input
	var v := k - KEY_0
	if v >= 1 and v <= (qs[qi].options as Array).size():
		_card_answer(qs[qi], v, "")
		m_card["q"] = qi + 1
		if int(m_card.q) == qs.size() - 1:
			m_typing = true
	return true

func _unhandled_input(ev: InputEvent) -> void:
	if matrix_on and m_typing and m_card_open and ev is InputEventKey and (ev as InputEventKey).pressed:
		var e := ev as InputEventKey
		if e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER:
			m_typing = false
			var qs := matrix_questions()
			if str(m_card.note) != "":
				_card_answer(qs[qs.size() - 1], 0, str(m_card.note))
			matrix_save_rating()
		elif e.keycode == KEY_ESCAPE:
			m_typing = false
			matrix_save_rating()
		elif e.keycode == KEY_BACKSPACE:
			m_card["note"] = str(m_card.note).left(maxi(0, str(m_card.note).length() - 1))
		elif e.unicode >= 32 and str(m_card.note).length() < 140:
			m_card["note"] = str(m_card.note) + String.chr(e.unicode)
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(ev)

# --- the labels ------------------------------------------------------------------------------------------------------------------------

func _row_base(sc: Dictionary) -> Dictionary:
	return {"id": str(sc.id), "kind": str(sc.kind), "tier": str(sc.get("tier", "")), "standin": MatrixData.is_standin(sc), "seed": m_seed, "tuning": matrix_tuning(),
		"mode": "watch" if m_watch else "play", "view": m_kind, "variant": m_variant if m_kind == "gallery" else -1, "looks": 0, "feels": 0, "felt": 0, "ab": "", "note": "", "result": m_resolved,
		"date": Time.get_datetime_string_from_system(false), "build_sha": MatrixData.build_sha()}

## One row for the answers given so far (looks, feels, felt, what was off, note). Returns "" or why it was not saved.
func matrix_save_rating() -> String:
	if int(m_card.answered) == 0:
		m_card_open = false
		return "nothing answered"
	var sc: Dictionary = m_list[m_i]
	var row := _row_base(sc)
	row["looks"] = int(m_card.looks)
	row["feels"] = int(m_card.feels)
	row["felt"] = int(m_card.felt)
	row["off"] = str(m_card.off)
	row["note"] = str(m_card.note)
	var err := MatrixData.append_label(row)
	m_card_open = false
	m_typing = false
	if err != "":
		m_card_msg = err
		return err
	m_rows_written += 1
	m_card = _new_card()
	var intended := str(sc.get("tier", ""))
	if intended != "" and int(row.felt) > 0:
		say("intended %s, you felt %s   (R restart, Tab next)" % [MatrixData.TIER_NAME.get(intended, intended), MatrixData.FELT[int(row.felt) - 1]])
	else:
		say("saved   (R restart, Tab next)")
	return ""

## One row for an A/B pick: "A", "B" or "=" (no difference).
func matrix_save_ab(pick: String) -> String:
	var sc: Dictionary = m_list[m_i]
	var row := _row_base(sc)
	row["ab"] = pick
	row["tuning"] = "A:%s | B:%s" % [str(Dev.tuning.slot_names.get("A", "")), str(Dev.tuning.slot_names.get("B", ""))] if Dev.tuning != null else "none"
	row["note"] = "A: %s; B: %s" % [str(m_ab_text.get("A", "")), str(m_ab_text.get("B", ""))]
	var err := MatrixData.append_label(row)
	if err != "":
		m_card_msg = err
		return err
	_card_answer({"key": "ab", "text": "A, B or same?", "options": ["A", "B", "same"]}, ["A", "B", "="].find(pick) + 1, "")
	m_rows_written += 1
	m_card_open = false
	m_ab = ""
	say("A/B: %s" % pick)
	return ""

func matrix_ab_start() -> void:
	if Dev.tuning == null:
		say("no tuning registry: A/B needs F10 Save A / Save B")
		return
	m_ab = "first"
	m_ab_first = str(Dev.tuning.active)
	m_ab_text = {}
	matrix_load(m_i)
	say("A/B: run 1 under tuning %s, then the other one" % matrix_tuning())

# --- the card on screen -----------------------------------------------------------------------------------------------------------------

func card_text() -> String:
	var sc: Dictionary = m_list[m_i]
	var lines := PackedStringArray()
	if m_card_kind == "ab":
		lines.append("A/B   %s   seed %d" % [str(sc.id), m_seed])
		lines.append("A: %s" % str(m_ab_text.get("A", "-")))
		lines.append("B: %s" % str(m_ab_text.get("B", "-")))
		lines.append("Which was better?   A   B   = same        R restart   Esc skip")
		return "\n".join(lines)
	var mark := MatrixData.standin_text(sc)
	lines.append("%s%s   %s" % [str(sc.id), ("   " + mark) if mark != "" else "", str(sc.title)])
	if m_resolved != "":
		lines.append("result: %s" % m_resolved)
	var qs := matrix_questions()
	var qi := int(m_card.q)
	lines.append("")
	lines.append("Question %d of %d:  %s" % [qi + 1, qs.size(), str(qs[qi].text)])
	if qi < qs.size() - 1:
		var opts: Array = qs[qi].options
		for i in opts.size():
			lines.append("   %d  %s" % [i + 1, str(opts[i])])
	else:
		lines.append("   > %s_" % str(m_card.note))
	lines.append("")
	lines.append("R restart   Esc close")
	if Time.get_ticks_msec() < m_card_msg_until:
		lines.append("!! " + m_card_msg)
	return "\n".join(lines)

func _build_matrix_card() -> void:
	m_card_panel = PanelContainer.new()
	m_card_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	m_card_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	m_card_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	m_card_panel.custom_minimum_size = Vector2(560, 0)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.04, 0.05, 0.05, 0.9)
	back.set_corner_radius_all(6)
	back.set_content_margin_all(12)
	m_card_panel.add_theme_stylebox_override("panel", back)
	m_card_label = Label.new()
	m_card_panel.add_child(m_card_label)
	m_card_panel.visible = false
	_layer.add_child(m_card_panel)
