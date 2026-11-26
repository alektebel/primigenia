extends RefCounted
## The scripted "sim" target of a lab scene (A163): root position, heading, speed, grade at 60 Hz. It stands in for the
## C core's root motion: both the today body and the physics body read exactly the same arrays.

const DT := 1.0 / 60.0
const SCENES := ["walk", "run", "slope", "rocks", "turn", "stop", "hit", "lunge"]
const SECONDS := {"walk": 5.0, "run": 4.0, "slope": 6.0, "rocks": 6.0, "turn": 5.0, "stop": 4.0, "hit": 4.0, "lunge": 3.0}
const HIT_T := 1.6
const LUNGE_T := 0.8

var n := 0
var px := PackedFloat32Array()
var pz := PackedFloat32Array()
var yaw := PackedFloat32Array()
var spd := PackedFloat32Array()      # |velocity| m/s
var vx := PackedFloat32Array()
var vz := PackedFloat32Array()
var gy := PackedFloat32Array()       # ground height under the root (smoothed like the sim)
var pitch := PackedFloat32Array()    # grade along the heading (rad, smoothed)
var hit_step := -1
var hit_speed := 2.0                 # lateral impulse (m/s) the physics body receives at hit_step
var terrain
var scene := "walk"

static func terrain_for(scene_name: String, unit: float):
	var T := load("res://labs/physics_body/pb_terrain.gd")
	return T.new("slope" if scene_name == "slope" else ("rocks" if scene_name == "rocks" else "flat"), unit)

func _init(scene_name: String, body: Dictionary, terr) -> void:
	scene = scene_name
	terrain = terr
	var secs: float = SECONDS[scene_name]
	n = int(secs / DT)
	var walk: float = body.walk
	var runv: float = body.run
	var L: float = body.length
	var x := 0.0
	var z := 0.0
	var th := 0.0
	var gyl := 0.0
	var pl := 0.0
	var first := true
	for i in n:
		var t := i * DT
		var v := 0.0
		match scene_name:
			"walk", "slope", "rocks", "hit", "turn":
				v = walk * smoothstep(0.0, 0.5, t)
			"run":
				v = runv * smoothstep(0.0, 0.6, t)
			"stop":
				v = walk * smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(1.8, 2.05, t))
			"lunge":
				var s := (t - LUNGE_T) / 0.45
				if s > 0.0 and s < 1.0:
					v = PI * 1.6 * L / (2.0 * 0.45) * sin(PI * s)
		if scene_name == "turn":
			th = -0.5 * PI * smoothstep(2.0, 2.6, t)
		if scene_name == "hit":
			var s2 := (t - HIT_T) / 0.18
			if s2 > 0.0 and s2 < 1.0:
				v -= PI * 0.4 * L / (2.0 * 0.18) * sin(PI * s2)
			if hit_step < 0 and t >= HIT_T:
				hit_step = i
		var fx := cos(th)
		var fz := sin(th)
		x += fx * v * DT
		z += fz * v * DT
		var a: float = 0.5 * float(body.unit)
		var h0: float = (terr.h(x, z) + terr.h(x + fx * 0.3 * L, z + fz * 0.3 * L) + terr.h(x - fx * 0.3 * L, z - fz * 0.3 * L)) / 3.0
		var p0: float = atan2(terr.h(x + fx * a, z + fz * a) - terr.h(x - fx * a, z - fz * a), 2.0 * a)
		if first:
			gyl = h0
			pl = p0
			first = false
		var k := 1.0 - exp(-DT / 0.10)
		gyl += (h0 - gyl) * k
		pl += (p0 - pl) * k
		px.append(x)
		pz.append(z)
		yaw.append(th)
		spd.append(absf(v))
		vx.append(fx * v)
		vz.append(fz * v)
		gy.append(gyl)
		pitch.append(pl)
