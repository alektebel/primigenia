extends SceneTree
## Range table of the GDScript port against the vectors pinned in tests/test_launch.c (branch sim/launch-a0): the flight vectors F1-F8
## and the launch vectors L1-L10. The brief asks for 2 %; the port is integer-exact, so it also checks equality with the C numbers.
##   nice -n 19 timeout 120 godot --headless --path godot --script res://game/throw/tests/throw_math_test.gd
const Math := preload("res://game/throw/throw_math.gd")
var checks := 0
var failures := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
# v, elev, h, rock g | steps, land_x, apex, speed | lab_x (the lab's 1 ms integrator, mm)
const FVS := [
	[17640,40,900,500, 189,30418,7246,17091, 30414],
	[14560,40,900,1000, 159,21589,5287,14657, 21581],
	[23900,30,1800,2000, 204,50420,8865,22982, 50410],
	[22300,40,2200,5000, 243,50146,12426,22186, 50134],
	[15000,40,1200,1000, 166,23121,5850,15250, 23114],
	[10000,45,1000,500, 126,10883,3519,10794, 10877],
	[44100,7,900,80, 97,47216,2267,35379, 47229],
	[6100,45,500,50, 79,4169,1439,6803, 4166],
]
# body_g, stance, height, limb, muscle, rock, arms, brace | mA, lift, vE, vJ, v, tw, tr, state
const LVS := [
	[39000,300,750,750,3900,500,1,200, 974,160,18450,17640,17640,47,269,0],
	[39000,300,750,750,3900,1000,1,200, 974,241,14558,15939,14558,70,295,0],
	[80000,400,1100,1000,16000,2000,1,400, 3520,156,19053,23632,19053,74,421,0],
	[140000,440,1450,1300,28000,2000,1,400, 7510,147,21157,31049,21157,77,393,0],
	[140000,440,1450,1300,56000,2000,1,400, 10870,95,26776,32942,26776,99,786,0],
	[260000,620,1900,1600,52000,5000,2,350, 16764,92,18804,40678,18804,87,308,0],
	[8000,180,400,250,500,2000,1,0, 80,1457,4214,0,0,0,0,0],
	[150000,500,1400,3600,25000,2000,1,0, 23491,1064,13531,0,0,0,0,0],
	[45000,150,1300,1300,9000,2000,1,0, 2414,372,15200,22859,15200,532,1530,2],
	[48000,300,800,600,4800,1000,1,200, 1022,148,16055,14313,14313,46,293,0],
]
func _initialize() -> void:
	var worst := 0.0
	for i in FVS.size():
		var e: Array = FVS[i]
		var f := Math.fly(e[0], e[1], e[2], e[3], 32768, 0)
		var rel := absf(float(f.land_x) - float(e[5])) / float(e[5])
		var rel_lab := absf(float(f.land_x) - float(e[8])) / float(e[8])
		worst = maxf(worst, maxf(rel, rel_lab))
		print("F%d  range %.2f m  C %.2f m  lab %.2f m  (%.3f %% / %.3f %%)  steps %d apex %d speed %d" % [i + 1, f.land_x / 1000.0, e[5] / 1000.0, e[8] / 1000.0, rel * 100.0, rel_lab * 100.0, f.steps, f.apex_y, f.speed])
		check(rel <= 0.02 and rel_lab <= 0.02, "F%d range within 2 %% of the C vector and the lab" % (i + 1))
		check(f.landed == 1 and f.steps == e[4] and f.land_x == e[5] and f.apex_y == e[6] and f.speed == e[7] and f.land_z == 0, "F%d is exactly the C vector (got steps %d x %d apex %d speed %d z %d)" % [i + 1, f.steps, f.land_x, f.apex_y, f.speed, f.land_z])
	for i in LVS.size():
		var e: Array = LVS[i]
		var o := Math.calc({"body_g": e[0], "stance_mm": e[1], "height_mm": e[2], "limb_mm": e[3], "muscle_g": e[4], "rock_g": e[5], "arms": e[6], "brace_pm": e[7]})
		var ok: bool = o.limb_mass_g == e[8] and o.lift_pm == e[9] and o.v_energy == e[10] and o.v_joint == e[11] and o.v == e[12] and o.tip_wind_pm == e[13] and o.tip_rel_pm == e[14] and o.tip_state == e[15]
		check(ok, "L%d launch numbers equal the C vector (got mA %d lift %d vE %d vJ %d v %d tip %d/%d st %d)" % [i + 1, o.limb_mass_g, o.lift_pm, o.v_energy, o.v_joint, o.v, o.tip_wind_pm, o.tip_rel_pm, o.tip_state])
	# heading: 45 degrees lands the same range along the diagonal; -x mirrors +x
	var d := Math.fly(20000, 40, 1000, 1000, 23170, 23170)
	var a := Math.fly(20000, 40, 1000, 1000, 32768, 0)
	var n := Math.fly(20000, 40, 1000, 1000, -32768, 0)
	check(absi(d.land_x - d.land_z) <= 2 and absf(Vector2(d.land_x, d.land_z).length() - a.land_x) / a.land_x < 0.01, "diagonal heading keeps the range")
	check(n.land_x == -a.land_x, "-x heading mirrors +x")
	# speed_for_range: the bisection lands within 1 % of the asked range, 20 and 45 m, for 0.5-5 kg
	for rg: int in [500, 1000, 2000, 5000]:
		for want: int in [20000, 32000, 45000]:
			var v := Math.speed_for_range(want, 40, 1500, rg)
			var f := Math.fly(v, 40, 1500, rg, 32768, 0)
			var rel := absf(float(f.land_x) - want) / want
			print("range %d m, rock %d g: v %d mm/s -> %.2f m (%.2f %%)" % [want / 1000, rg, v, f.land_x / 1000.0, rel * 100.0])
			check(rel <= 0.01 and v < 65535, "speed_for_range %d m rock %d g within 1 %% (v %d)" % [want / 1000, rg, v])
	print("throw_math_test: %d checks, %d failures, worst range error %.3f %%" % [checks, failures, worst * 100.0])
	quit(1 if failures > 0 else 0)
