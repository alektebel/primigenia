extends Node3D
## The wordless signs of the pass (A262.2, A263.4): big birds circling over the gap in the valley's wall, a far low call, and somebody at home who lifts the head towards it. No text, no
## mark, no sim. The birds are the game's own flock (game/island/fliers) and are always there; the rest are HOOKS for play to call when it wants the player to look that way:
##   hints.hint()                the call, and the nearest sibling looks that way a moment later. False when it is too soon after the last one
##   hints.call_out()            only the call (and the birds rise)
##   hints.glance(i := -1)       only the look of sibling i (-1: the nearest to the player that is awake and near enough to be seen)
##   signal called(from)         the call has sounded, from there: for a sting, a subtitle of sound, a test
## Play decides when (docs/briefs/cinematics.md round 6 proposes the moments).

signal called(from: Vector3)

const Pose := preload("res://game/stage/cine/cine_pose.gd")
const FLOCK := "res://game/island/fliers/flier_flock.gd"
# STARTING VALUES, judged on the demo clip (docs/evidence/cinematics/hints.jpg)
const BIRDS := 9                     # enough to be a circle and not a bird
const RING := [9.0, 14.0]            # m of the circles, inside the gap (20 m wide at that height): the flock's own flight needs 37 m to turn and leaves it, so here they are led round
const HIGH := [30.0, 50.0]           # m over the ground of the pass: against the sky for an eye at the nest (174 m)
const BIG := 1.7                     # times the game's Alariz (4.6 m across is 21 px on a 720 px picture from the nest: a speck)
const SPEED := 9.0                   # m/s, of a big soaring bird (a vulture in a thermal: 9 to 11)
const LEAN := 0.55                  # rad, into the turn (v2 / g r = 0.7 at the middle circle)
const EAR_M := 30.0                  # the call is played this far from the ear, towards the pass: from 174 m the audio falls off to nothing
const CALL := ["aggro", 0.55, 0.34]  # sound, volume, pitch: the giant's roar (pass_giant.gd: the same file at 0.5), an octave and a half under a scout's, far away
const AGAIN_S := 25.0                # no hint() sooner than this after the last
const GLANCE_AFTER := 0.55           # s: the sound first, then the head
const GLANCE_S := 1.9                # s it looks
const RISE := 12.0                   # m the birds go up at the call

var island: Node3D
var at := Vector3.ZERO               # the pass, as high as a giant's head
var flock: Node3D
var glances: Array = []              # [host, pose, seconds left, seconds to wait]
var _since := INF
var _t := 40.0

func setup(isl: Node3D, pass_at: Vector3) -> void:
	island = isl
	name = "PassHints"
	at = pass_at + Vector3.UP * 9.0
	if not ResourceLoader.exists(FLOCK):
		return
	flock = load(FLOCK).new()
	flock.name = "PassBirds"
	add_child(flock)
	var c := Vector2(pass_at.x, pass_at.z)
	var spots: Array = []
	for i in BIRDS:
		spots.append(c + Vector2.from_angle(TAU * i / BIRDS) * 6.0)
	flock.setup(Game.data, int(Game.settings.seed), island._nest, Callable(Game, "visual_ground"), Callable(), Callable(),
		{"flocks": [{"species": 0, "home": c, "n": BIRDS, "spots": spots, "seed": 7, "start_flying": true, "rot": 0.4}], "log": []})
	flock.set_process(false)
	flock.position = pass_at
	flock.scale = Vector3.ONE * BIG

func hint() -> bool:
	if _since < AGAIN_S:
		return false
	call_out()
	glance(-1, GLANCE_AFTER)
	return true

func call_out() -> void:
	_since = 0.0
	var ear: Vector3 = island.camera.global_position
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_at(CALL[0], ear + (at - ear).normalized() * minf(EAR_M, ear.distance_to(at)), CALL[1], CALL[2])
	called.emit(at)

## The brothers at home: creatures of the stage in the game as it is, bodies of family.gd in an old save.
func _home() -> Array:
	var out: Array = []
	var ents: Array = island.stage.cur.get("entities", []) if island.stage != null else []
	for id in island.hosts:
		if int(id) > 0 and int(id) < ents.size() and bool(ents[id].get("family", false)) and not bool(ents[id].get("dead", false)):
			out.append(island.hosts[id])
	if out.is_empty() and island.family != null:
		out = island.family.sibs.map(func(q): return q.host)
	return out

## True when somebody looks.
func glance(i := -1, wait := 0.0) -> bool:
	var sibs := _home()
	if i < 0:
		var me: Vector3 = island.hosts[0].global_position
		var best := 25.0                 # m: farther away nobody sees a head turn
		for k in sibs.size():
			var d: float = sibs[k].global_position.distance_to(me)
			if d < best and sibs[k].visible:
				best = d
				i = k
	if i < 0 or i >= sibs.size() or glances.any(func(g): return g[0] == sibs[i]):
		return false
	glances.append([sibs[i], Pose.new(), GLANCE_S, wait])
	return true

## Round and round, each on its own circle, banked as its turn asks for; now and then a few strokes of the wings, and more when something has made them rise.
func _lead(dt: float, up: float) -> void:
	_t += dt
	for k in flock.birds.size():
		var b: Dictionary = flock.birds[k]
		var r: float = lerpf(RING[0], RING[1], fposmod(k * 0.618, 1.0))
		var a: float = _t * SPEED / r + TAU * k / flock.birds.size()
		var h: float = lerpf(HIGH[0], HIGH[1], fposmod(k * 0.382, 1.0)) + 1.5 * sin(_t * 0.21 + k)
		b.pos = Vector3(cos(a) * r, h + up * (0.6 + 0.1 * k), sin(a) * r * 0.8) / BIG
		b.yaw = atan2(-sin(a), cos(a) * 0.8)
		b.pitch = 0.0
		b.roll = LEAN
		var beat: float = maxf(smoothstep(0.75, 1.0, sin(_t * 0.5 + k * 1.7)), 1.0 if up > 1.0 and _since < 5.0 else 0.0)
		b.amp = move_toward(b.amp, beat, dt * 1.5)
		b.phase += dt * TAU * 1.6 * maxf(b.amp, 0.2)
		b.fold = 0.0
		b.legs = 0.0
	flock._draw()

func _process(dt: float) -> void:
	_since += dt
	if flock != null:
		_lead(dt, RISE * smoothstep(0.0, 1.5, _since) * (1.0 - smoothstep(6.0, 14.0, _since)))
	for g in glances.duplicate():
		var h: Node3D = g[0]
		if not is_instance_valid(h):
			glances.erase(g)
			continue
		if g[3] > 0.0:
			g[3] -= dt
			if g[3] <= 0.0:              # the eyes, the head, and the body goes up a little: it has heard something
				var p = g[1]
				h.set_meta(&"hatch_pose", p)
				p.look_at = at
				p.to({"head.aim": 0.95, "eyes.aim": 1.0, "head.pitch": 0.4, "root.lift": 0.03, "root.pitch": 0.08, "eyes.wide": 0.6, "tail.pitch": 0.25})
			continue
		g[2] -= dt
		g[1].at = h.global_position
		if g[2] <= 0.0 and g[2] + dt > 0.0:
			g[1].rest()
		if g[2] < -0.9:                  # its springs are at rest again
			h.remove_meta(&"hatch_pose")
			glances.erase(g)
