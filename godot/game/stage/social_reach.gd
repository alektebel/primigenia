extends RefCounted
## The walk up to a creature (docs/briefs/social-any.md): it always ends. One step a tick; the answer is an order to send, "done", or why it cannot be done.
##   direct    APPROACH, the straight line it always was, while it gains ground
##   sidestep  the straight line is walkable but something stands in it (another creature: the planner does not see bodies): two steps to one side, then on
##   route     GO by the C planner, when the ground itself is in the way
##   nearest   no way to the creature: the planner to the nearest spot round it that has one, and then "you cannot get there"
## Front end only: a route is tested with CporeWorld.command_input, which plans on a scratch copy and changes nothing.

const V_KEEP := 0
const V_WAIT := 1
const V_GO := 2
const V_APPROACH := 4

# STARTING VALUES, all checked by game/tests/social_any_test.gd (no attempt may outlive its tick budget). 10 ticks = 1 s.
const GAIN_M := 0.3               # getting this much nearer counts as progress
const STALL_TICKS := 12           # standing still this long = something is in the way
const STILL_M := 0.5              # moved less than this in STALL_TICKS = standing still
const CHASE_TICKS := 100          # walking this long without getting nearer = it runs away
const TOTAL_TICKS := 1200         # nothing takes longer than this (300 m at a 2.5 m/s walk)
const SIDE_M := 3.0
const SIDE_TICKS := 14
const MAX_DETOURS := 6
const REPLAN_M := 3.0             # the creature moved this far from where the route goes: plan again
const PROBES := 3                 # route tests a tick: 0.3 ms each on average, 5 ms at worst (measured, greybox and Star valley)
const RINGS := [2.0, 4.0, 6.0, 9.0, 13.0, 18.0, 25.0, 35.0, 50.0, 70.0]
const SPOKES := 12

var id := -1
var phase := "direct"
var _t := 0
var _best := INF
var _best_t := 0
var _mark := Vector2.INF          # where the player stood at _mark_t: the stand-still test
var _mark_t := 0
var _goal := Vector2.INF
var _aim := Vector2.INF           # where the creature was when the goal was chosen
var _side_t := 0
var _side := 1.0
var _detours := 0
var _probe := 0
var _sent := false

func _init(creature: int) -> void:
	id = creature

## `dist` is to the creature's skin, `stop` how near is near enough. Returns {"order": Dictionary}, {"done": true} or {"fail": a Strings key}.
func step(world, state: Dictionary, dist: float, stop: float) -> Dictionary:
	var me := Vector2(float(state.entities[0].x), float(state.entities[0].z))
	var it := Vector2(float(state.entities[id].x), float(state.entities[id].z))
	var falling := bool(state.get("player", {}).get("falling", false))
	if dist <= stop and not falling:
		return {"done": true}
	if falling:
		_mark = Vector2.INF
		return {"order": {"verb": V_KEEP}}       # in the air C takes no order: wait for the ground
	_t += 1
	if _t > TOTAL_TICKS or _detours > MAX_DETOURS:
		return {"fail": "soc_cant_reach"}
	if dist < _best - GAIN_M:
		_best = dist
		_best_t = _t
	if _mark == Vector2.INF or me.distance_to(_mark) > STILL_M:
		_mark = me
		_mark_t = _t
	var stuck := _t - _mark_t >= STALL_TICKS
	match phase:
		"direct":
			if stuck:
				_detour(world, me, it)
			elif _t - _best_t > CHASE_TICKS:
				return {"fail": "soc_runs_away"}
		"sidestep":
			if _t - _side_t > SIDE_TICKS or me.distance_to(_goal) < 0.8:
				_go_direct()
			elif stuck:
				_side = -_side
				_detour(world, me, it)
		"route":
			if it.distance_to(_aim) > REPLAN_M:
				_go_direct()                       # it moved: the straight line may be open now
			elif stuck or (_sent and int(state.order.verb) != V_GO):
				_detours += 1                      # C gave the route up, or a body stands on it
				_start_side(world, me, it)
		"nearest":
			if _goal != Vector2.INF and (me.distance_to(_goal) < 1.2 or stuck or (_sent and int(state.order.verb) != V_GO)):
				return {"fail": "soc_cant_reach"}
	if phase == "search":
		return _search(world, me, it)
	return {"order": _order()}

func _order() -> Dictionary:
	if phase == "direct":
		return {"verb": V_APPROACH, "target": id}
	_sent = true
	return {"verb": V_GO, "x": _goal.x, "z": _goal.y}

func _go_direct() -> void:
	phase = "direct"
	_goal = Vector2.INF
	_mark = Vector2.INF
	_sent = false
	_best_t = _t

func _detour(world, me: Vector2, it: Vector2) -> void:
	_detours += 1
	_mark = Vector2.INF
	_sent = false
	if _detours <= 3 and world.can_walk(me.x, me.y, it.x, it.y, 0.6) and _start_side(world, me, it):
		return
	if _has_route(world, it):
		phase = "route"
		_goal = it
		_aim = it
		return
	phase = "search"
	_probe = 0
	_aim = it

func _start_side(world, me: Vector2, it: Vector2) -> bool:
	var ahead := (it - me).normalized()
	for turn in [1.2 * _side, -1.2 * _side, 2.0 * _side, -2.0 * _side]:
		var p := me + ahead.rotated(turn) * SIDE_M
		if world.can_walk(me.x, me.y, p.x, p.y, 0.6):
			phase = "sidestep"
			_goal = p
			_side_t = _t
			_mark = Vector2.INF
			_sent = false
			return true
	_go_direct()
	return false

static func _has_route(world, p: Vector2) -> bool:
	return int(world.command_input("go %.3f %.3f" % [p.x, p.y]).get("rc", -1)) == 0

# Rings round the creature, from the near one out, each starting on the player's side; a few tests a tick, standing still meanwhile.
func _search(world, me: Vector2, it: Vector2) -> Dictionary:
	var toward := (me - _aim).normalized()
	for k in PROBES:
		var ring: int = _probe / SPOKES
		if ring >= RINGS.size() or float(RINGS[ring]) > me.distance_to(it) - 1.0:
			return {"fail": "soc_cant_reach"}         # where you stand is already the nearest spot
		var spoke: int = _probe % SPOKES
		var turn := float((spoke + 1) / 2) * TAU / SPOKES * (1.0 if spoke % 2 == 0 else -1.0)
		_probe += 1
		var p := _aim + toward.rotated(turn) * float(RINGS[ring])
		if _has_route(world, p):
			phase = "nearest"
			_goal = p
			_mark = Vector2.INF
			_sent = false
			return {"order": _order()}
	return {"order": {"verb": V_WAIT}}
