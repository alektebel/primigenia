extends SceneTree
# Films a staged cinematic that begins at a moment of play, not on an event of the recorded run (opening, first_friend, pass_hint). Software GL + xvfb.
#   godot --fixed-fps 60 ... --script res://game/tests/cine_film.gd -- id=opening out=<dir> [every=2] [hour=10] [size=1280x720] [shots=0,2] [quality=high] [tail=20] [stage=<script of checks>]
# hour: the clock the picture is lit by (the game starts at 10:00, A263.5; the base this was made on starts at 08:00). `check`: no picture, only the numbers.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
var game
var island
var cine
var opt := {"id": "opening", "out": "", "every": "2", "hour": "-1", "size": "1280x720", "shots": "", "quality": "high", "tail": "20", "seed": "1"}
var bad := 0
var rel_n := 0

func _initialize() -> void:
	_run.call_deferred()

func say(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	bad += int(not ok)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	game.persist_settings = false
	game.autosave_allowed = false            # the opening does not start by itself here
	var check: bool = opt.has("check")
	game.settings.merge({"seed": int(opt.seed), "first_loop": true, "island": "greybox", "quality": opt.quality, "grass": 1000 if check else int(opt.get("grass", 252000)), "language": "es", "cinematics": true, "cinematics_in_tests": true}, true)
	RenderingServer.render_loop_enabled = false
	game.set_island(TerrainCache.get_or_build(TerrainCache.game_params(int(opt.seed), "greybox")).entry)
	game.goto_island()
	while game.stage == null or current_scene == null or current_scene.get("stage_ui") == null:
		await process_frame
	island = current_scene
	while not island.hosts.has(0) or island.hosts[0].has_meta(&"hatch_hold"):
		await process_frame
	for n in 40:                             # its first frame, with the world standing still
		await process_frame
		game.stage.paused = true
	if float(opt.hour) >= 0.0 and island.day_night != null:
		island.day_night.force_hour = float(opt.hour)
		island.day_night.force_light = 1.0
		island.day_night.k = 1.0
	cine = island.cine
	var s := String(opt.size)
	root.size = Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1)))
	for i in 4:
		await process_frame
	if opt.id == "pass_hint":
		await _hint_demo()
		quit()
		return
	game.stage.paused = false
	var ids := {}
	if opt.id == "first_friend":             # where it happens: in front of the leader of the herd
		var mid: Vector2 = island.first_loop_sites.grazer.pos
		var me: Vector2 = mid + (island._nest - mid).normalized() * 5.0
		island.hosts[0].position = Vector3(me.x, game.visual_ground(me.x, me.y), me.y)
	say(cine.play(String(opt.id), ids), "play(\"%s\")" % opt.id)
	if opt.out != "":
		DirAccess.make_dir_recursive_absolute(opt.out)
	var every := int(opt.every)
	var only := Array(String(opt.shots).split(",", false)).map(func(q): return int(q))
	var shot := -1
	var rel := 0
	var n := 0
	var tail := int(opt.tail)
	var watch := {}
	while n < 2400:
		await process_frame
		n += 1
		if cine.playing == "" and cine._next.is_empty():
			game.stage.paused = false
			tail -= 1
			if tail < 0:
				break
		if cine._shot != shot:
			shot = cine._shot
			rel = 0
		if cine.playing != "" and cine.scene != null and cine.phase in ["play", "leave"]:
			_watch(watch)
		if not check and rel % every == 0 and (only.is_empty() or cine.playing != "" and cine.phase in ["play", "leave"] and shot in only):
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			root.get_texture().get_image().save_jpg("%s/%04d_s%d_%03d.jpg" % [opt.out, n, shot + 1, rel], 0.92)
			_drawn(watch)
		rel += 1
	if opt.id == "opening":
		_handover()
	print("HEARD %s %.2f %s" % [opt.id, cine.t, JSON.stringify(cine.heard)])
	_report(watch)
	quit(int(bad > 0))

## Every picture: feet that stand must stand (m they move while planted), the held egg against both tusks, who is under the ground.
func _watch(w: Dictionary) -> void:
	if cine.playing == "opening":
		cine_thief = cine.scene._thief
		for who in ["player", "thief"]:
			var a = cine.scene.cast[who]
			_last[who] = [a.host.global_position, a.host.global_rotation.y, a.host.scale.y]
		_last.egg = cine.scene.cast.thief.egg.global_position
		_last.bowl = cine.scene.eggs.filter(func(e): return e.visible).size()
	var key := "%d" % cine._shot
	for who in cine.scene.cast:
		var c = cine.scene.cast[who]
		if c.giant != null or not c.host.visible:
			continue
		var pose = c.host.driver.controller.pose if c.host.driver.get("controller") != null else {}
		if not pose.has("contact_point"):
			continue
		var was: Array = _feet.get(who, [-9])
		if was[0] == cine._shot and was[1].size() == pose.contact.size():
			for i in pose.contact.size():
				if pose.contact[i] and was[1][i]:
					var d: float = Vector2(pose.contact_point[i].x - was[2][i].x, pose.contact_point[i].z - was[2][i].z).length() * c.size
					w["slide " + who] = maxf(w.get("slide " + who, 0.0), d)
		_feet[who] = [cine._shot, pose.contact.duplicate(), pose.contact_point.duplicate()]
	if cine.playing == "first_friend" and cine._shot == 4 and rel_n % 9 == 0:
		_nose()
	if opt.has("nod") and cine._shot == int(opt.nod) and rel_n % 2 == 0:      # which way a head points, degrees over the horizon
		var c = cine.scene.cast[opt.get("who", "thief")]
		var sk: Skeleton3D = c.host.body.skeleton
		var hd: Basis = (sk.global_transform * sk.get_bone_global_pose(c.host.body.head_bone)).basis.orthonormalized()
		var q: Dictionary = c.host.driver.controller.pose
		var act: Dictionary = q.get("act", {})
		var chain: Array = Array(c.host.body.neck_bones) + [c.host.body.head_bone]
		var ps: Array = chain.map(func(b): return "%.2f" % act.bone_dp[b]) if act.has("bone_dp") else []
		var qs: Array = chain.map(func(b): return "%.2f" % sk.get_bone_pose_rotation(b).get_euler().x)
		print("NOD t %.2f up %.0f act %s bones %s doing %s" % [cine._st, rad_to_deg(asin(hd.z.y)), ps, qs, str(c.host.layer().debug.get("ids", "")) if c.host.layer() != null else "no layer"])
	if opt.has("trace") and cine._shot == int(opt.trace) and cine.scene.cast.has("thief") and rel_n % 6 == 0:
		var p = cine.scene.cast.thief
		var g: Transform3D = p.hold(p.JAWS_ON)
		print("TRACE t %.2f reach %.2f short %.3f aside %.2f bent %.2f back %.2f grip %.3v egg %.3v head %.3v root %.3v held %.2f" % [cine._st, float(p.pose.x.get("head.reach", 0)), p.short, p.aside, p.bent, p.back, g.origin, p.egg.global_position, p.head(), p.host.global_position, p.held])
	rel_n += 1
	if cine.scene.cast.has("thief") and cine.scene.cast.thief.held > 0.0:
		var c = cine.scene.cast.thief
		w["gap"] = maxf(w.get("gap", 0.0), c.egg.global_position.distance_to(c.hold(c.JAWS_ON).origin) if c.held > 0.13 else 0.0)
		w["closed"] = c.gap

## The last picture of the opening against the first of play: metres and degrees between them, and what the world opens with.
var _last := {}
func _handover() -> void:
	var cur: Dictionary = game.stage.cur
	var nest: Vector2 = island._nest
	var id := -1
	for i in cur.entities.size():
		if i > 0 and int(cur.entities[i].get("raid", 0)) > 0 and island.hosts.has(i) and (id < 0 or island.hosts[i].position.distance_to(_last.thief[0]) < island.hosts[id].position.distance_to(_last.thief[0])):
			id = i
	print("HANDOVER tick %d thief id %d (film took %d) eggs drawn in the film %d, nest %s" % [int(cur.combat.tick), id, cine_thief, _last.bowl, str(cur.get("nest", cur.get("eggs", "?"))).left(300)])
	for w: String in ["player", "thief"]:
		var h: Node3D = island.hosts.get(0 if w == "player" else cine_thief)
		if h == null:
			print("HANDOVER %s: nobody in the world" % w)
			continue
		var out := Vector2(h.global_position.x, h.global_position.z) - nest
		print("HANDOVER %s apart %.3f m, turn %.1f deg, size %.3f film %.3f play; %.2f m from the nest, faces %.0f deg off straight away from it" % [w, h.global_position.distance_to(_last[w][0]), rad_to_deg(angle_difference(_last[w][1], h.global_rotation.y)),
			_last[w][2], h.scale.y, out.length(), rad_to_deg(angle_difference(atan2(out.x, out.y), h.global_rotation.y))])
	if island.get("_carried") is Node3D:
		print("HANDOVER egg apart %.3f m" % island._carried.global_position.distance_to(_last.egg))
var cine_thief := -1

func _drawn(w: Dictionary) -> void:
	if cine.scene == null or not cine.scene.cast.has("thief"):
		return
	var c = cine.scene.cast.thief
	if c.tusks == null or not c.host.visible or not c.egg.visible:
		return
	var q: Array = c.tusks.measure(c.egg.global_transform, c.size, 0.46)
	if c.held > 0.13:
		w["tusk_in"] = minf(w.get("tusk_in", 1.0), minf(q[0], q[1]))
		w["tusk_out"] = maxf(w.get("tusk_out", -1.0), maxf(q[0], q[1]))
	elif cine._shot >= 1:
		w["before"] = minf(w.get("before", 1.0), minf(q[0], q[1]))

func _report(w: Dictionary) -> void:
	print("NUMBERS ", w)

## The signs of the pass in the world as it is played, from behind the player at its nest: the birds, then the call, then a brother looks up. 6 s.
func _hint_demo() -> void:
	game.stage.paused = true
	island.set_process(false)
	for n in root.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	for n in ["ground_marks", "icons"]:
		if island.get(n) != null:
			island.get(n).visible = false
	for n in island.find_children("*", "Label3D", true, false) + island.find_children("HpBar", "MeshInstance3D", true, false):
		n.layers = 1 << 19
	island.camera.cull_mask &= ~(1 << 19)
	var o: Vector2 = island._nest
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(o.x + x, game.visual_ground(o.x + x, o.y - z) + y, o.y - z)
	var hints = island.cine.hints
	hints.called.connect(func(from: Vector3) -> void: print("called from ", from))
	var every := int(opt.every)
	var cam: Camera3D = island.camera
	cam.fov = 40.0
	cam.near = 0.1
	DirAccess.make_dir_recursive_absolute(opt.out)
	for n in 360:
		if n == 80:
			say(hints.hint(), "hint()")
			say(not hints.hint(), "a second one at once does nothing")
		var from: Vector3 = at.call(5.1, 1.5, -5.2)
		cam.global_transform = Transform3D(Basis(), from).looking_at(at.call(4.2, 1.45, 4.0), Vector3.UP)
		island.grass.set_center(from.lerp(at.call(0.9, 0.0, 9.0), 0.5))
		island._update_actors(1.0 / 60.0)
		await process_frame
		if n % every == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [opt.out, n], 0.92)
	print("who looked: ", hints._home().map(func(h): return h.global_position))

var _feet := {}

## How far the player's nose is from the leader's face, and which way: the tip against the nearest point of the head (under 0: in it).
func _nose() -> void:
	var a = cine.scene.cast.player
	var b = cine.scene.cast.leader
	var tip: Vector3 = a._tip()
	var best := INF
	var side := 0.0
	var at := Vector3.ZERO
	var sk: Skeleton3D = b.host.body.skeleton
	for m: MeshInstance3D in b.host.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.mesh.get_surface_count() == 0 or not m.is_visible_in_tree():
			continue
		for k in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(k)
			var ps: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns = arr[Mesh.ARRAY_NORMAL]
			var bones = arr[Mesh.ARRAY_BONES] if m.skin != null else null
			var we = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / ps.size() if bones != null else 0
			var mats: Array = []
			if per > 0:
				for q in m.skin.get_bind_count():
					var bone: int = m.skin.get_bind_bone(q) if m.skin.get_bind_name(q) == &"" else sk.find_bone(m.skin.get_bind_name(q))
					mats.append(sk.global_transform * sk.get_bone_global_pose(bone) * m.skin.get_bind_pose(q))
			for i in ps.size():
				var x := m.global_transform
				if per > 0:
					var v := Vector3.ZERO
					var o := 0
					for c in per:
						v += mats[bones[i * per + c]] * ps[i] * we[i * per + c]
						if we[i * per + c] > we[i * per + o]:
							o = c
					x = mats[bones[i * per + o]]
					x.origin += v - x * ps[i]
				var q: Vector3 = x * ps[i]
				var d := q.distance_squared_to(tip)
				if d < best:
					best = d
					at = q
					side = signf((tip - q).dot(x.basis * ns[i])) if ns != null else 1.0
	print("NOSE t %.2f %.3f m, tip %.3v nearest %.3v leader %.3v" % [cine._st, sqrt(best) * side, tip - cine.scene.at(0, 0), at - cine.scene.at(0, 0), b.host.global_position - cine.scene.at(0, 0)])
