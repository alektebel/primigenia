extends CanvasLayer

const FrameProfile := preload("res://devtools/frame_profile.gd")
## Facade for the stage: the mode ring, the field note, the signs, the menu. Documented in docs/godot/UI.md and
## docs/godot/UI-DIEGETIC.md. Add as a child of the stage; connect signals.

const Palette := preload("res://ui/palette.gd")
const Modes := preload("res://ui/modes.gd")
const Style := preload("res://ui/style.gd")
const Ring := preload("res://ui/mode_ring.gd")
const Petals := preload("res://ui/petals.gd")
const Defence := preload("res://ui/defence_marks.gd")
const Signs := preload("res://ui/quiet_signs.gd")
const Minimap := preload("res://ui/minimap.gd")
const Motes := preload("res://ui/motes.gd")
const Words := preload("res://ui/words.gd")
const Veil := preload("res://ui/veil.gd")
const RingFx := preload("res://ui/ring_fx.gd")
const CreatureBars := preload("res://ui/creature_bars.gd")
const InteractMark := preload("res://ui/interact_mark.gd")
const StaminaRing := preload("res://ui/stamina_ring.gd")
const Note := preload("res://ui/field_note.gd")
const Menu := preload("res://ui/menu.gd")
const PauseScreen := preload("res://ui/pause_screen.gd")
const ControlsPicture := preload("res://ui/controls_picture.gd")
const Stub := preload("res://ui/stub_view.gd")
const EndCard := preload("res://ui/end_card.gd")
const JournalView := preload("res://ui/journal_view.gd")
const Onboarding := preload("res://ui/onboarding.gd")
const LoadoutSheet := preload("res://ui/loadout_sheet.gd")
const QuestCard := preload("res://ui/quest_card.gd")
const InfoCard := preload("res://ui/info_card.gd")
const GoalMark := preload("res://ui/goal_mark.gd")
const KnownFacts := preload("res://ui/known_facts.gd")
const DigChip := preload("res://ui/dig_chip.gd")
const VerbBar := preload("res://ui/verb_bar.gd")
const TargetMarker := preload("res://ui/target_marker.gd")
const NestPrompt := preload("res://ui/nest_prompt.gd")

signal mode_changed(mode: StringName)
signal ability_pressed(index: int, ability: Dictionary)
signal gift_pressed
signal gift_cycle_pressed
signal guard_pressed
signal dodge_pressed(dir: int)
signal selection_changed(creature_id: Variant)
signal pause_toggled(paused: bool)
signal menu_requested
signal quit_requested                # Quit on the pause screen: the stage saves and closes (Game.quit_game)
signal save_requested
signal load_requested
signal ui_click
signal journal_requested
signal family_tree_requested
signal nest_requested
signal loadout_requested             # key L / the panel's own close: the stage decides whether the nest allows it
signal loadout_assign(slot: int, move: int)   # slot 0..3, move id or -1
signal verb_armed(mode: StringName)  # the verb bar or its key: pick this verb, then a creature
signal verb_cancelled                 # Esc: drop the armed verb and the locked target

## No mode until the player chooses one on the ring (a fight starts in Attack).
var mode: StringName = Modes.NONE
var abilities: Array = []
var selected: Dictionary = {}
var paused := false
var root: Control
var note
var ring
var petals
var defence
var signs
var minimap
var motes
var words
var veil
var ring_fx
var interact_mark                   # InteractMark: the "!" over what E can act on (A238)
var bars                            # CreatureBars: health lines over hostile, fighting and selected creatures
var menu                            # the old 12-row menu: dev builds only, console command `menu` (open_full_menu)
var pause_screen                    # PauseScreen: what Esc opens in play (A266.5)
var controls                        # ControlsPicture
var stub
var end_card                       # EndCard: the end of the alpha, shown once when the prologue is done
var journal
var onboarding
var loadout_panel
var dig_chip                        # DigChip: the dig entry at the player's feet
var verb_bar                        # VerbBar: Attack, Befriend, Eat, Observe, Intimidate (verb first, then the creature)
var stamina_ring                   # StaminaRing: the run bar beside the player's creature
var marker                          # TargetMarker: red or green arrows on the locked creature
var nest_prompt                     # NestPrompt: "E: Edit creature" while inside the nest radius
signal dig_pressed
signal interact_activated(key: String)      # a left click on a "!" mark in reach (the stage does what E does)
var quest_card                      # QuestCard: the task note, top-left (first-quest)
var info_card                       # InfoCard: the targeted creature, top-left, in place of the task note
var goal_mark                       # GoalMark: where the current task is (goals-obvious)
var facts := KnownFacts.new()       # what the player knows per species (GDScript stand-in for the C journal facts)
var loadout_abilities: Array = []   # the 4 hotbar entries of Attack mode once the stage knows the loadout
var audio
var camera: Camera3D
var ground_marks                    # GroundMarks (the rings on the ground), set by the stage
# (id) -> {pos: Vector3 (feet), height: float}; the stage gives the rendered position
var anchor_fn := Callable():
	set(v):
		anchor_fn = v
		if bars != null:
			bars.anchor_fn = v
		if marker != null:
			marker.anchor_fn = v
		if stamina_ring != null:
			stamina_ring.anchor_fn = v
var fight := false
var pointer_calm := false            # A238: pointer mode: the face-off bar (hotbar petals, Q / E / Space marks, the fight hint) never shows
var player_name := ""
var dying := false
const EggRow := preload("res://ui/egg_row.gd")
var egg_row: Control               # the eggs left, over the fog of a death
var loadout_available := false
var keys_pinned := false
var last_dna_source := ""
var selections := 0                 # how many selections were made: the first three show every mode name
var song_duel                       # SongDuel (ui/song_duel.gd): Tab and the lane keys while a creature that sings is engaged
var befriend_song := false          # the selected creature has a song: Befriend shows no 1-4 beat petals, the duel is its UI

func _init() -> void:
	layer = 10

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Palette.make_theme()
	add_child(root)
	veil = Veil.new()
	root.add_child(veil)
	egg_row = EggRow.new()
	root.add_child(egg_row)
	signs = Signs.new()
	root.add_child(signs)
	minimap = Minimap.new()
	root.add_child(minimap)
	quest_card = QuestCard.new()
	root.add_child(quest_card)
	info_card = InfoCard.new()
	root.add_child(info_card)
	dig_chip = DigChip.new()
	root.add_child(dig_chip)
	dig_chip.pressed.connect(func() -> void: dig_pressed.emit())
	note = Note.new()
	root.add_child(note)
	ring = Ring.new()
	root.add_child(ring)
	note.ring = ring
	petals = Petals.new()
	root.add_child(petals)
	defence = Defence.new()
	root.add_child(defence)
	ring_fx = RingFx.new()
	root.add_child(ring_fx)
	bars = CreatureBars.new()
	root.add_child(bars)
	bars.anchor_fn = anchor_fn
	bars.camera = camera
	goal_mark = GoalMark.new()
	root.add_child(goal_mark)
	goal_mark.camera = camera
	interact_mark = InteractMark.new()
	root.add_child(interact_mark)
	interact_mark.camera = camera
	interact_mark.activated.connect(func(key: String) -> void: interact_activated.emit(key))
	marker = TargetMarker.new()
	root.add_child(marker)
	marker.camera = camera
	marker.anchor_fn = anchor_fn
	stamina_ring = StaminaRing.new()
	root.add_child(stamina_ring)
	stamina_ring.camera = camera
	stamina_ring.anchor_fn = anchor_fn
	nest_prompt = NestPrompt.new()
	root.add_child(nest_prompt)
	nest_prompt.pressed.connect(func() -> void: nest_requested.emit())
	verb_bar = VerbBar.new()
	root.add_child(verb_bar)
	verb_bar.verb_chosen.connect(func(m: StringName) -> void:
		ui_click.emit()
		verb_armed.emit(m))
	words = Words.new()
	root.add_child(words)
	motes = Motes.new()
	root.add_child(motes)
	menu = Menu.new()
	root.add_child(menu)
	pause_screen = PauseScreen.new()
	root.add_child(pause_screen)
	controls = ControlsPicture.new()
	root.add_child(controls)
	pause_screen.continue_requested.connect(func() -> void: set_paused(false))
	pause_screen.controls_requested.connect(open_controls)
	pause_screen.quit_requested.connect(func() -> void: quit_requested.emit())
	pause_screen.language_changed.connect(_on_language)
	controls.closed.connect(func() -> void: pause_screen.visible = pause_screen.open)
	stub = Stub.new()
	root.add_child(stub)
	journal = JournalView.new()
	root.add_child(journal)
	end_card = EndCard.new()
	root.add_child(end_card)
	end_card.main_menu_requested.connect(func() -> void:
		end_card.keep()
		menu_requested.emit())
	onboarding = Onboarding.new(get_node_or_null("/root/Game"))
	loadout_panel = LoadoutSheet.new()
	root.add_child(loadout_panel)
	loadout_panel.assign.connect(func(slot: int, move: int) -> void: loadout_assign.emit(slot, move))
	loadout_panel.opened.connect(func() -> void: veil.set_flat(0.42))
	loadout_panel.closed.connect(func() -> void: veil.set_flat(0.62 if paused else 0.0))
	petals.petal_pressed.connect(func(i: int) -> void: _press(i, true))
	petals.gift_pressed.connect(func() -> void: gift_pressed.emit())
	defence.guard_pressed.connect(func() -> void: guard_pressed.emit())
	defence.dodge_pressed.connect(func(d: int) -> void: dodge_pressed.emit(d))
	ring.chosen.connect(func(m: StringName) -> void: set_mode(m))
	signs.seed_pressed.connect(func() -> void: set_paused(true, false))
	motes.landed.connect(func(tag: Variant, amount: int) -> void:
		if tag == "dna":
			signs.land_dna(amount)
		elif tag == "seed":
			signs.mark_seed())
	menu.resume_requested.connect(func() -> void: set_paused(false))
	menu.menu_requested.connect(func() -> void: menu_requested.emit())
	menu.save_requested.connect(func() -> void: save_requested.emit())
	menu.load_requested.connect(func() -> void: load_requested.emit())
	menu.journal_requested.connect(func() -> void: open_view("journal"))
	menu.family_tree_requested.connect(func() -> void: open_view("tree"))
	menu.nest_requested.connect(func() -> void:
		set_paused(false)
		nest_requested.emit())
	menu.loadout_requested.connect(func() -> void:
		set_paused(false)
		loadout_requested.emit())
	menu.keys_requested.connect(show_keys)
	menu.questions_requested.connect(show_questions)
	menu.setting_changed.connect(_on_setting)
	menu.hints_reset_requested.connect(func() -> void: onboarding.reset())
	stub.closed.connect(func() -> void: veil.set_flat(0.62 if paused else 0.0))
	journal.closed.connect(func() -> void:
		menu.modulate.a = 1.0
		veil.set_flat(0.62 if paused else 0.0))
	set_mode(mode)

# --- stage -> UI -------------------------------------------------------------------------------------------------

func set_camera(cam: Camera3D) -> void:
	camera = cam
	words.camera = cam
	ring_fx.camera = cam
	if bars != null:
		bars.camera = cam
	if marker != null:
		marker.camera = cam
	if interact_mark != null:
		interact_mark.camera = cam
	if goal_mark != null:
		goal_mark.camera = cam
	if stamina_ring != null:
		stamina_ring.camera = cam

func set_ground_marks(gm) -> void:
	ground_marks = gm
	ring_fx.ground_marks = gm

func bind_audio(a) -> void:
	audio = a
	menu.bind_audio(a)
	pause_screen.audio = a
	if a and not ui_click.is_connected(a.ui_click):
		ui_click.connect(a.ui_click)

func set_player(pname: String, hp: float, hp_max: float, stamina: float, stamina_max: float) -> void:
	player_name = pname
	signs.set_player(hp, hp_max, stamina, stamina_max)
	veil.low_health = lerpf(0.6, 1.0, clampf((0.30 - hp / maxf(hp_max, 1.0)) / 0.20, 0.0, 1.0)) if hp > 0.0 and hp / maxf(hp_max, 1.0) < 0.30 else 0.0

func set_run(stamina_1000: int, running: bool) -> void:
	signs.set_run(stamina_1000, running)
	stamina_ring.set_run(stamina_1000, running)

## info: see docs/godot/UI.md (id, name, species, temperament, diet, relationship, resolved, likes, hp, hp_max, world_pos,
## body_pos, height, radius_m, fight). Shows the field note and the ground ring and opens the mode ring (no mode is chosen
## yet) unless open_menu is false; `info.fight` with open_menu false goes straight to Attack (a fight started).
func select(info: Dictionary, open_menu: bool = true, menu_pos: Variant = null) -> void:
	if int(info.get("id", -1)) != int(selected.get("id", -2)):
		var g := get_node_or_null("/root/Game")     # by path: the headless --script tests compile this file before the autoload exists
		if g != null:
			g.loop_event.emit("select", {"id": int(info.get("id", -1)), "open_menu": open_menu})
	selected = info
	selections += 1
	info_card.set_info(info, facts)
	onboarding.notify("select")
	note.set_info(info)
	var carcass := int(info.get("carcass_meat", -1)) >= 0
	ring.carcass = carcass
	ring.refuses = bool(info.get("refuses", false))
	ring.names_all = selections <= 3
	set_mode(Modes.NONE, false)
	if ground_marks != null:
		ground_marks.select(int(info.get("id", -1)), float(info.get("radius_m", 0.6)))
	selection_changed.emit(info.get("id", null))
	if open_menu:
		open_radial(menu_pos if menu_pos is Vector2 else Vector2.ZERO)
	else:
		ring.close()
		if bool(info.get("fight", false)):
			set_mode(Modes.ATTACK)

## Refresh live fields (hp, relationship, world_pos) of the selected creature.
func update_target(info: Dictionary) -> void:
	if selected.is_empty():
		return
	selected.merge(info, true)
	note.set_info(selected)
	info_card.set_info(selected, facts)
	ring.refuses = bool(selected.get("refuses", false))

func clear_selection() -> void:
	selected = {}
	info_card.clear()
	if ground_marks != null:
		ground_marks.deselect()
	ring.carcass = false
	note.hide_note()
	ring.close()
	set_mode(Modes.NONE, false)
	selection_changed.emit(null)

func set_mode(m, emit: bool = true) -> void:
	if not Modes.is_mode(m):
		push_warning("unknown mode %s" % m)
		return
	mode = StringName(m)
	ring.current = mode
	if mode != Modes.NONE:
		note.mode_was_chosen()
		onboarding.notify("mode")
		if mode == Modes.EAT:
			onboarding.notify("eat")
	if ground_marks != null and not selected.is_empty():
		ground_marks.set_mode_style(mode)
	_sync_defence()
	petals.likes = selected.get("likes", []) if selected.get("likes", []) is Array else []
	petals.dislikes = selected.get("dislikes", []) if selected.get("dislikes", []) is Array else []
	if mode == Modes.NONE:
		set_abilities([])
	else:
		set_abilities([] if (mode == Modes.BEFRIEND and befriend_song) else (loadout_abilities if mode == Modes.ATTACK and not loadout_abilities.is_empty() else Modes.abilities_for(mode)))
	if emit:
		mode_changed.emit(mode)

## Befriend on a creature that sings: the duel replaces the 1-4 beat petals (and the beat ring). Called by the stage UI when the selection changes.
func set_befriend_song(on: bool) -> void:
	if on == befriend_song:
		return
	befriend_song = on
	if mode == Modes.BEFRIEND:
		set_abilities([] if on else Modes.abilities_for(Modes.BEFRIEND))

## Replace the move bar content: Array of {id, name, stamina?, enabled?}, max 4.
func set_abilities(list: Array) -> void:
	abilities = list.slice(0, 4)
	petals.set_items([] if (pointer_calm and mode == Modes.ATTACK) else abilities, mode)      # the keys 1-4 still press `abilities`; only the drawing is gone
	_sync_defence()

## The hotbar of Attack mode: 4 entries {id, name, move, role, stamina, cooldown, empty?}, in slot order (keys 1-4).
func set_loadout_abilities(list: Array) -> void:
	loadout_abilities = list.slice(0, 4)
	if mode == Modes.ATTACK:
		set_abilities(loadout_abilities)

## Cooldown fractions (1 = just used, 0 = ready) per hotbar slot.
func set_cooldowns(fracs: Array) -> void:
	petals.set_cooldowns(fracs)

## Per hotbar slot what keeps a ready move from firing: "stamina", "range" or "" (the attack bar draws a badge for each).
func set_conditions(list: Array) -> void:
	petals.set_conditions(list)

## The gift of the G key: item index (Modes.ITEMS) and how many are carried; H cycles the item.
func set_gift(item: int, count: int) -> void:
	petals.set_gift(item, count)

## A fight is on: guard and dodge show at your feet whatever the mode.
func set_fight(on: bool) -> void:
	fight = on
	_sync_defence()

func _sync_defence() -> void:
	defence.set_shown((fight or mode == Modes.ATTACK) and not pointer_calm)

## Open the mode ring on the selected creature (Tab reopens it); pos is a screen position, used when no camera can project
## the creature.
func open_radial(pos: Vector2 = Vector2.ZERO) -> void:
	if selected.is_empty():
		return
	_track_ring(pos)
	ring.open_at(ring.centre, ring.body_half_height, mode)

func show_damage(pos, amount: float, on_player: bool = false) -> void:
	if Style.numbers():
		words.number(pos, str(int(round(amount))), Palette.EMBER_HOT if on_player else Palette.BONE)

## Pointer fight: a damage number or a word that pops (bigger, any colour); shown whatever the Numbers setting says, because in this mode a hit has to be felt.
func show_pop(pos, text: String, color: Color, scale: float = 1.0) -> void:
	words.pop(pos, text, color, scale)

## A whisper line (one at a time, 3.5 s); `kind` only chooses the sound.
func show_message(text: String, kind: String = "info") -> void:
	words.whisper(text)
	if audio and kind != "info" and audio.has_method("ui_click"):
		audio.ui_click()

## The answer to something the player asked for and cannot have now: the same line, drawn to be read (words.tell).
func show_answer(text: String) -> void:
	words.tell(text)
	if audio and audio.has_method("ui_click"):
		audio.ui_click()

## A moment line (rare: a move learned, a bond): Alegreya Italic, with its glyph, queued.
func show_moment(text: String, glyph: String = "") -> void:
	words.moment(text, glyph)

## A task was done: this line is shown at once, before older moments.
func show_moment_now(text: String, glyph: String = "") -> void:
	words.moment_now(text, glyph)

## A clue was learned (observe): its text as a whisper, a mote from the creature to the seed (the journal).
func show_clue(world_pos: Variant, text: String) -> void:
	words.whisper(text)
	var from := root.size * Vector2(0.5, 0.6)
	if world_pos is Vector3 and camera != null and not camera.is_position_behind(world_pos):
		from = camera.unproject_position(world_pos)
	motes.fly(from, signs.seed_center(), "seed", 0)

## Death: time and colour drain into fog closing in from the edges; every sign but the seed goes (docs 7.12).
func begin_death(eggs := 0, spent := false) -> void:
	dying = true
	egg_row.eggs = eggs
	egg_row.spent = spent
	egg_row.want = true

func end_death() -> void:
	dying = false
	egg_row.want = false

## DNA gained: a copper mote flies from `world_pos` (a place in the world; the player if null) to the DNA sign, and the
## number waits for it. `source` is only a label for tests and the journal.
func show_dna(amount: int, source: String = "", world_pos: Variant = null) -> void:
	var from := Vector2.ZERO
	if world_pos is Vector3 and camera != null and not camera.is_position_behind(world_pos):
		from = camera.unproject_position(world_pos)
	elif defence.centre != Vector2.ZERO:
		from = defence.centre
	else:
		from = root.size * Vector2(0.5, 0.7)
	signs.hold_dna(amount)
	last_dna_source = source
	motes.fly(from, signs.dna_center(), "dna", amount)
	if Style.reduced_motion():
		signs.land_dna(amount)

## DNA total (journal), balance (the number), species resolved of those present, food.
func set_meters(dna_total: int, dna_balance: int, resolved: int, total: int, food: int, food_max: int) -> void:
	signs.set_meters(dna_total, dna_balance, resolved, total, food, food_max)

## Rings of the selected creature: the beat ring (befriend), observe progress, trust; observe/trust < 0 hide them.
func set_rings(beat: bool, beat_in: int, observe: float, trust: float, carcass: bool = false) -> void:
	if ground_marks == null or selected.is_empty():
		return
	match mode:
		Modes.BEFRIEND:
			ground_marks.set_value(maxf(trust, 0.0))
		Modes.OBSERVE:
			ground_marks.set_value(maxf(observe, 0.0))
		Modes.ATTACK:
			ground_marks.set_value(float(selected.get("hp", 1.0)) / maxf(float(selected.get("hp_max", 1.0)), 1.0))
		Modes.EAT:
			ground_marks.set_segments(4, maxi(int(selected.get("carcass_meat", 4)), 0))
	ground_marks.set_beat(beat_in if beat and mode == Modes.BEFRIEND and not befriend_song else -1, ground_marks.in_window(beat_in))

## A short number at a world position: only with Numbers: On (the marks say it otherwise).
func show_float(pos, text: String, color: Color = Palette.LEAF, _size_px: int = 22) -> void:
	if Style.numbers():
		words.number(pos, text, color)

func set_windup(progress: float, _label: String = "") -> void:
	if ground_marks != null:
		ground_marks.set_windup(progress if not selected.is_empty() else -1.0)

## kind: "hit", "guard", "dodge".
func flash(kind: String) -> void:
	if kind == "hit":
		signs.set_hit()
		veil.trigger_hit()
	else:
		defence.ripple()

## The pause screen (Esc). `by_key`: nothing is animated on a key press.
func set_paused(on: bool, by_key := true) -> void:
	paused = on
	menu.close_menu()
	controls.close_picture()
	if on:
		words.drop_answer()              # it would lie over the words of the screen
		pause_screen.open_screen(by_key)
		veil.set_flat(0.62)
	else:
		pause_screen.close_screen()
		stub.open = false
		journal.close_view()
		veil.set_flat(0.0)
	veil.cut()
	signs.menu_open = on
	if audio:
		audio.set_paused(on)
	pause_toggled.emit(on)

## The old menu with every setting (dev builds, console `menu`): same pause, other screen.
func open_full_menu() -> void:
	set_paused(true)
	pause_screen.close_screen()
	menu.open_menu()

func open_controls() -> void:
	pause_screen.visible = false         # the picture is read alone
	controls.open_picture()

## The language changed while things are on screen: whatever is drawn from Strings is drawn again; what holds its text is told by the next tick.
func _on_language() -> void:
	minimap.poke()
	_redraw(root)

func _redraw(n: Node) -> void:
	if n is CanvasItem:
		n.queue_redraw()
	for c in n.get_children():
		_redraw(c)

## Journal (J: the field journal, ui/journal_view.gd) or family tree (T: the real tree opens itself; the stub is the fallback).
func open_view(kind: String) -> void:
	if kind != "journal":
		family_tree_requested.emit()        # the real tree (game/stage/lineage_controller.gd) opens itself
		if not family_tree_requested.get_connections().is_empty():
			return
		stub.open_view(kind, signs.dna_total)
		veil.set_flat(0.5)
		return
	journal_requested.emit()
	if paused:
		menu.modulate.a = 0.0               # the menu steps aside while the book is open
	journal.open_view()
	veil.set_flat(0.62)

func close_view() -> void:
	stub.close_view()
	journal.close_view()
	veil.set_flat(0.62 if paused else 0.0)

## The key sheet (F1 held shows it too): pinned open from the menu until Esc.
## The pause menu's "Questions": the pending list on the dev card layer; the menu steps aside until it closes.
func show_questions() -> void:
	var dev = get_node_or_null("/root/Dev")
	if dev == null or dev.questions == null:
		return
	menu.modulate.a = 0.0
	if not dev.questions.list_closed.is_connected(_on_questions_closed):
		dev.questions.list_closed.connect(_on_questions_closed)
	dev.questions.open_list()

func _on_questions_closed() -> void:
	menu.modulate.a = 1.0

func show_keys() -> void:
	var dev = get_node_or_null("/root/Dev")
	if dev != null and dev.legend != null:
		dev.legend.pin_sheet(true)
		keys_pinned = true
	notify_onboarding("f1")

func notify_onboarding(event: String) -> void:
	onboarding.notify(event)

func _on_setting(key: String, _v) -> void:
	if key in ["minimap", "language", "ui_scale", "names_always", "numbers", "strong_outlines", "reduced_motion"]:
		minimap.poke()
	if key == "ui_scale":
		for c in [signs, ring, petals, defence, words, note, minimap]:
			c.queue_redraw()

# --- ring placement ----------------------------------------------------------------------------------------------

# The ring sits on the target's body centre in screen space; its radius follows the body's on-screen height.
func _track_ring(fallback: Vector2 = Vector2.ZERO) -> void:
	var feet := Vector3.ZERO
	var h := 1.5
	var have := false
	if anchor_fn.is_valid() and selected.has("id"):
		var a: Dictionary = anchor_fn.call(int(selected.id))
		if not a.is_empty():
			feet = a.pos
			h = float(a.height)
			have = true
	if not have and selected.has("body_pos"):
		feet = selected.body_pos - Vector3(0, float(selected.get("height", 1.5)) * 0.5, 0)
		h = float(selected.get("height", 1.5))
		have = true
	if have and camera != null and not camera.is_position_behind(feet + Vector3(0, h * 0.5, 0)):
		var mid := camera.unproject_position(feet + Vector3(0, h * 0.5, 0))
		var top := camera.unproject_position(feet + Vector3(0, h, 0))
		ring.centre = mid
		ring.body_half_height = maxf(absf(mid.y - top.y), 24.0)
	elif fallback != Vector2.ZERO:
		ring.centre = fallback
	elif ring.centre == Vector2.ZERO:
		ring.centre = root.size * 0.5

func _process(dt: float) -> void:
	if not FrameProfile.enabled:
		_profile__process(dt)
		return
	FrameProfile.begin()
	_profile__process(dt)
	FrameProfile.end(&"HUD animation")

func _profile__process(dt: float) -> void:
	_onboard(dt)
	veil.death = move_toward(veil.death, 1.0 if dying else 0.0, dt / 1.2)
	var book: float = journal.modulate.a if journal.visible else 0.0     # the signs and the map step back behind the open book
	signs.fade_all = maxf(veil.death, book)
	minimap.modulate.a = 1.0 - book
	marker.label_dx = (petals.petal_radius() / maxf(Style.u(1.0), 0.001) + 26.0) if petals.visible and not petals.bar_mode() else 22.0
	note.modulate.a = 0.0 if (marker.locked_id >= 0 or (pointer_calm and fight)) else 1.0      # the marker carries the name and relation of a locked target; the pointer fight shows neither (A238: one label at most, the info card)
	var calm: bool = not (paused or journal.visible or stub.open or dying or loadout_panel.visible_open)
	verb_bar.visible = calm
	nest_prompt.want = calm and loadout_available and not fight and not dying and not end_card.open
	nest_prompt.modulate.a = 1.0 if calm else 0.0
	marker.visible = calm
	interact_mark.want = calm and not fight and not dying
	stamina_ring.calm = calm
	var covered: bool = paused or journal.visible or stub.open or dying or loadout_panel.visible_open
	info_card.hide_now = covered or end_card.open
	info_card.fight = fight
	words.base_lift = 16.0 if petals.gift_visible() and petals.bar_mode() else 44.0      # clear of the gift button and its key
	quest_card.hide_now = covered or end_card.open
	verb_bar.visible = calm and not end_card.open
	info_card.left = quest_card.right_edge()                 # the creature card stands beside the Tasks card: what to do now stays readable with a creature picked
	goal_mark.want = calm and not fight and not end_card.open and minimap.fade < 0.5
	if not selected.is_empty():
		_track_ring()
		petals.centre = ring.centre
		petals.body_half_height = ring.body_half_height
	_track_player()

# Guard and dodge sit on the player's own ground ring, projected to the screen.
func _track_player() -> void:
	if not defence.shown and not defence.visible:
		return
	if camera != null and anchor_fn.is_valid():
		var a: Dictionary = anchor_fn.call(0)
		if not a.is_empty() and not camera.is_position_behind(a.pos):
			defence.centre = camera.unproject_position(a.pos)
			var top := camera.unproject_position(a.pos + Vector3(0, float(a.height), 0))
			defence.ring_radius = clampf(absf(defence.centre.y - top.y) * 0.5, Style.u(40.0), Style.u(90.0))
	elif defence.centre == Vector2.ZERO:
		defence.centre = root.size * Vector2(0.5, 0.78)

# --- input -------------------------------------------------------------------------------------------------------

func _press(i: int, animate := false) -> void:
	if mode == Modes.NONE or i < 0 or i >= abilities.size() or not bool(abilities[i].get("enabled", true)):
		return
	if animate:
		petals.press(i)
	onboarding.notify("ability")
	ui_click.emit()
	ability_pressed.emit(i, abilities[i])

## Who owns Esc, first match wins (docs/briefs/alpha-shell.md): a cinematic, the hatch or the end of the lineage (they hide this HUD) > the creator (it takes the key
## before it gets here) > the death fog (stage_ui.gd skips it) > end card > controls picture > journal, tree > pause screen > loadout > song > armed verb, ring,
## selection > opens the pause screen. In the pointer fight a lock or a selection is no mode to leave: Esc pauses at once.
func _unhandled_input(e: InputEvent) -> void:
	if (not visible or dying) and e.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()
		return
	if controls.open:
		if controls.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if end_card.open:
		if end_card.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if keys_pinned and e is InputEventKey and e.pressed and e.is_action_pressed("pause_menu"):
		_unpin_keys()
		get_viewport().set_input_as_handled()
		return
	if journal.open:
		if journal.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if stub.open:
		if stub.handle_input(e):
			if not stub.open:
				pass
			get_viewport().set_input_as_handled()
		return
	if paused:
		if menu.handle_input(e) if menu.open else pause_screen.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if loadout_panel.visible_open:
		if loadout_panel.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		if interact_mark.handle_input(e) or nest_prompt.handle_input(e) or verb_bar.handle_input(e) or dig_chip.handle_input(e) or signs.handle_input(e) or ring.handle_input(e) or petals.handle_input(e) or defence.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if song_duel != null and song_duel.handle_key(e, marker.locked_id, int(selected.get("id", -1))):
		get_viewport().set_input_as_handled()       # song mode: Tab, Esc and the lanes 1-5 are the duel's before anything else
		return
	if e.is_action_pressed("pause_menu"):
		if verb_bar.armed != Modes.NONE or (marker.locked_id >= 0 and not pointer_calm):
			verb_cancelled.emit()      # Esc drops the armed verb and the locked target first
		elif ring.visible:
			ring.close()               # Esc closes the ring first (the selection stays)
		elif not selected.is_empty() and not pointer_calm:
			clear_selection()          # then deselects; a third Esc opens the menu
		else:
			set_paused(true)
		get_viewport().set_input_as_handled()
		return
	for slot in VerbBar.SLOTS:
		if e.is_action_pressed(slot.action):
			verb_armed.emit(slot.mode)         # a key press arms at once: no animation on keyboard actions
			get_viewport().set_input_as_handled()
			return
	if e.is_action_pressed("quest_card"):
		quest_card.toggle()        # a key press folds it at once: no animation on keyboard-triggered actions
		return
	if e.is_action_pressed("journal"):
		open_view("journal")
		return
	if e.is_action_pressed("family_tree"):
		open_view("tree")
		return
	if e.is_action_pressed("gift") or (mode == Modes.BEFRIEND and e is InputEventKey and e.pressed and e.keycode == KEY_5):
		gift_pressed.emit()
		return
	if e.is_action_pressed("gift_cycle"):
		gift_cycle_pressed.emit()
		return
	if e.is_action_pressed("loadout"):
		onboarding.notify("loadout")
		loadout_requested.emit()
		return
	for i in 4:
		if e.is_action_pressed("ability_%d" % (i + 1)):
			_press(i)
			return
	if e.is_action_pressed("guard"):
		onboarding.notify("guard")
		guard_pressed.emit()
	elif e.is_action_pressed("dodge_right") and loadout_available and not fight:
		nest_requested.emit()          # E at the nest: edit the creature (nothing to dodge here)
	elif e.is_action_pressed("dodge_left"):
		onboarding.notify("guard")
		dodge_pressed.emit(-1)
	elif e.is_action_pressed("dodge_right"):
		onboarding.notify("guard")
		dodge_pressed.emit(1)
	elif e.is_action_pressed("radial_reopen"):
		if not selected.is_empty():
			open_radial()

func _unpin_keys() -> void:
	keys_pinned = false
	var dev = get_node_or_null("/root/Dev")
	if dev != null and dev.legend != null:
		dev.legend.pin_sheet(false)

# The hint line: one at a time, from the situation (docs 7.15); silent in menus and once everything is learned.
func _onboard(dt: float) -> void:
	var sit := {"ring": ring.visible, "mode": mode != Modes.NONE, "fight": fight and not pointer_calm,
		"carcass": int(selected.get("carcass_meat", -1)) >= 0, "nest": loadout_available}
	var h: Dictionary = onboarding.update(dt, sit) if not paused and not stub.open and not journal.open and not dying else {}
	if end_card.open:
		h = {}                             # the end card is read alone
	words.set_hint(h.get("text", ""), h.get("keys", ""))
	ring.names_all = selections <= 3 or onboarding.current == 3

func set_nest_edit_available(on: bool) -> void:
	menu.nest_edit_available = on

func set_loadout_available(on: bool) -> void:
	loadout_available = on
	menu.loadout_available = on
