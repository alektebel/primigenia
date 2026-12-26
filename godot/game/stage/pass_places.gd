extends RefCounted
## The two places of the prologue's last task (A257), in world metres, in one place. They are marks of the island file (data/islands/greybox.island.json): "Pass guard" is
## where the giant stands (`giant_post`), "Overlook" is where it is first seen. A terrain that moves its marks moves the task, the giant and the sim's obstacle with it.
## Vector2.INF on an island without them: the task is then done at once, so nothing can wait for a place that is not there.

const Landmarks := preload("res://game/island/greybox_landmarks.gd")
const OVERLOOK := Landmarks.OVERLOOK      # for an island file without the mark
const SEEN_M := 12.0                # STARTING VALUE: this near to the overlook the giant is seen (soak 4: with 5 m, whoever stopped 6 m short waited for ever)...
const CLOSE_M := 55.0                # STARTING VALUE: ...or this near to the giant itself (the overlook is at 40 m, so 15 m before it), for whoever went another way
const EYE_M := 1.5                   # ...and in both cases its body is in sight from the ground the player stands on: a rise in between hides it
const CHEST_M := 4.0                 # of the giant, over its feet (it stands 8.9 m tall); test_giant_seen.gd checks both on three seeds
const BODY_M := 2.5                  # STARTING VALUE: radius of the legs' circle, the sim's obstacle. The body drawn is about 6 m long
const OBSTACLE_GIANT := 38           # CP_OBSTACLE_GIANT, core/include/cpore/world.h

static var _marks := {}

static func _mark(island_id: String, name: String, fallback: Vector2) -> Vector2:
	if island_id != "greybox":
		return Vector2.INF
	if _marks.is_empty():
		_marks = Landmarks.read().get("marks", {})
	return _marks.get(name, fallback)

static func giant_post(island_id: String) -> Vector2:
	return _mark(island_id, "Pass guard", Vector2.INF)

static func overlook(island_id: String) -> Vector2:
	return _mark(island_id, "Overlook", OVERLOOK)

## The giant in the C setup (stage_setup.gd): solid, and it shoves back whoever comes near.
static func obstacle(island_id: String) -> Array:
	var p := giant_post(island_id)
	return [] if p == Vector2.INF else [{"x": p.x, "z": p.y, "r": BODY_M, "type": OBSTACLE_GIANT}]

## A player on their feet, out of a fight, at the overlook or near the giant.
static func seen(state: Dictionary, island_id: String) -> bool:
	var post := giant_post(island_id)
	if post == Vector2.INF:
		return true
	if int(state.get("active", -1)) >= 0 or int(state.get("respawn_ticks", 0)) > 0 or bool(state.entities[0].get("dead", false)):
		return false
	var me := Vector2(float(state.entities[0].get("x", INF)), float(state.entities[0].get("z", INF)))
	return (me.distance_to(overlook(island_id)) <= SEEN_M or me.distance_to(post) <= CLOSE_M) and in_view(me, post)

## The ground between the player's eyes and the giant's chest does not hide it. `ground` (Game.data.ground) is set by whoever has the island's land; without it nothing hides.
static var ground := Callable()
static func in_view(me: Vector2, post: Vector2) -> bool:
	if not ground.is_valid():
		return true
	var eye: float = float(ground.call(me.x, me.y)) + EYE_M
	var chest: float = float(ground.call(post.x, post.y)) + CHEST_M
	var n := int(me.distance_to(post))
	for i in range(1, n):
		var p := me.lerp(post, float(i) / n)
		if float(ground.call(p.x, p.y)) > lerpf(eye, chest, float(i) / n):
			return false
	return true
