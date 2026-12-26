extends Node3D
## The old Coloso at the pass (A167, A204): a body for the guard of the valley, in the place of the grey stand-in of valley_props.gd. Visual only, like the stand-in: no entity,
## no collision, no tick, no gameplay. It stands, breathes, and turns its head to a player who comes near; in its cinematic it walks (`walk`), on the legs of locomotion/.

const ActorHost := preload("res://game/actors/actor_host.gd")
const Profile := preload("res://game/stage/profile.gd")
const Pose := preload("res://game/stage/cine/cine_pose.gd")
## Back over the forelegs 6.1 m, head 8.9 m; the starter's 0.65 and 0.86: more than nine times. The canon's Atalaya made heavier, with the classic head (cine_bodies.gd draws it).
const GENOME := "res://game/data/coloso.json"
const LOOK_M := 90.0                 # it follows the player with its head inside this. STARTING VALUE
const AWAKE_M := 140.0               # farther than this from the camera it is a statue (cost). STARTING VALUE

signal footfall(at: Vector3)

var host
var pose = Pose.new(0.36)            # STARTING VALUE: the root of a starter's length over its own
var _clock := 0.0
var _path := {}                      # in a cinematic: {pos, yaw}; it is not at its post then
var _was := Vector3.INF

static func genome() -> Dictionary:
	return Profile.load_json(GENOME)

## `at`: where the stand-in is; `toward`: the ground point it faces (the nest: it looks into the valley).
func setup(at: Vector3, toward: Vector2) -> void:
	name = "PassGiant"
	host = ActorHost.new()
	host.name = "Body"
	add_child(host)
	host.setup(genome(), -1, {"radius_cm": 300}, Callable(Game, "visual_ground"), Game.creature_cache)
	host.footfall.connect(func(_id: int, p: Vector3, _s: float) -> void: footfall.emit(p))
	rotation = Vector3.ZERO
	set_meta("yaw", atan2(toward.x - at.x, toward.y - at.z))
	set_meta("at", at)
	_pose(0.0, {})

func yaw() -> float:
	return float(_path.get("yaw", get_meta("yaw")))

func at() -> Vector3:
	return _path.get("pos", get_meta("at"))

## A place on its way, for this frame; {} sends it back to its post (only where nobody sees it).
func walk(p: Dictionary) -> void:
	if p.is_empty() or _path.is_empty():
		host.driver.rebase()
		_was = Vector3.INF
	if p.is_empty():
		host.remove_meta(&"hatch_pose")
		pose.want.clear()
		pose.x.clear()
		pose.v.clear()
		pose.look_at = null
	else:
		host.set_meta(&"hatch_pose", pose)
	_path = p

## The next place it is given is a cut: no step takes it there.
func cut() -> void:
	_was = Vector3.INF

func _pose(dt: float, target: Dictionary) -> void:
	_clock += dt
	var ctx := {"sig": {}, "tick": int(_clock * 10.0), "alpha": fposmod(_clock * 10.0, 1.0), "beat_phase": 0, "lod": 0, "mode": "", "attend": not target.is_empty()}
	if not target.is_empty():
		ctx["target"] = target
	var vel := Vector3.ZERO
	if _was != Vector3.INF and dt > 0.0:
		vel = (at() - _was) / dt
		vel.y = 0.0
	_was = at()
	host.update(dt, {"pos": at(), "yaw": yaw(), "speed": vel.length(), "speed_c": vel.length(), "vel": vel, "sliding": false, "grip_deg": 51.6}, ctx)

func step(dt: float, camera: Camera3D, player) -> void:
	if camera == null or _path.is_empty() and camera.global_position.distance_to(at()) > AWAKE_M:
		return
	var target := {}
	if _path.is_empty() and player != null and player.global_position.distance_to(at()) < LOOK_M:
		target = {"id": 0, "pos": player.global_position, "radius": 0.6, "height": player.height(), "spheres": []}
	_pose(dt, target)
