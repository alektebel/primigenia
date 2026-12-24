extends Node3D
## The old Coloso at the pass (A167, A204): a body for the guard of the valley, in the place of the grey stand-in of valley_props.gd. Visual only, like the stand-in: no entity,
## no collision, no tick, no gameplay (FL6 is not built). It stands, breathes, and turns its head to a player who comes near.

const ActorHost := preload("res://game/actors/actor_host.gd")
const Profile := preload("res://game/stage/profile.gd")
## The body made on ui/cinematics (0336c002), data only: 8.9 m to the head, the starter's 0.87 m ten times over.
const GENOME := "res://game/data/coloso.json"
const LOOK_M := 90.0                 # it follows the player with its head inside this. STARTING VALUE
const AWAKE_M := 140.0               # farther than this from the camera it is a statue (cost). STARTING VALUE

var host
var _clock := 0.0

static func genome() -> Dictionary:
	return Profile.load_json(GENOME)

## `at`: where the stand-in is; `toward`: the ground point it faces (the nest: it looks into the valley).
func setup(at: Vector3, toward: Vector2) -> void:
	name = "PassGiant"
	host = ActorHost.new()
	host.name = "Body"
	add_child(host)
	host.setup(genome(), -1, {"radius_cm": 300}, Callable(Game, "visual_ground"), Game.creature_cache)
	rotation = Vector3.ZERO
	set_meta("yaw", atan2(toward.x - at.x, toward.y - at.z))
	set_meta("at", at)
	_pose(0.0, {})

func yaw() -> float:
	return float(get_meta("yaw"))

func _pose(dt: float, target: Dictionary) -> void:
	_clock += dt
	var ctx := {"sig": {}, "tick": int(_clock * 10.0), "alpha": fposmod(_clock * 10.0, 1.0), "beat_phase": 0, "lod": 0, "mode": "", "attend": not target.is_empty()}
	if not target.is_empty():
		ctx["target"] = target
	host.update(dt, {"pos": get_meta("at"), "yaw": yaw(), "speed": 0.0, "speed_c": 0.0, "vel": Vector3.ZERO, "sliding": false, "grip_deg": 51.6}, ctx)

func step(dt: float, camera: Camera3D, player) -> void:
	if camera == null or camera.global_position.distance_to(get_meta("at")) > AWAKE_M:
		return
	var target := {}
	if player != null and player.global_position.distance_to(get_meta("at")) < LOOK_M:
		target = {"id": 0, "pos": player.global_position, "radius": 0.6, "height": player.height(), "spheres": []}
	_pose(dt, target)
