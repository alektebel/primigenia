extends Node
## The song duel in the open world (owner 2026-11-30: "befriending anywhere uses the song system, like a face-off for music"). The C core owns all of it
## (core/src/stage_song.c, the LL-1 song code): which creature is engaged, its phrase, the judging, trust, walk-off and scare. This node is the presentation
## and the keys: Tab or B near a calm singer enters song mode, the number row plays the lanes (1 2 3 the voice, 4 the dance step, 5 the show-off), Shift,
## Ctrl, Tab, B or Esc leave it. It draws the note highway (ui/song_highway.gd), plays the voice, and cues the animations of both bodies:
##   sing (head up, a throat pulse and the mouth open per note, a tail flick on the beat), listen (head tilt while the other sings), dance_step, show_off,
##   mirror (the creature copies a Perfect), bond_hop. Presentation only: nothing here writes the world except the NOTE input, which is logged and replays.

const SongVoice := preload("res://audio/song_voice.gd")
const Highway := preload("res://ui/song_highway.gd")
const Strings := preload("res://ui/strings.gd")
const Style := preload("res://ui/style.gd")

const V_WAIT := 1
const V_NOTE := 23
const EV_SONG := 39
const EV_BOND_MADE := 12
const EV_FRIEND_JOINED := 32
const ENGAGE_M := 16.0            # core CP_SONG_ENGAGE_M
const BOND_CLOSE_MS := 3500           # STARTING VALUE: the song screen closes this long after the bond (time to read it and press U); checked by recruit_song_test
const LANE_PITCH := [0, 1, 2, 0, 2]   # the voice lane a body lane borrows for its sound (a low thump for the step, a bright note for the show-off)

signal changed(on: bool)

var stage: Node
var island: Node3D
var ui                            # GameUI
var voices: Array = []            # CporeWorld.song_voices()
var highway: Control
var want := false                 # song mode as the player asked for it (C confirms with the next tick)
var target := -1                  # the creature engaged by us (an entity id), -1 none
var _sung_phrase := -1
var _sung_k := 0
var _players := {}                # entity id -> AudioStreamPlayer3D at its mouth
var _last_phrase := -1
var with_visuals := true
var on_key := Callable()          # stage_ui: Tab named this creature (id), or nobody is near (-1)
var _bond_close := false         # the pending close is the bond's: say what U does once the screen is gone
var _leave_at := -1               # msec: the duel ends a moment after a walk-off or a scare (the last Miss and the message stay readable)

func setup(stage_node: Node, island_node: Node3D, ui_node) -> void:
	stage = stage_node
	island = island_node
	ui = ui_node
	voices = CporeWorld.song_voices()
	highway = Highway.new()
	highway.name = "SongHighway"
	ui.root.add_child(highway)

# --- who has a song -----------------------------------------------------------------------------------------------

## True when this creature sings: its species has a song in the table (species with none keep the old 1-4 beat UI) and it is a living, wild one.
func has_song(id: int) -> bool:
	if stage == null or stage.cur.is_empty() or id <= 0 or id >= stage.cur.entities.size():
		return false
	var e: Dictionary = stage.cur.entities[id]
	if bool(e.get("dead", false)) or bool(e.get("family", false)) or bool(e.get("hidden", false)):
		return false
	for n in stage.cur.get("nests", []):
		if str(n.kind) != "home" and (n.members as Array).has(id):
			return false                                  # a nest's members bond through the nest's own beats (the leader's call keeps its 1-4 UI)
	var sp := int(e.get("species", -1))
	return sp >= 0 and sp < voices.size() and bool(voices[sp].sings)

func _distance(id: int) -> float:
	var p: Dictionary = stage.cur.entities[0]
	var e: Dictionary = stage.cur.entities[id]
	return Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length()

## The duel is closing by itself (a bond, a walk-off, a scare): its last message is on the screen.
func ending() -> bool:
	return _leave_at >= 0

## The creature a Tab or B would sing to: the locked or selected one if it sings, else the nearest calm singer inside the engage range.
func candidate(prefer: int) -> int:
	if prefer > 0 and has_song(prefer) and _distance(prefer) <= ENGAGE_M + 6.0 and not bool(stage.cur.entities[prefer].get("hostile", false)) \
			and not bool(stage.cur.entities[prefer].get("bonded", false)):
		return prefer
	var best := -1
	var bd := 1e9
	for id in range(1, stage.cur.entities.size()):
		if not has_song(id) or bool(stage.cur.entities[id].get("bonded", false)) or bool(stage.cur.entities[id].get("hostile", false)):
			continue
		var d := _distance(id)
		if d <= ENGAGE_M and d < bd:
			best = id
			bd = d
	return best

func species_voice(id: int) -> Dictionary:
	var sp := int(stage.cur.entities[id].get("species", -1))
	return voices[sp] if sp >= 0 and sp < voices.size() else {}

# --- entering and leaving -----------------------------------------------------------------------------------------

## Song mode on, aimed at `id` (a creature that sings). C engages it at once if it is within 16 m: it stops, faces you and is drawn in to the ring.
func begin(id: int) -> bool:
	if want or not has_song(id):
		return false
	target = id
	want = true
	_leave_at = -1
	var v := species_voice(id)
	var gem := int(v.get("gem", 0))
	var shown: Array = [0, 1, 2]
	if bool(v.get("all_gems", false)):
		shown = [gem]                                     # Garfio, the heckler: star gems only
	elif gem >= 3:
		shown = [0, 1, 2, gem]                            # Zanco adds the dance step, Espinodo the show-off
	highway.lanes_shown = shown
	highway.creature_name = _name_of(id)
	highway.combo = 0
	highway.trust = float(stage.cur.entities[id].get("trust", 0))
	highway.bonded = false
	highway.song = {}
	highway.active = true
	stage.queue_order({"verb": V_NOTE, "move": -1, "dir": 1, "target": id})      # the target: C sings to this one, not to the nearest
	_sung_phrase = -1
	changed.emit(true)
	return true

func leave() -> void:
	if not want:
		return
	want = false
	target = -1
	_bond_close = false
	stage.queue_order({"verb": V_NOTE, "move": -1, "dir": 0})
	highway.active = false
	island.duel_modes.clear()
	changed.emit(false)

func _name_of(id: int) -> String:
	var sp := int(stage.cur.entities[id].get("species", -1))
	var all := CporeWorld.species()
	return str(all[sp].get("name", "")) if sp >= 0 and sp < all.size() else ""

# --- keys ---------------------------------------------------------------------------------------------------------

## Called first by GameUI._unhandled_input for every key press. True = consumed.
func handle_key(e: InputEventKey, locked: int, selected: int) -> bool:
	var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if want:
		match code:
			KEY_TAB, KEY_ESCAPE:
				leave()                                   # a key press: no animation on the toggle (AGENTS.md)
				return true
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5:
				var lane: int = (code - KEY_1) if code <= KEY_5 else (code - KEY_KP_1)
				press_lane(lane)
				return true
		return false
	if code == KEY_TAB:
		var pick := locked if locked > 0 else selected
		var id := candidate(pick)
		if on_key.is_valid() and (pick <= 0 or has_song(pick)):
			on_key.call(pick if pick > 0 else id)     # the stage walks up to it, or says why not (stage_ui.start_social)
			return true
		if id > 0:
			return begin(id)
	return false

## The millisecond inside the current tick, in sim time (so slow motion scales it): 0..99.
func stamp_ms() -> int:
	return clampi(int(stage.acc / 0.1 * 100.0), 0, 99)

func press_lane(lane: int) -> void:
	if not highway.lanes_shown.has(lane):
		return
	stage.queue_order({"verb": V_NOTE, "move": lane, "dir": stamp_ms()})
	highway.flash_t[lane] = Time.get_ticks_msec()
	_voice(0, lane, 260)
	match lane:
		3:
			_trigger(0, "dance_step", {})
		4:
			_trigger(0, "show_off", {})
		_:
			_trigger(0, "throat_pulse", {"amp": SongVoice.pulse_amp(3, lane)})
	_glyph(0, lane, 0.4)

# --- events from the C world --------------------------------------------------------------------------------------

func on_event(ev: Dictionary) -> void:
	var t := int(ev.type)
	if t == EV_BOND_MADE and want and int(ev.target) == target:
		_trigger(int(ev.target), "bond_hop", {})
		_trigger(0, "bond_hop", {})
		_leave_at = Time.get_ticks_msec() + BOND_CLOSE_MS       # the screen ends on the bond; U still works until then and after (alpha playtest 154234)
		_bond_close = true
		return
	if t == EV_FRIEND_JOINED and want and int(ev.by) == target:
		_trigger(int(ev.by), "recruit_trot", {})
		leave()
		return
	if t != EV_SONG or not want:
		return
	var singer := int(ev.by)
	match int(ev.move):
		0:
			_sung_phrase = -1
		1:
			var v := int(ev.value)
			var j := v / 16
			var lane := v % 16
			highway.pops.append({"t": Time.get_ticks_msec(), "j": j, "lane": lane})
			highway.bursts.append({"t": Time.get_ticks_msec(), "lane": lane, "j": j})
			if j == 3:
				highway.combo = 0
			else:
				highway.combo += 1
				highway.best_combo = maxi(highway.best_combo, highway.combo)
			highway.combo_t = Time.get_ticks_msec()
			if j == 1:                                    # a Perfect: the creature copies it
				_trigger(singer, "dance_step" if lane == 3 else "show_off" if lane == 4 else "mirror", {})
		2:
			ui.show_message(Strings.t("song_msg_walkoff", [highway.creature_name]), "warn")
			highway.combo = 0
			_leave_at = Time.get_ticks_msec() + 1800
		3:
			ui.show_message(Strings.t("song_msg_scared", [highway.creature_name]), "warn")
			highway.combo = 0
			_leave_at = Time.get_ticks_msec() + 1800

# --- per frame ----------------------------------------------------------------------------------------------------

func _process(_dt: float) -> void:
	if not want or stage == null or stage.cur.is_empty():
		return
	var st: Dictionary = stage.cur
	if _leave_at >= 0 and Time.get_ticks_msec() >= _leave_at:
		_leave_at = -1
		if _bond_close:
			ui.show_message(Strings.t("song_press_u"))
		leave()                                           # it walked off or was scared: song mode ends, you can move again
		return
	if int(st.active) >= 0:                               # a fight starts: the duel is over
		leave()
		return
	var s: Dictionary = st.get("song", {})
	var singer := int(s.get("singer", 0))
	var phase := str(s.get("phase", "idle"))
	var fleeing := int(s.get("fleeing", 0)) > 0
	highway.song = s
	highway.now_ms = float(s.get("now_ms", 0)) + float(stage.alpha()) * 100.0
	if singer > 0 and singer < st.entities.size():
		var e: Dictionary = st.entities[singer]
		highway.trust = float(s.get("trust", e.get("trust", 0)))
		highway.bonded = bool(e.get("bonded", false))
		highway.creature_name = _name_of(singer)
		if highway.bonded and _in_pack(st, singer):
			leave()
			return
	elif singer == 0:
		highway.bonded = false
	_modes(singer, phase, fleeing)
	if with_visuals:
		_schedule_sung_notes(s, singer)

func _in_pack(st: Dictionary, id: int) -> bool:
	for p in st.get("pack", []):
		if int(p.id) == id:
			return true
	return false

## The stances of the two bodies: the one that is not singing listens (head turned and tilted); the creature sings while it sings and during the count-in.
func _modes(singer: int, phase: String, fleeing: bool) -> void:
	var dm: Dictionary = island.duel_modes
	var creature_sings := phase in ["sing", "countin"]
	var player_sings := phase in ["answer", "rest", "idle"]
	dm[0] = "sing" if player_sings else "listen"
	if singer > 0 and not fleeing:
		dm[singer] = "sing" if (creature_sings or phase == "rest") else "listen"
	else:
		for k in dm.keys():
			if k != 0:
				dm.erase(k)

# --- the creature's phrase: each note at its time lights its lane, pulses the throat, sounds at the mouth -------------

func _schedule_sung_notes(s: Dictionary, singer: int) -> void:
	if s.is_empty() or singer <= 0 or str(s.get("phase", "idle")) == "idle":
		return
	var phrase := int(s.get("phrase", 0))
	if phrase != _sung_phrase:
		_sung_phrase = phrase
		_sung_k = 0
	var lanes: Array = s.get("lanes", [])
	var at: Array = s.get("at_ms", [])
	if lanes.is_empty():
		return
	var beat := float(s.get("beat_ms", 600))
	var start := float(s.get("start_ms", 0))
	var end := float(at[0]) - 2.0 * beat
	while _sung_k < lanes.size() and highway.now_ms >= start + float(_sung_k) * beat and highway.now_ms < end:
		var lane := int(lanes[_sung_k])
		highway.lit_t[lane] = Time.get_ticks_msec()
		_voice(singer, lane, int(beat * 0.7))
		match lane:
			3:
				_trigger(singer, "dance_step", {})
			4:
				_trigger(singer, "show_off", {})
			_:
				_trigger(singer, "throat_pulse", {"amp": SongVoice.pulse_amp(3, lane)})
		_glyph(singer, lane, 0.9)
		_sung_k += 1
	if highway.now_ms >= end:
		_sung_k = lanes.size()

# --- presentation helpers -----------------------------------------------------------------------------------------

func _trigger(id: int, action: String, args: Dictionary) -> void:
	var h = island.hosts.get(id)
	if h == null or not is_instance_valid(h):
		return
	var layer = h.layer()
	if layer != null:
		layer.trigger(action, args)

func _voice_of(id: int) -> Dictionary:
	var rad := 60
	if id > 0 and id < stage.cur.entities.size():
		rad = int(stage.cur.entities[id].get("radius_cm", 60))
	elif stage.cur.entities.size() > 0:
		rad = int(stage.cur.entities[0].get("radius_cm", 60))
	return {"voice_n": 3, "mass": SongVoice.mass_of({"radius_cm": rad}), "seed_pct": float((id * 37) % 13 - 6) / 6.0}

func _voice(id: int, lane: int, ms: int) -> void:
	var p = _voice_player(id)
	if p == null:
		return
	SongVoice.play(p, _voice_of(id), int(LANE_PITCH[clampi(lane, 0, 4)]), ms if lane < 3 else 180)

func _voice_player(id: int):
	if _players.has(id) and is_instance_valid(_players[id]):
		return _players[id]
	var h = island.hosts.get(id)
	if h == null or not is_instance_valid(h):
		return null
	var p := AudioStreamPlayer3D.new()
	p.position = Vector3(0, h.height() * 0.7, 0.5)
	p.unit_size = 6.0
	h.add_child(p)
	_players[id] = p
	return p

func _glyph(id: int, lane: int, life: float) -> void:
	var h = island.hosts.get(id)
	if h == null or not is_instance_valid(h):
		return
	var g := Label3D.new()
	g.text = "♪" if lane < 3 else "◆" if lane == 3 else "★"
	g.font_size = 96
	g.pixel_size = 0.006
	g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	g.modulate = Highway.LANE_COLORS[clampi(lane, 0, 4)]
	g.outline_size = 12
	g.no_depth_test = true
	g.position = Vector3(0, h.height() * 0.9 + 0.3 * float(mini(lane, 2)), 0.4)
	h.add_child(g)
	var tw := g.create_tween().set_parallel(true)
	tw.tween_property(g, "position:y", g.position.y + 1.4, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(g, "modulate:a", 0.0, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_callback(g.queue_free)
