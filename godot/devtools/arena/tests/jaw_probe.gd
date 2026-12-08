extends SceneTree
# Bite jaw probe (docs/briefs/bite-jaw.md step 1): per frame, one bite of the foe (600 ms) and one of the player (300 ms) on the wind-up card.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --path godot --script res://devtools/arena/tests/jaw_probe.gd -- <out.json> [who=foe|player] [stills dir]
# For each frame: C phase, the jaw.open the action data gives (layer debug "out"), the value the layer hands to the rig (parts.jaw), the jaw node's rotation.x, the lip gap in metres.
const BeatCards := preload("res://devtools/arena/beat_cards.gd")
const MatrixData := preload("res://devtools/arena/matrix_data.gd")
var Scene = null
const SUB := 10

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	_run.call_deferred()

func _jaw_parts(h) -> Array:
	var out := []
	if h == null or h.body == null or not ("parts" in h.body):
		return out
	for e in h.body.parts:
		if (e.hooks as Dictionary).has("jaw") and e.hooks.jaw is Node3D:
			out.append(e)
	return out

## the tip of the lower jaw (x centre, y centre, z max of the jaw's meshes, in the jaw's own frame) and its world position now
static func jaw_tip(jaw: Node3D) -> Vector3:
	var inv := jaw.global_transform.affine_inverse()
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var stack := [jaw]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.mesh != null:
			var a: AABB = (inv * (n as MeshInstance3D).global_transform) * (n as MeshInstance3D).get_aabb()
			lo = lo.min(a.position)
			hi = hi.max(a.end)
	if lo.x > 1e8:
		return Vector3.ZERO
	return Vector3((lo.x + hi.x) * 0.5, lo.y + (hi.y - lo.y) * 0.5, hi.z)

## lip gap: distance between the jaw tip now and the jaw tip with the jaw shut (rotation 0.06 as the rig's rest), metres, world scale
static func lip_gap(jaw: Node3D) -> float:
	var tip := jaw_tip(jaw)
	var now: Vector3 = jaw.global_transform * tip
	var rot := jaw.rotation.x
	jaw.rotation.x = 0.06
	var shut: Vector3 = jaw.global_transform * tip
	jaw.rotation.x = rot
	return now.distance_to(shut)

func _run() -> void:
	var out := "/tmp/jaw.json"
	var who := "foe"
	var stills := ""
	var closeup := false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: who = args[1]
	if args.size() > 2: stills = args[2]
	if args.size() > 3: closeup = args[3] == "close"
	var variant_i := int(args[4]) if args.size() > 4 else 0
	MatrixData.labels_path_override = "user://jaw-probe-labels.json"
	BeatCards.marks_path_override = "user://jaw-probe-marks.json"
	var sc = Scene.new()
	sc.auto_build = false
	sc.matrix_on = true
	root.add_child(sc)
	sc.matrix_open("beats", ["bite"])
	sc.note_log.write_csv = false
	sc.checks.write_file = false
	sc.set_process(false)
	sc.beats.practice = false
	sc.beats.variant_i = variant_i
	var stg = sc.session.stage
	stg.paused = true
	await process_frame
	stg.debug_now({"op": 6, "a": int(stg.cur.get("flags", 0)) | 1})
	var rows := []
	if closeup:
		for n in sc.find_children("*", "CanvasItem", true, false):
			if n is Control:
				(n as Control).visible = false
		for n in sc.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
	var rec_started := false
	var done := false
	var queued := false
	var foe_id := int(sc.session.foes[0].id)
	for k in 400:
		stg.acc = 0.0
		stg.step_ticks(1)
		if who == "player" and not rec_started and k >= 3 and k % 3 == 0:
			queued = true
			stg.queue_order({"verb": 5, "target": foe_id, "move": 0, "run": 0})
		for j in SUB:
			stg.acc = float(j + 1) * 0.1 / float(SUB)
			sc._process(0.1 / float(SUB))
			if closeup and sc.camera != null:
				var hh = sc.hosts[0 if who == "player" else foe_id]
				var mw: Vector3 = hh.mouth_world()
				if mw != Vector3.ZERO:
					var fwd := Vector3(sin(hh.rotation.y), 0.0, cos(hh.rotation.y))
					var side := Vector3(fwd.z, 0.0, -fwd.x)
					sc.camera.v_offset = 0.0
					sc.camera.global_position = mw + side * 2.6 + Vector3(0, 0.1, 0)
					sc.camera.look_at(mw + Vector3(0, -0.05, 0) + fwd * 0.0, Vector3.UP)
			var fs: Array = stg.cur.get("combat", {}).get("fighters", [])
			var f := {}
			for q in fs:
				if int(q.world_id) == (0 if who == "player" else foe_id):
					f = q
			if f.is_empty():
				continue
			var ph := int(f.phase)
			var mv := int(f.move)
			var bite: bool = mv == 0 and ph >= 1 and ph <= 3
			if not rec_started and bite and ph == 1:
				rec_started = true
			if rec_started and not bite:
				done = true
			if rec_started and not done:
				var h = sc.hosts[0 if who == "player" else foe_id]
				var lay = h.layer()
				var jp := _jaw_parts(h)
				var row := {"tick": int(stg.cur.tick), "j": j, "phase": ph, "phase_tick": int(f.get("phase_tick", -1)), "ids": lay.current_ids()}
				var evs := []
				for ev in stg.cur.get("combat", {}).get("events", []):
					evs.append(int(ev.type))
				row["events"] = evs
				row["pause"] = float(lay._pause_left)
				row["tau"] = float(lay._find("c_move").tau) if not lay._find("c_move").is_empty() else -1.0
				row["jaw_data"] = float(lay.debug.out["jaw.open"]) if lay.debug.has("out") else -9.0
				row["jaw_layer"] = float(lay.last_act.parts.jaw)
				row["tremble"] = float(lay.last_act.parts.tremble)
				row["parts_with_jaw"] = jp.size()
				if jp.size() > 0:
					var jn: Node3D = jp[0].hooks.jaw
					row["rot_x"] = jn.rotation.x
					row["gap_m"] = lip_gap(jn)
					row["type"] = str(jp[0].type)
					row["jaw_world"] = jn.global_position
					row["head_len"] = float(lay.map._chain_len([lay.map.head_chain[0]] + lay.map.head_chain)) if lay.map.head_chain.size() > 0 else -1.0
				rows.append(row)
				if stills != "":
					row["still"] = "%s/%s_%03d.jpg" % [stills, who, rows.size()]
					await process_frame
					await RenderingServer.frame_post_draw
					var img := root.get_texture().get_image()
					img.convert(Image.FORMAT_RGB8)
					img.save_jpg(row["still"], 0.9)
			elif done:
				break
		if done:
			break
	var fh := FileAccess.open(out, FileAccess.WRITE)
	fh.store_string(JSON.stringify(rows, "\t").replace("(", "[").replace(")", "]") + "\n")
	fh.close()
	print("PROBE rows=", rows.size(), " who=", who)
	quit()
