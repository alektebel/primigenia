extends RefCounted
# CporeWorld setup for the island (PLAN-heights H5): terrain 2 = the generated heightfield, read by the C
# world through CporeWorld.set_field(); ponds and the sea come from the field, the bound is half - 2 cells.

const RadialFauna := preload("res://game/island/radial_fauna.gd")

const Profile := preload("res://game/stage/profile.gd")
const PassPlaces := preload("res://game/stage/pass_places.gd")

const BOUND := 195.0               # the valley the nest and the encounter are searched in: a box of this half-width around the nest
const GARFIO_DISTANCE := 60.0
const CLOCK_START := 5000          # world clock at tick 0: 10:00 (A263.5; 500 ticks an hour, 0 = midnight). Dusk begins 6 min 40 s into a game, it is dark at 8 min 20 s and light again at 17 min 30 s

# data: TerrainData. player_profile / garfio_profile: CporeWorld profile dictionaries.
# probe: a CporeWorld with the field attached and reset into terrain 2, so Garfio's path is also checked with the C walk rule.
static func build(data, seed: int, player_profile: Dictionary, garfio_profile: Dictionary, with_wild: bool = true, probe = null, herds: bool = false, secrets: bool = true, radial_plan_out: Dictionary = {}, first_loop: bool = false, pack: bool = false) -> Dictionary:
	var setup: Dictionary = CporeWorld.default_setup(seed)
	setup.terrain = 2
	var nest := find_nest(data)
	setup.nest = nest
	setup.water = Vector3.ZERO
	setup.player = player_profile
	setup.wild = []
	setup.obstacles = []
	setup.start_clock = CLOCK_START
	if secrets and not (first_loop and data.island_id == "greybox"):
		# C2 secrets (docs/SECRETS-REPORT.md): the C world places the five meteor shards from the island field and opens the
		# hidden cave chamber behind the first (gameplay) cave entrance of the terrain.
		setup.secrets = 3
		if data.caves.size() > 0:
			var cave = data.caves[0]
			setup.cave = {"x": cave.position.x, "z": cave.position.z, "fx": cave.facing.x, "fz": cave.facing.z}
	if with_wild and first_loop:
		add_first_loop(setup, data, nest, seed, garfio_profile, probe, radial_plan_out)
		setup.obstacles = PassPlaces.obstacle(data.island_id)      # A257: the giant of the pass
		return setup
	if with_wild:
		var home = find_home(data, nest, probe)
		if home != null:
			var h: Vector2 = home
			setup.wild = [{"x": h.x, "z": h.y, "home_x": h.x, "home_z": h.y, "species": 3, "bot": -1, "profile": garfio_profile}]
		if herds:
			add_herds(setup, data, nest, probe)
			add_night_and_slug(setup, data, nest, probe)
			radial_plan_out.merge(add_radial(setup, data, seed, nest), true)
		if pack:
			add_pack(setup, nest)
	return setup

# A174 / A136 / AL-3 in every new game, not only the first-loop mode: a HOME nest at the player's nest and 3 same-species
# companions inside its 11 m circle (the C world owns them: slots, portraits, U recruit). Old saves (no "pack" marker) skip it.
static func add_pack(setup: Dictionary, nest: Vector2) -> void:
	setup["family"] = [nest + Vector2(-4, 2), nest + Vector2(4, 2), nest + Vector2(0, 7)]
	var nests: Array = setup.get("nests", [])
	nests.append({"kind": 0, "x": nest.x, "z": nest.y, "hp": 0.0, "leader": -1, "members": []})
	setup["nests"] = nests

# C2 (docs/P4.md 2.2): the valley holds more than Garfio so the Q43 loop has something to resolve. Rondo, Zanco and Espinodo
# each get a small group at a dry, gentle, reachable spot at HERD_DISTANCE from the nest, in directions that differ per species.
# Appended after Garfio, so entity 1 stays Garfio.
const HERD_DISTANCE := [85.0, 110.0, 140.0]
const HERD_COUNT := [4, 4, 3]
const HERD_ARC := [0.16, 0.41, 0.66]       # first direction to try, as a fraction of the circle

static func add_herds(setup: Dictionary, data, nest: Vector2, probe = null) -> void:
	var species: Array = CporeWorld.species()
	var taken: Array = []
	for w in setup.wild:
		taken.append(Vector2(w.home_x, w.home_z))
	for s in 3:
		var base = find_spot(data, nest, HERD_DISTANCE[s], HERD_ARC[s], probe, taken)
		if base == null:
			continue
		var b: Vector2 = base
		taken.append(b)
		var placed := 0
		for k in 12:
			if placed >= HERD_COUNT[s]:
				break
			var a := k * TAU / 12.0
			var p := b + Vector2(sin(a), cos(a)) * (3.0 + 2.0 * (k % 3)) if k > 0 else b
			if not dry(data, p.x, p.y) or not in_valley(p, nest, 1.0):
				continue
			setup.wild.append({"x": p.x, "z": p.y, "home_x": b.x, "home_z": b.y, "species": s, "bot": -1, "profile": species[s].profile})
			placed += 1

static func find_spot(data, nest: Vector2, distance: float, arc: float, probe, taken: Array, join := true):
	for j in 64:
		var a := (arc + j / 64.0) * TAU
		var target := nest + Vector2(sin(a), cos(a)) * distance
		if not in_valley(target, nest, 12.0):
			continue
		var near := false
		for t in taken:
			if (t as Vector2).distance_to(target) < 45.0:
				near = true
		if near or (join and not joined_to(data, target, taken)):
			continue
		var ok := true
		for s in 21:
			var p := nest.lerp(target, s / 20.0)
			if not dry(data, p.x, p.y) or data.normal(p.x, p.y).y <= spot_gentle(data):
				ok = false
				break
		if ok and shore_ok(data, target) and (probe == null or probe.can_walk(nest.x, nest.y, target.x, target.y, 0.6)):
			return target
	return null

# Island-realism M3: a spot, and every sample of a straight approach line, keeps this far from every trunk record of the sim (a 3 m body, the largest
# certified, plus half a metre; the trunk's own radius is added by the query). The nest keeps NEST_TRUNK_CLEAR (tests/island_gen.h island_nest).
const TRUNK_MARGIN := 3.5
const NEST_TRUNK_CLEAR := 12.0

static func trunk_free(data, x: float, z: float, margin: float) -> bool:
	return data.trunks.is_empty() or CporeTerrain.trunk_clear(data.trunks, x, z, margin)

static func dry(data, x: float, z: float) -> bool:
	return data.ground(x, z) > 1.0 and not data.is_pond_at(x, z) and trunk_free(data, x, z, TRUNK_MARGIN)

static func clear_of_water(x: float, z: float, water: Vector3) -> bool:
	return water.z <= 0.0 or Vector2(x, z).distance_to(Vector2(water.x, water.y)) > water.z + 4.0

static func in_valley(p: Vector2, nest: Vector2, margin: float) -> bool:
	return absf(p.x - nest.x) <= BOUND - margin and absf(p.y - nest.y) <= BOUND - margin

# B1 (Star massif, authored islands only): the nest valley holds a lake (up to 2.4 m deep, about 100 m radius) around the origin, so a nest cell must also
# keep NEST_SHORE metres from any pond or sea cell (8 probes at half and full distance) and stand on gentle ground. The C tests
# (tests/island_gen.h island_nest) use the same rule. On the ring island the origin passes it, so the nest stays at the origin there.
const NEST_SHORE := 30.0
const NEST_GENTLE := 0.9
# Herd and home spots, and every cell of the straight path from the nest to them, must be this level (normal.y; 0.9 = 25.8 degrees). It was 0.8
# (36.9 degrees) on the gentle ring island; on the Star massif a 0.79 grade bank put Babosa's home where no two-legged body can stand.
const SPOT_GENTLE := 0.9
const SPOT_GENTLE_RING := 0.8

# The authored island (Star massif, has climate maps) gets the stricter nest and spot rules; the seed-generated ring island keeps the old ones
# (its tests and scenarios are unchanged).
# A herd or home spot on the Star massif also keeps 4 m (the radius of the biggest certified body) from any pond or sea cell: the planner refuses a goal a
# big body cannot stand on, and the lake bank is close to several spots.
static func shore_ok(data, p: Vector2) -> bool:
	return not data.has_climate() or shore_clear(data, p.x, p.y, 8.0)

# Garfio's home must be seen from the nest (the low chase camera, 1.5 m up at the nest, 0.8 m up at the target; checked every 2 m): on the Star massif the first home
# at 60 m sat 6 m down behind the lip of the nest terrace, so the first creature the player meets was hidden and could not be clicked.
static func in_sight(data, nest: Vector2, target: Vector2, tip_height: float = 0.8) -> bool:
	if not data.has_climate() and tip_height <= 0.8:
		return true
	var eye: float = data.ground(nest.x, nest.y) + 1.5
	var tip: float = data.ground(target.x, target.y) + tip_height
	var steps := int(nest.distance_to(target) / 2.0)
	for i in range(1, steps):
		var t := float(i) / steps
		var p := nest.lerp(target, t)
		if data.ground(p.x, p.y) > lerpf(eye, tip, t) - 0.2:
			return false
	return true

# The straight line a-b is dry (no pond or sea sample every 3 m). Herds on the Star massif must be joined to each other and to Garfio's home by dry
# straight lines: the bot (and a player holding a lock) approaches in a straight line, and the lake of the nest valley otherwise leaves a herd across the water
# (seed 42: the first befriend target was 170 m away across the lake and the approach stalled at the shore).
static func line_dry(data, a: Vector2, b: Vector2) -> bool:
	var steps := int(a.distance_to(b) / 3.0) + 1
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if data.is_pond_at(p.x, p.y) or data.ground(p.x, p.y) <= 1.0:
			return false
	return true

static func joined_to(data, target: Vector2, taken: Array) -> bool:
	if not data.has_climate():
		return true
	for t in taken:
		if not line_dry(data, t, target):
			return false
	return true

static func spot_gentle(data) -> float:
	return SPOT_GENTLE if data.has_climate() else SPOT_GENTLE_RING

static func shore_clear(data, x: float, z: float, margin: float) -> bool:
	for r in [margin * 0.5, margin]:
		for k in 8:
			var a: float = k * TAU / 8.0
			if data.is_pond_at(x + sin(a) * r, z + cos(a) * r) or data.ground(x + sin(a) * r, z + cos(a) * r) <= 1.0:
				return false
	return true

static func nest_ok(data, x: float, z: float, water: Vector3) -> bool:
	if not dry(data, x, z) or not clear_of_water(x, z, water):
		return false
	return not data.has_climate() or (data.normal(x, z).y >= NEST_GENTLE and shore_clear(data, x, z, NEST_SHORE) and trunk_free(data, x, z, NEST_TRUNK_CLEAR))

# The valley centre, or the nearest cell on an expanding ring that is dry, gentle and clear of the shore.
static func find_nest(data, water: Vector3 = Vector3.ZERO) -> Vector2:
	if nest_ok(data, 0.0, 0.0, water):
		return Vector2.ZERO
	for radius in range(5, 190, 5):
		for k in 32:
			var a := k * TAU / 32.0
			var x := sin(a) * radius
			var z := cos(a) * radius
			if nest_ok(data, x, z, water):
				return Vector2(x, z)
	return Vector2.ZERO

# First of 64 directions at 60 m whose straight path from the nest is dry and gentle.
static func find_home(data, nest: Vector2, probe = null, distance: float = GARFIO_DISTANCE, require_view: bool = true):
	var directions := 256 if distance >= 150.0 else 64
	for k in directions:
		var a := k * TAU / float(directions)
		var target := nest + Vector2(sin(a), cos(a)) * distance
		if not in_valley(target, nest, 1.0):
			continue
		var ok := true
		for s in 21:
			var p := nest.lerp(target, s / 20.0)
			if not dry(data, p.x, p.y) or data.normal(p.x, p.y).y <= spot_gentle(data):
				ok = false
				break
		if ok and shore_ok(data, target) and (not require_view or in_sight(data, nest, target)) and (probe == null or probe.can_walk(nest.x, nest.y, target.x, target.y, 0.6)):
			return target
	return null

static func garfio_profile(manifest: Dictionary) -> Dictionary:
	var genome := Profile.load_json("res://game/data/garfio.json")
	var base: Dictionary = Profile.from_studio(genome, manifest).profile
	var tiers := Profile.load_json("res://game/data/garfio-combat.json")
	for k in tiers:
		base[k] = tiers[k]
	return base

# C2 secrets: the nocturnal Acechalunas (species 4) sleep by day near the hidden cave: their home is on the cave's graded apron,
# 14 m in front of the entrance. The sixth species, Babosa (species 5), grazes the damp slope of the valley.
const NIGHT_COUNT := 3
const SLUG_COUNT := 3 # Three still resolve an ally species; leaves room for six radial animals (24 total).
# Roster v9 (T9): 32 wild slots in C (CP_STAGE_MAX_WILD); the setup may fill up to CP_STAGE_ROSTER_CAP = 24, and 8 stay free (4 for cousins,
# 4 for the nest family, family.gd). The roster is kept at 23 for now: a 24th creature (the Brujula the old cap trimmed) shifts the
# first-quest e2e befriend task past its budget, so adding it is a separate content change.
const RADIAL_WILD_CAP := 23
const SLUG_DISTANCE := 125.0
const SLUG_ARC := 0.86

static func add_night_and_slug(setup: Dictionary, data, nest: Vector2, probe = null) -> void:
	var species: Array = CporeWorld.species()
	if setup.has("cave"):
		var c: Dictionary = setup.cave
		var mouth := Vector2(c.x, c.z)
		var f := Vector2(c.fx, c.fz)
		var perp := Vector2(-f.y, f.x)
		var placed: Array = []
		for d in [10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 36.0]:
			for lat in [0.0, -4.0, 4.0, -8.0, 8.0]:
				if placed.size() >= NIGHT_COUNT:
					break
				var p: Vector2 = mouth + f * d + perp * lat
				if not dry(data, p.x, p.y) or data.normal(p.x, p.y).y <= spot_gentle(data) or absf(p.x) > data.half - 100.0 or absf(p.y) > data.half - 100.0:
					continue
				var near := false
				for q in placed:
					if (q as Vector2).distance_to(p) < 4.0:
						near = true
				if not near:
					placed.append(p)
		for k in placed.size():
			var base: Vector2 = placed[0]
			setup.wild.append({"x": placed[k].x, "z": placed[k].y, "home_x": base.x, "home_z": base.y, "species": 4, "bot": -1, "profile": species[4].profile})
	var taken: Array = []
	for w in setup.wild:
		taken.append(Vector2(w.home_x, w.home_z))
	var spot = find_spot(data, nest, SLUG_DISTANCE, SLUG_ARC, probe, taken)
	if spot == null:
		spot = find_spot(data, nest, SLUG_DISTANCE, SLUG_ARC, probe, taken, false)   # the damp slope may lie across the lake: the sixth species is kept anyway
	if spot == null:
		return
	var b: Vector2 = spot
	var n := 0
	for k in 12:
		if n >= SLUG_COUNT:
			break
		var a := k * TAU / 12.0
		var p := b + Vector2(sin(a), cos(a)) * (3.0 + 2.0 * (k % 3)) if k > 0 else b
		if not dry(data, p.x, p.y) or not in_valley(p, nest, 1.0):
			continue
		setup.wild.append({"x": p.x, "z": p.y, "home_x": b.x, "home_z": b.y, "species": 5, "bot": -1, "profile": species[5].profile})
		n += 1

# The same habitat planner used by ambient fauna; only cuarteta remains ambient.
static func add_radial(setup: Dictionary, data, seed: int, nest: Vector2) -> Dictionary:
	var placement := RadialFauna.plan(data, seed, nest)
	var species: Array = CporeWorld.species()
	for id in ["corona", "brujula"]:   # corona first, so a full roster trims a Brujula before a Corona
		var sp := 6 if id == "brujula" else 7
		var spots: Array = placement[id].spots
		for p: Vector2 in spots:
			if setup.wild.size() >= RADIAL_WILD_CAP:
				break
			# Each animal keeps its coastal microhabitat as its home.
			setup.wild.append({"x": p.x, "z": p.y, "home_x": p.x, "home_z": p.y,
				"species": sp, "bot": -1, "legs": 5 if sp == 6 else 6, "profile": species[sp].profile})

	return placement

# A232 pointer mode (T3): the C setup flag. With `arena` the valley holds one Espinodo on the flattest dry spot ARENA_DISTANCE m from the nest and nothing
# else (no nests, no family, no herds), so the first thing in view is the fight. Returns the Espinodo's position or null.
const ARENA_SPREAD := 3.5       # starting value: foes this far apart across the view, so each is its own click target
const ARENA_DISTANCE := 14.0     # starting value: far enough to see it come, close enough to be in the fight in a few seconds
const ARENA_RAID_FRIENDS := 2     # `--arena=pointer:raid` brings two friends unless the line says otherwise (`pointer:raid:0`)

## `--arena=pointer[:F[:N]]` and `--arena=pointer:raid[:N]` -> {foes 1..3, friends 0..2, raid}. The raid is the raider trio of pointer-6's table (two scouts and a raider).
static func parse_arena(arg: String) -> Dictionary:
	var parts := arg.trim_prefix("--arena=").split(":")
	var out := {"foes": 1, "friends": 0, "raid": false}
	if parts.size() > 1 and parts[1] == "raid":
		out.raid = true
		out.foes = 3
		out.friends = ARENA_RAID_FRIENDS
		if parts.size() > 2:
			out.friends = clampi(int(parts[2]), 0, 2)
	else:
		if parts.size() > 1:
			out.foes = clampi(int(parts[1]), 1, 3)
		if parts.size() > 2:
			out.friends = clampi(int(parts[2]), 0, 2)
	return out

static func apply_pointer(setup: Dictionary, data, arena: bool, probe = null, foes: int = 1, friends: int = 0, raid: bool = false) -> Variant:
	setup["pointer"] = 1
	if not arena:
		return null
	var nest: Vector2 = setup.nest
	var best = null
	var best_n := -1.0
	for k in 24:
		var a := k * TAU / 24.0
		var p := nest + Vector2(sin(a), cos(a)) * ARENA_DISTANCE
		if not dry(data, p.x, p.y):
			continue
		var n: float = data.normal(p.x, p.y).y
		if n > best_n and (probe == null or probe.can_walk(nest.x, nest.y, p.x, p.y, 0.6)):
			best_n = n
			best = p
	if best == null:
		push_error("pointer arena: no dry spot near the nest")
		return null
	var species: Array = CporeWorld.species()
	var garfio: Dictionary = setup.wild[0].profile if not setup.wild.is_empty() else species[3].profile
	var wild: Array = []
	var multi := false
	# 1..3 foes (A232 target switching): an Espinodo, then a Garfio, then a second Espinodo, ARENA_SPREAD m apart on a line across the view from the nest
	var perp := Vector2(best.y - nest.y, -(best.x - nest.x)).normalized()
	var offs := [0.0, ARENA_SPREAD, -ARENA_SPREAD]
	for k in (3 if raid else clampi(foes, 1, 3)):
		var at: Vector2 = best + perp * float(offs[k])
		if k > 0 and not dry(data, at.x, at.y):
			at = best - perp * float(offs[k])
			if not dry(data, at.x, at.y):
				at = best
		var sp := 2 if raid else (3 if k == 1 else 2)
		var profile: Dictionary = (garfio if sp == 3 else species[2].profile).duplicate(true)
		if raid:
			# pointer-6's raid: two scouts (role 0, 0.7 x body) and a raider (role 1), the C raid profiles, fighting as one group (setup.multi)
			var role := 1 if k == 2 else 0
			profile = (species[2].raid_profiles[role] as Dictionary).duplicate(true)
			profile.radius_cm = 42 if role == 0 else 48   # the C guard size: A251 + owner 2026-12-22 option A
		elif sp == 2:
			profile.radius_cm = 60
		var spawn := {"x": at.x, "z": at.y, "home_x": at.x, "home_z": at.y, "species": sp, "bot": -1, "profile": profile}
		if raid or friends > 0:
			spawn["group"] = 1        # with friends the foes fight as one group (setup.multi, up to 4 at a time) as the first loop's raiders do; without friends the arena is as before
			multi = true
		wild.append(spawn)
	setup.wild = wild
	setup.erase("nests")
	setup.erase("family")
	setup.erase("multi")
	if multi:
		setup["multi"] = 1
	# friends (pointer-6b): the game's own pack members, the starter's kind: the A174 nest family. A HOME nest with the family positions behind the player (within 11 m of the nest);
	# the core hatches them bonded and in the pack at reset, as in the first loop.
	var nf := clampi(friends, 0, 2)
	if nf > 0:
		var back: Vector2 = (nest - (best as Vector2)).normalized()
		var side: Vector2 = Vector2(-back.y, back.x)
		var fam: Array = []
		for j in nf:
			var q: Vector2 = nest + back * 2.5 + side * (1.8 if j % 2 == 0 else -1.8)
			if not dry(data, q.x, q.y):
				q = nest
			fam.append(q)
		setup["family"] = fam
		setup["nests"] = [{"kind": 0, "x": nest.x, "z": nest.y, "hp": 0.0, "leader": -1, "members": []}]
	return best

# FL1: ownership of the equipped starter mouth, through the existing C legacy API.
# Called only after a fresh first-loop reset, never on a restored profile/scenario.
static func apply_starter_parts(world) -> int:
	return world.apply_legacy(-1, "fauces")

# FL5 starting HP [S], validated by the six-route §8 timing checks.
const RAIDER_NEST_HP := 190.0
# FL1 starting values (A156/A158), verified by test_first_loop on seeds 1/7/42.
static func hollow_depth(data, p: Vector2) -> float:
	var mean := 0.0
	for k in 16:
		var a := k * TAU / 16.0
		mean += data.ground(p.x + cos(a) * 30.0, p.y + sin(a) * 30.0) / 16.0
	return mean - data.ground(p.x, p.y)

static func nest_site_ok(data, nest: Vector2, p: Vector2, taken: Array, probe = null) -> bool:
	for other: Vector2 in taken:
		if p.distance_to(other) < 80.0 or absf((p - nest).angle_to(other - nest)) < deg_to_rad(100.0):
			return false
	if not dry(data, p.x, p.y) or hollow_depth(data, p) < 1.5:
		return false
	# Unlike old encounter placement, these geometry checks run without climate maps.
	if not in_sight(data, nest, p, 2.5) or not shore_clear(data, p.x, p.y, 8.0) or not line_dry(data, nest, p):
		return false
	for s in 31:
		var q := nest.lerp(p, s / 30.0)
		if not dry(data, q.x, q.y) or data.normal(q.x, q.y).y <= SPOT_GENTLE:
			return false
	return probe == null or probe.can_walk(nest.x, nest.y, p.x, p.y, 0.6)

# The authored valley (greybox) names its places in the island file: the land hides each one from the nest (A257), so the old search for a spot
# in view of the nest does not apply there. null on any other island. Reach and slopes: test_first_loop_valley.gd.
static func authored_site(data, name: String):
	if data.island_id != "greybox":
		return null
	return preload("res://game/island/greybox_landmarks.gd").read().get("marks", {}).get(name)

static func loop_site(data, nest: Vector2, name: String, taken: Array, probe = null):
	var p = authored_site(data, name)
	return p if p != null else find_nest_site(data, nest, taken, probe)

static func find_nest_site(data, nest: Vector2, taken: Array, probe = null):
	for radii in [[75.0, 70.0, 80.0, 65.0, 85.0, 60.0, 90.0], [55.0, 95.0, 50.0, 100.0, 105.0, 110.0]]:
		for distance: float in radii:
			for k in 128:
				var a := k * TAU / 128.0
				var p := nest + Vector2(sin(a), cos(a)) * distance
				if nest_site_ok(data, nest, p, taken, probe):
					return p
	return null

# FL2: the nests are in the C setup (setup.nests, CpStageNests): HOME at the player's nest (hp 0, never a target), the grazers' nest, and the
# raiders' mound (hp RAIDER_NEST_HP, 5 members: the big one leads). `out.first_loop` keeps the presentation tags.
static func add_first_loop(setup: Dictionary, data, nest: Vector2, seed: int, garfio: Dictionary, probe, out: Dictionary) -> void:
	var home = authored_site(data, "Garfio den")
	if home == null:
		home = find_home(data, nest, probe, 160.0, false) # A158: >=150m; checked by test_first_loop
	if home == null:
		push_error("first_loop: no reachable far Garfio home")
		return
	setup.wild.append({"x": home.x, "z": home.y, "home_x": home.x, "home_z": home.y, "species": 3, "bot": -1, "profile": garfio})
	var grazer = loop_site(data, nest, "Grazer hollow", [], probe)
	var raider = loop_site(data, nest, "Raider hollow", [grazer], probe) if grazer != null else null
	if grazer == null or raider == null:
		push_error("first_loop: missing nest site island=%s seed=%d" % [data.island_id, seed])
		return
	var species: Array = CporeWorld.species()
	var leader: int = setup.wild.size() + 1
	_add_loop_group(setup, data, grazer, 0, [60, 60, 60, 60], [1.0, 1.0, 1.0, 1.0], species[0].profile)
	var raider_first: int = setup.wild.size() + 1
	# Starting HP/radius multipliers from the FL1 brief; FL3's duel tests tune them.
	var raid_profiles: Array = species[2].raid_profiles # FL3: C owns the tuned spawn profiles (test_nest's population table).
	_add_loop_group(setup, data, raider, 2, [raid_profiles[0].hp, raid_profiles[0].hp, raid_profiles[1].hp, raid_profiles[1].hp, raid_profiles[2].hp], [0.7, 0.7, 1.0, 1.0, 1.4], species[2].profile)
	for j in 5:
		setup.wild[raider_first - 1 + j].profile = raid_profiles[0 if j < 2 else (1 if j < 4 else 2)].duplicate(true)
	var members_of := func(first_index: int, n: int) -> Array:
		var m := []
		for i in n:
			m.append(first_index + i)
		return m
	# A174 / AL-3: three same-species companions, authored within the 11 m HOME circle.
	# Starting offsets; FL7 tests check membership, distance, joins and the nest fight.
	setup["family"] = [nest + Vector2(-4, 2), nest + Vector2(4, 2), nest + Vector2(0, 7)]
	setup["nests"] = [
		{"kind": 0, "x": nest.x, "z": nest.y, "hp": 0.0, "leader": -1, "members": []},
		{"kind": 1, "x": grazer.x, "z": grazer.y, "hp": 0.0, "leader": leader - 1, "members": members_of.call(leader - 1, 4)},
		{"kind": 2, "x": raider.x, "z": raider.y, "hp": RAIDER_NEST_HP, "leader": raider_first - 1 + 4, "members": members_of.call(raider_first - 1, 5)},
	]
	setup["multi"] = 1     # CR-1: the raiders defend their mound together, up to 4 at a time (C: setup.multi; FL3 tunes only these spawn profiles)
	out["first_loop"] = {"grazer": {"pos": grazer, "leader": leader}, "raider": {"pos": raider, "first": raider_first}}
	var fallback := int(nest.distance_to(grazer) < 59.99 or nest.distance_to(grazer) > 90.01 or nest.distance_to(raider) < 59.99 or nest.distance_to(raider) > 90.01)
	print("first_loop sites island=%s seed=%d grazer=(%.2f,%.2f,%.2f,%.2f) raider=(%.2f,%.2f,%.2f,%.2f) fallback=%d" % [data.island_id, seed,
		grazer.x, grazer.y, nest.distance_to(grazer), hollow_depth(data, grazer), raider.x, raider.y, nest.distance_to(raider), hollow_depth(data, raider), fallback])
	# Zanco remains at its old 110m band, as explicitly requested by FL1.
	var zanco = authored_site(data, "Zanco meadow")
	if zanco == null:
		zanco = find_spot(data, nest, 110.0, HERD_ARC[1], probe, [])
	if zanco != null:
		_add_loop_group(setup, data, zanco, 1, [70, 70, 70, 70], [1.0, 1.0, 1.0, 1.0], species[1].profile)

static func _add_loop_group(setup: Dictionary, data, centre: Vector2, species: int, hp: Array, scales: Array, base: Dictionary) -> void:
	for i in hp.size():
		var a := (i - 1) * TAU / float(hp.size() - 1)
		var p := centre if i == 0 else centre + Vector2(sin(a), cos(a)) * 3.0
		if not dry(data, p.x, p.y):
			p = centre
		var profile := base.duplicate(true)
		profile.hp = float(hp[i])
		# species() uses radius_cm=0 for the legacy 0.6m body.
		var radius := int(base.get("radius_cm", 0))
		profile.radius_cm = maxi(1, roundi((60 if radius == 0 else radius) * float(scales[i])))
		setup.wild.append({"x": p.x, "z": p.y, "home_x": centre.x, "home_z": centre.y, "species": species, "bot": -1, "profile": profile})
