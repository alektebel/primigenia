extends Node3D
## Grey-box view of a beat card (docs/briefs/bite-beat-1.md item 3): every fighter is a plain capsule with a facing mark, no creature art and no particles. The wind-up is shown by
## a simple tell only: the capsule tints toward orange and leans back over the first 100 ms (BeatCards.grey_tell), holds it to the active tick, leans forward in the lunge and fades in
## the recovery. The owner judges timing and distance alone. It reads the stage's state and nothing else; it never reaches C.

const BeatCards := preload("res://devtools/arena/beat_cards.gd")
const Tracker := preload("res://devtools/ring/ring_tracker.gd")
const PH_WINDUP := 1
const PH_ACTIVE := 2
const PH_RECOVERY := 3
const LEAN_BACK := 0.40                 # rad, at the full tell
const LEAN_FWD := 0.30                  # rad in the active tick
const TELL_COLOR := Color(1.0, 0.42, 0.10)
const BASE_PLAYER := Color(0.45, 0.58, 0.80)
const BASE_FOE := Color(0.66, 0.60, 0.52)

var bodies := {}                        # entity id -> {pivot, mat, mark}
var tint_of := {}                       # entity id -> the tell now (0..1), for the tests

func setup(stage, ids: Array) -> void:
	for id in bodies:
		if is_instance_valid(bodies[id].pivot):
			bodies[id].pivot.queue_free()
	bodies.clear()
	tint_of.clear()
	for id in ids:
		_make(stage, int(id))

func _make(stage, id: int) -> void:
	var ent: Dictionary = stage.cur.entities[id]
	var r := maxf(0.25, Tracker.radius_of(ent)) * 0.7          # a creature body is long, not tall: the capsule is about as tall as its hips
	var pivot := Node3D.new()
	pivot.name = "Grey%d" % id
	add_child(pivot)
	var cap := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = r * 2.8
	cap.mesh = cm
	cap.position.y = cm.height * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BASE_PLAYER if id == 0 else BASE_FOE
	mat.roughness = 1.0
	cap.material_override = mat
	pivot.add_child(cap)
	var mark := MeshInstance3D.new()                      # the facing mark: a white wedge on the front of the capsule at head height
	var bm := BoxMesh.new()
	bm.size = Vector3(r * 0.35, r * 0.35, r * 0.9)
	mark.mesh = bm
	mark.position = Vector3(0.0, cm.height * 0.68, r * 0.95)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.97, 0.97, 0.93)
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark.material_override = mm
	pivot.add_child(mark)
	bodies[id] = {"pivot": pivot, "mat": mat, "r": r}

## Every frame: place the capsules where the stage's interpolation puts the bodies and draw the tell from the fighter's phase.
func update(stage) -> void:
	var cur: Dictionary = stage.cur
	if cur.is_empty():
		return
	var alpha: float = stage.alpha()
	var fighters: Array = cur.get("combat", {}).get("fighters", [])
	for id in bodies:
		var b: Dictionary = bodies[id]
		if int(id) >= cur.entities.size():
			continue
		var sm: Dictionary = stage.sample(int(id))
		var pivot: Node3D = b.pivot
		pivot.position = sm.pos
		pivot.rotation = Vector3(0.0, float(sm.yaw), 0.0)
		var amt := 0.0
		var lean := 0.0
		for f in fighters:
			if int(f.world_id) != int(id):
				continue
			var ph := int(f.phase)
			var mv := int(f.move)
			if mv < 0 or not bool(f.get("alive", true)):
				break
			var pt := int(f.phase_tick)
			var pl := maxi(1, int(f.phase_length))
			if ph == PH_WINDUP:
				amt = BeatCards.grey_tell((float(pt - 1) + alpha) * 100.0)
				lean = -LEAN_BACK * amt
			elif ph == PH_ACTIVE:
				amt = 1.0
				lean = LEAN_FWD
			elif ph == PH_RECOVERY:
				amt = 1.0 - clampf((float(pt) + alpha) / float(pl), 0.0, 1.0)
				lean = LEAN_FWD * amt
			break
		tint_of[int(id)] = amt
		(b.mat as StandardMaterial3D).albedo_color = (BASE_PLAYER if int(id) == 0 else BASE_FOE).lerp(TELL_COLOR, amt)
		pivot.rotation.x = lean
