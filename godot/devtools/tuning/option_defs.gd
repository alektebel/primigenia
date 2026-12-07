extends RefCounted
## The choice options that exist today (F10 option mode). Called once the island is ready (dev.gd); every setter is
## presentation or goes through an existing debug op, none touches core/. TODO list: docs/godot/DEVTOOLS.md.

const DBG_CLOCK := 5
const TICKS_PER_HOUR := 500.0      # a day is 12000 ticks (console `time`)
## hour of day of each light value; live = no jump
const LIGHT_HOURS := {"dawn": 6.8, "day": 12.5, "dusk": 18.2, "night": 0.0}
const CAMERA_Z := {"close": 0.0, "mid": 0.15, "far": 0.40, "tactical": 0.70}
const STARTERS := ["hatchling", "a_grazer", "b_runner", "c_sprawler", "d_knuckle"]
const Gait := preload("res://locomotion/loco_gait.gd")
const DigAnim := preload("res://actions/dig_anim.gd")
const ActionClock := preload("res://actions/action_clock.gd")

static func register(reg, island, console_registry = null) -> void:
	_creature(reg, island)
	_hatch(reg)
	_wingbeat(reg, island)
	_look(reg)
	_light(reg)
	_sky(reg, island)
	_camera(reg, island)
	_follow(reg)
	_world(reg)
	_overlays(reg, console_registry)
	_ring(reg)
	_lab(reg)
	_movement(reg)
	_speed(reg)
	_stamina(reg)

## Starter body: respawns the player with that genome through the existing evolve path (lineage_form, logged by the stage).
static func _creature(reg, island) -> void:
	var files: Dictionary = Game.STARTER_FILES
	reg.add_choice("starter", "creature", STARTERS, Game.STARTER, Callable(), func(v):
		if island != null and island.get("stage") != null:
			var err: String = preload("res://game/stage/lineage_session.gd").evolve_file(island, files[v])
			if err != "":
				push_warning("option starter %s: %s" % [v, err]),
		true, {"desc": "respawns the player body with that genome (a debug path: the old body stays as a cousin)."})

## Hatch animation (docs/briefs/hatch-anim.md): which of the three candidate hatches plays after a nest edit; `current` stays the default until the owner picks.
static func _hatch(reg) -> void:
	var HS := preload("res://game/stage/hatch_sequence.gd")
	reg.add_choice("hatch", "creature", HS.VERSIONS, "current", func(): return HS.version, func(v): HS.version = str(v), false,
		{"desc": "which hatch plays after a nest edit: current, wriggle (A), burst (B), peck (C). Visual only; F10 then Evolve in the editor to see it."})

## Wingbeat scaling (A56 open question, owner decides): the game's Pennycuick-style 4.5 m^-1/6 against the flight lab's geometric
## similarity 4.8 m^-1/3. Masses are the lab table's (starter B 36 kg, hatchling 30 kg); the live player's own rate is in `fly report`.
const BEAT_GAME := "game m^-1/6"
const BEAT_LAB := "lab m^-1/3"
static func _beat_desc() -> String:
	var Wing := preload("res://locomotion/loco_wing.gd")
	return "wingbeat rate law. B (36 kg): game %.1f Hz, lab %.1f Hz; hatchling (30 kg): game %.1f Hz, lab %.1f Hz; a 0.4 kg bird: game %.1f, lab %.1f. Applies to the wings at once (`fly report` shows the live rate)." % [
		Wing.beat_hz(36.0, "game"), Wing.beat_hz(36.0, "lab"), Wing.beat_hz(30.0, "game"), Wing.beat_hz(30.0, "lab"), Wing.beat_hz(0.4, "game"), Wing.beat_hz(0.4, "lab")]

static func _wingbeat(reg, island) -> void:
	var Wing := preload("res://locomotion/loco_wing.gd")
	reg.add_choice("wingbeat", "creature", [BEAT_GAME, BEAT_LAB], BEAT_GAME,
		func(): return BEAT_LAB if Wing.scaling == "lab" else BEAT_GAME,
		func(v):
			Wing.scaling = "lab" if v == BEAT_LAB else "game"
			var fl = island.get("flight") if island != null else null
			if fl != null:
				fl.rescale_wingbeat(),
		false, {"desc": _beat_desc()})

static func _look(reg) -> void:
	reg.add_choice("skin", "look", ["v1", "pre-v1"], "v1",
		func(): return "v1" if CreatureMaterials.realism else "pre-v1",
		func(v): CreatureMaterials.realism = (v == "v1"), false,
		{"desc": "realism pilot skin or the pre-pilot look; applies to creatures built after the change (change the starter)."})

	reg.add_choice("joints", "look", Array(CreatureJoints.NAMES), "40%",
		func(): return CreatureJoints.level_name(),
		func(v): CreatureJoints.set_level_name(v), false,
		{"desc": "size of the knee balls, limb roots (today = the old straight-up root) and the creator's vertebrae and joint handles (owner 456212): keeps 75 / 55 / 40 % of today's excess over the smallest size that still covers the joint; today = the old size. Applies to creatures built after the change (change the starter) and to the creator at its next rebuild."})

static func _light(reg) -> void:
	reg.add_choice("light", "light", ["live", "dawn", "day", "dusk", "night"], "live", Callable(), func(v):
		var st = Game.stage
		if v != "live" and st != null:
			st.debug_now({"op": DBG_CLOCK, "a": int(LIGHT_HOURS[v] * TICKS_PER_HOUR)}),
		true, {"desc": "jumps the clock: dawn 6:48, day 12:30, dusk 18:12, night 0:00 (a logged debug op)."})

## H2, the real sky (docs/briefs/sky-h2.md). `sky` painted (default until the owner approves) | real; quality low always stays painted.
## Knobs, neutral values in brackets: exposure x1.0, sun warmth 0.0, haze x1.0 (the Mie coefficients; the LUTs rebuild on a worker thread).
static func _sky(reg, _island) -> void:
	var Atmo := preload("res://game/island/atmosphere.gd")
	reg.add_choice("sky", "sky", ["painted", "real"], "painted",
		func(): return Atmo.current.mode if is_instance_valid(Atmo.current) else Atmo.mode_default,
		func(v):
			Atmo.mode_default = v
			if is_instance_valid(Atmo.current):
				Atmo.current.set_mode(v),
		false, {"desc": "painted = today's gradient sky; real = Hillaire 2020 atmosphere (sky-view LUT, sun disc). Quality low keeps painted. Night is painted either way. Clouds are the same on both."})
	reg.add("sky/exposure", "sky", 0.25, 4.0, 0.05, Atmo.EV_NEUTRAL,
		func(): return Atmo.current.exposure if is_instance_valid(Atmo.current) else Atmo.EV_NEUTRAL,
		func(v): if is_instance_valid(Atmo.current): Atmo.current.set_knobs(v, Atmo.current.warmth, Atmo.current.haze))
	reg.add("sky/warmth", "sky", -1.0, 1.0, 0.05, Atmo.WARMTH_NEUTRAL,
		func(): return Atmo.current.warmth if is_instance_valid(Atmo.current) else Atmo.WARMTH_NEUTRAL,
		func(v): if is_instance_valid(Atmo.current): Atmo.current.set_knobs(Atmo.current.exposure, v, Atmo.current.haze))
	reg.add("sky/haze", "sky", 0.2, 4.0, 0.05, Atmo.HAZE_NEUTRAL,
		func(): return Atmo.current.haze if is_instance_valid(Atmo.current) else Atmo.HAZE_NEUTRAL,
		func(v): if is_instance_valid(Atmo.current): Atmo.current.set_knobs(Atmo.current.exposure, Atmo.current.warmth, v))
	# ARTISTIC multipliers (A111): saturation neutral 1.0 (default SAT_ART), adapt neutral 1.0 = full adaptation, 0 = fixed exposure (default ADAPT_ART).
	reg.add("sky/saturation", "sky", 0.6, 2.0, 0.05, Atmo.SAT_ART,
		func(): return Atmo.current.saturation if is_instance_valid(Atmo.current) else Atmo.SAT_ART,
		func(v): if is_instance_valid(Atmo.current): Atmo.current.set_look(v, Atmo.current.adapt))
	reg.add("sky/adapt", "sky", 0.0, 1.0, 0.05, Atmo.ADAPT_ART,
		func(): return Atmo.current.adapt if is_instance_valid(Atmo.current) else Atmo.ADAPT_ART,
		func(v): if is_instance_valid(Atmo.current): Atmo.current.set_look(Atmo.current.saturation, v))

static func _camera(reg, island) -> void:
	reg.add_choice("view", "camera", ["default", "close", "mid", "far", "tactical"], "default", Callable(), func(v):
		var ch = island.get("chase") if island != null else null
		if ch == null:
			return
		if v == "default":
			ch.reset_behind()
		else:
			ch.set_zoom(CAMERA_Z[v], true),
		false, {"desc": "zoom presets of the chase camera (z 0, 0.15, 0.40, 0.70)."})

## After an orbit: the camera returns behind, stays, or returns only while running (the menu's Camera page, saved in the settings).
static func _follow(reg) -> void:
	var CS := preload("res://game/player/camera_settings.gd")
	reg.add_choice("follow", "camera", CS.FOLLOWS, "stays",
		func(): return str(Game.settings.get("camera/follow", "stays")),
		func(v): Game.settings["camera/follow"] = v, false,
		{"desc": "what the camera does after you orbit it: returns behind the creature, stays where you put it (default), or returns only while the creature runs or fights (default: stays)."})

static func _world(reg) -> void:
	var cur := str(Game.settings.get("quality", "auto"))     # the default is what the player's settings file says
	reg.add_choice("quality", "world", ["auto", "low", "medium", "high"], cur,
		func(): return str(Game.settings.get("quality", "auto")),
		func(v): Game.settings["quality"] = v, false,
		{"desc": "render tier; it is read when the island is built, so it applies at the next island start."})

## Fight ring (docs/briefs/fight-ring.md): a grey 80 x 80 m arena with counters for attack timing, movement and cancelled attacks. Picking a
## preset leaves the island for the ring (Esc comes back); "off" is the resting value. Dev only, never reaches C of the island.
static func _ring(reg) -> void:
	var ids: Array = ["off"]
	var dis := {}
	for p in preload("res://devtools/ring/ring_session.gd").PRESETS:
		ids.append(str(p.id))
		if p.has("needs") and not preload("res://devtools/ring/ring_session.gd").preset_available(str(p.id)):
			dis[str(p.id)] = "needs %s (A108), not merged" % p.needs
	reg.add_choice("fight ring", "world", ids, "off", func(): return "off", func(v):
		if str(v) != "off" and Game.has_method("goto_ring"):
			Game.goto_ring(str(v)),
		false, {"desc": "tools: a flat grey arena with checker, distance rings and attack counters (presses, landed, missed, cancelled with the reason). Right picks a preset and opens it; Esc inside returns to the island.", "disabled": dis})

## The loop lab (docs/plans/loop-lab.md): two arenas on the real C world, one for the fight beats and one for befriending as song. Loop mode comes later.
static func _lab(reg) -> void:
	reg.add_choice("loop lab", "world", ["off", "fight arena", "song arena", "matrix", "loop mode (later)"], "off", func(): return "off", func(v):
		if str(v) == "fight arena" and Game.has_method("goto_arena"):
			Game.goto_arena("fight")
		elif str(v) == "song arena" and Game.has_method("goto_arena"):
			Game.goto_arena("song")
		elif str(v) == "matrix" and Game.has_method("goto_arena"):
			Game.goto_arena("matrix"),
		false, {"desc": "tools: the fight arena (the raider scout, your siblings join), the song arena (echo the Rondo's 3-note phrase with 1-3, then U to recruit) and the matrix (fights and befriending in every combination; Tab / Shift+Tab cycle, Enter rates). Right picks one and opens it; Esc inside returns. Keys: R restart, T speed, P pause, N step, L labels, K checklist, F eat.",
			"disabled": {"loop mode (later)": "loop mode is a later step (LL-3)"}})

static func _overlays(reg, console_registry) -> void:
	reg.add_choice("path", "overlays", ["off", "on"], "off",
		func():
			var o = console_registry.services.get("path_overlay") if console_registry != null else null
			return "on" if o != null and o.enabled else "off",
		func(v):
			var o = console_registry.services.get("path_overlay") if console_registry != null else null
			if o != null:
				o.set_enabled(v == "on"), false,
		{"desc": "the planned GO route drawn on the ground."})
	reg.add_choice("notes", "overlays", ["off", "on"], "off",
		func(): return "on" if Dev.flag != null and Dev.flag.pins_overlay else "off",
		func(v): if Dev.flag != null: Dev.flag.set_pins_overlay(v == "on"), false,
		{"desc": "pins on every open note (always shown in flag mode, Shift+F8)."})
	reg.add_choice("legend", "overlays", ["off", "on"], "off",
		func(): return "on" if Dev.legend != null and Dev.legend.corner_visible else "off",
		func(v): if Dev.legend != null: Dev.legend.corner_visible = (v == "on"), false,
		{"desc": "the creature legend corner hint (key list)."})

static func _movement(reg) -> void:
	reg.add_choice("attack set", "movement", ["A (A74 picks)", "B (A75 extras)"], "A (A74 picks)",
		func(): return "B (A75 extras)" if ActionClock.attack_set == "b" else "A (A74 picks)",
		func(v): ActionClock.attack_set = "b" if str(v).begins_with("B") else "a", false,
		{"desc": "context attacks (A72/A74/A75): A = the owner's A74 picks. B = the second options he also liked: bite walking slow-step and far run-up snap, pounce standing quick spring and walking leap off the stride, and a spit pressed without hold is the glob (the charged lob from far). Same C timing; the roar far bellow-in-stride needs a different C state and is not in set B."})
	reg.add_choice("dig", "movement", DigAnim.VERSIONS, DigAnim.VERSIONS[0],
		func(): return DigAnim.version,
		func(v): DigAnim.version = str(v), false,
		{"desc": "how the body digs (docs/briefs/dig-look.md; the owner picks, none is final): A rake = forelegs claw one after the other; B scoop = both forelegs scoop together, the body rocks, deep nod; C kick = forelegs braced, body low and wiggling, the hind legs kick the soil out behind. A body with no forelegs digs with its mouth. Applies at once, the dig itself (C, ~2 s) is the same."})
	reg.add_choice("style", "movement", ["a42 port", "longer-lower", "froude default"], "a42 port",
		func(): return {"a42": "a42 port", "longer": "longer-lower", "froude": "froude default"}[Gait.style_mode],
		func(v): Gait.style_mode = {"a42 port": "a42", "longer-lower": "longer", "froude default": "froude"}[v], false,
		{"desc": "move styles (A42/A43): diagonal sprawl walk, slinky stalk (starter B), canter, rotary gallop; bipeds bouncier; longer-lower lengthens and lowers; froude default = the Froude gaits alone."})
	reg.add_choice("gait", "movement", ["today", "froude"], "froude",
		func(): return "froude" if Gait.froude_mode else "today",
		func(v): Gait.froude_mode = (v == "froude"), false,
		{"desc": "gait rules: froude = the gait lab's 9 rules (gait from Fr, duty curves, stride law, footfalls, bob, blends); today = the pre-port rules. Creatures already built keep their gait state, the new rules apply to every step."})
	reg.add_choice("body first", "movement", ["off", "soft", "medium", "firm"], "off",
		func(): return Gait.body_first,
		func(v): Gait.body_first = str(v), false,
		{"desc": "starts and stops (B1, A215; tracker M7.1): off = today. soft / medium / firm (link stiffness c = 2 / 3 / 4): the body lags the C root a little, leans into a start, pitches forward and rocks back once on a stop, and the feet land at the body's capture point (ahead in a stop, behind in a start) while it accelerates or brakes. Steady walking and running are unchanged. Applies at once. Try it: Shift to run, release to stop, with the zoo course startstop (`--zoo=hero,giant,mite --course=startstop`)."})
	reg.add_choice("gallop look", "movement", ["bold (default for now)", "natural", "subtle"], "bold (default for now)",
		func(): return {"bold": "bold (default for now)", "natural": "natural", "subtle": "subtle"}[Gait.gallop_look],
		func(v): Gait.gallop_look = str(v).split(" ")[0], false,
		{"desc": "quadruped gallop and canter: bold = 34% of the cycle in the air, two clear leg pairs, body rock x2, spine gather/extend, bigger bob, head counter-motion (canter milder); natural = the A42 table; subtle = calmer. Applies when the style next changes."})

## Speed knobs (owner 2026-11-22, "the creature moves too slow"): C motion parameters walk_fr (walk Froude number, default .24) and
## sprint_k (run Froude number, default 2.2 since A54; it was 1.5); both go through the logged PARAM debug op, so a session with them replays bit for bit.
## v = sqrt(Fr g h) with h = 0.56 * body radius (core/src/stage_world.c gait_speed). The choice description shows the m/s of the
## current player body.
const DBG_PARAM := 7
const HIP_PER_RADIUS := 0.56
const WALK_CHOICES := {"physics 0.24 (B ~1.1 m/s)": 0.24, "brisk 0.45 (B ~1.4 m/s)": 0.45, "fast 0.8 (B ~1.9 m/s)": 0.8, "2 m/s for B (~0.86)": 0.86}
const RUN_CHOICES := {"1.5": 1.5, "2.2 (default)": 2.2, "3.0": 3.0}

## Speed in m/s of a body of radius r (m) at Froude number fr.
static func speed_ms(fr: float, radius: float) -> float:
	return sqrt(fr * 9.81 * HIP_PER_RADIUS * radius)

static func _player_radius() -> float:
	var st = Game.stage
	if st == null or st.cur == null or st.cur.entities.is_empty():
		return 0.85
	return maxf(0.6, float(st.cur.entities[0].get("radius_cm", 60)) * 0.01)

static func _param_index(name: String) -> int:
	for p in CporeWorld.params():
		if p.name == name:
			return int(p.index)
	return -1

static func _set_param(name: String, v: float) -> void:
	var st = Game.stage
	var idx := _param_index(name)
	if st != null and idx >= 0:
		st.debug_now({"op": DBG_PARAM, "a": idx, "v": v})

static func _speed_desc(walk_fr: float, run_fr: float) -> String:
	var r := _player_radius()
	return "your creature (r %.2f m): walks %.1f m/s, runs %.1f m/s. " % [r, speed_ms(walk_fr, r), speed_ms(run_fr, r)]

static func _speed(reg) -> void:
	var cur_walk := [0.24]
	var cur_run := [2.2]
	reg.add_choice("walk speed", "movement", WALK_CHOICES.keys(), WALK_CHOICES.keys()[0], Callable(), func(v):
		cur_walk[0] = float(WALK_CHOICES[v])
		_set_param("walk_fr", cur_walk[0])
		reg.choices["walk speed"].desc = _speed_desc(cur_walk[0], cur_run[0]) + "walk Froude number (motion parameter walk_fr); player and wild walkers; the legs follow the speed.",
		true, {"desc": _speed_desc(0.24, 2.2) + "walk Froude number (motion parameter walk_fr); player and wild walkers; the legs follow the speed."})
	reg.add_choice("run speed", "movement", RUN_CHOICES.keys(), "2.2 (default)", Callable(), func(v):
		cur_run[0] = float(RUN_CHOICES[v])
		_set_param("sprint_k", cur_run[0])
		reg.choices["run speed"].desc = _speed_desc(cur_walk[0], cur_run[0]) + "run Froude number (motion parameter sprint_k), Shift or Ctrl.",
		true, {"desc": _speed_desc(0.24, 2.2) + "run Froude number (motion parameter sprint_k), Shift or Ctrl."})

## Infinite stamina (owner, P3 299e28): Dev.infinite_stamina keeps the C debug flag INF_STAMINA equal to this choice with one logged FLAGS op.
## Default on for a person at the game, off under a harness (the node decides). Covers the run bar, move stamina and the fight's creature.
static func _stamina(reg) -> void:
	var node = Dev.infinite_stamina if Dev != null else null
	var def := "on" if node != null and node.on else "off"
	reg.add_choice("infinite stamina", "movement", ["on", "off"], def,
		func(): return "on" if node != null and node.on else "off",
		func(v): if node != null: node.set_on(v == "on"), true,
		{"desc": "dev: run bar, move stamina and the fight's stamina stay full (C debug flag, one logged op, hp untouched). Default on in dev builds you play, off in tests, scenarios, the agent and the loop bot."})
