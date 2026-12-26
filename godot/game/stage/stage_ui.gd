extends Node

const FrameProfile := preload("res://devtools/frame_profile.gd")
const ActionClock := preload("res://actions/action_clock.gd")
const HOLD_MS := 450      # A74/A69: a spit key held this long throws the charged glob (the charged lob from far)
# Glue between the stage (C world bridge, island, actors) and the g-ui / g-audio modules (docs/godot/UI.md).
#
#   world tick   -> vitals, selection card, wind-up tell, damage numbers, flashes, combat sounds
#   click        -> Game.creature_clicked -> card + radial menu (G75)
#   mode / keys  -> C orders: attack #id <move> (keys 1-4 of the active mode), guard, dodge
#   frame        -> footsteps (locomotion foot contacts), ambience by height
#
# Orders reach the C world only through `provide()`, which replaces PlayerInput.sample as the stage's
# input provider: one-shot orders, a pending attack that keeps approaching until the fight starts, and
# keyboard / click movement otherwise (the same intents the web stage sent, web/stage/stage.js input()).

const GameUI := preload("res://ui/game_ui.gd")
const Modes := preload("res://ui/modes.gd")
const Palette := preload("res://ui/palette.gd")
const Strings := preload("res://ui/strings.gd")
const EggTask := preload("res://game/stage/egg_task.gd")
const Glyphs := preload("res://ui/glyphs.gd")
const Style := preload("res://ui/style.gd")
const Pointer := preload("res://game/player/pointer.gd")
const Profile := preload("res://game/stage/profile.gd")
const EditorFade := preload("res://game/stage/editor_fade.gd")
const SongDuel := preload("res://ui/song_duel.gd")
const Reach := preload("res://game/stage/social_reach.gd")
const PointerFight := preload("res://game/player/pointer_fight.gd")
const PointerFeel := preload("res://game/player/pointer_feel.gd")
const PointerFx := preload("res://game/island/pointer_fx.gd")
const JournalModel := preload("res://ui/journal_model.gd")
const V_WAIT := 1
const NEST_IDS := 3200               # world.h CP_NEST_ID: from here a target is a nest
const V_APPROACH := 4
const V_ATTACK := 5
const V_GUARD := 8
const V_DODGE := 9
const V_LOCK := 24          # CR-1: target 0 = the next foe of a multi-foe fight, or a wild id; the lock moves there (instant)
const V_LOADOUT := 10       # target = slot 1..4, move = move id or -1: instant, only at the nest (C: not_at_nest / in_fight)
const DODGE_LEFT := 2       # web/stage: Q -> 2, E -> 6
const DODGE_RIGHT := 6
const DODGE_BACK := 4        # A164: S + Q/E in a fight; C reads it as the back dodge, facing kept
const MOVE_IDS := ["bite", "charge", "guard", "spit", "tail_strike", "dodge", "claw_swipe", "peck", "pounce", "quill_volley", "roar", "stomp", "curl_up", "spine_volley", "flame"]
const MOVE_NAMES := ["Bite", "Charge", "Guard", "Spit", "Tail strike", "Dodge", "Claw swipe", "Peck", "Pounce", "Quill volley", "Roar", "Stomp", "Curl up", "Bone-spine frenzy", "Flamethrower"]

var pack_slots: Control
var _pack_on := false
var duel                              # SongDuel: befriending a creature that sings is a song duel (owner 2026-11-30)
var ui: CanvasLayer
var island: Node3D
var stage: Node
var player_input
var species: Array = []
var player_name := "Merodeador"
var selected_id := -1
var attack_orders: Array = []        # log of orders sent, for tests: {tick, text|input}
var last_outcome := 0
var _pending_attack = null           # {target, move, chain?}
## A64 chain: pressing bite again within CHAIN_TICKS of our own bite landing sends the quick peck instead (C has no new
## concept: it is a normal peck order, so it is validated, logged and replayed like any other); the standing attack then
## goes back to bite. The animation plays the chained peck for any peck that starts inside the same window (action_layer.CHAIN_TICKS).
const MOVE_BITE := 0
const MOVE_SPIT := 3
const MOVE_PECK := 7
const MOVE_ROAR := 10
const CHAIN_TICKS := 7
var _bite_hit_tick := -1000
# Verb-first targeting (docs/briefs/verb-target.md): `verb` is the armed verb (Modes.*, NONE when nothing is armed), `locked_id` the
# creature the player clicked with it (0 or less: none). The marker follows it; C does the pursuit and the verb.
var verb: StringName = Modes.NONE
var locked_id := -1
var hover_id := -1
var _pursuit = null                  # {id, stop, then}: walk up to a creature (APPROACH) before the keys or the observe take over
var _pending_social = null           # {verb, target, move, sent}: a C2 social order (befriend, gift, observe, intimidate, eat)
var _chains: Array = []               # CporeWorld.chains(): the observe clues per species
var _gift := 1                        # the gift item (Modes.ITEMS index) of the G key
var _style := "roar"                  # which intimidate animation the last Intimidate key chose
var _prev_action := 0
var _last_social_tick := -1
var _pending_sent_tick := -1
var _oneshot = null                  # CpStageInput dictionary
var _was_active := false
var _slope := 0.0
var _moves: Array = []                # CporeWorld.moves(), the C move table
var _loadout_key := ""                # last loadout state pushed to the hotbar (so it is rebuilt only on change)
var _ambience_started := false
var _fight_prev := false
var _dying := false
const SkipGateDeath := preload("res://ui/skip_gate.gd")
var _death_gate = SkipGateDeath.new()
var _eggs_alive := 0                 # eggs in the nest while the player was up

## The death fog is only a veil (the C sim respawns the player on its own ticks): any key, click or gamepad button ends it now, Esc included.
func skip_death() -> bool:
	if not _dying:
		return false
	_death_clock = 2.61
	return true

func _input(event: InputEvent) -> void:
	if _dying and _death_gate.wants_skip(event):
		skip_death()
var _death_clock := 0.0
var _last_pressed := -1
var _bonded_species := {}
var _recipe_state := "unknown"
var _pearls := 0
var aim_chevrons = null   # CR-1: ui/aim_chevrons.gd
var pf := PointerFight.new()         # A232 pointer fight (T3): click a foe = lock + repeating bite, right click = dash. Inert unless Game.pointer_mode
var _queue: Array = []               # orders of one pointer click (LOCK, then ATTACK): one per tick, ahead of everything else
var _dash_level := 0                 # the charge level of the last dash order (the lunge reads it when the core says `dashing`)
var _was_dashing := false
var refusal_shake := 0.0             # seconds left of the pips' shake after a refused dash (pointer_fx.gd reads it and counts it down)
const REFUSAL_SHAKE_S := 0.15        # <= 150 ms (brief pointer-3b item 3)
const QUIET_REFUSALS := ["dash_reserved", "on_cooldown", "staggered", "busy"]   # pointer-2's refusals of verb 25: no toast, the pips shake instead
var _dash_tick := -1                 # tick the last dash order was handed to the world (a refusal is quiet: the pips show it)
var _bite_tick := -1                 # tick the last bite / peck order was handed to the world (a cooldown refusal of it is quiet)
var _bite_click_tick := -1           # the same for a click on a mound: the pointer mode has no skill bar, so the mound's own bar pulses

func setup(island_node: Node3D, name_text: String) -> void:
	island = island_node
	stage = island.stage
	player_input = island.player_input
	player_name = name_text
	species = CporeWorld.species()
	_moves = CporeWorld.moves()
	_chains = CporeWorld.chains()
	ui = GameUI.new()
	ui.name = "GameUI"
	island.add_child(ui)
	duel = SongDuel.new()
	duel.name = "SongDuel"
	add_child(duel)
	duel.setup(stage, island, ui)
	ui.song_duel = duel
	duel.on_key = _on_song_key
	ui.ring.chosen.connect(_on_ring_chosen)
	pack_slots = preload("res://ui/pack_slots.gd").new()
	ui.root.add_child(pack_slots)
	pack_slots.recruit.connect(func(id: int): _send({"verb": 22, "target": id}, "recruit #%d" % id))
	pack_slots.find.connect(find_friend)
	ui.set_camera(Game.camera)
	ui.set_ground_marks(island.ground_marks)
	ui.anchor_fn = _anchor
	if Engine.has_singleton("Audio") or get_tree().root.has_node("Audio"):
		ui.bind_audio(get_tree().root.get_node("Audio"))
	ui.mode_changed.connect(_on_mode)
	ui.ability_pressed.connect(_on_ability)
	ui.guard_pressed.connect(func() -> void:
		if stage.cur.active >= 0:          # Space guards only in a fight; everywhere else it is the jump (island.gd)
			_send({"verb": V_GUARD}, "guard"))
	ui.dodge_pressed.connect(func(d: int) -> void:
		var back: bool = Input.is_action_pressed("move_back") and island.player_input.lock_frame_fn.is_valid() and island.player_input.lock_frame_fn.call() != null
		island.dodge_hint = {"dir": 0 if back else d, "until": Time.get_ticks_msec() + 700}      # which way the dodge animation leans
		_send({"verb": V_DODGE, "dir": DODGE_BACK if back else (DODGE_LEFT if d < 0 else DODGE_RIGHT)}, "dodge"))      # S + dodge in a fight: a hop back, still facing the foe (A164)
	ui.selection_changed.connect(func(id) -> void:
		selected_id = -1 if id == null else int(id)
		island.selected_id = selected_id
		if locked_id > 0 and (id == null or int(id) != locked_id):
			_drop_lock())
	ui.verb_armed.connect(arm_verb)
	ui.verb_cancelled.connect(cancel_verb)
	ui.loadout_panel.setup(_moves)
	ui.loadout_panel.assign.connect(assign_loadout)
	ui.loadout_requested.connect(toggle_loadout_panel)
	ui.nest_requested.connect(open_nest_editor)
	ui.interact_activated.connect(_interact_key)
	ui.menu.setting_changed.connect(func(key: String, v) -> void:
		if key == "edit_anywhere":
			stage.edit_anywhere = bool(v))
	ui.menu.camera_action.connect(island.camera_menu_action)
	ui.gift_pressed.connect(give_gift)
	ui.gift_cycle_pressed.connect(cycle_gift)
	ui.pause_toggled.connect(_on_pause)
	ui.quit_requested.connect(Game.quit_game)
	ui.journal.source = _journal_model
	ui.journal.opened.connect(_on_journal_toggled.bind(true))
	ui.journal.closed.connect(_on_journal_toggled.bind(false))
	ui.save_requested.connect(func() -> void: _toast(island.save_game(), Strings.t("saved")))
	ui.load_requested.connect(func() -> void: _toast(island.load_game(), Strings.t("loaded")))
	_setup_pointer()
	Game.creature_clicked.connect(_on_clicked)
	Game.world_ticked.connect(_on_tick)
	Game.combat_events.connect(_on_events)
	stage.input_provider = provide
	_on_tick(stage.cur)

# --- orders ---------------------------------------------------------------------

## CR-1: the lock goes to the next foe of the fight (the middle click). False when there is only one foe.
func lock_next() -> bool:
	var st: Dictionary = stage.cur
	if int(st.active) < 0 or foe_count(st) < 2:
		return false
	_send({"verb": V_LOCK, "target": 0}, "lock next")
	return true

## How many foes of the C roster are in the combat now (0 without a multi-fighter fight).
static func foe_count(st: Dictionary) -> int:
	var n := 0
	for f in st.get("combat", {}).get("roster", {}).get("foes", []):
		if bool(f.fighting):
			n += 1
	return n

static func in_roster(st: Dictionary, id: int) -> bool:
	for f in st.get("combat", {}).get("roster", {}).get("foes", []):
		if int(f.id) == id:
			return true
	return false

# --- pointer mode (A232, T3) ------------------------------------------------------------------

const POINTER_PICK_MARGIN := 0.2     # STARTING VALUE (m added to the foe's drawn radius for a click to count as on it; PF-1 checks it by hand)

func pointer_on() -> bool:
	return pf.enabled

func in_fight() -> bool:
	return not stage.cur.is_empty() and int(stage.cur.active) >= 0

func _setup_pointer() -> void:
	pf.enabled = Game.pointer_mode
	pf.in_fight = in_fight
	pf.pick_foe = pointer_pick_foe
	pf.ground_at = pointer_ground
	pf.player_xz = func() -> Vector2: return Vector2(float(stage.cur.entities[0].x), float(stage.cur.entities[0].z))
	pf.kept_target = kept_target
	pf.send = pointer_orders
	if ui != null:
		ui.pointer_calm = pf.enabled           # A238: no face-off bar (hotbar, Q/E/Space marks, hint line) in the pointer fight
	if pf.enabled and ui != null and ui.bars != null:
		ui.bars.lost_drain = 0.4          # pointer-5 item 11: the lost chunk of a health bar stays pale, then drains over 0.4 s

# --- pointer-5 (T5): hits are felt, the fight reads ------------------------------------------------------------------------

const EV_OPENED := 42                # CP_STAGE_EV_OPENED: by = the foe's world id, x z = where it stands, value = 12 ticks
const EV_GAVE_UP := 43               # CP_STAGE_EV_GAVE_UP
var _open_prev := {}                 # foe world id -> open_ticks at the previous tick (a hit this tick on a foe that was open is an opening hit)
var _open_now := {}
var _winding := {}                   # foe world id -> true while its wind-up runs (the tick sound plays when it starts)
var _pointer_heavy_sound := false    # set by _pointer_hit: the heavy hit cue replaces the stock hit sounds for this event
var _card := {}                      # the lost-fight card: foes {id: hp_max}, friends_start, hit_best, taken, dashes (reset when a fight starts)
var _card_on := false
var _card_dash_prev := false

func _fighter_world(idx: int, fighters: Array) -> int:
	return int(fighters[idx].world_id) if idx >= 0 and idx < fighters.size() else idx

func _player_fighter(state: Dictionary) -> Dictionary:
	for f in state.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0:
			return f
	return {}

## Per tick, pointer mode: the open clocks, the wind-up tick sound, the lost-fight card.
func _pointer_tick(state: Dictionary) -> void:
	var fighters: Array = state.get("combat", {}).get("fighters", [])
	var fight := int(state.active) >= 0
	_open_prev = _open_now
	_open_now = {}
	var audio = get_tree().root.get_node_or_null("Audio")
	var winding := {}
	for f in fighters:
		var wid := int(f.world_id)
		if int(f.get("team", 0)) != 1 or wid <= 0 or wid >= state.entities.size():
			continue
		_open_now[wid] = int(f.get("open_ticks", 0))
		if int(f.get("phase", 0)) == 1 and int(f.get("move", -1)) >= 0:
			winding[wid] = true
			if not _winding.has(wid) and audio != null and bool(f.get("alive", true)):
				var e: Dictionary = state.entities[wid]
				audio.pointer_cue("windup_tick", Vector3(e.x, Game.ground(e.x, e.z), e.z))
	_winding = winding
	_watch_dodge(state, fighters)
	# the card of this fight
	if fight and not _card_on:
		_card_on = true
		_card = {"foes": {}, "friends_start": (state.get("pack", []) as Array).size(), "hit_best": 0.0, "taken": 0.0, "dashes": 0}
		_card_dash_prev = false
	elif not fight and _card_on and int(state.outcome) == 0:
		_card_on = false
	if _card_on:
		for f in fighters:
			var wid := int(f.world_id)
			if int(f.get("team", 0)) == 1 and wid > 0 and wid < state.entities.size() and not _card.foes.has(wid):
				_card.foes[wid] = float(state.entities[wid].get("hp_max", 100.0))
		var pf0 := _player_fighter(state)
		var dashing := bool(pf0.get("dashing", false))
		if dashing and not _card_dash_prev:
			_card.dashes += 1
		_card_dash_prev = dashing

## A265.1: the player has dodged once when a warned bite aimed at them struck nothing and they dashed after the warning began. Then the picture of the control never shows again.
var _warn_at := {}                    # foe world id -> {dashed, hit} of the warned bite that is running
func _watch_dodge(state: Dictionary, fighters: Array) -> void:
	if bool(Game.settings.get("dodge_known", false)):
		return
	var dashing := bool(_player_fighter(state).get("dashing", false))
	var hurt := {}
	for ev in state.get("combat", {}).get("events", []):
		if int(ev.type) == 1 and int(ev.b) == 0 and int(ev.a) >= 0 and int(ev.a) < fighters.size():
			hurt[int(fighters[int(ev.a)].world_id)] = true
	var live := {}
	for f in fighters:
		var wid := int(f.world_id)
		if PointerFeel.warns_player(f, _moves) and not _warn_at.has(wid):
			_warn_at[wid] = {"dashed": false, "hit": false}
		if not _warn_at.has(wid):
			continue
		live[wid] = true
		var w: Dictionary = _warn_at[wid]
		w.dashed = w.dashed or dashing
		w.hit = w.hit or hurt.has(wid)
		if int(f.get("phase", 0)) in [1, 2] and int(f.get("move", -1)) >= 0 and bool(f.get("alive", true)):
			continue
		_warn_at.erase(wid)
		if w.dashed and not w.hit and bool(f.get("alive", true)) and (int(f.get("phase", 0)) == 3 or int(f.get("open_ticks", 0)) > 0):      # it struck: it recovers, or staggers open
			Game.settings["dodge_known"] = true
			Game.save_settings()
			return
	for wid in _warn_at.keys():
		if not live.has(wid):
			_warn_at.erase(wid)

## The player's bite damage: the move table's bite scaled by the mouth level of the player's profile (pointer_feel.gd LEVEL_DAMAGE).
func _player_bite() -> float:
	var prof: Dictionary = stage.world.get_setup().get("player", {})
	var lv := maxi(int(prof.get("mouth", 1)), 1)
	return float(_moves[0].damage) * (1.0 + PointerFeel.LEVEL_DAMAGE * float(lv - 1)) if not _moves.is_empty() else 11.0

## A hit event in pointer mode: numbers, the felt effects on the island, the sounds. Sets _pointer_heavy_sound when it played its own hit cue.
func _pointer_hit(ev: Dictionary, state: Dictionary, audio) -> void:
	var fighters: Array = state.get("combat", {}).get("fighters", [])
	var aid := _fighter_world(int(ev.a), fighters)
	var vid := _fighter_world(int(ev.b), fighters)
	if vid < 0 or vid >= state.entities.size():
		return
	var victim: Dictionary = state.entities[vid]
	var to_player := vid == 0
	var kill := bool(victim.get("dead", false)) or float(victim.get("hp", 1.0)) <= 0.0
	var level := 0
	var opened := false
	if aid == 0:
		level = int(_player_fighter(state).get("heavy", 0)) & 7
		opened = int(_open_prev.get(vid, 0)) > 0
	var friend_hit := aid > 0 and _is_friend(state, aid)       # pointer-6b: a pack friend's bite is a small event, never the player's heavy / shake / hit-stop
	var cls := PointerFeel.hit_class(int(ev.move), float(ev.amount), level, opened) if not friend_hit else PointerFeel.CLASS_LIGHT
	if to_player and _card_on:
		_card.taken += float(ev.amount)
		_card.hit_best = maxf(float(_card.hit_best), float(ev.amount))
	var vpos := Vector3(victim.x, Game.ground(victim.x, victim.z), victim.z)
	var apos := vpos
	if aid >= 0 and aid < state.entities.size():
		apos = Vector3(state.entities[aid].x, 0.0, state.entities[aid].z)
	var dir := vpos - apos
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var vh = island.hosts.get(vid)
	var vheight: float = float(vh.height()) if vh != null else 1.0
	var contact := vpos - dir * (float(victim.get("radius_cm", 60)) * 0.005) + Vector3(0, vheight * 0.5, 0)
	island.pointer_hit({"victim": vid, "attacker": aid, "cls": cls, "kill": kill, "to_player": to_player, "amount": float(ev.amount),
		"pos": contact, "dir": dir, "burst": int(ev.move) == -1, "friend": friend_hit})
	if PointerFeel.fell_word_due(kill, to_player, int(state.tick), int(_fell_at.get(vid, -1000))):
		# ALPHA-6 (note 154825): a body that dies says so, once, in words above it (the remains stay selectable as "remains")
		_fell_at[vid] = int(state.tick)
		ui.show_pop(vpos + Vector3(0, vheight * 1.1 + 1.0, 0), Strings.t("fell"), Palette.BONE, 1.3)
	if friend_hit:
		# a friend's hit: a small number in the friend's colour, off to the side of the foe's own numbers (the player's style is for the player's hits)
		ui.show_pop(vpos + Vector3(0.35, vheight * 0.9 + 0.2, 0), str(int(round(float(ev.amount)))), PointerFx.FRIEND, FRIEND_POP_SCALE)
		return
	# the number: bigger and yellow for a heavy hit, red on the player
	var heavy := cls == PointerFeel.CLASS_HEAVY
	var col: Color = Palette.EMBER_HOT if to_player else (PointerFeel.YELLOW if heavy else Palette.BONE)
	ui.show_pop(vpos + Vector3(0, vheight * 1.1 + 0.4, 0), str(int(round(float(ev.amount)))), col, 1.6 if heavy else 1.0)
	# the sound: a heavy hit is the hit pitched down, the player's own hurt is louder; a light hit on a foe is the stock hit + hurt
	if audio != null:
		var radius := float(victim.get("radius_cm", 60))
		if to_player:
			audio.pointer_cue("hurt_player", vpos)
			audio.hit(vpos, radius)
			_pointer_heavy_sound = true
		elif heavy:
			audio.pointer_cue("hit_heavy", vpos, clampf(audio.size_rate(radius) / audio.size_rate(60.0), 0.6, 1.5))
			if not kill:
				audio.cry("hurt", vpos, radius, 0.35)          # a creature that just died does not cry out
			_pointer_heavy_sound = true

var _fell_at := {}                   # world id -> tick of its "Down" word (one per death)
const FRIEND_POP_SCALE := 0.6        # a friend's hit number against 1.0 (the player's light hit) and 1.6 (heavy): small on purpose (pointer-6b, starting value)

## True when `id` (a world id) is in the player's pack.
func _is_friend(state: Dictionary, id: int) -> bool:
	for c in state.get("pack", []):
		if int(c.id) == id:
			return true
	return false

## Events 42 (a foe opened: our two-note chime; its stagger and the gold ring of pointer_fx.gd say the rest, A265.1) and 43 (a foe gave up the chase: a pop and a sound).
func _pointer_social(ev: Dictionary) -> void:
	var at := Vector3(float(ev.x), Game.ground(float(ev.x), float(ev.z)), float(ev.z))
	var h = island.hosts.get(int(ev.by))
	var top := (float(h.height()) if h != null else 1.2) * 1.15 + 0.5
	var audio = get_tree().root.get_node_or_null("Audio")
	if int(ev.type) == EV_OPENED:
		if audio != null:
			audio.pointer_cue("open", at)
	else:
		ui.show_pop(at + Vector3(0, top, 0), Strings.t("pointer_gave_up"), Palette.FOG, 1.2)
		if audio != null:
			audio.pointer_cue("gave_up", at)

## The card of the lost fight in the form pointer_feel.gd's defeat_reason reads.
func defeat_reason(state: Dictionary) -> Dictionary:
	var hp := 0.0
	var hp_max := 0.0
	for id in _card.get("foes", {}):
		hp_max += float(_card.foes[id])
		if int(id) < state.entities.size():
			hp += maxf(float(state.entities[int(id)].get("hp", 0.0)), 0.0)
	var card := {"foes_start": (_card.get("foes", {}) as Dictionary).size(), "friends_start": int(_card.get("friends_start", 0)),
		"foe_left_frac": hp / maxf(hp_max, 1.0), "hit_k": float(_card.get("hit_best", 0.0)) / maxf(_player_bite(), 1.0),
		"dash_used": int(_card.get("dashes", 0)), "dmg_taken": float(_card.get("taken", 0.0)), "player_hp_max": float(state.entities[0].get("hp_max", 100.0))}
	return PointerFeel.defeat_reason(card)

## The strength word of a hostile creature before the fight: pointer_feel.gd strength_ratio of (its health, its damage per second, the other hostile creatures within
## CROWD_RANGE_M of it) against your side (you and your pack: health and damage per second). Returns "even" | "tough" | "deadly", or "" when it is not a foe.
const CROWD_RANGE_M := 12.0          # STARTING VALUE: foes this close to it join its fight (the core recruits aggressive foes nearby)
func strength_of(id: int) -> String:
	var st: Dictionary = stage.cur
	if not is_foe(id) or species.is_empty():
		return ""
	var e: Dictionary = st.entities[id]
	var sp: Dictionary = species[int(e.species)] if int(e.species) >= 0 and int(e.species) < species.size() else {}
	var foe_dps := PointerFeel.profile_dps(sp.get("profile", {}), _moves)
	var others := 0
	for j in range(1, st.entities.size()):
		var o: Dictionary = st.entities[j]
		if j != id and bool(o.get("hostile", false)) and not bool(o.get("dead", false)) and not bool(o.get("bonded", false)) \
				and Vector2(float(o.x) - float(e.x), float(o.z) - float(e.z)).length() <= CROWD_RANGE_M:
			others += 1
	var prof: Dictionary = stage.world.get_setup().get("player", {})
	var side_hp := float(st.entities[0].hp)
	var side_dps := PointerFeel.profile_dps(prof, _moves, PointerFeel.PLAYER_BITE_S)
	for c in st.get("pack", []):
		var cid := int(c.id)
		if cid > 0 and cid < st.entities.size() and not bool(st.entities[cid].get("dead", false)):
			var ce: Dictionary = st.entities[cid]
			var csp: Dictionary = species[int(ce.species)] if int(ce.species) >= 0 and int(ce.species) < species.size() else {}
			side_hp += float(ce.hp)
			side_dps += PointerFeel.profile_dps(csp.get("profile", {}), _moves, PointerFeel.PLAYER_BITE_S)
	return PointerFeel.strength_word(PointerFeel.strength_ratio(float(e.hp), foe_dps, others, side_hp, side_dps))

## The label the cursor shows over a foe: its name and the strength word before a fight.
func foe_hover_label(id: int) -> String:
	var nm := str(info_for(id).name)
	if in_fight():
		return ""      # A238: in a fight the name is on the info card and the target marker is only a mark
	return "%s · %s" % [nm, Strings.t("pointer_strength_" + strength_of(id))]

## The creature a left press goes to: a living, hostile (or already fighting) one under the mouse. Anything else (a calm creature, a plant, the ground) is -1:
## the island's own click then selects it or walks, so befriending still works.
func pointer_pick_foe(mouse: Vector2) -> int:
	if Game.camera == null or stage.cur.is_empty():
		return -1
	if verb == Modes.BEFRIEND and not in_fight():
		return -1                 # B is armed: the click is a hello, never a bite (docs/briefs/social-any.md); lock_target says why an angry one will not listen
	var cam: Camera3D = Game.camera
	# only the cursor over the foe's body (its drawn radius plus POINTER_PICK_MARGIN m) attacks; anything else is a ground click (no generous screen-space radius)
	var picked := Pointer.pick_entity(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse), stage.cur.entities, Callable(Game, "visual_ground"), POINTER_PICK_MARGIN)
	var id := int(picked.get("id", -1)) if not picked.is_empty() else -1
	if is_foe(id):
		return id
	id = _near_foe(mouse)
	return id if id > 0 else _long_foe(mouse, float(picked.get("t", INF)))      # a calm animal behind it does not take the click

## A click no circle took, on the drawn body of a foe all the same: a guard at 0.80 and the leader at 0.90 (island.gd RAIDER_SCALE) are longer than their circle, and a click on the
## tail or the head was a walk (21 of 132 on a guard; thief_look_test).
const LONG_MARGIN := 0.12            # m round the drawn body, its tail's club and its spikes as they are posed now: STARTING VALUE (it was 0.35 round the middle of the body at rest; guard_click_test)
func _long_foe(mouse: Vector2, before := INF) -> int:
	var cam: Camera3D = Game.camera
	var from := cam.project_ray_origin(mouse)
	var ray := cam.project_ray_normal(mouse)
	var ground = Pointer.march(from, ray, Callable(Game, "visual_ground"))
	var best := -1
	var best_t := INF if ground == null else from.distance_to(ground) + 0.5
	best_t = minf(best_t, before)
	for i in range(1, stage.cur.entities.size()):
		var host = island.hosts.get(i)
		if host == null or not is_foe(i):
			continue
		var off: Vector3 = host.global_position - from
		var along := off.dot(ray)
		if along < 0.0 or along > 60.0 or off.length_squared() - along * along > 9.0:
			continue
		for s: Vector4 in host.whole_body():
			var c := Vector3(s.x, s.y, s.z) - from
			var t := c.dot(ray)
			if t > 0.0 and t < best_t and c.length_squared() - t * t < (s.w + LONG_MARGIN) * (s.w + LONG_MARGIN):
				best = i
				best_t = t
	return best

## review-feel F1: the foe you are after (in the fight, out for the egg, or selected) is also hit through your own animals standing in front of it, and never has less than
## FOE_PICK_MIN around its middle on screen: a near miss must not become a walk. Every other hostile keeps its exact body (pointer-3b: ground clicks near them are walks).
const FOE_PICK_MIN := 44.0            # interface units, radius: STARTING VALUE (Apple's 44 pt touch target, doubled because it moves); fight_frame_test checks it
func _near_foe(mouse: Vector2) -> int:
	var cam: Camera3D = Game.camera
	var after: Array = []
	for i in range(1, stage.cur.entities.size()):
		if is_foe(i) and (in_fight() or i == selected_id or _on_raid(i)):
			after.append(stage.cur.entities[i])
	if after.is_empty():
		return -1
	var hit := Pointer.pick_entity(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse), after, Callable(Game, "visual_ground"), POINTER_PICK_MARGIN)
	if not hit.is_empty():
		return int(hit.id)
	var best := -1
	var best_d := Style.u(FOE_PICK_MIN)
	for e: Dictionary in after:
		var a := _anchor(int(e.id))
		if a.is_empty():
			continue
		var mid: Vector3 = a.pos + Vector3.UP * float(a.height) * 0.5
		if cam.is_position_behind(mid):
			continue
		var d := cam.unproject_position(mid).distance_to(mouse)
		if d < best_d and _drawn(int(e.id), a, cam):
			best_d = d
			best = int(e.id)
	return best

## A foe: alive, not hidden, and hostile or one of the fight's own (the locked wild one or a roster foe).
func is_foe(id: int) -> bool:
	var ents: Array = stage.cur.entities
	if id <= 0 or id >= ents.size():
		return false
	var e: Dictionary = ents[id]
	if bool(e.get("dead", false)) or bool(e.get("hidden", false)):
		return false
	if bool(e.get("bonded", false)) or bool(e.get("family", false)):
		return false
	for m in stage.cur.get("pack", []):             # a pack member is never a foe, whatever its flags say (alpha playtest 154854)
		if int(m.id) == id:
			return false
	return bool(e.get("hostile", false)) or _raider(id) or (int(stage.cur.active) >= 0 and (id == int(stage.cur.active) + 1 or in_roster(stage.cur, id)))

## A raider out on a sortie (the scout that comes for the egg): the core calls it neither hostile nor a fighter until somebody bites, so a click on it opened the
## creature ring while the task card said "click it to bite it" (found by first_steps_test, whose bot clicks for real).
## A living raider while its mound stands: an enemy, on a sortie or at home, even while the core has it calm (after a defeat, on cooldown). With B armed it can still be greeted.
func _raider(id: int) -> bool:
	for n in stage.cur.get("nests", []):
		if str(n.get("kind", "")) == "raider" and str(n.get("state", "alive")) == "alive" and (id in n.get("members", []) or float(id) in n.get("members", [])):
			return true
	return _on_raid(id)

func _on_raid(id: int) -> bool:
	for n in stage.cur.get("nests", []):
		if str(n.get("kind", "")) == "raider" and (int(n.get("raiders", 0)) & (1 << (id - 1))) != 0:
			return true
	return false

func pointer_ground(mouse: Vector2) -> Variant:
	if Game.camera == null:
		return null
	var hit = Pointer.ground_hit(Game.camera, mouse, Callable(Game, "visual_ground"), maxf(900.0, island.chase.distance * 2.0))
	return null if hit == null else Vector2(hit.x, hit.z)

## The world id the fight is on: C's kept target, else the locked foe; 0 outside a fight.
func kept_target() -> int:
	var st: Dictionary = stage.cur
	if st.is_empty() or int(st.active) < 0:
		return 0
	for f in st.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0 and int(f.get("kept_target", 0)) > 0:
			return int(f.kept_target)
	return int(st.active) + 1

## One pointer click's orders, one per tick (LOCK first). An attack outside a fight runs in, as every approach does; the click also ends a walk.
func pointer_orders(orders: Array, label: String) -> void:
	for o in orders:
		var d: Dictionary = o.duplicate()
		if int(d.verb) == PointerFight.V_ATTACK:
			if not in_fight():
				d["run"] = 1
			player_input.clear_destination()
			_pending_attack = null
			_pursuit = null
		_queue.append(d)
	attack_orders.append({"tick": stage.cur.tick, "order": label})

func _send(input: Dictionary, label: String) -> void:
	if label != "bite nest":
		_mound = -1
	_oneshot = input
	attack_orders.append({"tick": stage.cur.tick, "order": label})

# --- the mound: one click goes on biting until it breaks (play notes 2026-12-24, 7b8659 and 08fd22) --------------------

const NEST_BITE_TICKS := 40          # nest.h CP_NEST_BITE_TICKS: the next bite may land this many ticks after the last one
const MOUND_RETRY_TICKS := 5         # STARTING VALUE: a bite refused because an older one still cools is asked again this often (play_notes_test)
const MOUND_WALK_M := 6.0            # inside island.gd NEST_BITE_FROM (8 m) with room to spare: the walk up to the mound ends here and the bite begins
var _mound := -1                     # the nest being bitten, -1 = none
var _mound_walk := false             # still on the planner's walk to it
var _mound_next := 0                 # tick of the next bite order

## A click on the mound: bite it until it breaks. Keys, a click elsewhere, another order, a fight, a death or a right click end it. `walk`: it is still far, the
## caller has just sent the player there. A click while it is on changes nothing but is answered: the bar pulses if the bite still cools.
func bite_mound(id: int, walk := false) -> void:
	if not walk and int(stage.cur.tick) < _mound_next and island.first_loop_markers != null:
		island.first_loop_markers.refuse()
	_pending_attack = null
	_pending_social = null
	_pursuit = null
	_mound = id
	_mound_walk = walk
	if not walk and int(stage.cur.tick) >= _mound_next:
		_send({"verb": V_ATTACK, "target": id, "move": MOVE_BITE}, "bite nest")

func leave_mound() -> void:
	_mound = -1

func mound_biting() -> bool:
	return _mound >= 0

## The order of the standing bite this tick, or null when the ordinary input goes on (nothing to bite, the walk there, the pause between two bites).
func _mound_order(st: Dictionary, s: Dictionary, active: bool):
	var n := {}
	for one in st.get("nests", []):
		if int(one.id) == _mound:
			n = one
	var gone: bool = n.is_empty() or str(n.get("state", "")) != "alive" or active or bool(st.entities[0].get("dead", false))
	if gone or int(s.verb) == 3 or (int(s.verb) == 2 and not _mound_walk) or _pending_attack != null or _pending_social != null or _pursuit != null:
		_mound = -1
		return null
	var d := Vector2(float(n.x) - float(st.entities[0].x), float(n.z) - float(st.entities[0].z)).length()
	if _mound_walk:
		if int(s.verb) == 2 and d > MOUND_WALK_M:
			return null
		_mound_walk = false
		player_input.clear_destination()
	if d > island.NEST_BITE_FROM:
		_mound = -1                      # the walk ended somewhere else, or something threw the player out
		return null
	if int(st.order.verb) == V_ATTACK and int(st.order.target) == _mound:
		return _walk_unless_run({"verb": 0, "run": _run_key(s)}, false)      # C is walking up to it: keep the order
	if int(st.tick) < _mound_next:
		return null
	_mound_next = int(st.tick) + MOUND_RETRY_TICKS
	return {"verb": V_ATTACK, "target": _mound, "move": MOVE_BITE}

# --- verb first, then the creature ---------------------------------------------------

# Arm a verb (the bar or its key). A locked target that is still valid for the new verb stays locked and the order is
# re-sent for the new verb; otherwise the lock goes and the player picks again.
func arm_verb(mode: StringName) -> void:
	if not Modes.is_mode(mode) or mode == Modes.NONE:
		return
	if mode == Modes.BEFRIEND and duel.want:
		duel.leave()                      # B again leaves song mode
		return
	if mode == Modes.RECRUIT and duel.want:
		# U on the song screen ("U: ask it to join you"): provide() sends only WAIT while the duel is on, so a recruit sent now would be
		# dropped. Take the singer, close the screen, and send the order (alpha playtest 155726).
		var singer: int = duel.target
		duel.leave()
		if singer > 0 and _valid_for(Modes.RECRUIT, singer):
			locked_id = singer            # the normal path below re-sends the order for it
	if mode == Modes.BEFRIEND and (int(stage.cur.active) >= 0 or int(stage.cur.respawn_ticks) > 0):
		say(social_blocker(locked_id if locked_id > 0 else int(stage.cur.active) + 1))      # nobody can be sung to now: say it, and leave the fight's own keys alone
		return
	verb = mode
	ui.verb_bar.arm(mode)
	if locked_id > 0 and _valid_for(mode, locked_id):
		ui.set_mode(mode)
		_engage()
		_sync_marker()
	elif locked_id > 0:
		_drop_lock()
		ui.clear_selection()
	if mode == Modes.RECRUIT and locked_id <= 0:
		var mate: int = _nearest_bonded(16.0)       # U with nobody picked: the nearest bonded creature within 16 m (as B does for a singer)
		var away: int = pack_slots.away_id() if pack_slots != null else -1
		if away > 0 and (mate <= 0 or GoalGuide.in_pack(stage.cur, mate)):
			cancel_verb()
			find_friend(away)                       # one of yours stayed at its home: "come with me" goes and gets it, instead of sending off the one beside you
		elif mate > 0:
			lock_target(mate)
	if mode == Modes.BEFRIEND and locked_id <= 0:
		# B near a calm singer: it is the creature (the nearest one within 16 m, or the selected one); no click needed
		var near: int = duel.candidate(selected_id)
		if near > 0:
			lock_target(near)

## A friend that stayed at its home follows again as soon as the player is within 30 m (stage_world.c CP_PACK_RESUME): walk there. Its card, or U with nobody else near.
func find_friend(id: int) -> void:
	if id <= 0 or id >= stage.cur.entities.size() or int(stage.cur.active) >= 0 or int(stage.cur.respawn_ticks) > 0:
		return
	var e: Dictionary = stage.cur.entities[id]
	leave_mound()
	_pending_attack = null
	_pending_social = null
	_pursuit = null
	player_input.set_destination(Vector2(float(e.x), float(e.z)))
	island.ground_marks.move_marker(Vector3(float(e.x), Game.visual_ground(float(e.x), float(e.z)), float(e.z)))

## goals-obvious: the herd leader calls: it is taken in Befriend, as B and a click would, so the keys 1-4 answer it. Nobody walks up: the player already stands near.
func hear_call(leader: int) -> void:
	if int(stage.cur.active) >= 0 or duel.want or (verb == Modes.BEFRIEND and locked_id == leader and selected_id == leader):
		return
	arm_verb(Modes.BEFRIEND)
	if lock_target(leader):
		_pursuit = null

## The verb of a finished step is put down, so the next click is an ordinary one.
func release_verb(mode: StringName) -> void:
	if verb == mode and not duel.want:
		cancel_verb()

const GoalGuide := preload("res://game/stage/goal_guide.gd")
func _nearest_bonded(radius: float) -> int:
	var ents: Array = stage.cur.entities
	if stage.cur.get("pack", []).size() < 3:       # a free slot: U is for the friend that waits for it, not for the sibling just sent home (goals-obvious)
		for n in stage.cur.get("nests", []):
			for id in n.get("members", []) if str(n.get("kind", "")) == "grazer" else []:
				var i := int(id)
				if _valid_for(Modes.RECRUIT, i) and not GoalGuide.in_pack(stage.cur, i) and Vector2(float(ents[i].x) - float(ents[0].x), float(ents[i].z) - float(ents[0].z)).length() <= radius:
					return i
	var best := -1
	var bd := radius
	for id in range(1, ents.size()):
		if not _valid_for(Modes.RECRUIT, id):
			continue
		var d := Vector2(float(ents[id].x) - float(ents[0].x), float(ents[id].z) - float(ents[0].z)).length()
		if d <= bd:
			best = id
			bd = d
	return best

# Esc or a right click: the verb, the lock, the pursuit and the selection all go; the creature stops where it is.
func cancel_verb() -> void:
	duel.leave()
	var had := verb != Modes.NONE or locked_id > 0
	verb = Modes.NONE
	ui.verb_bar.arm(Modes.NONE)
	if _mound >= 0:
		_mound = -1
		had = true
	_pending_attack = null
	_pending_social = null
	_pursuit = null
	hover_id = -1
	ui.marker.set_hover(-1, Modes.NONE, "")
	_drop_lock()
	if had and not ui.selected.is_empty():
		ui.clear_selection()
	if had and int(stage.cur.order.verb) != V_WAIT:
		_send({"verb": V_WAIT}, "cancel")

func verb_is_armed() -> bool:
	return verb != Modes.NONE

# The creature can be the target of this verb: Eat needs remains with meat, the others a living creature.
## Whether the creature's body is on screen, visible and not hidden by terrain (Pointer.is_drawn).
func _drawn(id: int, a: Dictionary, cam: Camera3D) -> bool:
	var host = island.hosts.get(id)
	var mid: Vector3 = a.pos + Vector3(0, float(a.height) * 0.5, 0)
	var top: Vector3 = a.pos + Vector3(0, float(a.height), 0)
	var body_px := 0.0
	if not cam.is_position_behind(mid) and not cam.is_position_behind(top):
		body_px = absf(cam.unproject_position(mid).y - cam.unproject_position(top).y) * 2.0
	var hidden: bool = id < stage.cur.entities.size() and bool(stage.cur.entities[id].get("hidden", false))
	return Pointer.is_drawn(host != null and host.is_visible_in_tree(), hidden, body_px, cam.global_position, top, Callable(Game, "visual_ground"))

func _valid_for(mode: StringName, id: int) -> bool:
	var ents: Array = stage.cur.entities
	if id <= 0 or id >= ents.size():
		return false
	var e: Dictionary = ents[id]
	if bool(e.get("hidden", false)):
		return false
	if mode == Modes.RECRUIT:
		return (bool(e.get("bonded", false)) or bool(e.get("family", false))) and not bool(e.get("dead", false))
	if mode == Modes.EAT:
		return bool(e.get("dead", false)) and int(e.get("meat", 0)) > 0
	return not bool(e.get("dead", false))

## A65: a body the player can eat by clicking it: remains with meat, and a diet that takes meat (C refuses herbivores).
func _edible(id: int) -> bool:
	return _valid_for(Modes.EAT, id) and int(stage.cur.get("social", {}).get("diet", 2)) != 0

const MATE_PICK := 14.0           # UI units: "on the body" of a wild creature when your own walk beside it

# The click / hover pick of an armed verb: the nearest valid creature to the mouse in screen space, generous radius.
func pick_for_verb(mouse: Vector2, mode: StringName = Modes.NONE) -> int:
	var m := verb if mode == Modes.NONE else mode
	if m == Modes.NONE or Game.camera == null or stage.cur.is_empty():
		return -1
	var cam: Camera3D = Game.camera
	var p: Dictionary = stage.cur.entities[0]
	var cands: Array = []
	var mates: Array = []
	for id in range(1, stage.cur.entities.size()):
		if not _valid_for(m, id):
			continue
		var e: Dictionary = stage.cur.entities[id]
		if m == Modes.ATTACK and (bool(e.get("bonded", false)) or bool(e.get("family", false))):
			continue                     # Attack stays armed after a fight: a click near a friend broke the bond and killed it (play notes 2026-12-24, tick 3080). Selected first, it can still be attacked
		if m == Modes.BEFRIEND and bool(e.get("family", false)):
			var fa := _anchor(id)
			if not fa.is_empty():
				mates.append({"id": id, "feet": fa.pos, "height": fa.height})      # your own walk in front of the one you mean: the wild one wins when the mouse is on its body
			continue
		if Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length() > 160.0:
			continue
		var a := _anchor(id)
		if a.is_empty():
			continue
		cands.append({"id": id, "feet": a.pos, "height": a.height})
	var project := func(w: Vector3) -> Variant:
		return null if cam.is_position_behind(w) else cam.unproject_position(w)
	# Nearest to the mouse first (cheap); only that one pays for the drawn test (a ray march). One that is not drawn (no host, asleep, a
	# speck, behind a ridge) is dropped and the next nearest is tried, so nothing undrawn can be picked or hovered.
	var wild := cands.duplicate()
	cands.append_array(mates)
	while not cands.is_empty():
		var best: int = Pointer.pick_screen(mouse, cands, project, Style.u(44.0))
		if best < 0:
			return -1
		if is_mate(best):
			for c in wild:                   # one of your own is nearest: a wild one still wins when the mouse is on its body
				var mid = project.call(c.feet + Vector3(0, float(c.height) * 0.5, 0))
				var top = project.call(c.feet + Vector3(0, float(c.height), 0))
				if mid != null and top != null and (mid as Vector2).distance_to(mouse) <= maxf(Style.u(MATE_PICK), (mid as Vector2).distance_to(top)) \
						and _drawn(int(c.id), {"pos": c.feet, "height": c.height}, cam):
					return int(c.id)
		for i in cands.size():
			if int(cands[i].id) == best:
				var c: Dictionary = cands[i]
				if _drawn(best, {"pos": c.feet, "height": c.height}, cam):
					return best
				cands.remove_at(i)
				break
	return -1

# The click on a creature with a verb armed: lock it, select it, and start the verb (pursuit and all).
func lock_target(id: int) -> bool:
	if verb == Modes.NONE or not _valid_for(verb, id):
		return false
	ui.select(info_for(id), false)
	locked_id = id
	ui.set_mode(verb)
	_engage()
	_sync_marker()
	return true

func _drop_lock() -> void:
	locked_id = -1
	_pursuit = null
	ui.marker.clear_lock()

# What C is told for the armed verb on the locked target. Attack and Eat are whole orders (C walks up and does them);
# Befriend, Observe and Intimidate first walk up (APPROACH), then the keys 1-4 do the verb (Observe starts on its own).
func _engage() -> void:
	if locked_id <= 0:
		return
	_pending_attack = null
	_pending_social = null
	_pursuit = null
	player_input.clear_destination()
	match verb:
		Modes.RECRUIT:
			_send({"verb": 22, "target": locked_id}, "recruit #%d" % locked_id)
		Modes.ATTACK:
			for i in ui.abilities.size():
				_attack(i)
				if _pending_attack != null:
					break
		Modes.EAT:
			social_order("eat", locked_id, 0)
		Modes.OBSERVE:
			_pursuit = {"id": locked_id, "stop": 7.0, "then": "observe"}
		Modes.BEFRIEND:
			var why := social_blocker(locked_id)
			if why != "":
				say(why, locked_id)
			elif duel.has_song(locked_id):
				_pursuit = {"id": locked_id, "stop": SONG_STOP, "then": "song"}      # walk up to the engage range; the song duel takes over (the creature is drawn in to its ring)
			else:
				_pursuit = {"id": locked_id, "stop": 4.5, "then": ""}           # no song for this species: the old 1-4 beat UI
				_say_herd(locked_id)
		Modes.INTIMIDATE:
			_pursuit = {"id": locked_id, "stop": 9.0, "then": ""}

# --- "any creature at any time, and if not, say why" (owner 2026-12-22, docs/briefs/social-any.md) ------------------------

const SONG_STOP := 13.0           # inside the core's engage range (CP_SONG_ENGAGE_M 16): the creature then comes to you
const SONG_NEAR := 6.0            # inside the core's phrase range (CP_SONG_RANGE_M 10): for one that does not come
const SOCIAL_FAR := 160.0         # as far as a creature can be picked (pick_for_verb)
const SONG_IDLE_TICKS := 25       # STARTING VALUE: a song screen with nobody singing and nobody coming for this long; checked by social_any_test

## Shows a `soc_*` / `err_*` line; {0} is the creature's name. "" says nothing.
func say(key: String, id: int = -1) -> void:
	if key == "":
		return
	if key == "soc_in_pack" and pack_slots != null:
		pack_slots.nudge_away()          # "Tara is already with you", said to somebody who wanted Suri: Suri's card shows where it is
	ui.show_answer(Strings.t(key, [str(info_for(id).name) if id > 0 and id < stage.cur.entities.size() else ""]))

## Why creature `id` cannot be socialised with right now (a Strings key), or "" when it can. The rules are the C world's (cp_stage_social_order_check,
## the song's eligible()); this only puts words to them, before an order is sent.
func social_blocker(id: int) -> String:
	var st: Dictionary = stage.cur
	if int(st.get("respawn_ticks", 0)) > 0:
		return "soc_down"
	if int(st.active) >= 0:
		return "soc_in_fight"
	if id <= 0 or id >= st.entities.size():
		return "err_target"
	var e: Dictionary = st.entities[id]
	if bool(e.get("dead", false)):
		return "soc_dead"
	if bool(e.get("hidden", false)):
		return "soc_asleep"
	for m in st.get("pack", []):
		if int(m.id) == id:
			return "soc_in_pack"
	if bool(e.get("family", false)):
		return "soc_friend_pack"
	if bool(e.get("bonded", false)):
		return "soc_friend"
	if _flat_dist(id) > SOCIAL_FAR:
		return "soc_too_far"
	if bool(e.get("hostile", false)):
		return "soc_hostile"
	if duel.has_song(id):
		return "soc_upset" if int(st.get("song", {}).get("fleeing", 0)) > 0 else ""
	if (int(e.get("temperament", 1)) == 2 and not bool(e.get("calm", false)) and int(e.get("relationship", 0)) < 2) or int(e.get("mood", 0)) <= -20:
		return "soc_hostile"
	return ""

func _flat_dist(id: int) -> float:
	var a: Dictionary = stage.cur.entities[0]
	var b: Dictionary = stage.cur.entities[id]
	return Vector2(float(b.x) - float(a.x), float(b.z) - float(a.z)).length()

## The herd bonds through its leader, in three beats (A243): what it wants from you now. "" for everybody else.
func _herd_note(id: int) -> String:
	for n in stage.cur.get("nests", []):
		if str(n.kind) != "grazer" or not (n.members as Array).has(id):
			continue
		if int(n.leader) != id and int(n.get("singer", n.leader)) != id:
			return "soc_hint_leader"
		if int(n.scatter_t) != 0:
			return "soc_herd_scared"
		if int(n.call_n) > 0 or int(n.beat) >= 2:
			return "soc_herd_wait"
		return "soc_herd_reed" if int(n.beat) == 1 else "soc_herd_near"
	return ""

## The herd's line for `id`, except while it is calling: then the call is on screen and "wait for it to call" would contradict it.
func _say_herd(id: int) -> void:
	if not _herd_calls(id):
		say(_herd_note(id), id)

func _herd_calls(id: int) -> bool:
	for n in stage.cur.get("nests", []):
		if int(n.get("singer", n.get("leader", -1))) == id and int(n.get("call_n", 0)) > 0 and int(n.scatter_t) == 0:
			return true
	return false

# --- the call you can hear (review-feel F2, audio/call_notes.gd): the leader sings its phrase in step with the glyphs, your key answers with the same note ---
var _call := {}                      # {by, notes, next, t}: the phrase being sung

func _call_starts(ev: Dictionary, state: Dictionary) -> void:
	var count := 3
	for n in state.get("nests", []):
		if int(n.id) == int(ev.target):
			count = int(n.call_n)
	var notes: Array = []
	for j in count:
		notes.append((int(ev.value) >> (2 * j)) & 3)
	_call = {"by": int(ev.by), "notes": notes, "next": 0, "t": 0.0}

func _call_sings(dt: float) -> void:
	if _call.is_empty() or get_tree().paused:
		return
	var k := int(_call.next)
	if k >= _call.notes.size():
		_call = {}
		return
	if float(_call.t) >= k * ui.petals.CallNotes.STEP_S:
		_sound_note(int(_call.notes[k]), int(_call.by))
		_call.next = k + 1
	_call.t += dt

## The key pressed for the leader's call: its own note, or the sour one when the call asks for another. The leader stops singing: it is your turn.
func _answer_sounds(key: int) -> void:
	for n in stage.cur.get("nests", []):
		if int(n.get("singer", n.get("leader", -1))) == selected_id and int(n.get("call_n", 0)) > 0 and int(n.scatter_t) == 0 and int(n.call_i) < int(n.call_n):
			_call = {}
			_sound_note(key if int(n.call[int(n.call_i)]) == key else -1, 0)
			return

func _sound_note(key: int, who: int) -> void:
	var audio = get_tree().root.get_node_or_null("Audio")
	if audio != null:
		audio.call_note(key, _target_pos(stage.cur, who))

func _herd_leader(id: int) -> bool:
	for n in stage.cur.get("nests", []):
		if str(n.kind) == "grazer" and id in [int(n.leader), int(n.get("singer", n.leader))]:
			return true
	return false

## Befriend creature `id`, from any input that names one (Tab, the mode ring, keys 1-4, a map icon): the same as B and a click on it.
func start_social(id: int) -> bool:
	var why := social_blocker(id)
	if why != "":
		say(why, id)
		return false
	if duel.has_song(id) and _flat_dist(id) <= duel.ENGAGE_M:
		return duel.begin(id)
	if verb != Modes.BEFRIEND:
		verb = Modes.BEFRIEND
		ui.verb_bar.arm(verb)
	return lock_target(id)

# The ring only changes the hotbar for a creature with skills; one that sings has no hotbar, so there the choice is the start.
func _on_ring_chosen(mode: StringName) -> void:
	if mode != Modes.BEFRIEND or selected_id <= 0:
		return
	var why := social_blocker(selected_id)
	if why != "":
		say(why, selected_id)
	elif duel.has_song(selected_id):
		start_social(selected_id)
	else:
		_say_herd(selected_id)

# Tab with a creature picked goes to that one; with none, to the nearest singer.
func _on_song_key(id: int) -> void:
	if id > 0:
		start_social(id)
	else:
		say("soc_nobody")

func is_mate(id: int) -> bool:
	return id > 0 and id < stage.cur.entities.size() and bool(stage.cur.entities[id].get("family", false))

## A click with B armed that found nobody to befriend: a dead, asleep or far creature, or scenery that looks alive. True when it said so (the click is used).
func social_miss(mouse: Vector2) -> bool:
	if verb != Modes.BEFRIEND or Game.camera == null:
		return false
	var cam: Camera3D = Game.camera
	var from := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	var cands: Array = []
	for id in range(1, stage.cur.entities.size()):
		var e: Dictionary = stage.cur.entities[id]
		var a := _anchor(id)
		if not a.is_empty() and not bool(e.get("hidden", false)) and (bool(e.get("dead", false)) or _flat_dist(id) > SOCIAL_FAR) and _drawn(id, a, cam):
			cands.append({"id": id, "feet": a.pos, "height": a.height})
	var best: int = Pointer.pick_screen(mouse, cands, func(w: Vector3) -> Variant: return null if cam.is_position_behind(w) else cam.unproject_position(w), Style.u(20.0))
	if best > 0:
		say(social_blocker(best), best)
		return true
	var scenery := scenery_at(from, dir)
	say(scenery)
	return scenery != ""

const BELL_R := 3.0               # metres round a sea bell / a bird that a click counts as "on it"
const BIRD_R := 1.0

## The line for the ambient animal under this ray (a sea bell, a bird), or "". They are drawings, not creatures of the world: nothing can be sent to them.
func scenery_at(from: Vector3, dir: Vector3) -> String:
	var hit = Pointer.march(from, dir, Callable(Game, "visual_ground"))
	var reach: float = 1e9 if hit == null else from.distance_to(hit) + BELL_R
	var fauna = island.get_node_or_null("RadialFauna")
	if fauna != null:
		for a in fauna.animals:
			if a.creature.visible and _ray_near(from, dir, a.creature.global_position + Vector3(0, 1.0, 0), BELL_R, reach):
				return "soc_sea_bell"
	var fliers = island.get_node_or_null("Fliers")
	if fliers != null:
		for b in fliers.birds:
			if _ray_near(from, dir, b.pos, BIRD_R, reach):
				return "soc_bird"
	return ""

static func _ray_near(from: Vector3, dir: Vector3, p: Vector3, r: float, reach: float) -> bool:
	var along := (p - from).dot(dir)
	return along > 0.0 and along < minf(reach, 250.0) and (from + dir * along).distance_to(p) <= r

# The pursuit's one step: social_reach.gd walks there or says it cannot. Returns the order, or null when the walk is over.
func _pursuit_blocked(id: int) -> bool:
	var why := social_blocker(id)
	if why == "" or why == "soc_friend":
		return false
	say(why, id)
	return true

func _pursue(st: Dictionary, s: Dictionary) -> Variant:
	var pu: Dictionary = _pursuit
	var pid: int = pu.id
	var singing: bool = pu.then is String and pu.then == "song"
	var stop: float = pu.stop
	if not pu.has("walk"):
		pu["walk"] = Reach.new(pid)
	var r: Dictionary = pu.walk.step(stage.world, st, _flat_dist(pid) - float(st.entities[pid].get("radius_cm", 60)) * 0.01, stop)
	if r.has("order"):
		if int(r.order.verb) == Reach.V_WAIT or int(r.order.verb) == Reach.V_KEEP:
			return r.order
		var o: Dictionary = r.order
		# running at the herd scatters it (cp_stage_grazer_danger), and running at a singer scares it (stage_song.c): the last metres are a walk
		var herd := _herd_note(pid) != ""
		o["run"] = 0 if herd else _run_key(s)
		return _walk_unless_run(o, herd or (singing and _flat_dist(pid) < SONG_STOP + 2.0))
	_pursuit = null
	if r.has("fail"):
		# as near as it gets. A creature with a song can still come to you, if it is in earshot
		if singing and str(r.fail) == "soc_cant_reach" and _flat_dist(pid) <= duel.ENGAGE_M and not pu.get("again", false):
			duel.begin(pid)
			_song_retry = true
		else:
			say(str(r.fail), pid)
		return {"verb": V_WAIT}
	if singing:
		duel.begin(pid)
		_song_retry = bool(pu.get("again", false))
	elif pu.then is Dictionary:
		social_order(pu.then.verb, pid, int(pu.then.move))
		_pending_social["again"] = true
	elif pu.then == "observe":
		social_order("observe", pid, 0)
	if singing or _herd_note(pid) != "":
		_settle = SETTLE_TICKS
		return {"verb": V_WAIT, "walk": 1}
	return null

var _settle := 0                  # the walk gait is held this many ticks after a slow walk ends: one tick at the default gait (a run) this near scares a singer and scatters the herd
const SETTLE_TICKS := 6           # STARTING VALUE: from 1.8 m/s to a stop; checked by social_any_test (the herd stays)
var _song_retry := false          # this duel already walked up once: the next silence is an answer
var _song_idle := 0
var _song_best := INF
var _skill_still := 0
const SKILL_CHASE_TICKS := 40     # STARTING VALUE: C walks after one that walks away just as fast for this long before social_reach takes over; checked by social_any_test

# The song screen is open and nobody sings (the creature cannot come, turned on you, or was taken by another): walk closer once, then say so and close it.
func _watch_song(st: Dictionary) -> void:
	var id: int = duel.target
	if not duel.want or id <= 0 or id >= st.entities.size() or duel.ending() or bool(st.entities[id].get("bonded", false)):
		_song_idle = 0
		_song_best = INF
		return
	var song: Dictionary = st.get("song", {})
	var d := _flat_dist(id)
	if (str(song.get("phase", "idle")) != "idle" and int(song.get("singer", 0)) == id) or d < _song_best - 0.3:
		_song_idle = 0
		_song_best = d
		return
	_song_idle += 1
	if _song_idle < SONG_IDLE_TICKS:
		return
	_song_idle = 0
	_song_best = INF
	duel.leave()
	var why := social_blocker(id)
	if why == "" and not _song_retry:
		if verb != Modes.BEFRIEND:
			verb = Modes.BEFRIEND
			ui.verb_bar.arm(verb)
		if lock_target(id) and _pursuit != null:
			_pursuit.stop = SONG_NEAR
			_pursuit["again"] = true
		return
	_song_retry = false
	say(why if why != "" else "soc_no_song", id)

# C walks a skill or a gift in along a straight line, for ever: when that stands still, social_reach takes the walk and the order goes out again after it.
func _watch_skill(st: Dictionary, ps: Dictionary) -> bool:
	if int(ps.verb) != 11 and int(ps.verb) != 12:
		return false
	var walking: bool = int(st.social.action.verb) == 0 and float(st.entities[0].speed) < 0.2 and not bool(st.player.falling)
	_skill_still = _skill_still + 1 if walking else 0
	var d := _flat_dist(int(ps.target))
	if int(st.social.action.verb) != 0 or d < float(ps.get("best", INF)) - Reach.GAIN_M:
		ps["best"] = d
		ps["best_t"] = int(st.tick)
	if _skill_still < Reach.STALL_TICKS and int(st.tick) - int(ps.get("best_t", st.tick)) < SKILL_CHASE_TICKS:
		return false
	_skill_still = 0
	_pending_social = null
	if ps.get("again", false):
		say("soc_cant_reach", int(ps.target))
	else:
		_pursuit = {"id": int(ps.target), "stop": 2.0 if int(ps.verb) == 12 else 3.4, "then": {"verb": "gift" if int(ps.verb) == 12 else "befriend", "move": int(ps.move)}}
	return true

func relation_of(id: int) -> String:
	var e: Dictionary = stage.cur.entities[id]
	if bool(e.get("dead", false)):
		return Strings.t("remains")
	if bool(e.get("hostile", false)):
		return Strings.t("rel_hostile")
	if int(e.get("relationship", 0)) >= 2 or bool(e.get("bonded", false)):
		return Strings.t("rel_friendly")
	var sp: Dictionary = species[e.species] if e.species >= 0 and e.species < species.size() else {}
	if JournalModel.diet_of(sp, int(e.species)) == 0:
		return Strings.t("rel_prey")
	return Strings.t("rel_neutral_mark")

func _hint_of(mode: StringName) -> String:
	match mode:
		Modes.BEFRIEND:
			if social_blocker(locked_id) != "":
				return ""                   # it cannot be sung to now: no keys to offer (the answer line says why)
			return Strings.t("hint_song" if duel.has_song(locked_id) else "hint_beat")
		Modes.OBSERVE:
			return Strings.t("hint_observe")
		Modes.INTIMIDATE:
			return Strings.t("hint_intimidate")
	return ""

func _sync_marker() -> void:
	if locked_id <= 0 or locked_id >= stage.cur.entities.size():
		return
	ui.marker.set_lock(locked_id, verb, str(ui.selected.get("name", "")), relation_of(locked_id), _hint_of(verb))

func _verb_hover() -> void:
	if ui == null or stage == null or stage.cur.is_empty():
		return
	var want := -1
	var hover_verb: StringName = verb
	if pf.enabled and verb == Modes.NONE and not Game.movement_blocked() and not ui.paused:
		var foe := pointer_pick_foe(get_viewport().get_mouse_position())
		if foe > 0:
			hover_id = foe
			ui.marker.set_hover(foe, Modes.ATTACK, foe_hover_label(foe))      # pointer-5: the strength word
			Input.set_default_cursor_shape(Input.CURSOR_CROSS)
			return
	if verb != Modes.NONE and not Game.movement_blocked() and not ui.paused:
		want = pick_for_verb(get_viewport().get_mouse_position())
	elif verb == Modes.NONE and not Game.movement_blocked() and not ui.paused:
		# A65: with no verb armed, an edible body under the mouse offers "eat" (a click walks there and eats)
		want = pick_for_verb(get_viewport().get_mouse_position(), Modes.EAT)
		if want > 0 and not _edible(want):
			want = -1
		hover_verb = Modes.EAT
	hover_id = want
	if hover_id > 0 and hover_id != locked_id:
		ui.marker.set_hover(hover_id, hover_verb, str(info_for(hover_id).name))
		if verb == Modes.NONE:
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	else:
		ui.marker.set_hover(-1, Modes.NONE, "")
		if verb == Modes.NONE:
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)

# Select first, then choose: picking a mode only changes the hotbar; nothing is ordered until an ability key (1-4) is pressed.
func _on_mode(mode: StringName) -> void:
	island.ui_mode = mode
	_pending_social = null

func _on_ability(index: int, ability: Dictionary) -> void:
	_last_pressed = index
	if selected_id <= 0 and stage.cur.active >= 0 and ui.mode == Modes.ATTACK:
		selected_id = stage.cur.active + 1
	if selected_id <= 0:
		return
	if ui.mode == Modes.ATTACK:
		_attack(index)
		return
	var verb: String = Modes.VERBS[ui.mode]
	var move := 0
	if verb == "befriend":
		var why := social_blocker(selected_id)
		if why == "" and _herd_leader(selected_id):
			why = _herd_note(selected_id)
			if why == "soc_herd_wait" and _herd_calls(selected_id):
				why = ""                   # it is calling: the key is the answer
		if why != "" and why != "soc_friend":      # a friend with no song still enjoys the skills
			say(why, selected_id)
			return
	if verb == "befriend" and duel.has_song(selected_id):
		start_social(selected_id)          # a creature that sings: the song duel, not the 1-4 beat
		return
	if verb == "befriend":
		_answer_sounds(index)
		move = index                       # sing, dance, charm, pose = CP_SOC_*
	elif verb == "intimidate":
		_style = str(ability.get("id", "roar"))
	social_order(verb, selected_id, move)

# A C2 social order: sent once, then the C world keeps it (walking into range, performing, finishing) until another
# order replaces it; the UI only has to stop re-sending and say why when C refuses.
func social_order(verb: String, target: int, move: int = 0) -> void:
	_pending_attack = null
	_pending_social = {"verb": int(Modes.VERB_NUMBERS[verb]), "target": target, "move": move, "sent": false}
	player_input.clear_destination()
	attack_orders.append({"tick": stage.cur.tick, "order": "%s #%d %d" % [verb, target, move]})

func give_gift() -> void:
	if selected_id <= 0:
		return
	for n in stage.cur.get("nests", []):
		if int(n.get("leader", -1)) == selected_id and bool(n.get("carried_reed", false)):
			social_order("gift", selected_id, 0)
			return
	var items: Array = stage.cur.social.items
	if int(items[_gift]) <= 0:
		ui.petals.refuse(4)
		say("err_no_item")
		return
	social_order("gift", selected_id, _gift)

func cycle_gift() -> void:
	var items: Array = stage.cur.social.items
	for k in 4:
		_gift = (_gift + 1) % 4
		if int(items[_gift]) > 0:
			break
	ui.set_gift(_gift, int(items[_gift]))

# Keys 1-4 fire the move in loadout slot `index` (A21), not a fixed move: the hotbar entry carries the C move id.
func _attack(index: int) -> void:
	var list: Array = ui.abilities if not ui.abilities.is_empty() else Modes.abilities_for(Modes.ATTACK)
	if index < 0 or index >= list.size() or bool(list[index].get("empty", false)):
		return
	var move_id := str(list[index].id)
	var move: int = int(list[index].move) if list[index].has("move") else MOVE_IDS.find(move_id)
	if move < 0:
		return
	var ent: Dictionary = stage.cur.entities[selected_id] if selected_id < stage.cur.entities.size() else {}
	if ent.is_empty() or ent.dead:
		return
	var chain := false
	if move == MOVE_BITE and chain_open():
		move = MOVE_PECK
		move_id = MOVE_IDS[MOVE_PECK]
		chain = true
	_pending_attack = {"target": selected_id, "move": move, "chain": chain, "tick": int(stage.cur.tick), "t0": Time.get_ticks_msec(), "key": "ability_%d" % (index + 1)}
	player_input.clear_destination()
	attack_orders.append({"tick": stage.cur.tick, "order": "attack #%d %s" % [selected_id, move_id]})

## True when our bite connected within the last CHAIN_TICKS ticks and the peck is in the loadout.
func chain_open() -> bool:
	if int(stage.cur.tick) - _bite_hit_tick > CHAIN_TICKS:
		return false
	for a in ui.abilities:
		if int(a.get("move", -1)) == MOVE_PECK and not bool(a.get("empty", false)):
			return true
	return false

# --- loadout (A21) --------------------------------------------------------------

# The order goes to the C world like any other input (one tick, logged and replayed); C answers not_at_nest,
# in_fight, not_known, unknown_move. `slot` is 0..3 (key - 1), `move` a move id or -1 to empty the slot.
func assign_loadout(slot: int, move: int) -> void:
	var lo: Dictionary = stage.cur.loadout
	if not bool(lo.can_edit):
		_refuse(-13)
		return
	stage.queue_order({"verb": V_LOADOUT, "target": slot + 1, "move": move})
	attack_orders.append({"tick": stage.cur.tick, "order": "loadout %d %s" % [slot + 1, MOVE_IDS[move] if move >= 0 else "none"]})

func toggle_loadout_panel() -> void:
	var lo: Dictionary = stage.cur.loadout
	if not ui.loadout_panel.visible_open and not bool(lo.can_edit):
		_refuse(-13)
		return
	ui.loadout_panel.refresh(lo)
	ui.loadout_panel.toggle()

# The hotbar of Attack mode: the slots of the C loadout, each with the role colour and its cooldown sweep.
func _loadout_abilities(lo: Dictionary) -> Array:
	var out: Array = []
	for i in 4:
		var id := int(lo.slots[i])
		if id < 0 or id >= _moves.size():
			out.append({"id": "", "name": "-", "empty": true, "enabled": false, "move": -1})
			continue
		var m: Dictionary = _moves[id]
		var shown: String = MOVE_NAMES[id] if id < MOVE_NAMES.size() else str(m.name).replace("_", " ").capitalize()
		for a in Modes.ABILITIES[Modes.ATTACK]:
			if a.id == m.name:
				shown = str(a.name)
		if Modes.EXTRA_MOVES.has(str(m.name)):
			shown = str(Modes.EXTRA_MOVES[str(m.name)])
		out.append({"id": str(m.name), "name": shown, "move": id, "role": str(m.role_name), "stamina": int(m.stamina),
			"cooldown": int(m.cooldown)})
	return out

# What keeps each ready slot from firing: "stamina" when the player has less than the move costs (the cost in the move table;
# C may add modifiers, so this is a hint and C stays the judge). "range" is fed by whoever knows the reach (none yet).
func _slot_conditions(state: Dictionary, abilities: Array) -> Array:
	var out := []
	var have := int(state.entities[0].stamina) if state.entities.size() > 0 else 0
	for a in abilities:
		var cost := int(a.get("stamina", 0))
		out.append("stamina" if not bool(a.get("empty", false)) and cost > 0 and have < cost else "")
	return out

func _cooldown_fractions(state: Dictionary, abilities: Array) -> Array:
	var fracs := []
	var left: Array = state.get("loadout", {}).get("cooldowns", [])
	for f in state.combat.fighters:
		if int(f.world_id) == 0:
			left = f.get("cooldowns", [])
	for a in abilities:
		var mv := int(a.get("move", -1))
		var total := int(a.get("cooldown", 0))
		fracs.append(0.0 if mv < 0 or total <= 0 or mv >= left.size() else clampf(float(left[mv]) / float(total), 0.0, 1.0))
	return fracs

# Replaces PlayerInput.sample as the input provider of the stage. As in web/stage/simulation.js action():
# a pending attack is sent every tick (the C verb only lasts while it is re-issued) until movement keys or a
# click-to-walk replace it, the target dies or the fight ends; guard and dodge are one tick each.
func provide() -> Dictionary:
	var o := _next_order()
	if int(o.get("verb", 0)) == V_ATTACK and int(o.get("move", -1)) in [MOVE_BITE, MOVE_PECK]:
		_bite_tick = int(stage.cur.tick)
	return o

func _next_order() -> Dictionary:
	var s: Dictionary = player_input.sample()
	if duel.want:
		# song mode: you stand planted (WASD does nothing, so you never stumble into the creature); Shift or Ctrl leaves it and runs, which scares it
		_pursuit = null
		_pending_social = null
		_pending_attack = null
		if _run_key(s) != 0 or Input.is_key_pressed(KEY_CTRL):
			duel.leave()
		return {"verb": V_WAIT, "walk": 1}
	if s.verb == 3 or s.verb == 2:
		_pending_attack = null
	var st: Dictionary = stage.cur
	if int(st.get("parts", {}).get("inspecting", 0)) != 0 and s.verb != 2 and s.verb != 3:
		return {"verb": 0}
	var active: bool = st.active >= 0
	if _was_active and not active:
		_pending_attack = null
	_was_active = active
	if not _queue.is_empty():
		var q: Dictionary = _queue.pop_front()
		if int(q.verb) == PointerFight.V_DASH:
			_dash_tick = int(st.tick)
			_dash_level = int(q.get("dir", 0))
		return q
	if _oneshot != null:
		var o: Dictionary = _oneshot
		_oneshot = null
		if int(o.verb) == V_ATTACK:
			_bite_click_tick = int(st.tick)          # the one-shot bite is the click on a mound (island._click_nest)
			_mound_next = maxi(_mound_next, int(st.tick) + MOUND_RETRY_TICKS)
		return o
	if _mound >= 0:
		var mo = _mound_order(st, s, active)
		if mo != null:
			return mo
	if _pending_social != null:
		var ps: Dictionary = _pending_social
		var gone: bool = ps.target >= st.entities.size() or active
		if s.verb == 3 or s.verb == 2 or gone:
			_pending_social = null        # keys or a click on the ground replace it; so does a fight
		elif not ps.sent:
			ps.sent = true
			_pending_sent_tick = int(st.tick)
			# befriending does not charge by default: it walks up unless a sprint / run key is held, which runs it (playtest 4f8fe4)
			return _walk_unless_run({"verb": ps.verb, "target": ps.target, "move": ps.move, "run": _run_key(s)}, true)
		elif int(st.order.verb) == ps.verb:
			if _watch_skill(st, ps):
				return {"verb": V_WAIT}
			return _walk_unless_run({"verb": 0, "run": _run_key(s)}, true)            # still running in C: keep it (WAIT would cancel it); Shift still latches / releases the run
		else:
			_pending_social = null        # finished or rejected
	if _pending_attack != null and active and st.get("combat", {}).has("roster"):
		var t0: int = _pending_attack.target
		if t0 != int(st.active) + 1 and (t0 >= st.entities.size() or bool(st.entities[t0].dead) or not in_roster(st, t0)):
			_pending_attack.target = int(st.active) + 1       # CR-1: the locked foe fell or left; the held attack goes on with the foe the lock passed to
	if _pending_attack != null:
		var tgt: int = _pending_attack.target
		if tgt >= st.entities.size() or st.entities[tgt].dead or (active and st.active + 1 != tgt and not in_roster(st, tgt)):
			_pending_attack = null
		else:
			if _pending_attack.get("chain", false) and int(st.tick) - int(_pending_attack.get("tick", 0)) > CHAIN_TICKS + 4:
				_pending_attack.move = MOVE_BITE          # the chained peck was never thrown: back to the bite
				_pending_attack.chain = false
			var order := {"verb": V_ATTACK, "target": tgt, "move": _pending_attack.move, "run": _run_key(s)}
			if not active:
				# The approach to a strike runs by default (playtest 51d0b8, 4f8fe4) with the run latch: the same gait as the sprint key
				# (motion.sprint_k), C drops the latch the moment the fight starts, and it costs run_stamina. The sprint FLAG is not sent:
				# it drains the fighter's own stamina, and a hunter that sprinted in arrives empty and never lands a blow (the e2e bot,
				# which holds both keys, lost its first fight that way). So holding Shift or the sprint key changes nothing here: both run.
				order["run"] = 1
			if int(_pending_attack.move) == MOVE_SPIT:
				# A74/A69: tap = the jet (the lob from far), hold the key = the charged glob (the charged lob). Set B (A75): the glob without holding.
				if not _pending_attack.has("hold"):
					var held := Time.get_ticks_msec() - int(_pending_attack.get("t0", 0))
					var down: bool = Input.is_action_pressed(str(_pending_attack.get("key", "ability_1")))
					if ActionClock.attack_set == "b":
						_pending_attack["hold"] = 1
					elif down and held < HOLD_MS:
						return {"verb": 0}            # still charging
					else:
						_pending_attack["hold"] = 1 if (down and held >= HOLD_MS) else 0
				order["dir"] = int(_pending_attack["hold"])      # ATTACK carries the hold in `dir` (logged as is)
			if int(_pending_attack.move) == MOVE_ROAR:
				order["dir"] = 1 if ActionClock.attack_set == "b" else 0  # A75: persisted by C as vhold/mhold
			return order
	if _pursuit != null:
		var pu: Dictionary = _pursuit
		var pid: int = pu.id
		if s.verb == 3 or s.verb == 2 or active or not _valid_for(verb, pid):
			_pursuit = null                 # keys, a click-walk or a fight cancel the pursuit (the lock stays)
			if s.verb != 3 and s.verb != 2 and verb == Modes.BEFRIEND:
				say(social_blocker(pid), pid)        # it was not the player who gave up: a fight began, it died, it fell asleep
		elif verb == Modes.BEFRIEND and _pursuit_blocked(pid):
			_pursuit = null                 # it turned on you on the way
			return {"verb": V_WAIT}
		else:
			var o = _pursue(st, s)
			return s if o == null else o
	if int(s.verb) == V_WAIT and not active and int(st.order.verb) == V_ATTACK and int(st.order.target) > 0:
		return _walk_unless_run({"verb": 0, "run": _run_key(s)}, false)      # on the way to bite the mound (hostile review 2) or to run the thief down (A263.2): standing by must not cancel it, or one click moves you one tick
	if _settle > 0:
		_settle -= 1
		if int(s.verb) == V_WAIT and int(s.get("run", 0)) == 0:
			s["walk"] = 1
	return s

func _walk_unless_run(o: Dictionary, slow_default: bool) -> Dictionary:
	# CP_STAGE_VERSION 5: the default gait is a run. An approach to befriend walks (the slow-approach beat) unless Shift sprints it; any approach
	# also walks while Alt is held. The attack approach always sprints (it sets run 1 itself).
	if int(o.get("run", 0)) == 0 and (slow_default or player_input.walk_held()):
		o["walk"] = 1
	return o

# The run latch an approach order carries: Shift (run, already in the sampled input) or the sprint key. Both are the same gait in C
# (the C sprint latch); the sprint FLAG is not used for approaches because it drains the fighter's own stamina into a fight.
func _run_key(sampled: Dictionary) -> int:
	return 1 if (int(sampled.get("run", 0)) != 0 or player_input.sprint_held()) else 0

# --- selection ------------------------------------------------------------------

# The rendered position and height of a creature (the host node), for the ring and the signs anchored to it.
func _anchor(id: int) -> Dictionary:
	if not island.hosts.has(id):
		return {}
	var h = island.hosts[id]
	var p: Vector3 = h.global_position
	p.y = Game.ground(p.x, p.z)
	var ent: Dictionary = stage.cur.entities[id] if id < stage.cur.entities.size() else {}
	return {"pos": p, "height": h.height() * (0.45 if bool(ent.get("dead", false)) else 1.0), "radius": maxf(0.6, float(ent.get("radius_cm", 60)) * 0.01) * 1.25}

# Old ones on the info card: an explicit list of species names until the C old-one flag exists (AT-1). Never guessed from size.
# TODO(AT-1): read the flag from the wild record.
const OLD_ONE_SPECIES := ["Coloso"]

# Seed of the known facts (AT-3 part 1; the C rules of part 2 replace it): the player sees and hears what the creatures near them do.
func _learn_facts(state: Dictionary, dt: float) -> void:
	var p: Dictionary = state.entities[0]
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for i in range(1, state.entities.size()):
		var e: Dictionary = state.entities[i]
		if bool(e.get("dead", false)) or int(e.get("species", -1)) < 0:
			continue
		var d := Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length()
		if d > ui.facts.SEEN_M:
			continue
		if cam != null and cam.is_position_behind(Vector3(e.x, Game.ground(e.x, e.z), e.z)):
			continue
		ui.facts.see(int(e.species), d, dt)
		if bool(e.get("bonded", false)) or bool(e.get("family", false)):
			ui.facts.befriended(int(e.species))

func info_for(id: int) -> Dictionary:
	var st: Dictionary = stage.cur
	var e: Dictionary = st.entities[id]
	var sp: Dictionary = species[e.species] if e.species >= 0 and e.species < species.size() else {}
	var pos := Vector3(e.x, Game.ground(e.x, e.z), e.z)
	var h := 1.5
	if island.hosts.has(id):
		h = island.hosts[id].height()
	var cousin: Dictionary = preload("res://game/stage/lineage_session.gd").cousin(stage.world, id)
	var shown_name: String = str(sp.get("name", "Creature"))
	if not cousin.is_empty():
		shown_name = preload("res://game/stage/lineage_session.gd").shown_name(str(cousin.name))
		if shown_name == "":                 # nobody named it: it is one of the old family, with a name like theirs
			shown_name = preload("res://ui/pack_slots.gd").sibling_name(int(Game.settings.seed), id, int(e.get("cousin_generation", 0)))
	if bool(e.get("family", false)):
		shown_name = preload("res://ui/pack_slots.gd").sibling_name(int(Game.settings.seed), id, int(e.get("lineage_species_id", 0)))
	elif bool(e.get("bonded", false)) and cousin.is_empty():
		shown_name = preload("res://ui/pack_slots.gd").friend_name(int(Game.settings.seed), id)
	var soc: Dictionary = st.get("social", {})
	var carcass: bool = bool(e.get("dead", false))
	var temper := int(e.get("temperament", sp.get("temperament", 1)))
	return {"id": id, "name": shown_name, "species": shown_name, "cousin_generation": int(e.get("cousin_generation", 0)),
		"radius_m": maxf(0.6, float(e.get("radius_cm", 60)) * 0.01), "height": h, "body_pos": pos + Vector3(0, h * 0.5, 0),
		"refuses": not carcass and (int(e.get("mood", 0)) <= -20 or (temper == 2 and int(e.get("relationship", 0)) <= 0)),
		"temperament": int(e.get("temperament", sp.get("temperament", 1))) if cousin.is_empty() else int(cousin.temperament), "diet": JournalModel.diet_of(sp, int(e.species)) if cousin.is_empty() else int(cousin.diet),
		"relationship": int(e.get("relationship", 0)), "resolved": int(soc.get("resolved", 0)), "resolved_total": int(soc.get("resolved_total", 4)),
		"trust": int(e.get("trust", 0)), "mood": int(e.get("mood", 0)), "bonded": bool(e.get("bonded", false)),
		"likes": e.get("likes", []), "dislikes": e.get("dislikes", []), "beat_in": int(e.get("beat_in", 0)),
		"carcass_meat": int(e.get("meat", 0)) if carcass else -1,
		"species_id": int(e.species), "family": bool(e.get("family", false)),
		"old_one": bool(sp.get("old_one", false)) or str(sp.get("name", "")) in OLD_ONE_SPECIES,
		"hp": e.hp, "hp_max": e.hp_max, "world_pos": pos + Vector3(0, h * 1.25 if not carcass else 0.6, 0)}

func _on_clicked(id: int, _pos: Vector3) -> void:
	if id <= 0 or id >= stage.cur.entities.size():
		return
	if verb == Modes.BEFRIEND:
		if not lock_target(id):             # a map icon with B armed: the same as a click on the creature itself
			say(social_blocker(id), id)
		return
	if verb == Modes.NONE and int(stage.cur.active) < 0 and _edible(id):
		# A65 click to eat: no verb armed and an edible body: the creature walks or runs there and eats (the order verb R sends)
		ui.select(info_for(id), false)
		ui.set_mode(Modes.EAT)
		social_order("eat", id, 0)
		return
	if int(stage.cur.active) >= 0 and id == int(stage.cur.active) + 1:
		var inf := info_for(id)         # clicking the one you are fighting keeps Attack (no ring in the middle of a fight)
		inf["fight"] = true
		ui.select(inf, false)
		return
	ui.select(info_for(id), true, island.last_click)

func select_id(id: int, menu_pos: Variant = null) -> void:
	ui.select(info_for(id), true, menu_pos)

# --- world -> UI ----------------------------------------------------------------

# When C starts a fight the UI selects the attacker in Attack mode directly (no ring); UI state only, no order is sent.
func _fight_selection(state: Dictionary) -> void:
	var active: bool = int(state.active) >= 0
	if active and not _fight_prev and verb == Modes.BEFRIEND and (_pursuit != null or _pending_social != null):
		say("soc_in_fight")                 # somebody attacked while you walked up to befriend another
	if active and not _fight_prev:
		var aid := int(state.active) + 1
		if aid < state.entities.size():
			if selected_id != aid:
				var inf := info_for(aid)
				inf["fight"] = true
				ui.select(inf, false)
			elif ui.mode != Modes.ATTACK:
				ui.set_mode(Modes.ATTACK)
	elif active and state.get("combat", {}).has("roster") and selected_id != int(state.active) + 1:
		var nid := int(state.active) + 1        # CR-1: the lock moved to another foe (middle click, an attack on it, or the handover): the selection follows
		if nid < state.entities.size():
			var inf2 := info_for(nid)
			inf2["fight"] = true
			ui.select(inf2, false)
	_fight_prev = active
	ui.set_fight(active)


var _slip_hint_shown := false

## A game was loaded: what it tells is old news. A fall the player is still lying in is shown again.
func reloaded() -> void:
	var st: Dictionary = stage.cur
	last_outcome = int(st.outcome)
	_recipe_state = str(st.get("recipes", {}).get("bone_spines", {}).get("state", "unknown"))
	_eggs_alive = int(st.get("parts", {}).get("eggs", 0))
	if _dying:
		_dying = false
		ui.end_death()
	if int(st.get("respawn_ticks", 0)) > 0:
		ui.begin_death(_eggs_alive, false)
		_death_clock = 0.0
		_dying = true
		_death_gate.begin()

func _on_tick(state: Dictionary) -> void:
	_update_interact(state)
	if pack_slots != null:
		_pack_on = Game.pack_enabled() or bool(Game.settings.get("first_loop", false))
		pack_slots.refresh(state, island._genome, int(Game.settings.seed))
	if not _slip_hint_shown and bool(state.get("player", {}).get("sliding", false)):
		_slip_hint_shown = true
		ui.show_message(Strings.t("slip_hint"), "warn")
	if bool(state.get("parts", {}).get("lost", false)):
		_lineage_ended()
	var lo: Dictionary = state.get("loadout", {"slots": [0, 1, 3, 4], "known": 0, "can_edit": false})
	var key := "%s|%d" % [lo.slots, int(lo.known)]
	if key != _loadout_key:
		_loadout_key = key
		ui.set_loadout_abilities(_loadout_abilities(lo))
	ui.set_cooldowns(_cooldown_fractions(state, ui.loadout_abilities))
	ui.set_conditions(_slot_conditions(state, ui.loadout_abilities) if ui.mode == Modes.ATTACK else [])
	ui.set_loadout_available(bool(lo.can_edit))
	ui.set_nest_edit_available(bool(state.get("parts", {}).get("can_edit", false)))
	if ui.loadout_panel.visible_open:
		ui.loadout_panel.refresh(lo)
		if not bool(lo.can_edit):
			ui.loadout_panel.close_panel()       # a fight started or the player walked away from the nest
	var p: Dictionary = state.entities[0]
	var recipes: Dictionary = state.get("recipes", {})
	var meters: Dictionary = recipes.get("meters", {})
	ui.signs.calcium = int(meters.get("calcium", {}).get("value", 0))
	ui.signs.mineral = int(meters.get("mineral", {}).get("value", 0))
	var rs: String = str(recipes.get("bone_spines", {}).get("state", "unknown"))
	ui.signs.recipe_seen = rs != "unknown"
	if rs != _recipe_state:
		_recipe_state = rs
		if rs != "unknown":
			ui.show_message(Strings.t("recipe_" + rs))
	ui.set_player(player_name, p.hp, p.hp_max, p.stamina, p.stamina_max)
	var run: Dictionary = state.get("player", {})
	ui.set_run(int(run.get("stamina", 1000)), bool(run.get("running", false)))
	_fight_selection(state)
	_update_bars(state)
	_on_social(state)
	_watch_song(state)
	if pf.enabled:
		_pointer_tick(state)
	_learn_facts(state, get_process_delta_time())
	if selected_id > 0 and selected_id < state.entities.size():
		var e: Dictionary = state.entities[selected_id]
		if bool(e.dead) and int(ui.selected.get("carcass_meat", -1)) < 0:
			ui.clear_selection()             # the one you selected fell: its ring breaks; the carcass can be selected next
			island.ground_marks.break_ring()
		elif (e.dead and int(e.get("meat", 0)) <= 0) or Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length() > (160.0 if selected_id == locked_id else 60.0):
			if selected_id == locked_id and verb == Modes.BEFRIEND and not bool(e.dead):
				say("soc_too_far", selected_id)
			ui.clear_selection()
		else:
			var inf := info_for(selected_id)
			inf.erase("id")
			ui.update_target(inf)
			if selected_id == locked_id:
				_sync_marker()
	# the enemy's wind-up tell
	var tell := -1.0
	var label := ""
	for f in state.combat.fighters:
		if int(f.world_id) == int(state.active) + 1 and f.phase == 1:   # the wild one's wind-up, not a friend's
			tell = clampf(float(f.phase_tick) / maxf(float(f.phase_length), 1.0), 0.0, 1.0)
			label = MOVE_NAMES[f.move] if f.move >= 0 and f.move < MOVE_NAMES.size() else ""
	ui.set_windup(tell, label)
	_update_aim_marks(state)
	_update_world_signs(state)
	if state.outcome != last_outcome:
		last_outcome = state.outcome
		match state.outcome:
			1:
				pass          # won: the foe falls and its DNA flies to you
			2:
				if pf.enabled:
					ui.show_moment(PointerFeel.defeat_text(defeat_reason(state)))       # A233.1: losing tells you why, one reason from the fight (pointer mode only)
				var eggs := int(state.get("parts", {}).get("eggs", 0))
				ui.begin_death(eggs, eggs < _eggs_alive)
				_death_clock = 0.0
				_dying = true
				_death_gate.begin()
			3:
				pass          # the wild creature goes home: its ring fades as it leaves, no text
	if not _dying and int(state.get("respawn_ticks", 0)) == 0:
		_eggs_alive = int(state.get("parts", {}).get("eggs", 0))

func _entity_pos(state: Dictionary, fighter: int) -> Vector3:
	var id: int = 0 if fighter == 0 else int(state.active) + 1
	if id >= state.entities.size():
		id = 0
	var e: Dictionary = state.entities[id]
	return Vector3(e.x, Game.ground(e.x, e.z), e.z)

func _on_events(events: Array) -> void:
	var state: Dictionary = stage.cur
	var audio = get_tree().root.get_node_or_null("Audio")
	for ev in events:
		var at := _entity_pos(state, int(ev.b))
		if int(ev.type) == 1 and int(ev.move) in [9, 13]:
			_darts(_entity_pos(state, int(ev.a)) + Vector3.UP, at + Vector3.UP)
		var radius := 60.0
		var vid: int = 0 if ev.b == 0 else int(state.active) + 1
		if vid < state.entities.size():
			radius = float(state.entities[vid].get("radius_cm", 60))
		if int(ev.type) == 1 and int(ev.a) == 0:
			if int(ev.move) == MOVE_BITE:
				_bite_hit_tick = int(state.tick)
			elif int(ev.move) == MOVE_PECK and _pending_attack != null and _pending_attack.get("chain", false):
				_pending_attack.move = MOVE_BITE          # the chain is done: the standing attack goes back to the bite
				_pending_attack.chain = false
		match int(ev.type):
			1:
				if pf.enabled:
					_pointer_hit(ev, state, audio)
				else:
					ui.show_damage(at + Vector3(0, 2.2, 0), ev.amount, ev.b == 0)
				if ev.b == 0:
					ui.flash("hit")
					island.ground_marks.windup_hit()
				else:
					island.ground_marks.hit(0.0)
			2, 3:
				if ev.b == 0:
					ui.flash("guard")
			4:
				if ev.b == 0:
					ui.flash("dodge")
		if audio != null and not (pf.enabled and int(ev.type) == 1 and _pointer_heavy_sound):
			audio.combat_event(int(ev.type), at, radius)      # pointer mode: a heavy hit played its own cue instead (see _pointer_hit)
		_pointer_heavy_sound = false

# err "" = success: show `ok_text`; otherwise the error sentence as a warning.
func _toast(err: String, ok_text: String) -> void:
	if err == "":
		ui.show_message(ok_text, "info")
		ui.set_paused(false)
	else:
		ui.show_message(err, "warn")

# The field journal reads the latest world state when it opens (ui/journal_model.gd says what each page reads); the world
# waits while the book is open, as it does behind the menu.
var _parts_catalogue: Array = []

func _journal_model() -> Dictionary:
	if _parts_catalogue.is_empty():
		_parts_catalogue = Profile.load_json("res://game/data/parts.json").get("parts", [])
	var model: Dictionary = JournalModel.build(stage.cur, species, _chains, _parts_catalogue)
	model["plants"] = island.plant_rows()
	model["tasks"] = island.first_quest.task_rows() if island.first_quest != null else []
	return model

# A plant was watched long enough: the whisper and the journal page (the plants themselves are saved with the game).
func plant_noticed(id: String) -> void:
	for r in preload("res://game/island/flora_placement.gd").recipes():
		if String(r.id) == id:
			ui.show_message(Strings.t("plant_new", [String(r.name.get("es" if Strings.language() == "es" else "en", id))]), "info")
			return

func _on_journal_toggled(open: bool) -> void:
	stage.process_mode = Node.PROCESS_MODE_DISABLED if open or ui.paused else Node.PROCESS_MODE_INHERIT

func _on_pause(paused: bool) -> void:
	if paused and pf.enabled:
		pf.cancel()                       # a held bite charge is released, never left holding the core's auto-bite
		island.pointer_restore()          # and the kill slow motion never outlives the pause
	stage.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	# the whole island stands still, not only the C world: bodies, camera, song, clouds, this node. The HUD (and the tree, lineage_controller.gd) goes on.
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	island.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	Game.paused_ui = paused
	Game.modal_open = paused or Game.modal_open
	pack_slots.visible = pack_slots.visible and not paused

# --- per frame ------------------------------------------------------------------

func _process(dt: float) -> void:
	if not FrameProfile.enabled:
		_profile__process(dt)
		return
	FrameProfile.begin()
	_profile__process(dt)
	FrameProfile.end(&"stage UI/audio")

func _profile__process(dt: float) -> void:
	_call_sings(dt)
	ui.marker.calm = locked_id > 0 and int(stage.cur.get("active", -1)) < 0 and _herd_calls(locked_id)      # review-feel F6: the notes over the skill keys say the rest
	_verb_hover()
	pack_slots.visible = _pack_on and not (ui.paused or ui.journal.open or ui.stub.open or ui.end_card.open or _lineage_end != null)      # a menu is read alone
	if _dying:
		_death_clock += dt
		if _death_clock > 2.6:
			_dying = false
			ui.end_death()
	Game.journal_open = ui.journal.open
	Game.modal_open = ui.paused or ui.journal.open or ui.loadout_panel.visible_open     # the ring is not modal: WASD keeps walking
	Game.radial_open = ui.ring.visible
	Game.paused_ui = ui.paused
	var audio = get_tree().root.get_node_or_null("Audio")
	if audio == null or island.player_pos == Vector3.INF:
		return
	if not _ambience_started and Input.is_anything_pressed():
		audio.start_ambience()
		_ambience_started = true
	var pos: Vector3 = island.player_pos
	var n: Vector3 = Game.data.normal(pos.x, pos.z)
	_slope = sqrt(maxf(1.0 - n.y * n.y, 0.0)) / maxf(n.y, 0.05)
	var speed: float = stage.cur.entities[0].speed
	audio.update_ambience(pos, pos.y - float(Game.terrain.get("params", {}).get("valley_floor_m", 42.0)) + 5.0, _slope, speed)

func on_footfall(id: int, pos: Vector3, speed: float) -> void:
	var audio = get_tree().root.get_node_or_null("Audio")
	if audio == null:
		return
	var radius := 60.0
	if id < stage.cur.entities.size():
		radius = float(stage.cur.entities[id].get("radius_cm", 60))
	if id == 0 or (pos - island.player_pos).length() < 40.0:
		audio.footstep(pos, speed, radius)

# --- C2: social state and events -> HUD ---------------------------------------------------------

const EV_SKILL := 10
const EV_GIFT := 11
const EV_BOND_MADE := 12
const EV_BOND_BROKEN := 13
const EV_SPECIES_RESOLVED := 14
const EV_DNA := 15
const EV_OBSERVE := 16
const EV_CHAIN_DONE := 17
const EV_INTIMIDATE := 18
const EV_CANCELLED := 19
const EV_EAT := 20
const DNA_SOURCES := ["kill", "bond", "ally", "dominate", "carcass", "exploration", "new species", "duplicate part", "fossil", "old bones", "meteor shard", "task"]

func _on_social(state: Dictionary) -> void:
	var soc: Dictionary = state.get("social", {})
	if soc.is_empty():
		return
	ui.set_meters(int(soc.dna_total), int(soc.dna_balance), int(soc.resolved), int(soc.resolved_total), int(soc.food), int(soc.food_max))
	ui.set_gift(_gift, int(soc.items[_gift]))
	for n in state.get("nests", []):
		if int(n.get("leader", -1)) == selected_id and bool(n.get("carried_reed", false)):
			ui.set_gift(0, 1) # existing plant glyph; the reed remains a C flag, not an inventory item
			break
	# rejected order: say why
	if _pending_sent_tick >= 0 and int(state.tick) == _pending_sent_tick + 1:
		_pending_sent_tick = -1
		if int(state.error) < 0:
			_refused_tick = int(state.tick)
			_refuse(int(state.error))
	ui.set_befriend_song(duel.has_song(selected_id))
	# rings around the selected creature
	var observe := -1.0
	var beat := false
	var beat_in := 0
	var trust := -1.0
	if selected_id > 0 and selected_id < state.entities.size():
		var e: Dictionary = state.entities[selected_id]
		if not bool(e.dead):
			beat = ui.mode == Modes.BEFRIEND and not duel.has_song(selected_id)     # a creature with a song has no 1-4 beat ring
			beat_in = int(e.get("beat_in", 0))
			trust = float(e.get("trust", 0)) / 100.0 if ui.mode == Modes.BEFRIEND else -1.0
			if int(soc.observe_target) == selected_id:
				observe = float(soc.observe_ticks) / maxf(float(soc.observe_ticks_max), 1.0)
		ui.set_rings(beat and not ui.marker.calm, beat_in, observe, trust, bool(e.dead))
	else:
		ui.set_rings(false, 0, -1.0, -1.0)
	# the creature performs what C is performing (animation is cosmetic, timed by the C action)
	var act: Dictionary = soc.action
	var verb := int(act.verb)
	if verb != _prev_action and verb != 0 and island.hosts.has(0):
		var layer = island.hosts[0].layer()
		if layer != null:
			var id := ""
			match verb:
				11:
					id = ["sing", "dance", "charm", "pose"][clampi(int(act.arg), 0, 3)]
				12:
					id = "gift"
				14:
					id = _style
			if id != "":
				layer.trigger(id)
	_prev_action = verb
	if pf.enabled:
		var dashing := false
		for f in state.get("combat", {}).get("fighters", []):
			if int(f.world_id) == 0:
				dashing = bool(f.get("dashing", false))
				break
		if dashing and not _was_dashing:
			island.pointer_lunge(_dash_level)         # the lunge plays while the core says the player is dashing
			var au = get_tree().root.get_node_or_null("Audio")
			if au != null:
				au.pointer_cue("dash", island.player_pos)
		_was_dashing = dashing
	for ev in state.get("route_events", []):
		if ev.type == "arrived" or _pursuit != null or (int(state.error) < 0 and _refused_tick == int(state.tick)):
			continue                                 # arriving needs no words (the move marker grows and fades); a pursuit and _refuse say their own
		elif pf.enabled and dash_refusal(str(ev.reason), int(state.tick)):
			refusal_shake = REFUSAL_SHAKE_S          # quiet: the pips shake, no toast
		elif bite_cooling(str(ev.reason), int(ev.tick)):
			if absi(int(ev.tick) - _bite_click_tick) <= 1 and island.first_loop_markers != null:
				island.first_loop_markers.refuse()   # no words: the bar over the mound pulses
		else:
			say(Strings.order_reason(str(ev.reason)))
	for ev in state.get("social_events", []):
		_social_event(ev, state)

## Pointer mode: a "blocked" route event that is the core refusing a dash (no charge, stunned, busy, or the dash flag off). Nothing else is quieted.
func dash_refusal(reason: String, tick: int) -> bool:
	if reason.begins_with("dash"):
		return true
	return _dash_tick >= 0 and tick - _dash_tick <= 2 and reason.get_slice(" (", 0) in QUIET_REFUSALS      # C says "busy (cooldown)" for a dash during a bite

## A bite ordered while the bite is cooling down. Owner, 2026-12-22 ("yes to ... the biting line"): no words for this one.
func bite_cooling(reason: String, tick: int) -> bool:
	return reason == "on_cooldown" and _bite_tick >= 0 and absi(tick - _bite_tick) <= 1

var _refused_tick := -1

# C refused an order: show it on the mark (a petal shakes, a line bumps, the ring flashes) and say why, every time (owner 2026-12-22;
# docs/godot/UI-DIEGETIC.md 7.10 had the words only twice). That stands for social refusals and the rest; for the bite's own cooldown the owner chose
# silence on 2026-12-22 (bite_cooling above).
func _refuse(code: int) -> void:
	match code:
		-25:
			ui.petals.refuse(_last_pressed)
			ui.signs.poke("calcium")
		-8, -9, -19:                       # on_cooldown, not_equipped, no_stamina
			ui.petals.refuse(_last_pressed)
			if code == -19:
				ui.signs.poke("stamina")
		-22:                               # full
			ui.signs.poke("hunger")
		-21:                               # cannot digest
			ui.petals.refuse(0)
		-15, -18:                          # refuses social play; staggered by a rival
			island.ground_marks.flash_ember()
		-13:                               # not at the nest
			ui.minimap.poke()
		-30:                               # the dash is refused (the core without T2, or no charge left): quiet, the pips show the charges
			return
	if code < 0:
		say("soc_down" if code == -14 and int(stage.cur.get("respawn_ticks", 0)) > 0 else Strings.order_reason(CporeWorld.order_error(code)))

# Per tick: the round map, the rings under whoever hunts you, the fog of death.
func _update_world_signs(state: Dictionary) -> void:
	var p: Dictionary = state.entities[0]
	var mm = ui.minimap
	mm.data = Game.data
	mm.player = Vector2(float(p.x), float(p.z))
	mm.heading = atan2(float(p.fx), -float(p.fz))
	mm.nest = island._nest
	mm.nest_sites = []
	for kind in island.first_loop_sites:
		mm.nest_sites.append({"pos": island.first_loop_sites[kind].pos, "kind": kind})
	mm.target = Vector2.INF
	if selected_id > 0 and selected_id < state.entities.size():
		var te: Dictionary = state.entities[selected_id]
		mm.target = Vector2(float(te.x), float(te.z))
		mm.target_hostile = bool(te.get("hostile", false))
	mm.fade = clampf(float(island.icons.alpha), 0.0, 1.0) if island.icons != null else 0.0
	ui.stamina_ring.map_fade = mm.fade
	mm.enabled = bool(Game.settings.get("minimap", true))
	mm.refresh()
	var hunters := []
	for i in range(1, state.entities.size()):
		var e: Dictionary = state.entities[i]
		if bool(e.get("hostile", false)) and not bool(e.dead) and Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length() < 40.0:
			hunters.append(i)
	island.ground_marks.calm = pf.enabled and int(state.active) >= 0        # A238: no ring, disc or threat ring on the ground in the pointer fight
	island.ground_marks.set_threats(hunters)

# CR-1 off-lock tells: a ring on every foe that winds up on the player without being the locked one, and a chevron on the screen edge when it is off screen.
func _update_aim_marks(state: Dictionary) -> void:
	if aim_chevrons == null:
		aim_chevrons = preload("res://ui/aim_chevrons.gd").new()
		aim_chevrons.name = "AimChevrons"
		ui.root.add_child(aim_chevrons)
		aim_chevrons.camera = Game.camera
	var list: Array = []
	if int(state.active) >= 0 and state.get("combat", {}).has("roster") and not pf.enabled:      # A238: the pointer fight reads a wind-up from the foe's body, not from a ring
		for f in state.combat.fighters:
			var id := int(f.world_id)
			if id <= 0 or id == int(state.active) + 1 or not bool(f.alive) or int(f.get("aim", -1)) != 0:
				continue
			if int(f.phase) != 1:
				continue
			var e: Dictionary = state.entities[id]
			list.append({"id": id, "world": Vector3(float(e.x), float(state.entities[0].get("y", 0.0)) + 1.0, float(e.z))})
	aim_chevrons.set_marks(list)

# Health lines (ui/creature_bars.gd): every creature that is hostile, in the fight or selected, with its distance to the player.
func _update_bars(state: Dictionary) -> void:
	var p: Dictionary = state.entities[0]
	if pf.enabled:
		ui.veil.pointer_hp = float(p.hp) / maxf(float(p.hp_max), 1.0)      # the red edge under 25 % health (veil.gd), eased
	var fighting := {}
	for f in state.combat.fighters:
		fighting[int(f.world_id)] = true
	var wounded := {}   # A108: a companion that is hurt keeps its line, in or out of a fight (names stay hidden, b8dde2)
	for c in state.get("pack", []):
		var pe: Dictionary = state.entities[int(c.id)] if int(c.id) < state.entities.size() else {}
		if not pe.is_empty() and float(pe.hp) < float(pe.hp_max) - 0.01:
			wounded[int(c.id)] = true
	var rows: Array = []
	var pointer_fight: bool = pf.enabled and int(state.active) >= 0
	ui.marker.text_off = pointer_fight or ui.info_card.active()       # the card has the name, the arrows' colour the relation, the skill keys the keys. the locked foe keeps its chevrons; its name, relation and hint are not repeated in the fight
	for i in range(1, state.entities.size()):
		var e: Dictionary = state.entities[i]
		if bool(e.dead) or (i == locked_id and ui.marker.calm):
			continue
		if pointer_fight and not fighting.has(i):
			continue        # A238: one bar per fighter. The idle hostile creatures standing around (and a selected bystander) draw none while the fight runs
		var focus: bool = fighting.has(i) or i == selected_id or wounded.has(i)
		var hostile: bool = bool(e.get("hostile", false))
		if not focus and not hostile:
			continue
		rows.append({"id": i, "hp": e.hp, "hp_max": e.hp_max, "hostile": hostile, "focus": focus,
			"dist": Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length()})
	ui.bars.set_creatures(rows)

func _target_pos(state: Dictionary, id: int) -> Vector3:
	if id <= 0 or id >= state.entities.size():
		return island.player_pos
	var e: Dictionary = state.entities[id]
	return Vector3(e.x, Game.ground(e.x, e.z) + (2.0 if not bool(e.dead) else 0.8), e.z)

func _species_name(i: int) -> String:
	return String(species[i].name) if i >= 0 and i < species.size() else "Creature"

func _darts(from: Vector3, to: Vector3) -> void:
	if from.distance_squared_to(to) < 0.01:
		return
	for k in 3:
		var dart := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 0.035
		mesh.height = 0.4
		mesh.radial_segments = 4
		dart.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Palette.BONE
		dart.material_override = material
		island.add_child(dart)
		dart.global_position = from + Vector3(float(k - 1) * 0.12, 0, 0)
		dart.look_at(to)
		dart.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		var tween := dart.create_tween()
		tween.tween_property(dart, "global_position", to, 0.18)
		tween.tween_callback(dart.queue_free)

const EV_FELL := 27

# The landing: a camera knock, a thump (a hit sound when it hurt), the damage number over the creature and the hit flash.
func _landed(drop_m: float, damage: float, state: Dictionary) -> void:
	var pl: Dictionary = state.entities[0]
	var at := Vector3(pl.x, Game.ground(pl.x, pl.z), pl.z)
	island.land_impact(clampf(damage / 40.0 + drop_m / 40.0, 0.0, 1.0))
	var audio = get_tree().root.get_node_or_null("Audio")
	if audio != null:
		if damage > 0.0:
			audio.hit(at)
		else:
			audio.play_at("step-1", at, 0.5, 0.7)
	if damage > 0.0:
		ui.show_float(at + Vector3(0, 2.2, 0), "-%d" % int(round(damage)), Palette.EMBER_HOT)
		ui.flash("hit")

var _part_table = null
## A part's name as the editor writes it, in the player's language.
func _part_name(id: String) -> String:
	if _part_table == null:
		_part_table = preload("res://studio/parts_db.gd").new()
	return _part_table.display_name(id, Strings.language()).to_lower() if _part_table.has(id) else id.replace("_", " ")

func _social_event(ev: Dictionary, state: Dictionary) -> void:
	if pf.enabled and (int(ev.type) == EV_OPENED or int(ev.type) == EV_GAVE_UP):
		_pointer_social(ev)
		return
	duel.on_event(ev)
	if int(ev.type) == 34 and int(ev.move) == 0:      # CP_STAGE_EV_NEST: a bite landed on a mound (value = its hp now)
		if int(ev.by) == 0:
			_mound_next = int(state.tick) + NEST_BITE_TICKS
		island.on_nest_bite(int(ev.target), int(ev.by))
		return
	if int(ev.type) == 39:      # CP_STAGE_EV_SONG: the duel's own
		return
	if int(ev.type) == 29:   # CP_STAGE_EV_VOLLEY
		_darts(_target_pos(state, int(ev.target)), Vector3(ev.x, Game.ground(ev.x, ev.z) + 1.0, ev.z))
		return
	if int(ev.type) == 21:
		for part in state.get("parts", {}).get("discovered", []):
			if int(part.index) == int(ev.target):
				var pname := _part_name(str(part.id))
				ui.show_message(Strings.t("nest_new_part", [pname]), "info")       # a short hint back to the nest
				if not ui.nest_prompt.new_parts.has(pname):
					ui.nest_prompt.new_parts.append(pname)
		return
	if int(ev.type) == 25:       # shard_found: the story line, one whisper (en/es), the shard's name as the moment
		var items: Array = state.get("shards", {}).get("items", [])
		var k := int(ev.move)
		if k >= 0 and k < items.size() and items[k].has("line"):
			ui.show_message(String(items[k].line_es if Strings.language() == "es" else items[k].line), "info")
			ui.show_moment(Strings.t("shard_found", [Strings.t("shard_%d" % k), int(ev.value)]), "journal")
		return
	if int(ev.type) == EV_FELL:  # landing after a fall: move = drop in cm, value = damage in HP
		if int(ev.by) == 0:
			_landed(float(ev.move) * 0.01, float(ev.value), state)
		return
	if int(ev.type) == 26:       # the cave: the passage, then the chamber
		ui.show_message(Strings.t("cave_chamber" if int(ev.move) == 2 else "cave_passage"), "info")
		return
	if int(ev.type) == 35:
		var cue := EggTask.raid_cue(int(ev.move))
		if not cue.is_empty() and int(ev.move) <= 3 and island.first_quest.card_speaks():
			island.first_quest.nudge()       # the card and the mark have the same news
		elif not cue.is_empty():
			if bool(cue[1]):
				ui.show_moment(Strings.t(cue[0]), "attack")
			else:
				ui.show_message(Strings.t(cue[0]), "good" if int(ev.move) == 3 else ("warn" if int(ev.move) == 4 else "info"))
		match int(ev.move):
			0:
				ui.minimap.raid_ping = Vector2(float(ev.x), float(ev.z))      # the event carries the raider mound (its source); `by` is 0 here, which used to fall back to the player
				ui.minimap.raid_left = 8.0
			1:
				ui.minimap.raid_ping = Vector2(float(ev.x), float(ev.z))      # where the scout stood when it took the egg: the map pings it too
				ui.minimap.raid_left = 8.0
		return
	if int(ev.type) == 36:
		if int(ev.move) == 4:
			_call_starts(ev, state)
		for n in state.get("nests", []):
			if int(n.id) == int(ev.target):
				ui.petals.call_event(ev, n)
		if island.first_quest.card_speaks():
			island.first_quest.nudge()
			return
		match int(ev.move):
			1:
				ui.show_message(Strings.t("herd_beat_1"), "good")
			2:
				ui.show_message(Strings.t("herd_beat_2"), "good")
			3:
				ui.show_message(Strings.t("herd_beat_3"), "good")
			4:
				pass          # review-feel F6: the call is heard, and its notes and keys stand over the skill bar; no third copy over the animal
			5:
				ui.show_message(Strings.t("herd_scatter"), "warn")
			6:
				var joined := false
				for member in state.get("pack", []):
					if int(member.id) == int(ev.value):
						joined = true
				ui.show_message(Strings.t("herd_joined" if joined else "herd_friend_waits"), "good")
		return
	if int(ev.type) == EV_EAT and int(ev.target) >= 3300:
		if not island.first_quest.card_speaks():
			ui.show_message(Strings.t("reed_picked"), "good")
		return
	var at := _target_pos(state, int(ev.target))
	var gm = island.ground_marks
	match int(ev.type):
		EV_SKILL:
			var gain := int(ev.value)
			var mv := int(ev.move)
			var in_rhythm := gain > 0 and (mv & 256) != 0
			if gain >= 0:
				ui.show_float(at, "+%d" % gain, Palette.LICHEN)
			else:
				ui.show_float(at, "%d" % gain, Palette.DANGER)
			if in_rhythm:
				_pearls = mini(_pearls + 1, 5)
				gm.ripple()
			else:
				if _pearls > 0 or gain <= 0:
					gm.wobble()
				_pearls = 0
			gm.set_pearls(_pearls)
		EV_GIFT:
			var d := int(ev.value)
			ui.show_float(at, "%+d" % d, Palette.LICHEN if d >= 0 else Palette.DANGER)
			if d <= -20:
				gm.flash_ember()
		EV_BOND_MADE:
			gm.ripple()
			_pearls = 0
			gm.set_pearls(0)
			var sp := int(ev.move)
			if not _bonded_species.has(sp):
				_bonded_species[sp] = true
				ui.show_moment(Strings.t("bonded", [_species_name(sp)]), "befriend")
		EV_BOND_BROKEN:
			gm.wobble()
			ui.show_message(Strings.t("bond_broken"), "warn")
		EV_SPECIES_RESOLVED:
			ui.show_moment(Strings.t("alliance" if int(ev.value) == 1 else "dominated", [_species_name(int(ev.move))]), "befriend" if int(ev.value) == 1 else "attack")
		EV_DNA:
			var src: int = int(ev.move)
			ui.show_dna(int(ev.value), DNA_SOURCES[src] if src >= 0 and src < DNA_SOURCES.size() else "", at)
		EV_OBSERVE:
			var sp2 := int(ev.value)
			var clue: String = Strings.clue(String(_chains[sp2].observe[int(ev.move)])) if sp2 < _chains.size() else ""
			ui.show_clue(at, "%s: %s" % [_species_name(sp2), clue])
		EV_CHAIN_DONE:
			var mv2 := int(ev.move)
			var mname: String = String(_moves[mv2].name) if mv2 >= 0 and mv2 < _moves.size() else ""
			ui.show_moment(Strings.t("learned", [mname.replace("_", " ").capitalize() if mname != "" else "?"]), Glyphs.for_move(mname) if mname != "" else "journal")
		EV_INTIMIDATE:
			gm.shock(island.player_pos, at, float(ev.value) > 0.0)
			if float(ev.value) > 0.0:
				gm.ripple()
			else:
				gm.flash_ember()
		EV_CANCELLED:
			var r := int(ev.value)
			if r == 2:
				gm.flash_ember()
			elif r == 5:
				gm.flash_bone()
			elif r < 0 and r != -2:
				_refuse(r)
			if int(ev.move) in [11, 12]:           # befriend, gift
				if r == 2:
					say("soc_heckled")
				elif r == 4:
					say("soc_left", int(ev.target))
				elif r == -2:
					say(social_blocker(int(ev.target)), int(ev.target))
		EV_EAT:
			var eater := int(ev.get("by", -1))
			if eater > 0 and eater < state.entities.size():       # seen eating: the diet fact (TODO C event, AT-3 part 2)
				var ee: Dictionary = state.entities[eater]
				var pe: Dictionary = state.entities[0]
				ui.facts.ate_near(int(ee.get("species", -1)), Vector2(float(ee.x) - float(pe.x), float(ee.z) - float(pe.z)).length())
			# the meal animation follows the C eat action (island ctx.eat); the bite itself only adds the chunk, crumbs and sound
			var l = island.hosts[0].layer() if island.hosts.has(0) else null
			island.on_eat_bite(int(ev.target), int(ev.move))
			if l != null:
				l.eat_bite(int(ev.move))
			elif island.hosts.has(0):
				island.hosts[0].driver_eat_pulse()
			# the last bite (ev.move <= 0): the design's rising bone glyph is deferred; the ring is simply gone with the meat

var nest_editor = null             # the open nest editor (studio.gd), else null
func open_nest_editor() -> void:
	if not bool(stage.world.state().get("parts", {}).get("can_edit", false)):
		_refuse(-13)
		return
	ui.nest_prompt.new_parts.clear()
	EditorFade.play(island)              # A260: the valley fades into the editor, which already answers
	var editor = preload("res://studio/ui/studio.gd").new()
	editor.nest_world = stage.world
	editor.nest_genome = island._genome
	if not stage.world.get_setup().get("family", []).is_empty():      # the alpha's world, the one whose body the shape survey measured
		editor.nest_line = island._line_genome
	stage.paused = true
	var camera_before: Dictionary = island.camera_state()   # the camera comes back exactly as it was (play-1128 note 3bcd24)
	island.editor_open = true
	var layer := CanvasLayer.new()
	layer.layer = 30
	island.add_child(layer)
	layer.add_child(editor)
	nest_editor = editor
	preload("res://game/stage/mouth_guard.gd").watch(editor.model)
	_open_on_reward(editor)
	Game.loop_event.emit("editor_open", {"dna": int(stage.cur.get("social", {}).get("dna_balance", 0))})
	layer.tree_exited.connect(func() -> void:
		if nest_editor == editor:             # closed and opened again within one frame: the newer editor keeps the screen
			nest_editor = null
			island.editor_open = false
			island.restore_camera(camera_before)
		Game.loop_event.emit("editor_close", {"dna": int(Game.stage.cur.get("social", {}).get("dna_balance", 0)) if Game.stage != null else -1}))
	var reload := func(genome: Dictionary, evolved_now := false) -> void:
		EditorFade.play(island)              # A260: the editor fades into what comes next
		var old: Dictionary = island._genome
		stage.paused = false                 # the scenario records the time state: save it running
		var built = preload("res://devtools/scenario.gd").build(stage, island.scenario_ctx(), "save", "nest edit", "", false)
		built.json.genome = genome
		if evolved_now:
			built.json.family_genome = genome      # the siblings take the new shape only now, not on "Hecho" (A263.6)
		built.json.camera = camera_before
		layer.queue_free()
		var changed: bool = JSON.stringify(genome) != JSON.stringify(island._genome)
		island.load_scenario({"dict": built.json, "state": built.state, "recipe": ""})
		stage.paused = false                 # a loaded scenario starts paused; the nest edit resumes play
		island.autosave.soon()
		if changed:
			hand_over_new_body(old, evolved_now)
	editor.exit_requested.connect(func() -> void:
		if not editor.applied_genome.is_empty():
			reload.call(editor.applied_genome)       # free repaint/rearrange kept on leaving
			return
		EditorFade.play(island)
		stage.restore_from(stage.world.snapshot())
		stage.paused = false
		layer.queue_free())
	editor.nest_confirmed.connect(func(genome: Dictionary) -> void:
		if island.first_steps != null:
			island.first_steps.evolved()
		reload.call(genome, true))

## review-feel F3: when the task in front is "grow", the editor opens on the spines it is about, not on the mouths.
func _open_on_reward(editor) -> void:
	var fq = island.first_quest
	if fq == null or String(fq.front().get("act", "")) != "edit" or editor.model.doc.parts.any(func(p): return String(p.type) == "pua"):
		return
	editor.show_part("pua")

## THE HAND-OVER from the editor to the world with a new body on it: whatever shows the reward starts here, and only here.
## `old` is the body left behind, `evolved_now` true after Evolve (false: a free repaint kept on leaving). The first evolution
## has its cinematic in the place of the hatch (cine_director.gd evolve).
func hand_over_new_body(old: Dictionary, evolved_now: bool) -> void:
	if evolved_now and island.cine != null and island.cine.evolve(old):
		return
	play_hatch(hatch_force, old)

## A73: the new body hatches from an egg at the nest. Purely visual: the C change is already done; the sim waits (stage.paused) while
## it plays and resumes when it ends or is skipped. Headless runs skip it unless `force`.
var hatch: Node3D
var hatch_force := false              # tests: a headless run plays the hatch too
func play_hatch(force := false, old := {}) -> void:
	if hatch != null and is_instance_valid(hatch):
		return
	hatch = preload("res://game/stage/hatch_sequence.gd").new()
	stage.paused = true
	var was_visible: bool = ui.visible
	hatch.finished.connect(func() -> void:
		ui.visible = was_visible
		stage.paused = false
		hatch = null)
	hatch.reward_types = hatch.new_parts(old, island._genome)
	hatch.start(island, force)
	if hatch != null and not hatch.done:
		ui.visible = false               # a clean frame: no game HUD while the egg hatches (the dev time-control tag, dev builds only, stays)

# A25: no eggs left. The stage is frozen by C; show the end of the lineage and return to the last save.
var _lineage_end: CanvasLayer
func _lineage_ended() -> void:
	if _lineage_end != null:
		return
	stage.paused = true
	if island.autosave != null and island.autosave.on:
		preload("res://game/stage/save_slot.gd").back_to_safe()
	ui.visible = false               # the end is read alone
	_lineage_end = CanvasLayer.new()
	_lineage_end.layer = 40
	island.add_child(_lineage_end)
	var dim := ColorRect.new()              # the fog closing in: a veil, as in the menu
	dim.color = Color(0.094, 0.133, 0.122, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lineage_end.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 18)
	dim.add_child(box)
	var title := Label.new()
	title.text = Strings.t("lineage_end")
	title.add_theme_font_override("font", Style.font_italic())
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Palette.BONE)
	title.add_theme_color_override("font_outline_color", Color(Palette.INK, 0.55))
	title.add_theme_constant_override("outline_size", 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = Strings.t("lineage_end_sub")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_override("font", Style.font_sans())
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Palette.FOG)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var back := Button.new()
	back.text = Strings.t("lineage_end_back")
	back.flat = true
	back.custom_minimum_size = Vector2(0, 52)
	back.add_theme_font_override("font", Style.font_sans(true))
	back.add_theme_font_size_override("font_size", 23)
	back.add_theme_color_override("font_color", Palette.COPPER)
	back.add_theme_color_override("font_hover_color", Palette.BONE)
	back.add_theme_color_override("font_focus_color", Palette.BONE)
	back.add_theme_color_override("font_pressed_color", Palette.BONE)
	var line := StyleBoxFlat.new()          # focus is a copper line under the words, not a box
	line.bg_color = Color(0, 0, 0, 0)
	line.border_color = Palette.COPPER
	line.border_width_bottom = 2
	line.content_margin_bottom = 6
	var none := StyleBoxEmpty.new()
	back.add_theme_stylebox_override("focus", line)
	for n in ["normal", "hover", "pressed"]:
		back.add_theme_stylebox_override(n, none)
	back.pressed.connect(return_to_last_save)
	box.add_child(back)
	back.grab_focus()

## Loads the last save (no wipe, no new game). Without a save the stage goes back to the menu.
func return_to_last_save() -> String:
	var err: String = island.load_game()
	if err != "":
		var game := get_node_or_null("/root/Game")
		if game != null and game.has_method("goto_menu"):
			game.goto_menu()
		return err
	if _lineage_end != null:
		_lineage_end.queue_free()
		_lineage_end = null
		ui.visible = true
	stage.paused = false
	return ""


# --- A238: what E (or a click on the "!" mark) acts on ----------------------------------------------------------------------------------------
const Interact := preload("res://game/stage/interact.gd")
var _interact_items: Array = []

## Every tick: the objects E can act on, as marks over them. The mark carries the action's name for the hover and the progress of a running inspect.
func _update_interact(state: Dictionary) -> void:
	if ui == null or ui.interact_mark == null:
		return
	_interact_items = Interact.items(state)
	var marks: Array = []
	var shown: Array = Interact.noticed(_interact_items)
	for it in Interact.far(_interact_items):
		if not shown.has(it):
			shown.append(it)
	for it in shown:
		var y: float = Game.visual_ground(float(it.x), float(it.z)) + Interact.mark_height(it)
		marks.append({"key": it.key, "world": Vector3(float(it.x), y, float(it.z)), "text": it.text, "in_reach": it.in_reach, "progress": it.progress, "edge": bool(it.get("far", false))})
	ui.interact_mark.set_items(marks)

## E, from the keyboard (before every other handler: part finds and shards are E's; the fight's dodge is for fights only). Handled when it did something or was already doing it.
func _unhandled_key_input(event: InputEvent) -> void:
	if stage == null or stage.paused or not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode != KEY_E:
		return
	if _interact_key(""):
		get_viewport().set_input_as_handled()

## The order of the nearest object in reach (`key` "" ), or of the one named `key` (a click on its mark). True when E was used.
func _interact_key(key: String) -> bool:
	if stage == null or stage.cur.is_empty():
		return false
	_interact_items = Interact.items(stage.cur)
	var it := {}
	if key == "":
		it = Interact.in_reach(_interact_items)
		if it.is_empty():
			if not Interact.noticed(_interact_items).is_empty() and not (ui != null and ui.loadout_available) and int(stage.cur.active) < 0:
				ui.show_message(Strings.t("interact_closer"), "info")       # the mark is shown from 8 m, E works inside 2.5 m: say so instead of doing nothing
				return true
			return false
	else:
		for c in _interact_items:
			if str(c.key) == key and bool(c.in_reach):
				it = c
		if it.is_empty():
			return false
	var order := Interact.order_for(it)
	if not order.is_empty():
		stage.queue_order(order)
	return true
