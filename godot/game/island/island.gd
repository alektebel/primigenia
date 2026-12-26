extends Node3D

const FrameProfile := preload("res://devtools/frame_profile.gd")
# The island scene: sky/environment, sun, terrain chunks, water, grass, the 10 Hz stage world,
# creatures, chase camera and controls. Built in code from Game.data (set by the boot flow).

const Look := preload("res://game/island/look.gd")
const WorldLight := preload("res://game/island/world_light.gd")
const LookMap := preload("res://game/island/look_map.gd")
const EnvironmentFactory := preload("res://game/island/environment.gd")
const TerrainChunks := preload("res://game/island/terrain_chunks.gd")
const Water := preload("res://game/island/water.gd")
const Rivers := preload("res://game/island/rivers.gd")
const Clouds := preload("res://game/island/clouds.gd")
const Grass := preload("res://game/island/grass.gd")
const StageWorld := preload("res://game/stage/stage_world.gd")
const CaveSite := preload("res://game/island/cave_site.gd")
const DayNight := preload("res://game/island/day_night.gd")
const Atmosphere := preload("res://game/island/atmosphere.gd")
const StageSetup := preload("res://game/stage/stage_setup.gd")
const Profile := preload("res://game/stage/profile.gd")
const PlayerInput := preload("res://game/player/player_input.gd")
const Pointer := preload("res://game/player/pointer.gd")
const Gesture := preload("res://game/player/pointer_gesture.gd")
const ChaseCamera := preload("res://game/player/chase_camera.gd")
const CameraSettings := preload("res://game/player/camera_settings.gd")
const FlightMode := preload("res://game/player/flight_mode.gd")
const ActorHost := preload("res://game/actors/actor_host.gd")
const StageUI := preload("res://game/stage/stage_ui.gd")
const Scenario := preload("res://devtools/scenario.gd")
const SaveSlot := preload("res://game/stage/save_slot.gd")
const Hold := preload("res://game/stage/hold.gd")
const StrategicIcons := preload("res://game/island/strategic_icons.gd")
const GroundMarks := preload("res://game/island/ground_marks.gd")
const CellLegacy := preload("res://cell/cell_legacy.gd")
const Strings := preload("res://ui/strings.gd")

const FAR_GRASS_Z := 0.6          # zoom above which grass, shadows and models are switched off
const MODEL_OFF_Z := 0.85
const DEN_SEEN := 60.0
const ActionFeed := preload("res://actions/action_feed.gd")
const PlantGaze := preload("res://game/island/plant_gaze.gd")
const NestEgg := preload("res://game/island/egg.gd")
const EggTask := preload("res://game/stage/egg_task.gd")
const TuskGrip := preload("res://game/island/tusk_grip.gd")
var _carried: MeshInstance3D = null     # the egg in the scout's mouth
const CameraOccluders := preload("res://game/player/camera_occluders.gd")

var terrain_chunks: Node3D
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var atmosphere                 # Atmosphere: the real sky (H2); painted unless the F10 option `sky` says real
var day_night                  # DayNight: sun, ambient and exposure follow the C clock
var cave_site                  # CaveSite: the hidden chamber (null/off when the world has none)
var _hidden := {}              # entity id -> true while a nocturnal creature sleeps (draw nothing)
var water: Node3D
var rivers: Node3D
var props := preload("res://game/island/island_props.gd").new()
var grass: MultiMeshInstance3D
var camera: Camera3D
var debug_camera: Camera3D       # alias of camera (tests and evidence move it directly)
var stage: Node
var player_input
var chase
var stage_ui
var first_steps: Node            # FirstSteps: the guided start (game/stage/first_steps.gd)
var cine: Node                   # Cine: the prologue's cinematics (game/stage/cine/cine_director.gd)
var first_quest                  # FirstQuest: the task chain, the dig verb and the flame's burn (game/stage/first_quest.gd)
var autosave: Node             # Autosave (game/stage/autosave.gd)
var hold: Node                 # Hold (game/stage/hold.gd) while a continued game waits for the first press
var _save_failed := false      # the save that was to be continued did not load: back to the start screen
var ground_marks               # GroundMarks: the white circle where you click, the rings under creatures
var _had_dest := false
var _hover_id := -1            # the creature under the pointer (7.16): its ring shows after 0.25 s
var _hover_t := 0.0
var _hover_poll := 0.0
var _hover_mouse := Vector2(-1, -1)
var hosts := {}                  # entity id -> ActorHost
var chase_enabled := true
var player_pos := Vector3.INF
var flight                         # FlightMode: the dev-flag flight test (null before the stage is built)
var last_click := Vector2.ZERO     # screen position of the last click that picked a creature (the radial opens there)
var occluders_enabled := true
var _cam_prev_player = null     # Vector2: where the player was at the last camera update
const CAM_CUT_M := 25.0          # a player move this big in one frame is a teleport: the camera cuts
var icons: CanvasLayer
var pois_fn: Callable            # sites hook for the strategic map (see strategic_icons.gd; D2 registry plugs in here)
var _mouse_held := false
var _follow_clock := 0.0       # hold to follow: the mouse target is sent at most every FOLLOW_PERIOD s
const FOLLOW_PERIOD := 0.15
var _genome: Dictionary = {}
var _family_genome: Dictionary = {}      # the body of the last evolution: the siblings keep its shape until the next one (A263.6); the paint is always the player's
var _line_genome: Dictionary = {}        # the first body of the line: what the creator's handles measure from (A261.1)
var _garfio_profile: Dictionary = {}   # kept so creatures spawned later (dev console, scenarios) get a body
var gaze := PlantGaze.new()        # plants noticed by resting the pointer on them (brief creature-fixes 6)
var _gaze_poll := 0.0
var gesture := Gesture.new()       # the left button: click, hold or orbit drag
var _orbit_btn := 0               # right/middle button held (1 = right, 2 = middle)
var _mid_travel := 0.0
var _far := false
var _sun_shadows_ok := true    # the sun draws a shadow map on this tier (WorldLight); low does not
var first_loop_sites := {}
var first_loop_markers: Node3D
var valley_props: Node3D
var paint_forest: PaintForest   # PW-1 painted trees of the alpha valley; absent in the bare grey view
var _nest := Vector2.ZERO
var family: Node3D                  # Family: the siblings at the nest (visual only, no C slots)
var _open_z := -1.0                 # the zoom of the widened opening shot while it holds; -1 = released
const FL1_OPEN_M := 11.8            # least opening camera distance: 10 body heights of the former starter (1.17 m), which held the family
var _den = null
var _den_seen := false
var action_feed := ActionFeed.new()   # C state -> action signals (read only)
var dodge_hint := {"dir": 0, "until": 0}     # the player's dodge key, for the dodge animation's side
var ui_mode := &""
var selected_id := -1
var action_signals: Dictionary = {}   # last frame's per-entity signals (tests read it)

func _ready() -> void:
	add_to_group("valley_look")
	build()

## Console `look grey|dressed` (Game.set_valley_look): live part of the switch. The terrain's grey uniform flips and everything in the group
## "dressing" (scatter, props and trees of the dressed valley, later briefs) is hidden in grey. The stand-ins of ValleyProps keep their colour
## until the next island load (they are gameplay markers, visible in both looks).
func apply_look(grey: bool) -> void:
	if terrain_chunks != null:
		terrain_chunks.set_grey(grey)
	get_tree().call_group("dressing", "set_visible", not grey)

# PLAN-rock step 9 switch (Game.settings.sun_shadows, off by default): terrain, scree, meadow and grass go dark in terrain shadows.
func set_sun_shadows(on: bool) -> void:
	if on:
		var ms: int = data_for_shadows().apply_sun_shadows(Look.sun_dir())
		print("sun shadows baked in %d ms" % ms)
	terrain_chunks.set_uniform("rock_shadows", 1.0 if on else 0.0)
	grass.set_sun_shadows(on)

## The nest follows the player's body: the hatchling gets a hatchling's nest, the Merodeador the full one (the C nest radius is not touched).
## The size is the C body's: in the alpha a new shape does not change it (A261.3).
func _nest_scale() -> float:
	var ents: Array = stage.cur.get("entities", []) if stage != null else []
	var r := int(ents[0].get("radius_cm", 0)) if not ents.is_empty() else 0
	return props.nest_scale_for(float(r if r > 0 else Profile.body_radius_cm(_genome.get("nodes", []))))

var _grip: TuskGrip
var _grip_host = null
var _grip_body = null
## The eggs in the bowl are the lives left; the one a scout stole is in its mouth.
func _nest_eggs(delta: float) -> void:
	var ents: Array = stage.cur.get("entities", [])
	var thief: int = EggTask.carrier(stage.cur, EggTask.mound(stage.cur))
	var who: int = thief if thief > 0 else 0       # a scout took it, or the player hatched from it
	props.set_eggs(int(stage.cur.get("parts", {}).get("eggs", 3)), Vector2(float(ents[who].x), float(ents[who].z)) if not ents.is_empty() else null)
	props.make_way(ents, delta)

## The stolen egg goes with the scout, in its tusks. After the bodies have moved: the grip is on the pose of this frame.
func _carry_egg() -> void:
	var thief: int = EggTask.carrier(stage.cur, EggTask.mound(stage.cur))
	var host = hosts.get(thief) if thief > 0 else null
	if host == null or not is_instance_valid(host) or not host.visible:
		if _carried != null:
			_carried.visible = false
		return
	if _carried == null:
		_carried = NestEgg.make()
		_carried.name = "CarriedEgg"
		add_child(_carried)
	_carried.visible = true
	if _grip_host != host or _grip_body != host.body:
		_grip_host = host
		_grip_body = host.body
		_grip = TuskGrip.new()
		_grip.setup(host.body, host.scale.y, NestEgg.HEIGHT)
	if _grip.ok:
		_carried.global_transform = _grip.carry(NestEgg.HEIGHT)
	else:                                # a mouth without tusks
		_carried.global_position = host.global_position + (host.mouth_world() - host.global_position) * host.scale.y - Vector3.UP * 0.046

## After the body changed (evolution, a loaded creature): rebuild only the nest if its size no longer fits.
func refit_nest() -> void:
	if props != null and props.has_node("Nest"):      # (the valley's nest is at the origin: a test for ZERO here meant it never grew)
		props.set_nest_scale(_nest_scale(), Game.data, _nest, int(Game.terrain.seed))
		grass.material.set_shader_parameter("nest_clear", props.clear_radii())

## The bare playability view (`--grey`, setting look = grey): no painted trees. Set by the I1-1 tier work; read here as plain settings.
func _bare_view() -> bool:
	return (Game.has_method("look_grey") and bool(Game.call("look_grey"))) or str(Game.settings.get("look", "")) == "grey" or bool(Game.settings.get("grey", false)) or not bool(Game.settings.get("paint_trees", true))

func _props_tier() -> int:
	var tier: int = terrain_chunks.tier
	if Game.settings.quality == "auto" and tier == 2:
		tier = 1
	return tier

func _place_props(setup: Dictionary, records_in = null) -> void:
	_nest = setup.nest
	grass.material.set_shader_parameter("nest_center", _nest)
	if first_loop_markers != null:
		first_loop_markers.grass = grass.material
		first_loop_markers.tell_grass()
	NestEgg.wear(_genome)
	props.nest_scale = _nest_scale()
	grass.material.set_shader_parameter("nest_clear", props.clear_radii())
	if valley_props != null:
		if records_in == null:
			records_in = props.records_for(Game.data, setup, int(Game.terrain.seed), _props_tier(), Game.settings)
		valley_props.add_home_forage(records_in, Game.data, setup.nest)
	await props.build(Game.data, setup, int(Game.terrain.seed), _props_tier(), Game.settings, records_in, _slice)

func data_for_shadows():
	return Game.data

var kit_reused := false            # terrain, water, rivers, grass and props came from Game's kit instead of being built
var build_ms := {}                # phase -> milliseconds of the last build (brief creature-fixes 5; printed once per entry)
var _phase_t := 0
var build_cpu_ms := {}
var build_stall_ms := {}
var slowest_frames: Array = []
var _phase_wait_us := 0
var _phase_worker_us := 0
var _frame_t := 0
var _frame_phase := "environment"
var _stage_was_paused := false
var new_game := false            # a player's, from the start screen: no save, no scenario, no bench, no arena

# The pieces that only depend on the terrain and the quality settings: Game parks them across a scene change.
func kit_nodes() -> Dictionary:
	return {"terrain": terrain_chunks, "water": water, "rivers": rivers, "grass": grass, "props": props}

func _phase(name: String) -> void:
	var now := Time.get_ticks_usec()
	build_ms[name] = (now - _phase_t) / 1000.0
	build_stall_ms[name] = _phase_wait_us / 1000.0
	build_cpu_ms[name] = (now - _phase_t - _phase_wait_us + _phase_worker_us) / 1000.0
	_phase_wait_us = 0
	_phase_worker_us = 0
	_phase_t = now
	Game.entry_phase(name)

const FrameGuard := preload("res://game/frame_guard.gd")
var frame_guard: Node = null       # lowers the picture when the game stays slow (A266.6)
var _building := false             # the island is being built across frames (a loading screen is up): nothing runs yet

## With a loading screen up, the build yields a frame between its phases so the screen animates; without one it never suspends.
func _slice() -> void:
	if Game.veil != null and is_instance_valid(Game.veil):
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		_phase_wait_us += Time.get_ticks_usec() - t

func _entry_frame() -> void:
	var now := Time.get_ticks_usec()
	if _frame_t > 0:
		slowest_frames.append({"phase": _frame_phase, "ms": (now - _frame_t) / 1000.0})
		slowest_frames.sort_custom(func(a, b): return a.ms > b.ms)
		slowest_frames.resize(mini(5, slowest_frames.size()))
	_frame_t = now

## A pure-data computation on a worker thread while the screen animates (only when the loading screen is up).
func _offload(fn: Callable) -> Variant:
	if Game.veil == null or not is_instance_valid(Game.veil):
		return fn.call()
	var th := Thread.new()
	var work := {"us": 0}
	th.start(func():
		var started := Time.get_ticks_usec()
		var result = fn.call()
		work.us = Time.get_ticks_usec() - started
		return result)
	while th.is_alive():
		await _slice()
	var result = th.wait_to_finish()
	_phase_worker_us += work.us
	return result

func build() -> void:
	var data = Game.data
	_building = true
	var rest_phases := ["camera", "stage_setup", "stage_reset", "props_flora", "nav_warm", "creatures", "ui_and_rest", "shader_warmup"]
	Game.entry_plan((["environment", "kit_reused"] if Game.peek_kit() else ["environment", "terrain_meshes", "water", "rivers", "grass"]) + rest_phases)
	_phase_t = Time.get_ticks_usec()
	var t_start := _phase_t
	get_tree().process_frame.connect(_entry_frame)
	Clouds.apply(Game.settings.get("weather", ""))
	world_env = WorldEnvironment.new()
	world_env.environment = EnvironmentFactory.make_environment()
	RenderTier.world_look = str(Game.settings.get("world_look", "clear"))
	RenderTier.apply_world_environment(world_env.environment)   # engine-lit tier only (CPORE_LIT, Forward+)
	add_child(world_env)
	sun = EnvironmentFactory.make_sun()
	add_child(sun)
	_frame_phase = "environment"
	await _slice()
	_phase("environment")
	var kit: Dictionary = Game.take_kit()
	if not kit.is_empty():
		# the terrain, water, rivers, grass and flora of the last island are still built: take them back (see Game.park_island)
		terrain_chunks = kit.terrain
		water = kit.water
		rivers = kit.rivers
		grass = kit.grass
		props.free()
		props = kit.props
		for n in [terrain_chunks, water, rivers, grass]:
			add_child(n)
		kit_reused = true
		_frame_phase = "kit_reused"
		await _slice()
		_phase("kit_reused")
	else:
		_frame_phase = "terrain_meshes"
		terrain_chunks = TerrainChunks.new()
		terrain_chunks.name = "Terrain"
		add_child(terrain_chunks)
		var baked_look := {}
		if RenderTier.lit():
			baked_look = await _offload(func() -> Dictionary: return LookMap.bake(data))   # the engine-lit terrain's look map (pure data, worker)
		terrain_chunks.build(data, baked_look)
		var tier0: int = terrain_chunks.tier
		_frame_phase = "terrain_meshes"
		await _slice()
		_phase("terrain_meshes")
		_frame_phase = "water"
		water = Water.new()
		water.tier = tier0
		water.name = "Water"
		add_child(water)
		water.build(data, await _offload(func() -> Dictionary: return Water.lake_arrays(data)))
		_frame_phase = "water"
		await _slice()
		_phase("water")
		_frame_phase = "rivers"
		rivers = Rivers.new()
		rivers.tier = tier0
		rivers.name = "Rivers"
		add_child(rivers)
		rivers.build(data, await _offload(func() -> Array: return Rivers.chains(data)))
		_frame_phase = "rivers"
		await _slice()
		_phase("rivers")
		_frame_phase = "grass"
		var t0 := Time.get_ticks_msec()
		grass = Grass.new()
		grass.tier = tier0
		grass.name = "Grass"
		add_child(grass)
		grass.build(data, int(Game.settings.grass))
		if water.pond_tex != null:
			grass.material.set_shader_parameter("pond_tex", water.pond_tex)
			grass.material.set_shader_parameter("use_pond", 1.0)
			if RenderTier.lit():      # the engine-lit ground is wet where these lakes are, and nowhere else
				terrain_chunks.set_uniform("pond_tex", water.pond_tex)
				terrain_chunks.set_uniform("has_ponds", true)
		_frame_phase = "grass"
		await _slice()
		_phase("grass")
		print("grass built in %d ms (%d blades)" % [Time.get_ticks_msec() - t0, int(Game.settings.grass)])
	_frame_phase = "camera"
	var wl_tier: int = terrain_chunks.tier
	WorldLight.configure_sun(sun, wl_tier)   # shadow reach and cascades per tier; low draws none
	_sun_shadows_ok = WorldLight.lit(wl_tier)
	sun.shadow_enabled = _sun_shadows_ok
	# Low tier has no shadow map. The baked terrain sun visibility (PLAN-rock step 9) could stand in for it, but with the 16 degree sun it darkens
	# every bank and swell of the meadow (docs/godot/WL1.md), so it stays opt-in (settings.sun_shadows) as before.
	if Game.settings.get("sun_shadows", false):
		set_sun_shadows(true)
	RenderTier.apply_viewport(get_viewport())
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 48.0
	camera.near = 0.25
	camera.far = 12000.0
	add_child(camera)
	camera.current = true
	# Submit island geometry together in the warm-up viewport, rather than
	# compiling a new pipeline on every creature/flora build frame.
	if Game.veil != null and is_instance_valid(Game.veil):
		camera.cull_mask = 0
	debug_camera = camera
	Game.camera = camera
	_frame_phase = "camera"
	await _slice()
	_phase("camera")
	await _build_stage()
	build_ms["total"] = (Time.get_ticks_usec() - t_start) / 1000.0
	_building = false
	if stage != null:
		stage.paused = _stage_was_paused
		if new_game:                 # A263: the theft, before the first tick; it ends in the player's own camera with the thief where the world has it
			cine.curtain = Game.veil
			cine.play("opening")
	if not Game.applied_legacy.is_empty():      # the whisper starts when the loading screen hands over, not while it is up
		stage_ui.ui.show_message(Strings.t("legacy_whisper", [Strings.t("legacy_cell_" + str(Game.applied_legacy.diet)), Strings.t("legacy_def_" + str(Game.applied_legacy.defense))]))
	get_tree().process_frame.disconnect(_entry_frame)
	if FrameGuard.wanted(Game.settings) and Game.bench == null:
		frame_guard = FrameGuard.new()
		frame_guard.name = "FrameGuard"
		add_child(frame_guard)
		frame_guard.setup(self, terrain_chunks.tier)
	Game.report_entry(build_ms, build_cpu_ms, build_stall_ms, slowest_frames)
	set_process(true)
	Game.island_ready.emit()
	Game.loop_event.emit("island_ready", {"ms": int(Game.entry_log[-1].ms) if not Game.entry_log.is_empty() else int(build_ms.get("total", 0)),
		"phases": Game.entry_log[-1].phases if not Game.entry_log.is_empty() else build_ms, "entry": Game.entry_log.size()})
	if _save_failed:
		Game.forget_scenario()
		Game.goto_menu.call_deferred()

## Dev builds: the player owns every part of the creature it brought (C debug op GRANT, part ids = the manifest order).
func _grant_genome_parts(genome: Dictionary) -> void:
	var ids: Array = preload("res://game/stage/lineage_session.gd").part_ids()
	var done := {}
	for p in genome.get("parts", []):
		var id: int = ids.find(str(p.type))
		if id >= 0 and not done.has(id):
			done[id] = true
			stage.debug_now({"op": 8, "id": 0, "a": id})

func _build_stage() -> void:
	_frame_phase = "stage_setup"
	var manifest := Profile.load_json("res://game/data/parts.json")
	var genome: Dictionary = Game.player_genome().duplicate(true)
	if Game.pending_scenario.is_empty():
		# A25 trims the creature to the starter parts. A31: in dev builds ("Jugar con esta criatura" in the studio, a creature saved from
		# the creator) every part stays, and the C world is told the player owns them (debug op GRANT, logged), so the nest checks accept it.
		var keep_all: bool = FlightMode._dev_on()
		var starter_mouth := "fauces" if bool(Game.settings.get("first_loop", false)) else "pico"
		if not keep_all:
			var keep: Array = [starter_mouth, "pata", "ojo"]
			# the starter's own legs and details are its identity (B: hooves, ears, crest); mouths and weapons still come from the nest
			var starter: Dictionary = Game._read_genome(Game.STARTER_FILES[Game.STARTER if bool(Game.settings.get("first_loop", false)) else "b_runner"])
			if str(genome.get("name", "")) == str(starter.get("name", "?")):
				var cat := {}
				for mp in manifest.get("parts", []):
					cat[str(mp.id)] = str(mp.get("category", ""))
				for sp in starter.get("parts", []):
					if not cat.get(str(sp.type), "") in ["mouths", "weapons"] and not keep.has(sp.type):
						keep.append(sp.type)
			genome.parts = genome.parts.filter(func(p): return p.type in keep)
		if not genome.parts.any(func(p): return p.type == "fauces" or p.type == "pico") and not keep_all:
			genome.parts.append({"type": starter_mouth, "t": 1.0, "ang": 0.0, "size": 1.0, "level": 1, "tier": 0})
		genome.schema = "cpore.creature/5"
		for part in genome.parts:
			part["level"] = 1
			part["tier"] = 0
	# The bridge: a NEW game started from the cell carries its legacy (scale and starter part here, diet and owned part in the C world).
	Game.applied_legacy = {}
	if Game.pending_scenario.is_empty() and not Game.creature_legacy.is_empty():
		Game.applied_legacy = Game.creature_legacy
		genome = CellLegacy.apply_genome(genome, Game.applied_legacy)
	Game.creature_legacy = {}
	_genome = genome
	_family_genome = genome
	_line_genome = genome
	var pr := Profile.from_studio(genome, manifest)
	if not pr.ok:
		push_error("player genome has no combat profile: %s" % pr.error)
		return
	var garfio_profile := StageSetup.garfio_profile(manifest)
	_garfio_profile = garfio_profile
	stage = StageWorld.new()
	stage.name = "Stage"
	# The C world walks on the generated heights (PLAN-heights): attach them before anything resets it.
	if stage.world.set_field(Game.terrain) != 0:
		push_error("the island field was rejected: %s" % stage.world.last_error())
		return
	stage.world.reset({"terrain": 2})     # a probe state so StageSetup can ask the C walk rule
	var radial_plan := {}
	var setup := StageSetup.build(Game.data, int(Game.settings.seed), pr.profile, garfio_profile, bool(Game.settings.wild), stage.world, bool(Game.settings.get("herds", true)), bool(Game.settings.get("secrets", true)), radial_plan, bool(Game.settings.get("first_loop", false)), Game.pack_enabled())
	first_loop_sites = radial_plan.get("first_loop", {})
	if Game.pointer_mode:
		StageSetup.apply_pointer(setup, Game.data, Game.pointer_arena, stage.world, Game.pointer_arena_foes, Game.pointer_arena_friends, Game.pointer_arena_raid)       # A232: the C flag (and the arena's lone Espinodo)
		if Game.pointer_arena:
			first_loop_sites = {}
	if not first_loop_sites.is_empty():
		first_loop_markers = preload("res://game/island/nest_markers.gd").new()
		first_loop_markers.name = "NestMarkers"
		add_child(first_loop_markers)
		var homes := first_loop_sites.duplicate()
		for w in setup.wild:                  # drawn only: the first Zanco group's home and Garfio's
			var who: String = {1: "zanco", 3: "garfio"}.get(int(w.species), "")
			if who != "" and not homes.has(who):
				homes[who] = {"pos": Vector2(w.home_x, w.home_z)}
		first_loop_markers.build(Game.data, homes, setup.nest, clampi(_props_tier() - 1, 0, 2))
		if Game.data.island_id == "greybox":
			valley_props = preload("res://game/island/valley_props.gd").new()
			valley_props.name = "ValleyProps"
			add_child(valley_props)
			valley_props.build(Game.data, Game.look_grey())
			if not _bare_view():
				paint_forest = PaintForest.new()      # PW-1: the painted forest ring (visual only, built on a worker thread, one chunk per frame)
				paint_forest.name = "PaintForest"
				add_child(paint_forest)
				paint_forest.build(Game.data, int(Game.terrain.seed), setup.nest, clampi(_props_tier() - 1, 0, 2))
	stage.edit_anywhere = bool(Game.settings.get("edit_anywhere", false))
	stage.process_priority = -10     # the world ticks before the actors read it (action timing, G77)
	add_child(stage)
	_stage_was_paused = stage.paused
	stage.paused = true            # nothing ticks while the build is spread over frames
	_frame_phase = "stage_setup"
	await _slice()
	_phase("stage_setup")
	_frame_phase = "stage_reset"
	_den = Vector2(setup.wild[0].home_x, setup.wild[0].home_z) if setup.wild.size() > 0 else null
	var ground := Callable(Game, "visual_ground")
	stage.ground_fn = ground
	player_input = PlayerInput.new()
	player_input.blocked = Callable(Game, "movement_blocked")
	player_input.lock_frame_fn = func() -> Variant: return PlayerInput.lock_bearing(stage.cur if stage != null else {})     # face-off: the keys are relative to the line to the foe
	_sync_controls()
	stage.input_provider = player_input.sample
	player_input.limit = stage.world.bound() - 0.1
	stage.after_tick = player_input.after_tick
	if stage.reset(setup) != 0:
		push_error("the C world rejected the island setup")
		return
	if Game.pending_scenario.is_empty() and bool(Game.settings.get("first_loop", false)):
		if StageSetup.apply_starter_parts(stage) != 0:
			push_error("the first-loop starting jaws were rejected")
	if not Game.applied_legacy.is_empty():
		var lrc: int = stage.apply_legacy(CellLegacy.diet_for(Game.applied_legacy), CellLegacy.part_for(Game.applied_legacy))
		if lrc != 0:
			push_error("the cell legacy was rejected by the C world (%d)" % lrc)
	if setup.has("family") and not bool(Game.settings.get("first_loop", false)) and Game.pending_scenario.is_empty():
		# The text session log has no family or nest lines, so a pack world replays from its starting snapshot (as a loaded save does), not from the setup.
		stage.restore_from(stage.world.snapshot())
	_frame_phase = "stage_reset"
	await _slice()
	_phase("stage_reset")
	# The stage is paused. No world reset, tick, debug or path query until join.
	var nav_job := {"us": 0}
	var nav_world = stage.world # hold the RefCounted world through the worker
	var nav_task := WorkerThreadPool.add_task(func() -> void:
		var started := Time.get_ticks_usec()
		nav_world.nav_warm()
		nav_job.us = Time.get_ticks_usec() - started)
	_frame_phase = "props_flora"
	props.name = "IslandProps"
	add_child(props)
	var rec = await _offload(func() -> Array: return props.records_for(Game.data, setup, int(Game.terrain.seed), _props_tier(), Game.settings))
	await _place_props(setup, rec)
	_frame_phase = "props_flora"
	await _slice()
	_phase("props_flora")
	_frame_phase = "nav_warm"
	while not WorkerThreadPool.is_task_completed(nav_task):
		await _slice()
	WorkerThreadPool.wait_for_task_completion(nav_task)
	await _slice()
	_phase("nav_warm")
	build_cpu_ms["nav_warm"] += nav_job.us / 1000.0
	stage.ticked.connect(func(state: Dictionary) -> void: Game.world_ticked.emit(state))
	stage.combat_events.connect(func(events: Array) -> void: Game.combat_events.emit(events))
	Game.stage = stage
	_frame_phase = "creatures"
	var player_host := ActorHost.new()
	player_host.name = "Player"
	add_child(player_host)
	player_host.setup(genome, 0, setup.player, ground, Game.creature_cache)
	hosts[0] = player_host
	family = preload("res://game/island/family.gd").new()
	family.name = "Family"
	add_child(family)
	if not Game.pack_enabled() and not bool(Game.settings.get("first_loop", false)):   # old saves only: a visual family; the C family replaces it
		family.setup(genome, int(Game.settings.seed), setup.nest, ground, func() -> Vector3: return player_pos,
			func(p: Vector2) -> bool: return walk_blocked(Vector3(p.x, 0.0, p.y)))
	await _slice()
	for i in setup.wild.size():
		var h := ActorHost.new()
		h.name = "Wild%d" % (i + 1)
		add_child(h)
		h.setup(_species_body(int(setup.wild[i].species)), i + 1, setup.wild[i].profile, ground, Game.creature_cache)
		h.set_meta("base_scale", _drawn_scale(setup.wild[i]))
		hosts[i + 1] = h
		await _slice()
	_frame_phase = "creatures"
	await _slice()
	_phase("creatures")
	_frame_phase = "ui_and_rest"
	var yaw := PI
	if setup.wild.size() > 0:
		yaw = atan2(setup.nest.x - setup.wild[0].home_x, setup.nest.y - setup.wild[0].home_z)
	chase = ChaseCamera.new(player_host.height(), yaw, ground)
	chase.strategic_distance = Game.data.size_m * 0.85
	if not first_loop_sites.is_empty():
		# FL1 starting spawn framing, checked at 1280x720 by first_loop_e2e.
		var centre: Vector2 = (first_loop_sites.grazer.pos + first_loop_sites.raider.pos) * 0.5
		chase.view_yaw = atan2(setup.nest.x - centre.x, setup.nest.y - centre.y)
		chase.yaw = chase.view_yaw
		CameraSettings.apply_look(chase, Game.settings, VALLEY_LOOK)
		# The camera's distance is in body heights, but the family stands at fixed metres behind the start (up to 7 m): a small body
		# (A251) would leave the last one under the bottom edge. The opening shot never comes nearer than FL1_OPEN_M; it is let go at the
		# first step (_release_opening), so a small body is as big on screen while it walks as any other.
		var zz := 0.15
		while zz < 0.4 and chase.curve_distance(zz) * chase.dist_mul < FL1_OPEN_M:
			zz += 0.005
		if zz > 0.15:
			chase.set_zoom(zz, true)
			chase.cut()
			_open_z = chase.z_target
	chase.fight_ref = chase.curve_distance(ChaseCamera.Z_CHASE) if first_loop_sites.is_empty() else chase.curve_distance(VALLEY_LOOK.z) * VALLEY_LOOK["camera/distance"]      # the automatic view: a player's own zoom is measured against it
	chase.fight_auto_fov = 0.0 if first_loop_sites.is_empty() else VALLEY_LOOK["camera/fov"]
	chase.free_orbit = bool(Game.settings.get("camera/free_orbit", false))
	var occ := CameraOccluders.new()          # trunks, bushes and rocks as camera-only proxies (the flora has no physics)
	occ.build(props.records, props)
	if first_loop_markers != null and first_loop_markers.markers.has("raider"):
		occ.set_mound(first_loop_markers.markers["raider"].position, first_loop_markers.MOUND_R, first_loop_markers.MOUND_H)
	chase.occluders = occ
	icons = StrategicIcons.new()
	icons.camera = camera
	icons.ground_fn = ground
	icons.pois_fn = pois_fn if pois_fn.is_valid() else _default_pois
	icons.actors_fn = _icon_actors
	add_child(icons)
	ground_marks = GroundMarks.new()
	ground_marks.name = "GroundMarks"
	ground_marks.island = self
	add_child(ground_marks)
	await _slice()
	Game.creature_clicked.connect(func(_id: int, _p: Vector3) -> void: ground_marks.clear_move(false))
	stage_ui = StageUI.new()
	stage_ui.name = "StageUI"
	add_child(stage_ui)
	stage_ui.setup(self, str(genome.get("name", "Merodeador")))
	await _slice()
	flight = FlightMode.new()
	flight.setup(self, stage)
	await _slice()
	if bool(Game.settings.wild) and not (bool(Game.settings.get("first_loop", false)) and Game.data.island_id == "greybox"):    # S5a: visual-only radial fauna (no C entities), see radial_fauna.gd
		var radial_fauna := preload("res://game/island/radial_fauna.gd").new()
		radial_fauna.name = "RadialFauna"
		add_child(radial_fauna)
		var plan: Dictionary = radial_plan
		if plan.is_empty():
			plan = await _offload(func() -> Dictionary: return preload("res://game/island/radial_fauna.gd").plan(Game.data, int(Game.settings.seed), setup.nest))
		await radial_fauna.setup(Game.data, int(Game.settings.seed), setup.nest, ground, func() -> Vector3: return camera.global_position, plan, _slice, Game.creature_cache)
		await _slice()
		var fliers := preload("res://game/island/fliers/flier_flock.gd").new()     # A59 ambient fliers: visual-only flocks over the valley
		fliers.name = "Fliers"
		add_child(fliers)
		fliers.night_fn = func() -> float: return 1.0 - smoothstep(0.0, 0.8, day_night.k) if day_night != null else 0.0
		fliers.setup(Game.data, int(Game.settings.seed), setup.nest, ground, func() -> Vector3: return camera.global_position, func() -> Vector3: return player_pos)
	await _slice()
	_build_secrets(ground)      # before the part nodes: the cave fossil stands on the chamber floor, not on the rock above it
	await _slice()
	var part_nodes := preload("res://game/stage/part_nodes.gd").new()
	add_child(part_nodes)
	part_nodes.setup(stage, ground)
	await _slice()
	var lineage_error := preload("res://game/stage/lineage_session.gd").install(stage, genome)
	await _slice()
	if lineage_error != "":
		push_error(lineage_error)
	stage_ui._on_tick(stage.cur)
	if Game.pending_scenario.is_empty() and FlightMode._dev_on():
		_grant_genome_parts(genome)
	for h in hosts.values():
		h.footfall.connect(stage_ui.on_footfall)
	stage_ui.ui.menu_requested.connect(Game.goto_menu)
	var lineage_controller := preload("res://game/stage/lineage_controller.gd").new()
	add_child(lineage_controller)
	lineage_controller.setup(self)
	await _slice()
	first_quest = preload("res://game/stage/first_quest.gd").new()
	first_quest.name = "FirstQuest"
	add_child(first_quest)
	first_quest.setup(self)
	first_steps = preload("res://game/stage/first_steps.gd").new()
	first_steps.name = "FirstSteps"
	add_child(first_steps)
	first_steps.setup(self)
	cine = preload("res://game/stage/cine/cine_director.gd").new()
	cine.name = "Cine"
	add_child(cine)
	cine.setup(self)
	_update_actors(0.0)
	await _slice()
	_update_camera(0.0)
	_frame_phase = "ui_and_rest"
	await _slice()
	_phase("ui_and_rest")
	_frame_phase = "shader_warmup"
	await preload("res://game/loading/pipeline_warmup.gd").new().render(self, _slice)
	camera.cull_mask = 0xFFFFF
	await _slice()
	_phase("shader_warmup")
	autosave = preload("res://game/stage/autosave.gd").new()
	autosave.name = "Autosave"
	add_child(autosave)
	autosave.setup(self)
	if Game.pending_scenario.is_empty():
		if Game.autosave_allowed:
			new_game = true
			autosave.begin(true)
	else:
		var parsed: Dictionary = Game.pending_scenario
		Game.pending_scenario = {}
		var err := load_scenario(parsed)
		if err != "":
			Game.startup_error = err
			push_error(err)
			if bool(parsed.get("slot", false)):      # this world was built around the save's settings and body: it is no new game either
				SaveSlot.set_aside(str(parsed.path), err)
				_save_failed = true
		elif bool(parsed.get("slot", false)) and Game.autosave_allowed:
			autosave.begin(false)
		if err == "" and bool(parsed.get("hold", false)) and Hold.wanted():
			hold = Hold.new()
			hold.setup(self, Game.veil)
			add_child(hold)

# --- scenarios and saves (devtools/scenario.gd) ------------------------------------------------------

func camera_state() -> Dictionary:
	var out := {}
	if chase != null:
		for k in ["yaw", "pitch", "distance", "orbit_pitch", "z_target"]:
			var v = chase.get(k)
			if v != null:
				out[k] = v
	return out

## Puts the chase camera back as camera_state() recorded it. The zoom is set with no glide (a restored z_target alone left the eased z where
## it was, so the camera flew back from wherever it had been: play-1128 note 3bcd24, the map distance after the creator).
func restore_camera(cam: Dictionary) -> void:
	if chase == null or cam.is_empty():
		return
	for k in cam:
		if k != "z_target" and chase.get(k) != null:
			chase.set(k, cam[k])
	if cam.has("z_target"):
		chase.set_zoom(float(cam.z_target), true)

func scenario_ctx() -> Dictionary:
	var isl := {}
	if stage.world.has_field():
		var info: Dictionary = stage.world.field_info()
		isl = {"id": Game.data.island_id, "seed": info.seed, "terrain_version": CporeTerrain.version(), "terrain_hash": info.hash,
			"desc": SaveSlot.island_desc(int(info.seed), str(Game.data.island_id))}
	var ctx := {"first_loop": bool(Game.settings.get("first_loop", false)), "pack": Game.pack_enabled(), "genome": _genome, "family_genome": _family_genome, "line_genome": _line_genome, "legacy": Game.applied_legacy, "island": isl, "camera": camera_state(), "plants": gaze.to_list()}
	if first_quest != null:
		ctx["quest"] = first_quest.to_dict()
	if stage_ui != null:
		ctx["facts"] = stage_ui.ui.facts.to_dict()
	if cine != null:
		ctx["cine"] = cine.to_list()
	var dev = get_tree().root.get_node_or_null("Dev")
	if dev != null and dev.has_method("tuning_state"):
		ctx["tuning"] = dev.tuning_state()
	return ctx

func save_scenario(path: String, kind: String, note: String) -> String:
	return Scenario.save(stage, scenario_ctx(), path, kind, note)

func save_game() -> String:
	# EV-3 (docs/briefs/proof-save-editor-result.md): a save is the world as it stands. Three things the file must never carry:
	if bool(stage.cur.get("parts", {}).get("lost", false)):
		return Strings.t("save_lost")                # a lost lineage saved over the last good save made "return to the last save" load the end card again, for ever
	stage.drain_orders()                              # the quest's reward payment is queued for the next tick; the file would hold the task done and the DNA unpaid
	autosave.save(true, true)
	return "" if SaveSlot.last_ok else Strings.t("save_failed")

## What a save holds beside the world. The sim waits during the creator and the hatch, and a kill plays in slow motion: Continue starts at the normal pace.
func save_ctx() -> Dictionary:
	var ctx := scenario_ctx()
	ctx["time"] = {"timescale": 1.0, "paused": false}
	var ed = stage_ui.nest_editor
	if is_instance_valid(ed) and not ed.applied_genome.is_empty():
		ctx["genome"] = ed.applied_genome        # a free repaint is in the world already, the body on the island is not rebuilt until the creator closes
	return ctx

## Back to the safe point: the last task done or the player's own Save.
func load_game() -> String:
	var parsed: Dictionary = SaveSlot.open(true)
	return load_scenario(parsed) if not parsed.is_empty() else "no save"

# Applies a read() scenario to the running island. Returns "" or one readable sentence.
func load_scenario(parsed: Dictionary) -> String:
	if autosave != null and (parsed.has("alpha_beat") or str(parsed.dict.get("kind", "")) != "save"):
		autosave.on = false                      # a dev scenario from here on: not the player's game
	if parsed.has("alpha_beat"):
		return Dev.fast_playtest.load_beat(parsed.alpha_beat) if Dev.fast_playtest != null else "alpha scenarios require dev tools"
	var res := Scenario.load_into(parsed, stage, scenario_ctx())
	if not res.ok:
		return res.error
	var d: Dictionary = parsed.dict
	if bool(Game.settings.get("first_loop", false)):
		stage.add_giant(preload("res://game/stage/pass_places.gd").obstacle(String(Game.data.island_id)))
	Game.applied_legacy = d.get("legacy", {})
	var genome: Dictionary = d.get("genome", {})
	if not genome.is_empty():
		var last: Dictionary = d.get("family_genome", {})
		_family_genome = genome if last.is_empty() else last      # saves from before A263.6 do not say
		var line: Dictionary = d.get("line_genome", {})
		_line_genome = genome if line.is_empty() else line        # nor those from before A261: their body of now is the reference
	var setup: Dictionary = stage.world.get_setup()
	_place_props(setup)
	if not genome.is_empty() and genome != _genome:
		_genome = genome
		refit_nest()                 # a body that grew (evolution) gets the nest that fits it
		hosts[0].queue_free()
		var h := ActorHost.new()
		h.name = "Player"
		add_child(h)
		h.setup(genome, 0, setup.player, Callable(Game, "visual_ground"))
		hosts[0] = h
		if stage_ui != null:
			h.footfall.connect(stage_ui.on_footfall)
	for id in hosts.keys():
		if id <= 0:
			continue
		var remove: bool = id >= stage.cur.entities.size()
		if not remove:
			var e: Dictionary = stage.cur.entities[id]
			var cousin: Dictionary = preload("res://game/stage/lineage_session.gd").cousin(stage.world, id) if int(e.get("cousin_generation", 0)) > 0 else {}
			if bool(e.get("family", false)):
				remove = true
			elif cousin.is_empty():
				remove = hosts[id].has_meta("lineage_body")
			else:
				remove = str(hosts[id].get_meta("lineage_body", "")) != str(cousin.body_json)
		if remove:
			hosts[id].queue_free()
			hosts.erase(id)
	_sync_hosts()
	if player_input != null:
		player_input.clear_destination()
	if stage_ui != null:
		stage_ui.ui.clear_selection()
		if d.has("facts"):
			stage_ui.ui.facts.from_dict(d.facts)
		stage_ui.reloaded()
	gaze.from_list(d.get("plants", []))
	if first_quest != null:
		first_quest.from_dict(d.get("quest", {}))
	if first_steps != null:
		first_steps.reloaded()
	if cine != null:
		cine.from_list(d.get("cine", []))
	if chase != null:
		restore_camera(d.get("camera", {}))
	_update_actors(0.0)
	_update_camera(0.0)
	if res.get("note", "") != "" and stage_ui != null:
		stage_ui.ui.show_message(res.note, "warn")
	return ""

# Each wild species has its own genome (res://game/data/<name>.json: Rondo, Zanco, Espinodo, Garfio), built by the same
# procedural creature builder and realism layer as the player. The C collision radius is the same 0.6 m for all four
# (radius_cm 0 in CP_STAGE_SPECIES), so the scale puts each body's footprint width at about that circle: Garfio's is 1.12 m
# unscaled, Rondo 1.22 x 0.8, Zanco 1.08 x 0.75 (tall: legs and neck), Espinodo 1.72 x 0.65 (its tail hammer sticks out).
const SPECIES_BODY := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]
const SPECIES_SCALE := [0.8, 0.75, 0.65, 1.0, 0.8, 0.85, 0.6, 0.55]
static var _body_cache := {}

func _species_body(species: int) -> Dictionary:
	var k := clampi(species, 0, SPECIES_BODY.size() - 1)
	if not _body_cache.has(k):
		_body_cache[k] = Profile.load_json("res://game/data/%s.json" % SPECIES_BODY[k])
	return _body_cache[k].duplicate(true)

func _species_scale(species: int) -> float:
	return SPECIES_SCALE[clampi(species, 0, SPECIES_SCALE.size() - 1)]

## The raiders of the first loop, drawn by role and not by their circle (stage_setup.gd 0.42 / 0.48 / 0.67 m; the core tells them apart by it, so it stays): the scout is big enough for
## the egg in its jaws (A263.1), the guards are bigger than the scout and the leader than the guards. STARTING VALUES: the owner judges them on the picture; thief_look_test.gd measures
## head, egg, clicks and bites.
const RAIDER_SCALE := {42: 0.726, 48: 0.80, 67: 0.90}          # by radius_cm
func _drawn_scale(spawn: Dictionary) -> float:
	var k := _species_scale(int(spawn.species))
	if not bool(Game.settings.get("first_loop", false)) or int(spawn.species) != 2:
		return k
	var cm := int(spawn.profile.radius_cm)
	return RAIDER_SCALE.get(cm, k * cm / 60.0)

# Creatures that appear after the build (console spawn, restored scenarios) get a body when their species has one.
func _sync_hosts() -> void:
	var es: Array = stage.cur.entities
	for i in range(1, es.size()):
		if hosts.has(i):
			continue
		var cousin: Dictionary = preload("res://game/stage/lineage_session.gd").cousin(stage.world, i) if int(es[i].get("cousin_generation", 0)) > 0 else {}
		var h := ActorHost.new()
		h.name = "Wild%d" % i
		add_child(h)
		var body: Dictionary = _species_body(int(es[i].species)) if cousin.is_empty() else JSON.parse_string(cousin.body_json)
		var profile: Dictionary = _garfio_profile if cousin.is_empty() else stage.world.get_setup().wild[i - 1].profile
		if bool(es[i].get("family", false)):
			body = _family_genome.duplicate(true)
			body["skin"] = _genome.get("skin", {}).duplicate(true)
			profile = stage.world.get_setup().wild[i - 1].profile
		h.setup(body, i, profile, Callable(Game, "visual_ground"), Game.creature_cache)
		h.set_meta("base_scale", 1.0 if bool(es[i].get("family", false)) else _drawn_scale(stage.world.get_setup().wild[i - 1]))
		if not cousin.is_empty():
			h.set_meta("lineage_body", str(cousin.body_json))
		hosts[i] = h
		if stage_ui != null:
			h.footfall.connect(stage_ui.on_footfall)

# C2 secrets: the hidden cave chamber (ground rule + interior), the five shards and the day/night dressing. The C world owns all
# three (stage_secrets.c); a world reset without secrets simply has nothing to draw.
func _build_secrets(ground: Callable) -> void:
	day_night = DayNight.new()
	day_night.name = "DayNight"
	day_night.env = world_env.environment
	day_night.sun = sun
	add_child(day_night)
	day_night.apply_state(stage.cur)
	day_night.k = float(stage.cur.get("day", {}).get("light", 1000)) / 1000.0
	day_night.update_now()
	stage.ticked.connect(day_night.apply_state)
	atmosphere = Atmosphere.new()
	atmosphere.name = "Atmosphere"
	atmosphere.env = world_env.environment
	atmosphere.camera = camera
	atmosphere.day_night = day_night
	atmosphere.quality_low = terrain_chunks.tier <= 1
	add_child(atmosphere)
	atmosphere.set_mode(Atmosphere.mode_default)
	var cave: Dictionary = stage.cur.get("cave", {})
	cave_site = CaveSite.from_state(cave)
	Game.data.cave_site = cave_site if cave_site.on else null
	if cave_site.on:
		cave_site.build(self)
	if not stage.cur.get("shards", {}).get("items", []).is_empty():
		var shards := preload("res://game/stage/shard_nodes.gd").new()
		add_child(shards)
		shards.setup(stage, ground)

# The player's pose: the C world's, or the flyer's while the flight test is in the air.
func player_sample() -> Dictionary:
	var base: Dictionary = stage.sample(0)
	return flight.sample(base) if flight != null else base

# A carcass shrinks by a quarter of its meat per C bite: eased (not a pop), pulled in a little by each bite, and gone with the last.
var _food_scale := {}
var _bite_pulse := {}
func _carcass_scale(id: int, meat: int, dt: float) -> float:
	var want := (0.3 + 0.7 * float(meat) / 4.0) if meat > 0 else 0.0
	var cur: float = _food_scale.get(id, want)
	cur = lerpf(cur, want, 1.0 - exp(-9.0 * dt)) if want < cur else want
	if absf(cur - want) < 0.004:
		cur = want
	_food_scale[id] = cur
	var pulse: float = _bite_pulse.get(id, 0.0)
	_bite_pulse[id] = maxf(0.0, pulse - dt * 5.0)
	return cur * (1.0 - 0.07 * pulse)

## A C bite landed on carcass `target` (`left` bites remain): the pulse, the crumbs, the chunk flying off and a soft sound.
func on_eat_bite(target: int, left: int) -> void:
	_bite_pulse[target] = 1.0
	if not hosts.has(target):
		return
	var at: Vector3 = hosts[target].global_position + Vector3.UP * 0.25 * float(hosts[target].scale.y)
	var tint := Color(0.52, 0.18, 0.15)
	var sz: float = 0.5 * hosts[target].scale.y
	preload("res://actions/action_fx.gd").crumbs(self, at, tint, sz, left <= 0)
	var audio = get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("eat_bite"):
		audio.eat_bite(at, left <= 0)

## What the player's layer reads while C runs the eat action: {mode: "act", t, target, pos (the food), kind}.
func _eat_ctx() -> Dictionary:
	var act = stage.cur.get("social", {}).get("action", null)
	if typeof(act) != TYPE_DICTIONARY or str(act.get("verb", "")) != "eat":
		return {}
	var tid := int(act.get("target", -1))
	if tid < 0 or tid >= stage.cur.entities.size():
		return {}
	var food: Vector3 = stage.sample(tid).pos
	var pp: Vector3 = player_sample().pos
	var toward := Vector3(pp.x - food.x, 0.0, pp.z - food.z).normalized()
	var meat := float(stage.cur.entities[tid].get("meat", 0))
	var r := 0.35 * (0.3 + 0.7 * meat / 4.0) * float(hosts[tid].get_meta("base_scale", 1.0)) if hosts.has(tid) else 0.2
	return {"mode": "act", "t": int(act.get("t", 0)), "target": tid, "kind": "carcass", "pos": food + toward * r + Vector3.UP * r * 0.8}

func _update_actors(dt: float) -> void:
	if not FrameProfile.enabled:
		_profile__update_actors(dt)
		return
	FrameProfile.begin()
	_profile__update_actors(dt)
	FrameProfile.end(&"actors/context/occluders")

func _profile__update_actors(dt: float) -> void:
	_sync_hosts()
	if flight != null:
		flight.tick(dt)
	action_signals = action_feed.read(stage.prev, stage.cur, stage.alpha())
	var tick: int = int(stage.cur.combat.tick)
	var alpha: float = stage.alpha()
	var player_pose := player_sample()
	var samples := {0: player_pose}
	var p0: Vector3 = player_pose.pos
	_hidden.clear()
	for e in stage.cur.entities:
		if bool(e.get("hidden", false)):
			_hidden[int(e.id)] = true
	for id in hosts:
		if not samples.has(id):
			samples[id] = stage.sample(id)
		var sm: Dictionary = samples[id]
		if id == 0:
			sm["falling"] = bool(stage.cur.get("player", {}).get("falling", false))
			sm["jumping"] = bool(stage.cur.get("player", {}).get("jumping", false)) or (bool(stage.prev.get("player", {}).get("jumping", false)) and stage.alpha() < 1.0)
			sm["intent"] = player_input.intent_yaw()      # head and shoulders lead the body
		var d: float = (sm.pos as Vector3).distance_to(p0)
		if id > 0:
			_stand_beside(id, sm, dt)
		var sig: Dictionary = action_signals.get(id, {})
		var ctx := {"sig": sig, "tick": tick, "alpha": alpha, "beat_phase": (7 * id) % 12, "lod": 0 if d < 40.0 else (1 if d < 80.0 else 2), "mode": "", "attend": false}
		if duel_modes.has(id):
			ctx["mode"] = str(duel_modes[id])     # the song duel (ui/song_duel.gd): "sing" or "listen" stance for the player and the singer
		var tid: int = int(sig.get("target_id", -1))
		if tid < 0 and id == 0 and selected_id > 0:
			tid = selected_id
		if tid >= 0 and hosts.has(tid) and tid != id:
			var th: Node3D = hosts[tid]
			if not samples.has(tid):
				samples[tid] = stage.sample(tid)
			var ts: Dictionary = samples[tid]
			var ent: Dictionary = stage.cur.entities[tid]
			ctx["target"] = {"id": tid, "pos": ts.pos, "radius": float(ent.get("radius_cm", 60)) * 0.01, "height": th.height(), "spheres": th.occluders() if d < 40.0 else []}
		if id == 0:
			ctx["dodge_dir"] = int(dodge_hint.dir) if Time.get_ticks_msec() < int(dodge_hint.until) else 0
			if int(stage.cur.order.verb) == 13:      # C is running the player's observe order
				ctx["mode"] = "observe"
			var dg: Dictionary = stage.cur.get("dig", {})
			ctx["dig"] = {"on": int(dg.get("digging", 0)) > 0, "t": int(dg.get("digging", 0)), "ticks": int(dg.get("ticks", 0))}
			var eat := _eat_ctx()
			if not eat.is_empty():
				ctx["eat"] = eat
				if hosts.has(int(eat.target)) and not ctx.has("target"):
					var th2: Node3D = hosts[int(eat.target)]
					ctx["target"] = {"id": int(eat.target), "pos": stage.sample(int(eat.target)).pos, "radius": 0.5, "height": th2.height(), "spheres": []}
		elif ui_mode == &"befriend" and id == selected_id and not duel_modes.has(id) and not bool(sig.get("in_fight", false)) and d < 12.0:
			ctx["attend"] = true
		hosts[id].update_visual(dt, sm, ctx, hosts[id].visual_interval(camera, d), Engine.get_process_frames())
		if id > 0:
			# the driver sets the host basis (yaw) every frame, so the size goes on after it: a species' size, and a carcass
			# shrinks as it is eaten (4 bites)
			var ent0: Dictionary = stage.cur.entities[id]
			var base: float = float(hosts[id].get_meta("base_scale", 1.0))
			if bool(ent0.get("dead", false)):
				var cs := _carcass_scale(id, int(ent0.get("meat", 0)), dt)
				hosts[id].scale = Vector3.ONE * base * maxf(cs, 0.001)
				if cs <= 0.02 and int(ent0.get("meat", 0)) <= 0:
					_hidden[id] = true            # eaten to the bone: gone
			else:
				hosts[id].scale = Vector3.ONE * base
	if flight != null:
		flight.post_update(dt)
	var p: Dictionary = player_sample() if flight != null else player_pose
	player_pos = p.pos
	RenderingServer.global_shader_parameter_set("foliage_focus", Color(player_pos.x, player_pos.y + 0.7, player_pos.z, 1.0))   # flora.gdshader dithers foliage out of the line of sight
	var occ := []
	if occluders_enabled:
		for id in hosts:
			# Only the first twelve spheres reach the shaders; avoid constructing the discarded tail.
			if occ.size() >= 12:
				break
			if id == 0 or (hosts[id].global_position - player_pos).length() < 40.0:
				occ.append_array(hosts[id].occluders())
	while occ.size() > 12:
		occ.pop_back()
	while occ.size() < 12:
		occ.append(Vector4(0, -999, 0, 0))
	terrain_chunks.apply_occluders(player_pos, occ)
	grass.apply_occluders(player_pos, occ)
	var tread := []
	for id in hosts:
		if tread.size() < 12 and hosts[id].visible and (id == 0 or hosts[id].global_position.distance_to(player_pos) < 24.0):
			tread.append(Vector4(hosts[id].global_position.x, hosts[id].global_position.z, Grass.tread_radius(hosts[id].height()), 0.0))
	grass.apply_tread(tread)
	grass.set_center(player_pos)

# A landing after a fall: a small, short camera shake (presentation only: a decaying sine, no random numbers).
# `impact` 0..1 is the strength (the drop beyond the safe height, saturating); a soft landing is a faint thump.
var duel_modes := {}               # entity id -> action-layer stance of the song duel, written by ui/song_duel.gd (presentation only)
var _shake_amp := 0.0
var _cave_k := 0.0                 # 0 = the chase camera, 1 = the cave camera (eased)
const CAVE_BLEND_TAU := 0.25
var _shake_clock := 0.0
const SHAKE_DECAY := 5.0
const SHAKE_MAX := 0.12                # metres at the full strength
func land_impact(impact: float) -> void:
	_shake_amp = maxf(_shake_amp, SHAKE_MAX * clampf(impact, 0.15, 1.0))
## A64 shared melee impact (actions/impact_fx.gd): the camera takes a small knock, scaled by the attacker's size and the damage, and
## fading with the distance from the camera. Dust, sparks and the flash are spawned by the creatures themselves.
const ImpactFx := preload("res://actions/impact_fx.gd")
func melee_impact(data: Dictionary) -> void:
	var strength: float = ImpactFx.shake_strength(float(data.size), float(data.amount))
	var near: float = 1.0
	if camera != null:
		near = clampf(1.0 - (camera.global_position.distance_to(data.pos) - 4.0) / 24.0, 0.0, 1.0)
	var mine: bool = int(data.attacker) == 0 or int(data.victim) == 0
	if near <= 0.0:
		return
	land_impact(strength * near * (1.0 if mine else 0.5))
var _sprint_idx := -2
## The player's run speed (m/s), v = sqrt(Fr g h) with h = 0.56 x body radius and Fr = the C motion parameter sprint_k: the camera's speed
## cues (wider fov, a little follow lag) start at 80% of it (A54).
func _run_top_speed() -> float:
	if stage == null or stage.cur == null or stage.cur.entities.is_empty():
		return chase.top_speed
	if _sprint_idx == -2:
		_sprint_idx = -1
		for p in CporeWorld.params():
			if p.name == "sprint_k":
				_sprint_idx = int(p.index)
	var k: float = stage.world.param(_sprint_idx) if _sprint_idx >= 0 else 2.2
	var r: float = maxf(0.6, float(stage.cur.entities[0].get("radius_cm", 60)) * 0.01)
	return sqrt(k * 9.81 * 0.56 * r) * maxf(0.1, stage.world.param(0))     # x M, the game speed multiplier (A164)

func _landing_shake(dt: float) -> Vector3:
	if _shake_amp < 0.001 or Game.settings.get("camera/shake", true) == false:
		_shake_amp = 0.0
		return Vector3.ZERO
	_shake_clock += dt
	_shake_amp *= exp(-SHAKE_DECAY * dt)
	return Vector3(0.0, sin(_shake_clock * 38.0), 0.0) * _shake_amp + camera.global_transform.basis.x * (sin(_shake_clock * 31.0) * _shake_amp * 0.5)

func _update_camera(dt: float) -> void:
	if not FrameProfile.enabled:
		_profile__update_camera(dt)
		return
	FrameProfile.begin()
	_profile__update_camera(dt)
	FrameProfile.end(&"camera")

func _profile__update_camera(dt: float) -> void:
	if not chase_enabled or chase == null:
		_apply_zoom_budget(chase.z if chase != null else 0.0)    # creature visibility (hidden sleepers) must not depend on the chase camera
		return
	var p: Dictionary = player_sample()
	var state: Dictionary = stage.cur
	var fighting: bool = state.active >= 0
	if flight != null:
		chase.air_on = flight.active() and flight.model.airborne()
		chase.air_y = p.pos.y
		chase.air_dive = flight.model != null and flight.model.mode == "dive"
		chase.air_bank = flight.model.bank_t if chase.air_on else 0.0
	var enemy = null
	if fighting:
		var lt = PlayerInput.lock_target(state)       # the foe the player's fighter faces (A164), else the wild one the fight is with
		var e: Dictionary = state.entities[int(lt) if lt != null else state.active + 1]
		enemy = {"x": e.x, "z": e.z}
		_frame_fight(state, enemy, int(lt) if lt != null else int(state.active) + 1)
	var vp := get_viewport().get_visible_rect().size
	chase.kick = bool(Game.settings.get("camera/kick", true))
	if stage_ui != null and stage_ui.pack_slots != null and stage_ui.pack_slots.is_visible_in_tree():
		chase.panel_r = clampf(1.0 - stage_ui.pack_slots.column.global_position.x / maxf(vp.x, 1.0), 0.0, 0.3)
		chase.panel_l = chase.panel_r * 0.35       # the column of verbs on the left is a third as wide
	else:
		chase.panel_r = 0.0
		chase.panel_l = 0.0
	CameraSettings.apply(chase, Game.settings)          # the player's camera settings, live (a slider drag shows at once)
	chase.top_speed = _run_top_speed()
	chase.mouse_walk = player_input.destination != null      # walking to a click or following the mouse: the camera does not turn for it
	# An explicit cut (a teleport, a respawn, a return from the editor): the eased camera state restarts instead of gliding across the map.
	var here := Vector2(p.pos.x, p.pos.z)
	if _cam_prev_player != null and here.distance_to(_cam_prev_player) > CAM_CUT_M:
		chase.cut()
	_cam_prev_player = here
	_release_opening(float(p.speed))
	var r: Dictionary = chase.update({"x": p.pos.x, "z": p.pos.z, "yaw": p.yaw, "speed": p.speed, "vx": p.vel.x, "vz": p.vel.z}, enemy, fighting, dt, vp.x / maxf(vp.y, 1.0))
	camera.fov = chase.fov_base + float(r.fov_add)
	camera.near = clampf(float(r.distance) * 0.012, 0.05, 40.0)       # keep the depth buffer precise at 3 km
	var in_cave: bool = cave_site != null and cave_site.on and cave_site.zone(p.pos.x, p.pos.z) != 0
	_cave_k = lerpf(_cave_k, 1.0 if in_cave else 0.0, 1.0 - exp(-dt / CAVE_BLEND_TAU) if dt > 0.0 else 1.0)       # the cave's close camera blends in and out, it never cuts
	if not in_cave and _cave_k < 0.002:
		_cave_k = 0.0
	var view := {"position": r.position, "aim": r.aim}
	if _cave_k > 0.0:
		var cave := _cave_camera(r, p.pos)
		view = {"position": (r.position as Vector3).lerp(cave.position, _cave_k), "aim": (r.aim as Vector3).lerp(cave.aim, _cave_k)}
	camera.position = view.position + _landing_shake(dt)
	camera.look_at(view.aim)
	if chase.trauma > 0.0 or _trauma_roll != 0.0:
		_apply_trauma_shake()           # pointer-5: the trauma shake (zero unless pointer mode added some)
	if absf(float(r.get("roll", 0.0))) > 1e-4:
		camera.rotate_object_local(Vector3.BACK, float(r.roll))       # the horizon tilts with part of the bank
	player_input.view_yaw = chase.view_yaw
	_apply_zoom_budget(chase.z)
	icons.update_alpha(chase.icon_alpha())

## review-feel F1, the picture only: in the sim your own may stand in the same spot as the foe they bite (0.0 to 0.2 m measured), and the two bodies drew one inside the other.
## Here such a body is drawn one body away from the foe, on the side it already faces the foe from, and never between the foe and the camera. The sim keeps its position.
var _beside := {}                    # id -> eased offset, Vector2 metres
const BESIDE_TAU := 0.12             # s
const BESIDE_CLEAR := 0.9            # rad: how far from the line foe-camera it stands (STARTING VALUE, fight_frame_test 'covered')
func _stand_beside(id: int, sm: Dictionary, dt: float) -> void:
	var want := Vector2.ZERO
	var foe := int(stage.cur.active) + 1
	var ents: Array = stage.cur.entities
	if foe > 0 and foe != id and foe < ents.size() and camera != null and not bool(ents[id].get("dead", false)) and stage.cur.get("pack", []).any(func(m): return int(m.id) == id):
		var at: Vector3 = stage.sample(foe).pos
		var off := Vector2(sm.pos.x - at.x, sm.pos.z - at.z)
		var room := (float(ents[foe].get("radius_cm", 60)) + float(ents[id].get("radius_cm", 60))) * 0.01
		if off.length() < room:
			var dir := -Vector2(sin(float(sm.yaw)), cos(float(sm.yaw)))
			var to_cam := Vector2(camera.global_position.x - at.x, camera.global_position.z - at.z)
			var a := to_cam.angle_to(dir)
			if absf(a) < BESIDE_CLEAR:
				dir = to_cam.normalized().rotated(BESIDE_CLEAR if a >= 0.0 else -BESIDE_CLEAR)
			want = dir * room - off
	var now: Vector2 = _beside.get(id, Vector2.ZERO)
	now = now.lerp(want, 1.0 - exp(-dt / BESIDE_TAU))
	if want == Vector2.ZERO and now.length() < 0.01:
		_beside.erase(id)
		return
	_beside[id] = now
	var p: Vector3 = sm.pos
	sm["pos"] = Vector3(p.x + now.x, p.y + Game.ground(p.x + now.x, p.z + now.y) - Game.ground(p.x, p.z), p.z + now.y)

const VALLEY_LOOK := {"camera/fov": 85.0, "camera/distance": 2.5, "z": 0.15}      # FL1: the first loop's automatic view

## What the fight framing (chase_camera.gd FIGHT_SHARE) needs to know: how tall the foe is and where your own stand.
func _frame_fight(state: Dictionary, enemy: Dictionary, foe: int) -> void:
	if hosts.has(foe):
		enemy["h"] = hosts[foe].height()
	chase.family.clear()
	for m in state.get("pack", []):
		var id := int(m.id)
		if id > 0 and id != foe and hosts.has(id) and not bool(state.entities[id].get("dead", false)):
			var at: Vector3 = hosts[id].global_position
			chase.family.append(Vector3(at.x, hosts[id].height(), at.z))

# Inside the hidden cave the chase camera is replaced by a close one under the roof: 6.5 m back along the chase direction and 2.4 m
# up, pulled toward the player until it is inside the shell (or in front of the mouth, in the open air), no higher than the roof.
func _cave_camera(r: Dictionary, player: Vector3) -> Dictionary:
	if cave_site == null or not cave_site.on:
		return {"position": r.position, "aim": r.aim}
	var back := Vector3(r.position.x - player.x, 0.0, r.position.z - player.z)
	back = Vector3(0, 0, 1) if back.length() < 0.1 else back.normalized()
	var fl: float = cave_site.floor_h
	var cam: Vector3 = player + back * 6.5 + Vector3(0, 2.4, 0)
	for i in 12:
		var roof: float = cave_site.roof_at(cam.x, cam.z)
		if (roof < 1e8 and roof > 1.6) or cave_site.frame(cam.x, cam.z).x < -3.0:
			break
		cam = player + (cam - player) * 0.8
	var roof2: float = cave_site.roof_at(cam.x, cam.z)
	var top: float = fl + (roof2 - 0.7 if roof2 < 1e8 else 6.0)
	cam.y = clampf(cam.y, fl + 0.6, maxf(top, fl + 1.0))
	return {"position": cam, "aim": player + Vector3(0, 1.0, 0)}

# Cheap far zoom: grass, sun shadows and creature models are off where they cannot be seen (icons replace models).
func _apply_zoom_budget(zz: float) -> void:
	var far := zz >= FAR_GRASS_Z
	if far != _far:
		_far = far
		grass.visible = not far
		sun.shadow_enabled = _sun_shadows_ok and not far
	var models := zz < MODEL_OFF_Z
	for id in hosts:
		var h = hosts[id]
		var want: bool = models and not _hidden.has(id)
		if h.visible != want:
			h.visible = want

# Default sites for the strategic map: the nest, and the den of the wild species (a `?` until the player has come
# within DEN_SEEN metres). The sites registry (D2) replaces this through `pois_fn` (see strategic_icons.gd).
func _default_pois() -> Array:
	var out: Array = [{"id": "nest", "kind": "nest", "pos": _nest, "discovered": true, "label": "Nest"}]
	for kind in first_loop_sites:
		out.append({"id": kind + "_nest", "kind": "nest", "pos": first_loop_sites[kind].pos, "discovered": true, "label": kind.capitalize() + " nest"})
	if _den != null:
		if not _den_seen and Vector2(player_pos.x, player_pos.z).distance_to(_den) < DEN_SEEN:
			_den_seen = true
		out.append({"id": "den", "kind": "den", "pos": _den, "discovered": _den_seen, "label": "Den"})
	return out

func _icon_actors() -> Array:
	var out: Array = []
	if stage == null or stage.cur.is_empty():
		return out
	for id in hosts:
		var e: Dictionary = stage.cur.entities[id]
		if e.get("dead", false) or bool(e.get("hidden", false)):
			continue
		var smp: Dictionary = stage.sample(id)
		out.append({"id": id, "kind": "player" if id == 0 else "creature", "pos": smp.pos, "yaw": smp.yaw})
	return out

# Controls settings and the creature's pose into the input (latch frame, tank steering, intent).
func _sync_controls() -> void:
	player_input.strafe_latch = bool(Game.settings.get("controls/strafe_latch", true))
	player_input.tank = bool(Game.settings.get("controls/tank", false))
	if stage != null and not stage.cur.is_empty():
		var e: Dictionary = stage.cur.entities[0]
		player_input.facing_yaw = atan2(e.fx, e.fz)
		player_input.position = Vector2(e.x, e.z)

## The widened opening shot (FL1_OPEN_M) ends when the player first walks: the camera eases in to the default zoom with the wheel's own easing.
## A zoom the player chose in between is theirs and stays.
func _release_opening(speed: float) -> void:
	if _open_z < 0.0:
		return
	if absf(chase.z_target - _open_z) > 1e-4:
		_open_z = -1.0
	elif speed > 0.4:                 # the camera's own "moving" (chase_camera.gd update)
		chase.set_zoom(0.15)
		_open_z = -1.0

func _process(delta: float) -> void:
	if not FrameProfile.enabled:
		_profile__process(delta)
		return
	FrameProfile.begin()
	_profile__process(delta)
	FrameProfile.end(&"island other")

func _profile__process(delta: float) -> void:
	Clouds.set_time(Time.get_ticks_msec() * 0.001)
	if first_loop_markers != null and stage != null and not stage.cur.is_empty():
		first_loop_markers.apply_state(stage.cur.get("nests", []))   # FL2: the raider mound's bar and remains
		first_loop_markers.fit_bars(camera)
		if chase != null and chase.occluders != null and first_loop_markers.broken.has("raider"):
			chase.occluders.set_mound(first_loop_markers.markers["raider"].position, 0.0, 0.0, false)
	if stage == null or _building:
		return
	if props != null:
		_nest_eggs(delta)
	_sync_controls()
	_update_actors(delta)
	if props != null:
		_carry_egg()
	_update_camera(delta)
	_update_lock_marker(delta)
	gesture.tick(delta)
	if stage_ui != null and stage_ui.pf.enabled:
		stage_ui.pf.tick(delta)
		_update_pointer_fx(delta)
		_update_pointer_feel(delta)
	_update_move_marker()
	_update_hover(delta)
	_update_plants(delta)
	_mouse_held = gesture.holding
	if _mouse_held and not Game.movement_blocked():
		_follow_clock -= delta
		if _follow_clock <= 0.0:
			_follow_clock = FOLLOW_PERIOD
			_click_ground(false, get_viewport().get_mouse_position(), true)
	else:
		_follow_clock = 0.0

# Mouse (docs/godot/CAMERA-ZOOM.md section 1): wheel zooms along the one curve; the LEFT button never moves the camera (a
# press that moves more than DRAG_PX is ignored, otherwise it is a click acted on at release or, held, steers the creature
# towards the mouse); right and middle drag orbit; a middle click or Home puts the camera back behind the creature.
var editor_open := false    # the nest editor overlay is up: the wheel and keys belong to it, the camera underneath stays where it was
func _unhandled_input(event: InputEvent) -> void:
	if stage == null or chase == null or _building or editor_open:
		return
	if flight != null and flight.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
		# Space = jump on the ground, for every creature (a winged one flies if Space is pressed again in the air). In a fight Space keeps
		# its combat meaning (guard, stage_ui.gd), so no jump is requested then.
		if int(stage.cur.active) < 0:
			player_input.request_jump()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_on_motion(event as InputEventMouseMotion)
	elif event.is_action_pressed("zoom_in"):
		chase.zoom(-1.0)
	elif event.is_action_pressed("zoom_out"):
		chase.zoom(1.0)
	elif event.is_action_pressed("camera_reset"):
		chase.reset_behind()
	elif event is InputEventKey and _camera_view_key(event as InputEventKey):
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		_on_button(event as InputEventMouseButton)

## Saved views (3 slots) and the landscape/close toggle. Keys: 7 8 9 recall, Alt+7 8 9 save, C landscape <-> close. Cuts, no animation.
func _camera_view_key(e: InputEventKey) -> bool:
	if not e.pressed or e.echo or Game.movement_blocked():
		return false
	for i in CameraSettings.SLOTS:
		if e.is_action_pressed("camera_save_%d" % (i + 1), false, true):
			CameraSettings.save_view(chase, Game.settings, i + 1)
			Game.save_settings()
			if stage_ui != null:
				stage_ui.ui.show_message(Strings.t("view_saved", [i + 1]))
			return true
		if e.is_action_pressed("camera_view_%d" % (i + 1), false, true):
			if CameraSettings.recall_view(chase, Game.settings, i + 1):
				Game.save_settings()
			return true
	if e.is_action_pressed("camera_landscape", false, true):
		var landscape: bool = absf(chase.z_target - float(CameraSettings.preset("landscape").z)) < 1e-4 and chase.dist_mul > 1.2
		CameraSettings.use_preset(chase, Game.settings, "close" if landscape else "landscape")
		Game.save_settings()
		return true
	return false

## The camera page of the menu: a preset, reset, or a saved view slot.
func camera_menu_action(id: String) -> void:
	if chase == null:
		return
	if id == "reset":
		CameraSettings.reset(chase, Game.settings)
	elif id in ["landscape", "close"]:
		CameraSettings.use_preset(chase, Game.settings, id)
	elif id.begins_with("save_"):
		CameraSettings.save_view(chase, Game.settings, int(id.substr(5)))
	elif id.begins_with("go_"):
		CameraSettings.recall_view(chase, Game.settings, int(id.substr(3)))
	Game.save_settings()

func _on_button(e: InputEventMouseButton) -> void:
	var pf = stage_ui.pf if stage_ui != null and stage_ui.pf.enabled else null     # A232 pointer fight: null with pointer mode off, and every branch below is today's
	if pf != null and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and pf.left_press(e.position):
			return                                     # on a foe: the hold is measured, the bite goes out at release (pointer_fight.gd)
		if not e.pressed and pf.left_pending():
			pf.left_release()
			return
	if pf != null and e.button_index == MOUSE_BUTTON_RIGHT:
		if e.pressed and pf.right_press(e.position):
			return                                     # in a fight the right button charges a dash and never turns the camera
		if not e.pressed and pf.right_pending():
			pf.right_release(e.position)
			return
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			gesture.press(e.position, e.double_click)
		else:
			var kind := gesture.release()
			chase.orbit_active = _orbit_btn != 0
			if kind == "click":
				_click(gesture.press_pos, gesture.double)
			elif kind == "hold" and ground_marks != null:
				ground_marks.follow_release()
			_mouse_held = false
	elif e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_MIDDLE:
		var bit := 1 if e.button_index == MOUSE_BUTTON_RIGHT else 2
		if e.pressed:
			_orbit_btn |= bit
			_mid_travel = 0.0
			chase.orbit_active = true
		else:
			_orbit_btn &= ~bit
			chase.orbit_active = _orbit_btn != 0
			if e.button_index == MOUSE_BUTTON_MIDDLE and _mid_travel < Gesture.DRAG_PX:
				if stage_ui == null or not stage_ui.lock_next():     # CR-1: in a fight with several foes the wheel click moves the lock; otherwise it recentres the camera
					chase.reset_behind()
			elif e.button_index == MOUSE_BUTTON_RIGHT and _mid_travel < Gesture.DRAG_PX and stage_ui != null and (stage_ui.verb_is_armed() or stage_ui.locked_id > 0 or stage_ui.mound_biting()):
				stage_ui.cancel_verb()          # a right click that was not an orbit drag cancels the verb and the lock

func _on_motion(e: InputEventMouseMotion) -> void:
	if stage_ui != null and stage_ui.pf.enabled:
		stage_ui.pf.motion(e.relative)
	gesture.motion(e.position)           # a left drag is classified (and then ignored): the left button never moves the camera
	var orbiting := _orbit_btn != 0
	if _orbit_btn != 0:
		_mid_travel += e.relative.length()
	if orbiting:
		chase.orbit_active = true
		chase.orbit(e.relative.x, e.relative.y)
		if player_input.frame_yaw != null:
			player_input.frame_yaw = chase.view_yaw     # steering with the mouse while keys are held

# --- A232 pointer fight feedback (T3) ---------------------------------------------------------------------------------
const PointerFx := preload("res://game/island/pointer_fx.gd")
var pointer_fx: Node3D
var _lunge_on := false

func _update_pointer_fx(dt: float) -> void:
	if pointer_fx == null:
		pointer_fx = PointerFx.new()
		pointer_fx.name = "PointerFx"
		add_child(pointer_fx)
	pointer_fx.update(dt, self, stage_ui)
	# the dash lunge: the layer's stretch on the player body (visual only)
	var h = hosts.get(0)
	var layer = h.layer() if h != null else null
	if layer != null and (layer.lunge_t > 0.0 or _lunge_on):
		h.scale = layer.lunge_scale()
		_lunge_on = layer.lunge_t > 0.0

# --- pointer-5 (T5): hits are felt ---------------------------------------------------------------------------------------
const PointerFeel := preload("res://game/player/pointer_feel.gd")
var _slowmo := PointerFeel.SlowMo.new()
var _squash: Dictionary = {}          # world id -> {t, k}: the victim's squash, eased out
var _trauma_roll := 0.0
var _trauma_clock := 0.0

func _apply_trauma_shake() -> void:
	var off: Vector3 = chase.shake_offset(_trauma_clock)
	camera.translate_object_local(off)
	_trauma_roll = chase.shake_roll(_trauma_clock)
	if absf(_trauma_roll) > 1e-5:
		camera.rotate_object_local(Vector3.BACK, _trauma_roll)
	if chase.trauma <= 0.0:
		_trauma_roll = 0.0

## Per frame in pointer mode: the trauma decays, the kill slow motion counts real seconds, the squashes ease out.
func _update_pointer_feel(delta: float) -> void:
	chase.shake_on = Game.settings.get("camera/shake", true) != false
	if not chase.shake_on:
		chase.trauma = 0.0
	_trauma_clock += delta
	chase.step_trauma(delta)
	_slowmo.step(delta / maxf(Engine.time_scale, 0.01))
	for id in _squash.keys():
		var q: Dictionary = _squash[id]
		q.t = maxf(float(q.t) - delta, 0.0)
		var h = hosts.get(id)
		if h != null:
			var sc: Vector3 = PointerFeel.squash_scale(float(q.t), float(q.k))
			if id == 0:
				sc *= (h.layer().lunge_scale() if h.layer() != null else Vector3.ONE)
			h.scale = sc * float(h.get_meta("base_scale", 1.0))      # on top of its own size: without it a hit scout swelled to full size for a moment (A263.1)
		if float(q.t) <= 0.0:
			_squash.erase(id)
			if h != null and not (id == 0 and _lunge_on):
				h.scale = Vector3.ONE * float(h.get_meta("base_scale", 1.0))

## Put Engine.time_scale back (leaving the island, pausing): the kill slow motion never outlives the scene.
func pointer_restore() -> void:
	_slowmo.restore()

func _exit_tree() -> void:
	_slowmo.restore()

## One hit of the fight, felt (stage_ui.gd decides what it was): both bodies hold for the hit-stop tier, the victim flashes 80 ms and squashes, the camera takes trauma,
## a kill is slow motion, and a hit that no layer made a burst for (a dash hit) gets the contact dust. Everything visual: the core is never paused.
## `d`: victim, attacker (world ids), cls, kill, to_player, amount, pos (contact point), dir (attacker to victim), burst (bool).
func pointer_hit(d: Dictionary) -> void:
	if bool(d.get("friend", false)):
		# a friend's bite: the victim's flash and a light squash, nothing of the player's own feel (no hit-stop, trauma or kill slow motion)
		var fh = hosts.get(int(d.victim))
		var fl = fh.layer() if fh != null else null
		if fl != null and PointerFeel.body_reacts(bool(d.get("kill", false))):
			fl.flash_life = PointerFeel.FLASH_S
			fl.flash = maxf(fl.flash, ImpactFx.flash_strength(float(d.amount)))
		if PointerFeel.body_reacts(bool(d.get("kill", false))):
			_squash[int(d.victim)] = {"t": PointerFeel.SQUASH_S, "k": 0.5}
		return
	var stop: float = PointerFeel.hit_stop(str(d.cls), bool(d.kill))
	for id in [int(d.victim), int(d.attacker)]:
		var h = hosts.get(id)
		var layer = h.layer() if h != null else null
		if layer != null:
			layer.hit_pause(stop)
			if id == int(d.victim) and PointerFeel.body_reacts(bool(d.kill)):
				layer.flash_life = PointerFeel.FLASH_S
				layer.flash = maxf(layer.flash, ImpactFx.flash_strength(float(d.amount)))
	if PointerFeel.body_reacts(bool(d.kill)):
		_squash[int(d.victim)] = {"t": PointerFeel.SQUASH_S, "k": 1.0 if str(d.cls) == PointerFeel.CLASS_HEAVY else 0.6}
	if chase != null:
		chase.add_trauma(PointerFeel.trauma_for(str(d.cls), bool(d.to_player)))
	if bool(d.kill) and Game.settings.get("pointer/slowmo", true) != false and not _slowmo.active():
		_slowmo.start()
	if bool(d.get("burst", false)):
		var hv = hosts.get(int(d.attacker))
		var size: float = float(hv.height()) if hv != null else 1.0
		ImpactFx.contact(self, {"pos": d.pos, "dir": d.dir, "size": size, "amount": float(d.amount)})

## The player dashed (the order just went to the world): the strike clip and the stretch. `level` 0..6.
func pointer_lunge(level: int) -> void:
	var h = hosts.get(0)
	var layer = h.layer() if h != null else null
	if layer != null:
		layer.lunge(float(level) / 6.0)

# A click: a strategic icon (select; double-click zooms back down), a creature, or the ground (walk there).
func _click(pos: Vector2, _double: bool) -> void:
	if icons != null and icons.alpha >= 0.3:
		var it: Dictionary = icons.pick(pos)
		if not it.is_empty():
			last_click = pos
			Game.creature_clicked.emit(it.id, it.pos)
			return
	_click_ground(true, pos)

func _click_ground(allow_pick: bool, mouse: Vector2, follow: bool = false) -> void:
	var ground := Callable(Game, "visual_ground")
	var verb_first: bool = allow_pick and stage_ui != null and stage_ui.verb_is_armed()
	var picked := Pointer.pick_entity(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse), stage.cur.entities, ground) if allow_pick else {}
	if stage_ui != null:
		stage_ui.leave_mound()           # a click on the mound itself takes it up again below
	if allow_pick and stage_ui != null and stage_ui.verb in [&"", &"attack", &"eat"] and _click_solid(mouse, picked):
		last_click = mouse               # Attack stays armed after a fight: it must not lock one of your own beside the mound (hostile review 2, n30)
		return
	if verb_first:
		# verb first, then the creature: the nearest valid creature to the click in screen space (generous radius) is locked
		var vid: int = stage_ui.pick_for_verb(mouse)
		if (vid <= 0 or stage_ui.is_mate(vid)) and stage_ui.social_miss(mouse):
			last_click = mouse               # nobody to befriend there, and stage_ui said why
			return
		if vid > 0 and stage_ui.lock_target(vid):
			player_input.clear_destination()
			last_click = mouse
			ground_marks.clear_move(false)
			return
	elif allow_pick:
		if not picked.is_empty():
			# Selecting a creature is not an order: the click-walk / sprint in progress goes on (playtest 2d7828). A verb the player
			# then picks replaces it (stage_ui clears the destination when it sends one).
			last_click = mouse
			Game.creature_clicked.emit(picked.id, picked.pos)
			return
	if allow_pick and not verb_first and stage_ui != null and selected_id > 0 and not (stage_ui.pf.enabled and stage_ui.in_fight()):
		stage_ui.ui.clear_selection()       # a click on empty ground deselects (and walks there); an armed verb keeps its lock
	var hit = Pointer.ground_hit(camera, mouse, ground, maxf(900.0, chase.distance * 2.0))
	if hit != null and allow_pick and stage_ui != null and (_click_reed(hit) or _click_nest(hit)):
		last_click = mouse
		return
	if hit != null:
		if walk_blocked(hit):
			player_input.clear_destination()
			if not follow:
				ground_marks.move_blocked(hit)
			return
		if follow:
			player_input.follow_to(Vector2(hit.x, hit.z))
			ground_marks.follow_marker(hit)
		else:
			player_input.set_destination(Vector2(hit.x, hit.z))
			ground_marks.move_marker(hit)

const SOLID_MIN_PX := 22.0      # STARTING VALUE: a reed far away still has this half width for the mouse (half of Apple's 44 pt target); review2_test

## The reed, the egg and the mound answer anywhere on what is drawn of them, not only at their foot. What stands in front wins; one of your own standing inside the mound
## is not in front of it, nor is a dead body before a mound that stands.
func _click_solid(mouse: Vector2, picked: Dictionary) -> bool:
	if first_loop_markers == null:
		return false
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var best := {}
	var best_t := INF
	for s: Dictionary in first_loop_markers.solids(stage.cur.get("nests", [])):
		var least: float = 0.0 if s.kind == "mound" else from.distance_to(s.foot) * tan(deg_to_rad(camera.fov) * 0.5) * SOLID_MIN_PX * 2.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0)
		var t := Pointer.hit_solid(from, dir, s.foot, maxf(s.radius, least), s.height)
		if t < best_t:
			best_t = t
			best = s
	var body_first: bool = not picked.is_empty() and float(picked.t) < best_t
	if body_first and best.get("kind", "") == "mound" and bool(stage.cur.entities[int(picked.id)].get("dead", false)):
		body_first = false               # A265.2: while the mound stands, a guard lying before it does not take the click meant for the mound (solids() drops a broken one)
	if best.is_empty() or body_first:
		return false
	var land = Pointer.march(from, dir, Callable(Game, "visual_ground"))
	if land != null and from.distance_to(land) < best_t - 0.5:
		return false                     # a rise stands before it
	return _click_nest(best.foot) or _walk_to_mound(best.foot, int(best.id)) if best.kind == "mound" else _click_reed(best.foot)

## Too far for the bite's straight walk: the planner walks to the near side of the mound first.
func _walk_to_mound(at: Vector3, id: int) -> bool:
	var side := Vector2(player_pos.x - at.x, player_pos.z - at.z).normalized() * NEST_CLICK_R
	var to := Vector2(at.x, at.z) + side
	player_input.set_destination(to)
	ground_marks.move_marker(Vector3(to.x, Game.visual_ground(to.x, to.y), to.y))
	stage_ui.bite_mound(id, true)        # and bites it when it gets there
	return true

const BITE_LEAD_S := 0.12       # the bite clip starts this long before its contact (action_layer.gd bite_at): the hit is seen and heard when the mouth lands

## A bite landed on the mound: the player bites, dust and splinters fly, the mound shakes, its bar drops, and it is heard. Visual only.
func on_nest_bite(id: int, by := 0) -> void:
	for n in stage.cur.get("nests", []):
		if int(n.id) != id or first_loop_markers == null:
			continue
		var host = hosts.get(by)
		var where: Vector3 = host.global_position if by != 0 and host != null else player_pos
		var from := Vector3(where.x - float(n.x), 0.0, where.z - float(n.z)).normalized()
		var at := Vector3(float(n.x), 0.0, float(n.z)) + from * 1.5
		var tall: float = float(host.height()) if host != null else 1.0
		at.y = Game.visual_ground(at.x, at.z) + clampf(tall * 0.6, 0.3, 1.2)
		if host != null and host.layer() != null:
			host.layer().bite_at(at)
		var land := func() -> void:
			ImpactFx.contact(self, {"pos": at, "dir": -from, "size": tall, "amount": 13.0})
			first_loop_markers.hit(str(n.kind))
			if chase != null and by == 0:           # the picture shakes for your own bites; a mate's are seen and heard (A265.2)
				chase.add_trauma(PointerFeel.trauma_for("light", false))
			var au = get_tree().root.get_node_or_null("Audio")
			if au != null:
				au.pointer_cue("hit_heavy", at)
		create_tween().tween_callback(land).set_delay(BITE_LEAD_S)

# The first click walks to the reeds; a click in reach picks through C's EAT verb.
func _click_reed(hit: Vector3) -> bool:
	for n in stage.cur.get("nests", []):
		if str(n.get("kind", "")) not in ["grazer", "raider"] or int(n.get("food_left", 0)) <= 0:
			continue
		var p := Vector2(float(n.food_x), float(n.food_z))
		if p.distance_to(Vector2(hit.x, hit.z)) > 2.5:
			continue
		if p.distance_to(Vector2(player_pos.x, player_pos.z)) > 2.0:
			player_input.set_destination(p)
			ground_marks.move_marker(Vector3(p.x, Game.visual_ground(p.x, p.y), p.y))
		else:
			player_input.clear_destination()
			stage_ui._send({"verb": 15, "target": int(n.food_id)}, "return egg" if str(n.kind) == "raider" else "pick sap reed")
		return true
	return false

const NEST_BITE_FROM := 8.0    # the bite order walks in a straight line (no planner): from farther, a click on the mound walks there by the planner (GO) first
const NEST_CLICK_R := 3.0   # FL2: a click this close to a standing raider mound bites it (the player walks there; C refuses a far one)

## FL2: a ground click on a living mound orders a bite on it (ATTACK on target 3200+k with the bite, move 0). Returns true when it did.
func _click_nest(hit: Vector3) -> bool:
	for n in stage.cur.get("nests", []):
		if str(n.get("state", "")) != "alive" or float(n.get("hp_max", 0.0)) <= 0.0:
			continue
		if Vector2(hit.x - float(n.x), hit.z - float(n.z)).length() <= NEST_CLICK_R:
			if Vector2(player_pos.x - float(n.x), player_pos.z - float(n.z)).length() > NEST_BITE_FROM:
				return false     # too far for a straight walk into the hollow: the click walks there by the planner first
			player_input.clear_destination()
			stage_ui.bite_mound(int(n.id))
			return true
	return false

# Deep water (sea, lake, deep river: the C world blocks on them) or ground steeper than the slope ceiling: a click there
# orders nothing and shows the cut "cannot go there" ring.
func walk_blocked(hit: Vector3) -> bool:
	var d = Game.data
	var k: int = d.cell_index(hit.x, hit.z)
	if d.is_sea(k) or d.is_pond(k) or d.river_class(k) >= 3:
		return true
	return d.normal(hit.x, hit.z).y < 0.621     # cos(51.6 degrees): creatures never rest on steeper ground

# The marker clears when the destination goes away: arrived (it expands and fades) or cancelled (WASD, a new order: quick).
# Face-off lock marker (faceoff-4): a small copper cone over the foe the fight is locked on; it fades in and out (ease-out, 0.15 s), no bobbing.
var _lock_marker: MeshInstance3D
var _lock_marker_a := 0.0
func _update_lock_marker(dt: float) -> void:
	var lt = PlayerInput.lock_target(stage.cur) if stage != null and not stage.cur.is_empty() else null
	if lt == null and _lock_marker == null:
		return
	if _lock_marker == null:
		_lock_marker = MeshInstance3D.new()
		_lock_marker.name = "LockMarker"
		var cone := CylinderMesh.new()
		cone.top_radius = 0.5
		cone.bottom_radius = 0.0
		cone.height = 0.8
		cone.radial_segments = 4        # a small downward diamond-ish pointer
		cone.rings = 1
		_lock_marker.mesh = cone
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.93, 0.56, 0.24, 0.9)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.render_priority = 4
		_lock_marker.material_override = m
		_lock_marker.visible = false
		add_child(_lock_marker)
	_lock_marker_a = lerpf(_lock_marker_a, 1.0 if lt != null else 0.0, 1.0 - exp(-dt / 0.06) if dt > 0.0 else 1.0)
	if lt != null and hosts.has(int(lt)):
		var host: Node3D = hosts[int(lt)]
		var k: float = clampf(host.height() * 0.22, 0.12, 1.2)       # a small cone: about a fifth of the body's height
		_lock_marker.scale = Vector3.ONE * k
		_lock_marker.global_position = host.global_position + Vector3.UP * (host.height() * 1.15 + 0.5 * k)
		(_lock_marker.material_override as StandardMaterial3D).albedo_color.a = 0.9 * _lock_marker_a
	_lock_marker.visible = _lock_marker_a > 0.02 and lt != null

func _update_move_marker() -> void:
	if ground_marks == null or player_input == null:
		return
	ground_marks.player_radius = maxf(0.6, float(stage.cur.entities[0].get("radius_cm", 60)) * 0.01) if not stage.cur.is_empty() else 0.6
	var has: bool = player_input.destination != null
	if _had_dest and not has and not ground_marks.follow_active() and ground_marks.move_visible():
		var d := Vector2(player_pos.x - ground_marks.destination().x, player_pos.z - ground_marks.destination().z).length()
		ground_marks.clear_move(d < GroundMarks.ARRIVE_RADIUS + 1.5)
	_had_dest = has

# Pointer over a creature for 0.25 s: its ring shows at 0.4 in its relationship style (docs/godot/UI-DIEGETIC.md 7.16).
# Observing plants: the pointer resting on a plant for PlantGaze.DWELL seconds writes it into the journal. Creatures come first
# (a hovered creature, a fight, a held button or an open book never count), so this never competes with the radial.
func _update_plants(dt: float) -> void:
	if not FrameProfile.enabled:
		_profile__update_plants(dt)
		return
	FrameProfile.begin()
	_profile__update_plants(dt)
	FrameProfile.end(&"flora")

func _profile__update_plants(dt: float) -> void:
	if camera == null or stage == null or stage_ui == null:
		return
	_gaze_poll += dt
	if _gaze_poll < 0.1:
		return
	var step := _gaze_poll
	_gaze_poll = 0.0
	var id := ""
	if not Game.movement_blocked() and not gesture.down and _hover_id < 0 and int(stage.cur.active) < 0 and selected_id <= 0:
		var m := get_viewport().get_mouse_position()
		id = gaze.pick(props.records, camera.project_ray_origin(m), camera.project_ray_normal(m))
	var found := gaze.tick(step, id)
	if found != "":
		stage_ui.plant_noticed(found)

func plant_rows() -> Array:
	return gaze.journal_rows(preload("res://game/island/flora_placement.gd").recipes())

func _update_hover(dt: float) -> void:
	if ground_marks == null or camera == null or stage == null:
		return
	_hover_poll -= dt
	if _hover_poll > 0.0:
		return
	_hover_poll = 0.1
	var id := -1
	if not Game.movement_blocked() and not gesture.down:
		var m := get_viewport().get_mouse_position()
		if m == _hover_mouse and _hover_id >= -1:
			id = _hover_id
		else:
			_hover_mouse = m
			var picked := Pointer.pick_entity(camera.project_ray_origin(m), camera.project_ray_normal(m), stage.cur.entities, Callable(Game, "ground"))
			id = int(picked.id) if not picked.is_empty() else -1
	if id != _hover_id:
		_hover_id = id
		_hover_t = 0.0
	else:
		_hover_t += 0.1
	var want := _hover_id if _hover_t >= 0.25 else -1
	if want >= 0 and want < stage.cur.entities.size():
		var e: Dictionary = stage.cur.entities[want]
		ground_marks.set_hover(want, int(e.get("relationship", 0)), bool(e.get("hostile", false)))
	else:
		ground_marks.set_hover(-1)
