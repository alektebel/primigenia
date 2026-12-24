extends "res://game/tests/goals_test.gd"
# review-feel F1: how big the first enemy is on screen and whether the player's own family hides it, sampled every frame of the first fight (1x speed).
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/fight_frame.gd -- seed=1 [stills=<dir>]
# Everything is measured at 1280x720 from the camera projection of the drawn bodies.
const Pointer := preload("res://game/player/pointer.gd")
const SETTLE_S := 0.7                # the camera has eased in by then (chase_camera.gd: boom tau 0.3 s towards the foe)
var rows: Array = []                 # {t, h (foe height px), box (Rect2), covered, boom, fov, sep}
var measured := false
var jump := 0.0                      # largest camera step between two frames, m
var _cam_was := Vector3.INF

func _pointer_fight() -> void:
	if measured:
		await super._pointer_fight()
		return
	measured = true
	game.stage.timescale = 1.0
	var t := 0.0
	var next := 0
	while int(state().active) >= 0 and t < 12.0:
		var id := int(state().active) + 1
		if next <= 0:
			_pbite(id)
			next = 30
		next -= 1
		_sample(id, t)
		if rows.size() % 10 == 0:
			_try_picks(id)
		if stills != "" and rows.size() in [60, 110, 150]:
			await _still("fight_1s")
		await frames(1)
		t += 1.0 / 60.0
	_frame_report()

func body_box(id: int) -> Rect2:
	var h = island.hosts[id]
	var cam: Camera3D = game.camera
	var tall := float(h.height())
	var r := float(ent(id).get("radius_cm", 60)) * 0.01
	var fwd := Vector3(float(ent(id).fx), 0, float(ent(id).fz)).normalized()
	var side := fwd.cross(Vector3.UP)
	var out := Rect2()
	var first := true
	for k: Array in [[-1, 0, 0], [1, 0, 0], [-1, 0, 1], [1, 0, 1], [0, -0.4, 0], [0, 0.4, 0], [0, -0.4, 1], [0, 0.4, 1]]:
		var p: Vector3 = h.global_position + fwd * r * float(k[0]) + side * r * float(k[1]) + Vector3.UP * tall * float(k[2])
		if cam.is_position_behind(p):
			return Rect2()
		var s := cam.unproject_position(p)
		out = Rect2(s, Vector2.ZERO) if first else out.expand(s)
		first = false
	return out

func _sample(id: int, t: float) -> void:
	var cam: Camera3D = game.camera
	var box := body_box(id)
	var far := cam.global_position.distance_to(island.hosts[id].global_position)
	var covered := false
	var by := []
	for i in range(1, state().entities.size()):
		if i == id or not bool(ent(i).get("family", false)) or bool(ent(i).get("dead", false)) or not island.hosts.has(i):
			continue
		if cam.global_position.distance_to(island.hosts[i].global_position) < far and body_box(i).has_point(box.get_center()):
			covered = true
			by.append("%d %.1fm" % [i, Vector2(ent(i).x - ent(id).x, ent(i).z - ent(id).z).length()])
	if _cam_was != Vector3.INF:
		jump = maxf(jump, cam.global_position.distance_to(_cam_was))
	_cam_was = cam.global_position
	rows.append({"id": id, "by": by, "side": island.chase._lock_side, "lift": island.chase.pitch, "t": t, "h": box.size.y, "long": maxf(box.size.x, box.size.y), "in": Rect2(0, 0, 1280, 720).encloses(box), "covered": covered, "boom": far, "sep": dist_to(id), "me": body_box(0).size.y,
		"me_in": Rect2(0, 0, 1280, 720).encloses(body_box(0))})

static func median(list: Array) -> float:
	var l := list.duplicate()
	l.sort()
	return 0.0 if l.is_empty() else float(l[l.size() / 2])

func _frame_report() -> void:
	var late := rows.filter(func(r): return float(r.t) >= SETTLE_S)
	if late.is_empty():
		late = rows.slice(-1)
	var share := func(k: String) -> float: return float(late.filter(func(r): return bool(r[k])).size()) / maxf(late.size(), 1.0)
	print("fight_frame seed=%d frames=%d foe height px median %.0f min %.0f | long side median %.0f | in frame %.2f me in %.2f | covered by family %.2f | camera to foe %.1f m | fov %.0f | sep %.1f | me px %.0f | foe height m %.2f | biggest camera step %.2f m" % [
		seed_n, late.size(), median(late.map(func(r): return r.h)), late.map(func(r): return r.h).min(), median(late.map(func(r): return r.long)), share.call("in"), share.call("me_in"), share.call("covered"),
		median(late.map(func(r): return r.boom)), game.camera.fov, median(late.map(func(r): return r.sep)), median(late.map(func(r): return r.me)), float(island.hosts[int(late[0].get("id", 1))].height()), jump])
	print("fight_frame covered by %s" % str(rows.filter(func(r): return int(r.t * 60) % 15 == 0).map(func(r): return "%.2f:%s side %.0f lift %.2f" % [r.t, str(r.by), r.side, r.lift])))
	print("fight_frame zoom z=%.2f mul=%.2f trace %s" % [island.chase.z_target, island.chase.dist_mul, str(rows.filter(func(r): return int(r.t * 60) % 30 == 0).map(func(r): return "%.1f:%.0fpx@%.1fm" % [r.t, r.h, r.boom]))])

func _play() -> void:
	while not measured and tick() < 3000:
		if int(state().active) >= 0:
			if stills != "":
				await _still("fight_0s")
			await _pointer_fight()
			break
		for i in range(1, state().entities.size()):
			if sui._on_raid(i) and sui.is_foe(i) and dist_to(i) < 14.0:
				_try_picks(i)
		var g := _pick(Guide.goals(state(), fq.quest))
		if not g.is_empty():
			await _do(g)
		await frames(1)

## Clicks at the foe's drawn middle, and FOE_PICK_MIN less a little beside the point, at the opening frame (the body is smallest there) and in the fight.
var picks := 0
var pick_hits := 0
var old_hits := 0                    # the same clicks by the body ray alone (the picking before review-feel)
var ground_ok := true
func _try_picks(id: int) -> void:
	var a: Dictionary = sui._anchor(id)
	if a.is_empty() or not sui._drawn(id, a, game.camera):
		return
	var mid: Vector2 = game.camera.unproject_position(a.pos + Vector3.UP * float(a.height) * 0.5)
	for k in 8:
		picks += 1
		var ray: Vector2 = mid + Vector2.from_angle(k * TAU / 8.0) * 40.0
		var old := Pointer.pick_entity(game.camera.project_ray_origin(ray), game.camera.project_ray_normal(ray), state().entities, Callable(game, "visual_ground"), sui.POINTER_PICK_MARGIN)
		old_hits += int(int(old.get("id", -1)) == id and sui.is_foe(id))
		pick_hits += int(sui.pointer_pick_foe(mid + Vector2.from_angle(k * TAU / 8.0) * 40.0) == id)
	ground_ok = ground_ok and sui.pointer_pick_foe(mid + Vector2(game.camera.get_viewport().size.y * 0.4, 0)) != id

func _report() -> void:
	check(measured, "the first fight was seen")
	var late := rows.filter(func(r): return float(r.t) >= SETTLE_S)
	if late.is_empty():
		return
	var share := func(k: String) -> float: return float(late.filter(func(r): return bool(r[k])).size()) / late.size()
	var h := median(late.map(func(r): return r.h)) / 720.0
	check(h >= 0.18 and h <= 0.35, "the first foe is %.0f %% of the screen height (18 to 35; it was 7.5)" % (100.0 * h))
	check(share.call("in") >= 0.95 and share.call("me_in") >= 0.95, "both fighters stay in the frame (%.2f, %.2f)" % [share.call("in"), share.call("me_in")])
	check(share.call("covered") <= 0.25, "your own stand over the foe in %.0f %% of the frames (<= 25; it was 23 to 56)" % (100.0 * share.call("covered")))
	check(picks > 0 and pick_hits == picks, "a click 40 px off the foe's middle is a bite (%d of %d; by the old picking %d)" % [pick_hits, picks, old_hits])
	check(ground_ok, "a click far from it is not")
