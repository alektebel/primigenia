extends SceneTree
## Round 2: the draw-call merge must not change a pixel. Renders the starter and Espinodo (and any ids given) at both detail tiers, unmerged
## and merged, three views each, and prints the largest per-channel difference and the number of pixels that differ.
## xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/draw_compare.gd -- <outdir> [ids,comma] [width]
## ids: starter (game/data/starters/e_first.json) or a species file name in game/data/.
const SCALE := {"starter": 1.0, "espinodo": .65, "rondo": .8, "garfio": 1.0, "acechalunas": .8, "merodeador": 1.0}

func _initialize() -> void:
	_run.call_deferred()

func _genome(id: String) -> Dictionary:
	var path := "res://game/data/starters/e_first.json" if id == "starter" else "res://game/data/%s.json" % id
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = Array(a[1].split(",")) if a.size() > 1 else ["starter", "espinodo"]
	var w := int(a[2]) if a.size() > 2 else 960
	var stage := CreaturePreview.new(self, Vector2i(w, w * 9 / 16))
	var worst := 0
	var worst_px := 0
	for tier in ["high", "low"]:
		root.get_node("Game").settings.quality = tier
		for id in ids:
			var shots := {}
			# The same animal rendered twice: as built, then merged in place (two separate builds differ in the skin pattern, so they cannot be compared).
			var c := Creature.new()
			stage.world_root.add_child(c)
			c.load_genome(_genome(id))
			c.scale = Vector3.ONE * float(SCALE.get(id, 1.0))
			for merged in [false, true]:
				# Breathing swells the torso with TIME in the skin shader: freeze it so two frames can be compared.
				for m in c.materials.skin_materials():
					m.set_shader_parameter("breathe", 0.0)
				if merged and OS.get_environment("DC_CONTROL") == "":
					var st: Dictionary = preload("res://creature/draw_merge.gd").merge(c)
					print("%s %s merged %d -> %d meshes" % [tier, id, st.before, st.after])
				for i in 6:
					await process_frame
				var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
				var mid: Vector3 = c.global_transform * ((c.rest[0] + c.rest[Creature.NS - 1]) * .5 + Vector3(0, c.ground_offset, 0))
				var len: float = c.rest[0].distance_to(c.rest[Creature.NS - 1]) * float(SCALE.get(id, 1.0))
				var views := {"quarter": [mid, .6, .3, maxf(len * 1.7, 2.2), 40.0], "side": [mid, PI / 2, .12, maxf(len * 1.7, 2.2), 40.0], "head": [head, -.5, .25, maxf(len * .55, .9), 34.0]}
				for v in views:
					var p: Array = views[v]
					stage.orbit(p[0], p[1], p[2], p[3], p[4])
					var img: Image = await stage.capture(self, 4)
					shots[[v, merged]] = img
			c.queue_free()
			await process_frame
			for v in ["quarter", "side", "head"]:
				var ia: Image = shots[[v, false]]
				var ib: Image = shots[[v, true]]
				var mx := 0
				var cnt := 0
				var diff := Image.create(ia.get_width(), ia.get_height(), false, Image.FORMAT_RGB8)
				for y in ia.get_height():
					for x in ia.get_width():
						var ca := ia.get_pixel(x, y)
						var cb := ib.get_pixel(x, y)
						var d := maxi(maxi(absi(roundi(ca.r * 255) - roundi(cb.r * 255)), absi(roundi(ca.g * 255) - roundi(cb.g * 255))), absi(roundi(ca.b * 255) - roundi(cb.b * 255)))
						if d > 0:
							cnt += 1
							mx = maxi(mx, d)
						diff.set_pixel(x, y, Color(minf(d * 8.0 / 255.0, 1.0), 0, 0))
				print("DIFF %s %s %s max=%d pixels=%d of %d" % [tier, id, v, mx, cnt, ia.get_width() * ia.get_height()])
				worst = maxi(worst, mx)
				worst_px = maxi(worst_px, cnt)
				ia.save_jpg("%s/%s-%s-%s-unmerged.jpg" % [out, id, tier, v], .9)
				ib.save_jpg("%s/%s-%s-%s-merged.jpg" % [out, id, tier, v], .9)
				if cnt > 0:
					diff.save_jpg("%s/%s-%s-%s-diffx8.jpg" % [out, id, tier, v], .9)
	print("WORST max=%d pixels=%d" % [worst, worst_px])
	quit()
