extends Node3D
## A staged scene (cine_shots.gd, `scene`): where a cinematic needs its actors to WALK and its camera to be exact. It has its own ground plan: the origin is where the creature
## hides, z goes from there towards the giant's post and x to the right of who looks that way, metres. The place is found at run time near the player: flat, no trunk between
## the lens and the giant. It draws a rock and pebbles and walks the actors along their paths, on their own legs. All of it is taken away behind the eyelid.

const Puppet := preload("res://game/stage/cine/cine_puppet.gd")
const ActorHost := preload("res://game/actors/actor_host.gd")
const Far := preload("res://game/stage/cine/cine_far.gd")
const Shell := preload("res://game/stage/cine/cine_shell.gd")
const Family := preload("res://game/island/family.gd")
const NEAR_M := 14.0                 # STARTING VALUE: the scene is at most this far from where the player stood
const EGG_H := 0.46                  # m, the game's own egg (game/island/egg.gd HEIGHT on the nests branch): the scout has it by one end, its jaws 0.57 rad open (cine_puppet.gd `hold`)
## THE LIGHT of the staged cinematics (decided for the owner, waits for their word): a fixed late afternoon, whatever the clock says. The picture only: the world's clock is not
## touched. -1 = the light of the moment.
const LIGHT_HOUR := 17.0
const SUN_BIAS := 4.0                # of the sun's shadows while a scene plays. STARTING VALUE, judged on the sheets
const FILL := 5.0                    # STARTING VALUE, the same
const SHELL := Color(0.74, 0.59, 0.41)      # of an egg: under the low sun a paler one burns out to white

const SHELL_PALE := Color(0.58, 0.545, 0.48)      # of the player's own egg: beside its brothers in the nest (egg.gd `wear`). STARTING VALUE, judged side by side

const EGG_LEAN := 0.6                 # rad the stolen egg leans away from who takes it: cine_puppet.gd TUSKS_DOWN and tusk_grip.gd LEAN

var island: Node3D
var kind := ""                       # "pass" (the giant), "nest" (the egg), "home" (the evolution), "opening" (the theft), "herd" (the first friend)
var o := Vector2.ZERO
var yaw := 0.0                       # of the z axis
var cast := {}                       # name -> cine_puppet.gd
var eggs: Array = []
var pebbles: Array = []              # [node, ground y, height, speed]
var ground_fn := Callable()          # plain ground, for the acts filmed alone
var mark_fn := Callable()
var _mine: Array = []                # bodies made for this scene
var _hidden: Array = []
var _light := []
var _fill: OmniLight3D
var _sun_bias := 0.0
var _sun_energy := 0.0
var _ambient := -1.0                 # the ambient light of play, while a shot has less
var _shell: Node3D
var _size := Vector3.ONE             # of the player's body
var far: Node3D                      # cine_far.gd
var level := false                   # the plan of kind "beyond" is flown over
var _egg_rest := Vector2.ZERO        # of the egg it takes, in the plan
var _thief := -1                     # the entity that has the egg in the world, for the hand over
var _friend := -1
var _real_now := false               # the shot shows the world as it stands: its creatures, the eggs in the bowl
var _rng := RandomNumberGenerator.new()      # a picture's own: never the world's

static func p2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func ground(p: Vector2) -> Vector3:
	return Vector3(p.x, float(ground_fn.call(p.x, p.y)) if ground_fn.is_valid() else Game.visual_ground(p.x, p.y), p.y)

func ground_at(x: float, z: float) -> float:
	return ground(Vector2(x, z)).y

## Plan -> world. y is over the ground under that point.
func at(x: float, z: float, y := 0.0) -> Vector3:
	return _at(o, yaw, x, z) + Vector3.UP * y

func _at(from: Vector2, a: float, x: float, z: float) -> Vector3:
	return ground(from + Vector2(sin(a), cos(a)) * z + Vector2(-cos(a), sin(a)) * x)

func setup(isl: Node3D, what: String, ids: Dictionary) -> void:
	island = isl
	kind = what
	name = "CineScene"
	_rng.seed = 7
	var guard: Vector3 = island.cine.giant.at() if island.cine.giant != null else Vector3(o.x, 0, o.y - 100.0)
	if kind in ["opening", "nest"]:
		_set_theft()
	elif kind == "herd":
		_set_herd(ids)
	elif kind == "beyond":                   # x east, z north of the nest, as the opening
		o = island._nest
		yaw = PI
		level = true
		_join("giant", island.cine.giant)
		far = Far.new()
		add_child(far)
		far.setup(ground(o).y)
	elif kind == "pass":
		_find(island.hosts[0].position, guard)
		_dress()
		_join("giant", island.cine.giant)
	else:
		o = island._nest
		var to: Vector2 = p2(guard)
		yaw = atan2(to.x - o.x, to.y - o.y)
		if island.grass != null:             # short grass up to the rim, no bare dark ring
			island.grass.material.set_shader_parameter("nest_clear", Vector2(1.05, 1.5))
		_clearing(at(0.3, 0.6), 7.5, 0.24)
	_join("player", island.hosts[0])
	if kind == "home":
		var old: Dictionary = ids.get("old", island._genome)
		_join("old", _body(old, 1.0))
		for i in 2:
			_join("kin%d" % i, _body(Family.varied_genome(old, int(Game.settings.seed), i), 0.94))
	for h in island.hosts.values() + (island.family.sibs.map(func(q): return q.host) if island.family != null else []):
		if h != island.hosts[0] and (p2(h.global_position).distance_to(p2(at(0, 3))) < 30.0 or kind == "opening" and island.hosts.get(_thief) == h):
			_hidden.append(h)
	var dn = island.day_night
	if dn != null and LIGHT_HOUR >= 0.0 and kind != "opening":      # that one gives the picture back to play without an eyelid: it is lit as play is
		_light = [dn.force_hour, dn.force_light]
		dn.force_hour = LIGHT_HOUR
		dn.force_light = 1.0
		dn.k = 1.0
	if island.get("sun") is DirectionalLight3D and kind != "opening":      # a low sun grazes the skin: with the bias of play its edges break up into lit dots
		_sun_bias = island.sun.shadow_normal_bias
		_sun_energy = island.sun.light_energy
		island.sun.shadow_normal_bias = SUN_BIAS
	if kind == "pass":                       # the giant stands between us and the sun: a little light on the side we see
		_fill = OmniLight3D.new()
		_fill.omni_range = 16.0
		_fill.light_energy = FILL
		_fill.light_color = Color(1.0, 0.9, 0.78)
		island.add_child(_fill)

## The thief of the raid, in every cinematic (A263): an Espinodo as big as the leader of the raiders (0.726 of the species; stage_nest.c gives a scout 0.455, too small for this egg).
const THIEF := "res://game/data/espinodo.json"
const THIEF_K := 0.726
const BIG_EGG := 0.72                # m the player's own egg: half as tall again as its brothers'. STARTING VALUE, judged on the stills
const V_THIEF := 2.6                 # m/s it runs with the egg (CP_RAID_CARRY_K, docs/briefs/opening-rules.md)

## The theft. x east, z north of the nest, as the storyboard was drawn. The player's egg lies where the player will stand; the thief is given back to the world where the world has it.
func _set_theft() -> void:
	o = island._nest
	yaw = PI
	var me: Vector3 = island.hosts[0].position
	if kind == "opening" and p2(me).distance_to(o) < 1.0:
		o = p2(me)
	var spots: Array = []
	var c = island.props.get("clutch") if island.props != null else null
	if c != null and is_instance_valid(c):
		for i in c.rest.size():
			spots.append(c.global_transform * (c.rest[i] as Transform3D))
	else:
		for q: Array in [[0.03, 0.78], [-0.36, 0.65], [-0.65, 0.4]]:
			spots.append(q)
	var left := 3 if kind == "opening" else clampi(int(island.stage.cur.get("parts", {}).get("eggs", 2)) + 1, 1, 3)      # what was in the nest when it came
	for q in spots.slice(0, left):
		if q is Transform3D:
			_lay(q.origin, (q as Transform3D).basis.orthonormalized(), true)
		else:
			_lay(Vector3(q[0], 0, q[1]), Basis(Vector3.RIGHT, 0.4))
	eggs[0].global_basis = (Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, EGG_LEAN)).scaled(eggs[0].global_basis.get_scale())      # its top away from who comes for it: the tusks go under
	_egg_rest = Vector2(eggs[0].global_position.x - o.x, o.y - eggs[0].global_position.z)
	_clutch(false)
	_join("thief", _body(_json(THIEF), THIEF_K))
	cast.thief.takes(eggs[0], EGG_H)
	if kind == "nest":
		return
	_join("sib", _body(Family.varied_genome(island._genome, int(Game.settings.seed), 0), 1.0))
	_join("giant", island.cine.giant)
	var st: Dictionary = island.stage.cur
	for n in st.get("nests", []):
		if str(n.get("kind", "")) == "raider":
			_thief = island.cine.EggTask.carrier(st, n)

## The first friend. z goes from the player into the herd's nest, whose middle is at z 5.3 (the storyboard's plan); of the ways in near the player's own, the one with the clearest view.
const RONDO := "res://game/data/rondo.json"
const RONDO_K := 0.8                 # as island.gd `_species_scale` draws it
func _set_herd(ids: Dictionary) -> void:
	var lead = island.hosts.get(int(ids.get("leader", -1)))
	var mid: Vector2 = p2(lead.position) if lead != null else island.first_loop_sites.grazer.pos
	var me := p2(island.hosts[0].position)
	var to := atan2(mid.x - me.x, mid.y - me.y) if me.distance_to(mid) > 0.5 else 0.0
	var best := INF
	for turn: float in [0.0, 20.0, -20.0, 40.0, -40.0, 60.0, -60.0, 90.0, -90.0]:
		var a := to + deg_to_rad(turn)
		var p := mid - Vector2(sin(a), cos(a)) * 5.3
		var s := absf(turn) * 0.01
		var y0 := ground(p).y
		for q: Array in [[0, 1], [0, 3], [0, 5.2], [4.4, 1.6], [3.0, -0.5]]:
			s += maxf(0.0, absf(_at(p, a, q[0], q[1]).y - y0) - 0.4)
		if island.chase.occluders != null:
			for q: Array in [[4.6, 1.4, 0, 3.0], [2.0, 2.5, 0, 2.5], [1.5, 2.9, 0, 0.4], [1.25, 3.1, 0, 5.0], [-1.6, -0.3, 0.7, 4.2], [3.8, 1.0, 0, 1.5], [0, 3, 0, 12]]:
				s += 2.0 * (1.0 - float(island.chase.occluders.cast(_at(p, a, q[0], q[1]) + Vector3.UP * 0.8, _at(p, a, q[2], q[3]) + Vector3.UP * 0.6, 0.4)))
		if s < best - 0.01:
			best = s
			o = p
			yaw = a
	for who in ["leader", "friend", "herd1", "herd2"]:
		_join(who, _body(_json(RONDO), RONDO_K))
	_clearing(at(0.0, 1.8), 4.2, 0.45)

## An egg of the nest, its middle over the point x, z of the plan and lying on what is there; or exactly at a place of the world.
func _lay(p: Vector3, b: Basis, there := false) -> void:
	var e: MeshInstance3D = _egg(EGG_H)
	var up := absf(b.y.y)
	e.global_basis = b.scaled_local(e.scale)
	e.global_position = p if there else at(p.x, p.z) + Vector3.UP * (_nest_y(p.x, p.z) + EGG_H * sqrt(0.25 * up * up + 0.36 * 0.36 * (1.0 - up * up)) - 0.03)
	eggs.append(e)

const NEST_EGG := "res://game/island/egg.gd"      # the game's one egg, where the base has it (nests branch)
func _egg(h: float) -> MeshInstance3D:
	if ResourceLoader.exists(NEST_EGG):
		var m: MeshInstance3D = load(NEST_EGG).make(h)
		island.add_child(m)
		return m
	var e: MeshInstance3D = island.cine._egg_mesh(h)
	e.material_override.emission_energy_multiplier = 0.0
	e.material_override.albedo_color = SHELL
	return e

## The eggs the world has in the bowl: out of the picture while the scene lays its own.
func _clutch(on: bool) -> void:
	var c = island.props.get("clutch") if island.props != null else null
	if c != null and is_instance_valid(c):
		c.visible = on

static func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _body(genome: Dictionary, k: float) -> Node3D:
	var h := ActorHost.new()
	island.add_child(h)
	var a := at(0, 0)
	h.setup(genome, 900 + _mine.size(), {"radius_cm": 60}, Puppet.small_ground(ground_at, k, a), Game.creature_cache)
	h.set_meta(&"cine_anchor", a)
	h.scale = Vector3.ONE * k
	h.footfall.connect(func(id: int, p: Vector3, speed: float) -> void: island.cine._on_small_step(id, a + (p - a) * k, speed * k))
	_mine.append(h)
	return h

func _join(who: String, h: Node3D) -> void:
	cast[who] = Puppet.new(h, mark)
	if h == island.hosts[0]:
		_size = h.scale
		h.set_meta(&"hatch_hold", true)      # island._update_actors leaves it alone: this file draws it

## The straw under a point of the plan (island_props.gd builds the nest as a ring round a hollow).
func _nest_y(x: float, z: float) -> float:
	var q := p2(at(x, z)) - o
	if not island.props.has_method("nest_pile"):      # the woven nest (game/island/nest_art.gd `bank`, the same cross-section)
		var k := float(island.props.get("nest_scale")) if island.props.get("nest_scale") != null else 1.0
		var r := Vector2(q.x, q.y / 0.82).length()
		return 0.025 * k + smoothstep(0.0, 1.0, clampf(1.0 - absf(r / k - 1.68) / 0.72, 0.0, 1.0)) * 0.45 * k
	return maxf(0.0, island.props.nest_pile(Game.data, o, Game.visual_ground(o.x, o.y), q, 0.03).y - (at(x, z).y - at(0, 0).y))

## A point by name, for looks and cameras: "giant_head", "player_head", "<name>_egg", "egg", or [x, y, z] of the plan.
func mark(n) -> Vector3:
	if mark_fn.is_valid():
		return mark_fn.call(n)
	if n is Array:
		return at(n[0], n[2], n[1])
	var who := String(n)
	if who == "egg":
		return eggs[0].global_position if not eggs.is_empty() else at(0, 0, 0.5)
	if who == "shell":
		return at(0, 0, 0.4)
	if who == "new_part":
		return _new_part()
	return cast[who.trim_suffix("_head")].head()

## Where the first part is that the new body has and the old one had not (its head, when nothing was added).
func _new_part() -> Vector3:
	var had := {}
	for e in cast.old.host.body.parts:
		had[e.type] = int(had.get(e.type, 0)) + 1
	var sum := Vector3.ZERO
	var n := 0
	for e in cast.player.host.body.parts:
		had[e.type] = int(had.get(e.type, 0)) - 1
		if had[e.type] < 0 and (n == 0 or e.node.global_position.distance_to(sum / n) < 0.5):
			sum += e.node.global_position
			n += 1
	return sum / n if n > 0 else cast.player.head()

func _find(player: Vector3, goal: Vector3) -> void:
	var me := p2(player)
	var to := atan2(goal.x - player.x, goal.z - player.z)
	var best := INF
	for d: float in [0.0, 4.0, 8.0, NEAR_M]:
		for i in (1 if d == 0.0 else 8):
			var p := me + Vector2.from_angle(TAU * i / 8.0) * d
			for turn: float in [0.0, 15.0, -15.0, 32.0, -32.0]:
				var s := _cost(p, to + deg_to_rad(turn)) + d * 0.03 + absf(turn) * 0.01
				if s < best - 0.01:
					best = s
					o = p
					yaw = to + deg_to_rad(turn)

## What spoils a place: slope, trunks, the nests, creatures.
func _cost(p: Vector2, a: float) -> float:
	var y0 := ground(p).y
	var s := 0.0
	for q: Array in [[0, -9], [2, -4], [0, 3], [2, 7.5], [9, 9.5], [-3, 10], [4, 4], [-4, 4]]:
		s += maxf(0.0, absf(_at(p, a, q[0], q[1]).y - y0) - 0.5) * 0.8
	var occ = island.chase.occluders
	if occ != null:
		for q: Array in [[1.9, -9, -1, 7, 1.0], [0.8, -2.7, -1, 7, 1.2], [3.6, 2.2, 0, 0, 0.5], [10, 9.5, 2, 7.5, 2.5], [2, 7.5, -4, 11, 2.5], [0.8, -2.7, 7, 8, 0.6]]:
			var u: Vector3 = _at(p, a, q[0], q[1]) + Vector3.UP * 1.0
			var w: Vector3 = _at(p, a, q[2], q[3]) + Vector3.UP * 1.0
			s += 2.0 * (1.0 - float(occ.cast(u, w, q[4])))
			s += 1.0 * (1.0 - float(occ.cast(u, w + Vector3.UP * 4.0, q[4] * 0.6)))
	for kind in island.first_loop_sites:
		if p.distance_to(island.first_loop_sites[kind].pos) < 14.0:
			s += 3.0
	if p.distance_to(island._nest) < 14.0:
		s += 3.0
	return s

## The rock, some small stones, pebbles that jump when the ground shakes; short grass where the actors are.
func _dress() -> void:
	# The big one is twice as high as who hides behind it and longer than its body (starter: 0.86 m high, 1.3 m long).
	for r: Array in [["boulder", 0, -0.45, 0.85, 1.55, 1.25, 0.4], ["boulder", 1, -2.0, 1.5, 0.8, 0.8, 1.9], ["boulder", 1, -2.4, 0.1, 0.25, 0.3, 0.9]]:
		var m := MeshInstance3D.new()
		m.mesh = island.props.geometry(r[0], r[1], true)
		var bb: AABB = m.mesh.get_aabb()
		m.basis = Basis(Vector3.UP, yaw + float(r[6])).scaled_local(Vector3(float(r[5]) / bb.end.x, float(r[4]) / bb.end.y, float(r[5]) / bb.end.z))
		add_child(m)
		m.global_position = at(r[2], r[3], -0.03)
	var ball := SphereMesh.new()
	ball.radial_segments = 7
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.50, 0.46, 0.38)
	mat.roughness = 1.0
	ball.material = mat
	for i in 26:
		var m := MeshInstance3D.new()
		m.mesh = ball
		var k := _rng.randf_range(0.025, 0.06)
		m.basis = Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(k * 1.3, k * 0.8, k))
		add_child(m)
		m.global_position = at(_rng.randf_range(0.6, 3.0), _rng.randf_range(-0.9, 1.9))
		pebbles.append([m, m.global_position.y, 0.0, 0.0])
	_clearing(at(0.6, 0.0), 4.6, 0.22)

func _clearing(p: Vector3, r: float, keep: float) -> void:
	if island.grass != null:
		island.grass.material.set_shader_parameter("clear_at", Vector4(p.x, p.z, r, keep))

func drop() -> void:
	_clearing(Vector3.ZERO, 0.0, 1.0)
	if island.grass != null:
		island.grass.material.set_shader_parameter("nest_clear", island.props.clear_radii())
	for e in eggs + _mine + ([_shell] if _shell != null else []):
		e.queue_free()
	var h: Node3D = island.hosts[0]
	h.remove_meta(&"hatch_hold")
	h.remove_meta(&"hatch_pose")
	h.remove_meta(&"cine")
	h.scale = _size
	h.driver.rebase()
	h.visible = true
	for q in _hidden:
		if is_instance_valid(q):
			q.visible = true
	if _sun_bias > 0.0:
		island.sun.shadow_normal_bias = _sun_bias
		island.sun.light_energy = _sun_energy
	if _ambient >= 0.0:
		island.world_env.environment.ambient_light_energy = _ambient
	if _fill != null:
		_fill.queue_free()
	if not _light.is_empty():
		island.day_night.force_hour = _light[0]
		island.day_night.force_light = _light[1]
	if cast.has("giant"):
		cast.giant.giant.walk({})
	_clutch(true)
	queue_free()

func thump(k: float) -> void:
	for p in pebbles:
		if p[2] <= 0.0:
			p[3] = _rng.randf_range(0.5, 1.1) * k

# --- paths ------------------------------------------------------------------------------------------------------------------------------

## Share of the way gone at share `u` of the time: speeds up over `a` of it, slows down over `b`.
static func _go(u: float, a: float, b: float) -> float:
	var top := 1.0 / (1.0 - 0.5 * (a + b))
	if u < a:
		return top * u * u / (2.0 * a)
	if u > 1.0 - b:
		return 1.0 - top * (1.0 - u) * (1.0 - u) / (2.0 * b)
	return top * (u - 0.5 * a)

## legs: [{t: [t0, t1], from: [x, z], to: [x, z], yaw: [degrees, degrees], ease: [in, out]}], degrees from the z axis, + to the left.
func on_path(legs: Array, t: float) -> Dictionary:
	var l: Dictionary = legs[0]
	if l.has("real"):
		return _to_real(l, t)
	for q in legs:
		if t >= float(q.t[0]):
			l = q
	var u := clampf((t - float(l.t[0])) / maxf(0.001, float(l.t[1]) - float(l.t[0])), 0.0, 1.0)
	var e: Array = l.get("ease", [0.25, 0.35])
	var k := _go(u, float(e[0]), float(e[1]))
	if t < float(l.t[0]) and float(e[0]) < 0.05:      # it was walking before the picture began
		k = (t - float(l.t[0])) / maxf(0.001, float(l.t[1]) - float(l.t[0])) / (1.0 - 0.5 * (float(e[0]) + float(e[1])))
	var ky := smoothstep(0.0, 1.0, u)
	var by := _egg_rest if bool(l.get("egg", false)) else Vector2.ZERO      # from where the stolen egg lay
	return {"pos": at(by.x + lerpf(l.from[0], l.to[0], k), by.y + lerpf(l.from[1], l.to[1], k), float(l.get("up", 0.0))), "yaw": yaw + deg_to_rad(lerpf(l.yaw[0], l.yaw[1], ky))}

## The way of somebody the world will have again when the camera is back: it is then (`end` seconds into the shot) where the world has it, coming at `v` m/s; the world decides how
## it stands. leg: {real: name, end, v, or: [x, z, yaw] of the plan when the world has nobody for it}.
func _to_real(l: Dictionary, t: float) -> Dictionary:
	var id := 0 if String(l.real) == "player" else (_thief if String(l.real) == "thief" else _friend)
	var p := Vector2.ZERO
	var a := 0.0
	var ents: Array = island.stage.cur.entities
	if id >= 0 and id < ents.size():
		var e: Dictionary = ents[id]
		p = Vector2(float(e.x), float(e.z))
		a = atan2(float(e.get("fx", 0.0)), float(e.get("fz", 1.0)))
	if id < 0 or id >= ents.size() or l.has("turn") and absf(angle_difference(a, yaw + deg_to_rad(float(l["or"][2])))) > float(l.turn):
		a = yaw + deg_to_rad(float(l["or"][2]))
		if id < 0 or id >= ents.size():
			p = p2(at(l["or"][0], l["or"][1]))
	return {"pos": ground(p - Vector2(sin(a), cos(a)) * float(l.get("v", 0.0)) * maxf(0.0, float(l.end) - t)), "yaw": a}

## The same, but the camera does not stop at a key: a curve through all of them, still at both ends (`flow` of a shot).
func _key(k: Array) -> Vector3:
	var p := at(k[1], k[3], k[2])
	if level:                                # heights over the plan's middle, not over the hill or the cliff under the point
		p.y = ground(o).y + float(k[2])
	return p

func on_flow(keys: Array, t: float) -> Vector3:
	var n := keys.size()
	if t <= float(keys[0][0]):
		return _key(keys[0])
	for i in range(1, n):
		if t < float(keys[i][0]) or i == n - 1:
			var q := func(j: int) -> Vector3: return _key(keys[j])
			var speed := func(j: int) -> Vector3:
				return Vector3.ZERO if j == 0 or j == n - 1 else (q.call(j + 1) - q.call(j - 1)) / (float(keys[j + 1][0]) - float(keys[j - 1][0]))
			var d := float(keys[i][0]) - float(keys[i - 1][0])
			var u := clampf((t - float(keys[i - 1][0])) / d, 0.0, 1.0)
			var a: Vector3 = q.call(i - 1)
			var b: Vector3 = q.call(i)
			return a * (2 * u * u * u - 3 * u * u + 1) + speed.call(i - 1) * d * (u * u * u - 2 * u * u + u) + b * (-2 * u * u * u + 3 * u * u) + speed.call(i) * d * (u * u * u - u * u)
	return Vector3.ZERO

## Keys [[t, x, y, z], ...] -> world, soft at every key.
func on_keys(keys: Array, t: float) -> Vector3:
	var a: Array = keys[0]
	for i in keys.size():
		var b: Array = keys[i]
		if t < float(b[0]) or i == keys.size() - 1:
			var k := smoothstep(float(a[0]), maxf(float(b[0]), float(a[0]) + 0.001), t)
			return _key(a).lerp(_key(b), k)
		a = b
	return Vector3.ZERO

## A cut to `shot`: everybody in it is settled into its first picture. `cues`: name -> those due at once.
func settle(shot: Dictionary, cues: Dictionary) -> void:
	for p in pebbles:
		p[2] = 0.0
		p[3] = 0.0
	var walks: Dictionary = shot.get("walk", {})
	for who in walks:
		if cast.has(who):
			cast[who].settle(func(t: float) -> Dictionary: return _way(shot, who, t), cues.get(who, []))

## Its place in a shot; against the light it stands across the picture, wherever the sun is.
func _way(shot: Dictionary, who: String, t: float) -> Dictionary:
	var s := on_path(shot.walk[who], t)
	if shot.has("backlit"):
		var sun: Vector3 = island.sun.global_basis.z
		s.yaw = atan2(sun.x, sun.z) + deg_to_rad(145.0)
	return s

func step(dt: float, shot: Dictionary, t: float) -> void:
	for p in pebbles:
		if p[3] != 0.0 or p[2] > 0.0:
			p[3] -= 9.81 * dt
			p[2] = maxf(0.0, p[2] + p[3] * dt)
			if p[2] <= 0.0:
				p[3] = 0.0
			p[0].global_position.y = p[1] + p[2]
	var walks: Dictionary = shot.get("walk", {})
	for who in cast:                         # who has no way in a shot is not in it
		var c = cast[who]
		if c.giant == null:
			c.host.visible = walks.has(who)
		if not walks.has(who):
			continue
		var s := _way(shot, who, t)
		c.step(dt, s)
	_real_now = bool(shot.get("world", false))
	for h in _hidden:                        # nobody else stands in the scene: the giant would walk through them
		if is_instance_valid(h):
			h.visible = _real_now and h != island.hosts.get(_thief)
	if kind in ["opening", "nest"]:
		_clutch(_real_now)
		for i in eggs.size():                # the one it took goes with it
			eggs[i].visible = walks.has("thief") and cast.thief.held > 0.0 if i == 0 and (cast.thief.held > 0.0 or shot.has("stolen")) else not _real_now
	if island.get("_carried") is Node3D:     # the egg play draws in the mouth of the thief that is hidden
		island._carried.visible = false
	_shells(shot, t)
	if far != null:
		far.plume_at(t)
	if _fill != null:
		var f: Array = shot.get("fill", [FILL, -3.0, -2.0, -5.0])
		if t <= 0.0:                         # it stands still while the head turns through it
			_fill.global_position = mark("giant_head") + Basis(Vector3.UP, yaw) * Vector3(-f[1], f[2], f[3])
			if shot.has("fill_at"):
				_fill.global_position = at(shot.fill_at[1], shot.fill_at[3], shot.fill_at[2])
		_fill.light_energy = shot.fill_at[0] if shot.has("fill_at") else f[0]
	if shot.has("shade") or _ambient >= 0.0:
		var env: Environment = island.world_env.environment
		if _ambient < 0.0:
			_ambient = env.ambient_light_energy
		if shot.has("shade"):
			env.ambient_light_energy = _ambient * float(shot.shade)
			RenderingServer.global_shader_parameter_set("skin_ambient", Vector3(env.ambient_light_color.r, env.ambient_light_color.g, env.ambient_light_color.b) * env.ambient_light_energy * 0.8)
		else:                                # day_night.gd writes it again every frame
			env.ambient_light_energy = _ambient
			_ambient = -1.0
	if _sun_energy <= 0.0 and island.get("sun") is DirectionalLight3D:
		_sun_energy = island.sun.light_energy
	if island.get("sun") is DirectionalLight3D and shot.has("dim"):
		island.sun.light_energy = _sun_energy * float(shot.dim)
	elif _sun_energy > 0.0:
		island.sun.light_energy = _sun_energy

# --- the shell of the evolution -------------------------------------------------------------------------------------------------------

## The egg of a shot (cine_shell.gd), made at its first one. In the shot where it breaks (`born`: when) the body in it is small and grows as it stands up out of it.
func _shells(shot: Dictionary, t: float) -> void:
	var what := String(shot.get("shell", ""))
	if what != "" and _shell == null:
		_shell = Shell.new()
		island.add_child(_shell)
		_shell.front = -yaw - PI / 2         # its azimuth 0 is the world's x; the camera is on the side away from the pass
		_shell.setup(1.05 * island.hosts[0].height() if kind == "home" else BIG_EGG, SHELL if kind == "home" else SHELL_PALE)
		_shell.global_position = at(0, 0, maxf(0.0, _nest_y(0, 0) - 0.05))
	if _shell != null:
		_shell.visible = what != ""
		if what != "":
			_shell.show_at(what, t)
	if kind == "home" or kind == "opening":
		var born := float(shot.get("born", -1.0))
		var k := lerpf(0.72, 1.0, smoothstep(born, born + 0.8, t)) if born >= 0.0 else 1.0
		var c = cast.player
		c.size = _size.y * k
		c.host.scale = _size * k
		c.pose.scale = c.size
		if born >= 0.0 and t < born:
			c.host.visible = false
		elif born >= 0.0 and kind == "opening":      # through the first hole in the shell: somebody is in there
			c.size *= 0.7
			c.host.scale = Vector3.ONE * c.size
