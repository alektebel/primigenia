extends SceneTree
## Evidence for faceoff-4 (no GPU): top-down footprints of six bodies walking forward, sidestepping left and walking backwards while facing +Z.
##   godot --headless --path godot --script locomotion/test/steps_sheet.gd -- <out.jpg>
## One cell per body and direction: the planted foot positions in the body frame over 5 s (dots, one colour per leg; the white arrow is the facing, +Z up, the body centre is the cell centre).
const Sim = preload("sim.gd")
const Bodies = preload("bodies.gd")
const Gait = preload("../loco_gait.gd")
const CELL := 280
const COLS := ["forward", "left", "back"]
const COL := [Color("e8a735"), Color("d8432f"), Color("4d8f5a"), Color("4a7fd0"), Color("b060d0"), Color("40c0c0"), Color("e0e060"), Color("e08080")]

func _init() -> void:
	Gait.style_mode = "froude"
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/steps_sheet.jpg"
	var plans := ["biped", "horizontal_biped", "light_quadruped", "heavy_quadruped", "hexapod", "wader"]
	var img := Image.create(CELL * COLS.size(), CELL * plans.size(), false, Image.FORMAT_RGB8)
	img.fill(Color(0.12, 0.13, 0.15))
	for r in plans.size():
		for c in COLS.size():
			var off: float = {"forward": 0.0, "left": PI * 0.5, "back": PI}[COLS[c]]
			var s = Sim.new(Bodies.get_body(plans[r]))
			s.keep_frames = false
			s.vel_off = off
			var v: float = s.speed_for_froude(0.3)
			var h: float = s.morph.hip_height
			var scale := float(CELL) / (4.0 * h)      # 4 hip heights per cell
			var dt := 1.0 / 60.0
			var origin := Vector2(c * CELL + CELL / 2, r * CELL + CELL / 2)
			var pts: Array = []
			for k in 60 * 7:
				s.run(dt, func(_t): return v, Callable(), dt)
				if k > 60 * 2 and k % 2 == 0:
					var p = s.ctl.pose
					var inv: Transform3D = (p.root as Transform3D).affine_inverse()
					for i in s.morph.legs.size():
						if p.contact[i]:
							pts.append([i, inv * (p.feet[i] as Vector3)])
			for q in pts:
				var f: Vector3 = q[1]
				var px := origin + Vector2(-f.x, -f.z) * scale
				_dot(img, px, 1, COL[int(q[0]) % COL.size()])
			# facing arrow: +Z is up in the image
			var a0 := origin + Vector2(0, 0)
			for k2 in 30:
				_dot(img, a0 + Vector2(0, -k2), 0, Color.WHITE)
			_dot(img, a0 + Vector2(0, -32), 3, Color.WHITE)
	img.save_jpg(out, 0.9)
	print("steps sheet written: ", out, " (rows: ", plans, ", columns: ", COLS, ")")
	quit()

func _dot(img: Image, p: Vector2, r: int, col: Color) -> void:
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var x := int(p.x) + dx
			var y := int(p.y) + dy
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, col)
