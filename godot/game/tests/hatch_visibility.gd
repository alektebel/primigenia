extends SceneTree
## Hatch round 3 (docs/briefs/hatch-anim-3.md), peck on the real rig, software GL, id pass:
##   * share of the creature's skin pixels NOT hidden by shell: >= 30 % when the cap is off, >= 60 % when it hauls out, >= 95 % at the end;
##   * camera: look pitch never above 35 degrees, angular speed per frame under the limit, no cut (the last frame is the chase pose).
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 800x450x24" godot --rendering-driver opengl3 \
##     --resolution 640x360 --path godot --script res://game/tests/hatch_visibility.gd [-- bodies=starter,hero4,biped]
const Sheet := preload("res://game/tests/hatch_sheet.gd")
const PITCH_MAX := 20.0
const SPEED_MAX := 110.0                 # degrees per second of the view direction (the swing in and out of the chase pose)
const CAP_OFF := 2.45
const HAULING := 2.95
const NEED := [0.30, 0.60, 0.95]
const HEIGHT_MIN := 0.35
var shell_px := 0
var skin_h := 0.0                        # height of the skin's bounding box in the last pass, as a share of the frame height
var checks := 0
var fails := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: ", m)
	print(("ok   " if c else "FAIL ") + m)

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		meshes(c, out)

func flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func skin_pixels() -> int:
	await settle(2)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var d := im.get_data()
	var n := 0
	var cy := 0
	var y0 := 99999
	var y1 := -1
	var w := im.get_width()
	for i in range(0, d.size(), 3):
		if d[i] > 180 and d[i + 1] < 80 and d[i + 2] > 180:
			n += 1
			var yy := (i / 3) / w
			y0 = mini(y0, yy)
			y1 = maxi(y1, yy)
		elif d[i] < 60 and d[i + 1] > 180 and d[i + 2] > 180:
			cy += 1
	shell_px = cy
	skin_h = float(y1 - y0 + 1) / float(im.get_height()) if y1 >= 0 else 0.0
	return n

## Highest world y of a shell piece that is still visible.
func piece_top(p: Dictionary) -> float:
	var node: Node3D = p.node
	if not node.visible:
		return -1e9
	var top := -1e9
	for v in p.verts:
		top = maxf(top, (node.global_transform * (v as Vector3)).y)
	return top

## The highest hip of the rig (world y) and the tops of the shell pieces still standing, tilting or falling (not yet landed on the straw).
func hip_top(host) -> float:
	var T: Transform3D = host.body.global_transform
	var back := -1e9
	for l in host.body.legs:
		back = maxf(back, (T * l.hip).y)
	return back

func live_tops(a) -> Array:
	var out := []
	for p in a._pieces:
		if a._tt < float(p.fall_t1):
			out.append(piece_top(p))
	return out

func _run() -> void:
	var bodies := ["starter", "hero4", "biped"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("bodies="):
			bodies = a.substr(7).split(",")
	root.size = Vector2i(640, 360)
	var sh = Sheet.new()
	sh.Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	sh.ActorHost = load("res://game/actors/actor_host.gd")
	var Seq = load("res://game/stage/hatch_sequence.gd")
	Seq.version = "peck"
	for body in bodies:
		var world: Node3D = sh.build_scene(root)
		for c in world.get_children():       # black world: only skin (magenta) and shell (cyan) show
			if c is WorldEnvironment:
				c.environment.background_color = Color(0, 0, 0)
			elif c is MeshInstance3D:
				c.material_override = flat(Color(0, 0, 0))
		var isl = Sheet.FakeIsland.new()
		world.add_child(isl)
		var host = sh.make_host(isl, sh.body_genome(body))
		var cam := Camera3D.new()
		isl.add_child(cam)
		cam.current = true
		var fwd := Vector3(sin(0.5), 0, cos(0.5))
		cam.global_position = -fwd * 5.5 + Vector3(0, 2.2, 0)
		cam.look_at(Vector3(0, 0.4, 0))
		isl.camera = cam
		isl.hosts[0] = host
		var cam0 := cam.global_transform
		var seq = Seq.new()
		seq.start(isl, true)
		seq.set_process(false)
		var a = seq._anim
		var skin: Array = []
		meshes(host.body, skin)
		var skin_mat := flat(Color(1, 0, 1))
		for m in skin:
			(m as MeshInstance3D).material_override = skin_mat
			(m as MeshInstance3D).material_overlay = null
		var shell: Array = []
		meshes(a._root, shell)
		var shell_mat := flat(Color(0, 1, 1))
		for m in shell:
			(m as MeshInstance3D).material_override = shell_mat
		var marks := [1.9, 2.15, 2.4, CAP_OFF, 2.7, HAULING, 3.2, 3.5, 3.8, 4.1, 4.4, a.duration - 0.04]
		var mi := 0
		var shares := []
		var heights := []
		var back_max := -1e9                    # the creature's back: its highest hip in the last frame (the standing posture)
		var tops_by_frame := []
		var joint_top_by_frame := []
		var hip_by_frame := []
		var max_pitch := 0.0
		var max_speed := 0.0
		var max_jump := 0.0
		var prev_f := -cam.global_transform.basis.z
		var prev_p := cam.global_transform.origin
		var t := 0.0
		var dt := 1.0 / 30.0
		while mi < marks.size():
			seq._process(dt)
			t += dt
			var xf := cam.global_transform
			var f := -xf.basis.z
			max_pitch = maxf(max_pitch, rad_to_deg(asin(-f.y)))
			max_speed = maxf(max_speed, rad_to_deg(prev_f.angle_to(f)) / dt)
			max_jump = maxf(max_jump, xf.origin.distance_to(prev_p))
			prev_f = f
			prev_p = xf.origin
			back_max = hip_top(host)
			if t >= 2.5 and t <= 3.0:
				tops_by_frame.append(live_tops(a))
				var jt := -1e9
				for q in a.joint_points():
					jt = maxf(jt, (q as Vector3).y)
				joint_top_by_frame.append(jt)
				hip_by_frame.append(hip_top(host))
			if t >= marks[mi] - 0.0001:
				a._root.visible = false
				var base := await skin_pixels()
				a._root.visible = true
				var vis := await skin_pixels()
				shares.append(float(vis) / maxf(float(base), 1.0))
				var hs := skin_h
				heights.append(hs)
				print("  %s t=%.2f skin px without shell %d, with shell %d (shell px %d), skin height %.0f%% of the frame" % [body, t, base, vis, shell_px, hs * 100.0])
				mi += 1
		var last_off := cam.global_transform.origin.distance_to(cam0.origin) + (cam.global_transform.basis.z - cam0.basis.z).length()
		# marks: 0 1.9, 1 2.15, 2 2.4 (honest, report only), 3 cap off, 5 hauling, last = end
		print("  %s share of skin not hidden by shell at 1.9 / 2.15 / 2.4 s (counts skin pixels in the id pass: magenta with the shell shown over the same pixels with it hidden; the folded body is inside a closed egg): %.0f%% / %.0f%% / %.0f%%" % [body, shares[0] * 100.0, shares[1] * 100.0, shares[2] * 100.0])
		ok(shares[3] >= NEED[0], "%s: %.0f%% of the skin visible with the cap off (need %.0f%%)" % [body, shares[3] * 100.0, NEED[0] * 100.0])
		ok(shares[5] >= NEED[1], "%s: %.0f%% visible while hauling out (need %.0f%%)" % [body, shares[5] * 100.0, NEED[1] * 100.0])
		ok(shares[shares.size() - 1] >= NEED[2], "%s: %.0f%% visible at the end (need %.0f%%)" % [body, shares[shares.size() - 1] * 100.0, NEED[2] * 100.0])
		var hmin := 1.0
		for k in range(3, heights.size() - 1):          # cap-off to the first step (the last mark is the chase pose, not part of it)
			hmin = minf(hmin, heights[k])
		ok(hmin >= HEIGHT_MIN, "%s: the creature is at least %.0f%% of the frame height from cap-off to the first step (smallest %.0f%%)" % [body, HEIGHT_MIN * 100.0, hmin * 100.0])
		var max_tall := [0, 0, 0]
		for fi in tops_by_frame.size():
			var cb := 0
			var cj := 0
			var ch := 0
			for tp in tops_by_frame[fi]:
				if tp > back_max:
					cb += 1
				if tp > joint_top_by_frame[fi]:
					cj += 1
				if tp > hip_by_frame[fi]:
					ch += 1
			max_tall = [maxi(max_tall[0], cb), maxi(max_tall[1], cj), maxi(max_tall[2], ch)]
		# The gate is the creature's own top at that moment (its highest joint: it is hauling out, folded, so its back line is lower than
		# when standing). The two stricter heights are printed for the record.
		print("  %s shell pieces still standing or falling, most at one frame in 2.5-3.0 s, taller than: its highest joint %d | its highest hip now %d | its hip when standing at the end (%.2f m) %d" % [body, max_tall[1], max_tall[2], back_max, max_tall[0]])
		ok(max_tall[1] <= 3, "%s: between 2.5 and 3.0 s at most 3 shell pieces standing or falling taller than the creature's highest joint: %d" % [body, max_tall[1]])
		ok(max_pitch <= PITCH_MAX, "%s: camera look pitch peaks at %.1f degrees (limit %.0f)" % [body, max_pitch, PITCH_MAX])
		ok(max_speed <= SPEED_MAX, "%s: camera angular speed peaks at %.0f deg/s (limit %.0f)" % [body, max_speed, SPEED_MAX])
		ok(max_jump < 0.5, "%s: camera never jumps (largest step %.2f m per frame)" % [body, max_jump])
		ok(last_off < 0.05, "%s: the last frame is the chase pose (off by %.3f)" % [body, last_off])
		seq._finish()
		world.queue_free()
		await settle(2)
	print("hatch visibility: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
