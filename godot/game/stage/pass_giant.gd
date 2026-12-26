extends Node
## The giant's answer when somebody comes too near (A257): it roars as the sim shoves them back (event 38, stage_world.c giant_step). It has no body of its own: it uses
## the one the cinematics keep (island.cine.giant, cine_director.gd). Only while there is no director does it put that same body (cine/cine_giant.gd) at the pass itself.

const Giant := preload("res://game/stage/cine/cine_giant.gd")
const TestIsolation := preload("res://devtools/test_isolation.gd")
const EV_GIANT := 38

var island: Node3D
var _own: Node3D

func setup(isl: Node3D) -> void:
	island = isl
	island.stage.ticked.connect(_on_tick)

## Called once the island is whole (first tick): the director is built after the quest.
func _on_tick(state: Dictionary) -> void:
	if _own == null and island.get("cine") == null and island.valley_props != null and not Game.look_grey() and (not TestIsolation.active() or bool(Game.settings.get("cinematics_in_tests", false))):
		_own = Giant.new()
		island.add_child(_own)
		_own.setup(island.valley_props.guard.position, island._nest)
		island.valley_props.guard.visible = false
	for ev in state.get("social_events", []):
		if int(ev.type) == EV_GIANT and int(ev.by) == 0:
			roar()

func body() -> Node3D:
	var cine = island.get("cine")
	return cine.giant if cine != null else _own

func roar() -> void:
	var g := body()
	if g == null:
		return
	if g.host.layer() != null:
		g.host.layer().trigger("roar")
	var audio = get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_at("aggro", g.get_meta("at") + Vector3.UP * float(g.host.height()) * 0.6, 1.0, 0.5)      # as in the cinematic (cine_shots.gd)

func _process(dt: float) -> void:
	if _own != null and island.camera != null:
		_own.step(dt, island.camera, island.hosts.get(0))
