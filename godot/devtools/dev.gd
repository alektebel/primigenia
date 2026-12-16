extends Node

const FrameProfile := preload("res://devtools/frame_profile.gd")
## Autoload "Dev": the dev tools root (PLAN-devtools.md). The key legend is always on; everything else
## is created here only when `enabled`.
##
## Owner-question defaults live in the constants below so they are easy to change in one place.

const Legend := preload("res://devtools/legend.gd")
const TimeControl := preload("res://devtools/time_control.gd")
const Console := preload("res://devtools/console/console.gd")
const Sites := preload("res://devtools/sites.gd")
const TuningRegistry := preload("res://devtools/tuning/registry.gd")
const TuningPanel := preload("res://devtools/tuning/panel.gd")
const Feedback := preload("res://devtools/feedback.gd")
const AgentServer := preload("res://devtools/agent/agent_server.gd")
const SitePicker := preload("res://devtools/site_picker.gd")
const PathOverlay := preload("res://devtools/path_overlay.gd")
const OptionsHud := preload("res://devtools/tuning/options_hud.gd")
const FlagMode := preload("res://devtools/notes/flag_mode.gd")
const NoteCard := preload("res://devtools/notes/note_card.gd")
const NotesBrowser := preload("res://devtools/notes/notes_browser.gd")
const MetaOverlay := preload("res://devtools/notes/meta_overlay.gd")
const NoteMeta := preload("res://devtools/notes/note_meta.gd")
const NoteCommands := preload("res://devtools/notes/note_commands.gd")
const QuestionCard := preload("res://devtools/questions/question_card.gd")
const QuestionCommands := preload("res://devtools/questions/question_commands.gd")
const LoopRecorder := preload("res://devtools/loop/loop_recorder.gd")
const LoopCommands := preload("res://devtools/loop/loop_commands.gd")
const InfiniteStamina := preload("res://devtools/infinite_stamina.gd")
const OptionDefs := preload("res://devtools/tuning/option_defs.gd")

## 1. Dev tools ON in every debug build (the editor and `godot --path godot`); `--dev` forces on in any
##    build, `--no-dev` forces off.
const ON_IN_DEBUG_BUILDS := true
## 2. The console key is the physical key left of 1 and F12 (see project.godot, action dev_console).
## 3. F8 feedback folder: repo-root `feedback/` (git-ignored) when writable, else user://feedback/.
const FEEDBACK_REPO_DIR := "feedback"
const FEEDBACK_USER_DIR := "user://feedback"
## 5. Island fights next to cliffs or water: stop the fighters at the edge (PLAN-heights H2).
## 6. Island mode (FIELD terrain) stays out of the WASM and Python bindings in C0.
## 7. Caves stay unwalkable in C0 (no interior in the heightfield).

var fast_playtest: CanvasLayer
var enabled := false
var legend: CanvasLayer
var time_control: CanvasLayer
var infinite_stamina: Node    # dev toggle (default on for a person at the game, off in harnesses)
var picker: CanvasLayer
var agent: Node               # AgentServer when started with --agent
var feedback: CanvasLayer
var tuning                    # TuningRegistry (entries appear when the island is ready)
var tuning_panel: CanvasLayer
var options_hud: CanvasLayer  # F10 option mode
var flag: CanvasLayer         # flag mode and in-game notes (Shift+F8)
var note_card: CanvasLayer    # the N note card (Ctrl+N quick note)
var browser: CanvasLayer      # the notes browser (Shift+N)
var meta_overlay: CanvasLayer # the live metadata overlay (F11)
var loop: Node                # LoopRecorder: the creature-loop JSONL (always on in play and in tests, not only with dev tools)
var questions: CanvasLayer    # owner question cards and the pause-menu list
var sites                     # Sites for the running island (built when it is ready)
var console: CanvasLayer     # console.console.registry is the command registry (also used by the agent socket)

## Command-line flags a release build still honours after "--" (A240, ALPHA-2); every other flag is dropped.
const RELEASE_ARGS := ["--ship-check", "--menu", "--classic-menu", "--pointer", "--grey"]

## The user args of this run. In a release export only RELEASE_ARGS survive: --dev, --fast, --arena, --blob-lab,
## --play, --agent, --scenario, --cell, --zoo-case, --genome and the rest are ignored. Editor and debug runs see all of them.
static func user_args(debug_build: bool = OS.is_debug_build(), args: PackedStringArray = OS.get_cmdline_user_args()) -> PackedStringArray:
	if debug_build:
		return args
	var out := PackedStringArray()
	for a in args:
		if a in RELEASE_ARGS:
			out.append(a)
	return out

## The player note key (N, Ctrl+N) works in every build; it is the tester's feedback path. Nothing else does in release.
var notes_on := false

static func compute_enabled(args: PackedStringArray, debug_build: bool) -> bool:
	if not debug_build:
		return false      # a release export: no dev tool, not even with --dev
	if "--no-dev" in args:
		return false
	if "--dev" in args:
		return true
	return ON_IN_DEBUG_BUILDS and debug_build

func _ready() -> void:
	enabled = compute_enabled(OS.get_cmdline_user_args(), OS.is_debug_build())
	notes_on = true
	loop = LoopRecorder.new()
	loop.name = "LoopRecorder"
	add_child(loop)
	legend = Legend.new()
	legend.name = "Legend"
	add_child(legend)
	if not enabled:
		note_card = NoteCard.new()      # release: the player note key only
		note_card.name = "NoteCard"
		add_child(note_card)
	if enabled:
		Feedback.install_logger()
		feedback = Feedback.new()
		feedback.name = "Feedback"
		add_child(feedback)
		time_control = TimeControl.new()
		time_control.name = "TimeControl"
		add_child(time_control)
		infinite_stamina = InfiniteStamina.new()
		infinite_stamina.name = "InfiniteStamina"
		add_child(infinite_stamina)
		console = Console.new()
		console.name = "Console"
		add_child(console)
		picker = SitePicker.new()
		picker.name = "SitePicker"
		picker.registry = console.registry if console.registry != null else null
		add_child(picker)
		tuning = TuningRegistry.new()
		tuning.register_commands(console.registry)
		tuning_panel = TuningPanel.new()
		tuning_panel.name = "TuningPanel"
		tuning_panel.tuning = tuning
		add_child(tuning_panel)
		options_hud = OptionsHud.new()
		options_hud.name = "OptionsHud"
		options_hud.tuning = tuning
		add_child(options_hud)
		flag = FlagMode.new()
		flag.name = "FlagMode"
		add_child(flag)
		note_card = NoteCard.new()
		note_card.name = "NoteCard"
		add_child(note_card)
		browser = NotesBrowser.new()
		browser.name = "NotesBrowser"
		add_child(browser)
		meta_overlay = MetaOverlay.new()
		meta_overlay.name = "MetaOverlay"
		add_child(meta_overlay)
		NoteCommands.register(console.registry, flag)
		questions = QuestionCard.new()
		questions.name = "Questions"
		add_child(questions)
		QuestionCommands.register(console.registry, questions)
		LoopCommands.register(console.registry, loop)
		fast_playtest = preload("res://devtools/fast_playtest.gd").new()
		add_child(fast_playtest)
		fast_playtest.register_commands(console.registry)
		if "--agent" in OS.get_cmdline_user_args():
			agent = AgentServer.new()
			agent.name = "AgentServer"
			add_child(agent)
		Game.island_ready.connect(_on_island_ready)
		Game.loop_event.connect(func(n: String, _d: Dictionary) -> void: question_event(n))

func _on_island_ready() -> void:
	if Game.data == null or Game.stage == null:
		return
	sites = Sites.new()
	sites.seed_id = int(Game.settings.seed)
	sites.list = Sites.for_island(Game.data, Game.terrain.get("params", {}), Game.stage.world.get_setup())
	sites.load_bookmarks()
	console.registry.services["sites"] = sites
	if console.registry.services.get("path_overlay") == null:
		var po := PathOverlay.new()
		add_child(po)
		console.registry.services["path_overlay"] = po
	tuning.bind_sim(Game.stage)
	tuning.bind_island(get_tree().current_scene)
	var isl = get_tree().current_scene
	if isl != null and isl.get("flight") != null:
		isl.flight.register_console(console.registry)
	OptionDefs.register(tuning, isl, console.registry)
	_apply_opts_arg()
	fast_playtest.island_ready(isl, sites)
	picker.sites = sites
	picker.registry = console.registry

## `-- --opts="light=day skin=v1"` sets option-mode variants once the island is ready (scorecards, agents).
func _apply_opts_arg() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--opts="):
			var r: Dictionary = console.registry.execute("opt " + a.substr(7).strip_edges())
			if not r.ok:
				push_warning("--opts: " + str(r.error))

## Both A/B slots and the active one, recorded by scenarios and feedback bundles.
func tuning_state() -> Dictionary:
	return tuning.state() if tuning != null else {}

func _process(_dt: float) -> void:
	if not FrameProfile.enabled:
		_profile__process(_dt)
		return
	FrameProfile.begin()
	_profile__process(_dt)
	FrameProfile.end(&"dev monitors")

func _profile__process(_dt: float) -> void:
	if enabled:
		NoteMeta.sample(_dt)
	if enabled and tuning != null and legend != null:
		legend.header_extra = tuning.chip()

## Game events the owner questions wait for (`when: on_event:<name>`): first_evolve, quest_done:<task id>.
func question_event(name: String) -> void:
	if questions != null:
		questions.notify_event(name)
