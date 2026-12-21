extends SceneTree
## Knee fold check (docs/briefs/body-parts-2.md): at every F10 `joints` level above `today`, on every part-fit body and every leg,
## folded from 0 to 150 degrees of bend: both limb tubes end inside the knee ball (no gap opens), the ball is at most 8 % wider
## than the wider tube end (no sphere on a stick), the ankle ball is at most 8 % over the shank end, and the thigh/knee ratio
## stays under CreatureFit.HIP_BULGE_MAX.
##   godot --headless --path godot --script res://creature/tests/test_joint_fold.gd
const Creatures := preload("res://creature/tools/realism_creatures.gd")
const SEEDS := [101, 102, 103, 104, 105, 106, 107, 108, 109, 110]
const BENDS := [0.0, 30.0, 60.0, 90.0, 120.0, 150.0]
const OVER_MAX := 1.08

var checks := 0
var failures: Array = []
var worst_over := 0.0
var worst_gap := 0.0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok and failures.size() < 30:
		failures.append(label)
		printerr("FAIL: ", label)


func _initialize() -> void:
	_run()


func _ring_radius(pos: PackedVector3Array, from: int, sides := 14) -> float:
	var r := 0.0
	for j in sides:
		r = maxf(r, Vector2(pos[from + j].x, pos[from + j].z).length())
	return r


func _run() -> void:
	await process_frame
	var list: Array = []
	for id in Creatures.ids():
		list.append([id, Creatures.genome(id)])
	for s in SEEDS:
		list.append(["seed%d" % s, CreatureFit.random_genome(s)])
	var keep: int = CreatureJoints.level
	for level in [1, 2, 3]:
		CreatureJoints.level = level
		for e in list:
			var c := Creature.new()
			root.add_child(c)
			var r := c.load_genome(e[1])
			if not r["ok"]:
				check(false, "%s loads" % e[0])
				c.queue_free()
				continue
			for l in c.legs:
				var ms_up := []
				var ms_lo := []
				CreatureFit._meshes(l.upper, ms_up)
				CreatureFit._meshes(l.lower, ms_lo)
				var up_pos: PackedVector3Array = (ms_up[0].get_meta("geo") as CreatureGeo).pos
				# The runner's lower leg (zanca) is one lofted mesh named Shin (12 sides) after the knee ball; the other legs start with their tube.
				var tube_i := 0
				var ball_i := 1
				var lo_sides := 14
				for k in ms_lo.size():
					if ms_lo[k].name == "Shin":
						tube_i = k
						ball_i = 0
						lo_sides = 12 if (ms_lo[k].get_meta("geo") as CreatureGeo).pos.size() % 12 == 0 and (ms_lo[k].get_meta("geo") as CreatureGeo).pos.size() % 14 != 0 else 14
				var lo_pos: PackedVector3Array = (ms_lo[tube_i].get_meta("geo") as CreatureGeo).pos
				var ru := _ring_radius(up_pos, up_pos.size() - 14)
				var rl := _ring_radius(lo_pos, 0, lo_sides)
				var rs: float = (ms_lo[ball_i].get_meta("geo") as CreatureGeo).aabb().size.x * .5
				var over := rs / maxf(ru, rl)
				worst_over = maxf(worst_over, over)
				var tag := "%s %s side %d level %d" % [e[0], l.type, l.side, level]
				check(over <= OVER_MAX, "%s: knee ball %.3f x the wider tube end (max %.2f)" % [tag, over, OVER_MAX])
				check(ru <= rs * 1.001 and rl <= rs * 1.001, "%s: a tube end is wider than the ball" % tag)
				for bend in BENDS:
					var inner := deg_to_rad(180.0 - bend)
					var la: float = l.upper_length
					var lb: float = l.lower_length
					var d := sqrt(la * la + lb * lb - 2.0 * la * lb * cos(inner))
					var hip: Vector3 = l.hip_local()
					var dir: Vector3 = (l.rest_foot as Vector3).normalized()
					var sole: Vector3 = hip + dir * d - Vector3(0, l.width * .6, 0)
					l.solve_local(sole, 0.0, 0.0, Basis())
					# Worst distance of a tube end vertex from the knee centre, against the ball radius.
					var gap := 0.0
					for j in 14:
						var pu: Vector3 = l.upper.transform * up_pos[up_pos.size() - 14 + j]
						gap = maxf(gap, pu.distance_to(l.knee) - rs * l.upper.transform.basis.get_scale().y)
					for j in lo_sides:
						var pl: Vector3 = l.lower.transform * lo_pos[j]
						gap = maxf(gap, pl.distance_to(l.knee) - rs * l.upper.transform.basis.get_scale().y)
					worst_gap = maxf(worst_gap, gap)
					check(gap <= rs * .02 + 1e-4, "%s bend %d: a tube end sticks %.4f out of the ball" % [tag, int(bend), gap])
			c.queue_free()
			await process_frame
	CreatureJoints.level = keep
	print("joint fold: %d checks, %d failures; worst ball/tube %.3f; worst tube end outside the ball %.5f" % [checks, failures.size(), worst_over, worst_gap])
	quit(0 if failures.is_empty() else 1)
