extends RefCounted
## The player-set camera (docs/briefs/camera-free.md): the settings keys, their ranges, the presets and the saved views.
## Game.settings is the one source: the menu and F10 write it, the island applies it to the ChaseCamera every frame (live preview).
## Defaults: the camera stays where the player puts it (owner 2026-11-25); every other value is today's. `returns` keeps the old behaviour.

const FOLLOWS := ["returns", "stays", "running"]       # index = ChaseCamera.FOLLOW_*
## key -> [default, min, max, step] for the sliders
const SLIDERS := {
	"camera/distance": [1.0, 0.5, 2.5, 0.05],
	"camera/height": [0.0, -10.0, 30.0, 1.0],
	"camera/tilt": [0.0, 0.0, 25.0, 1.0],
	"camera/fov": [48.0, 40.0, 90.0, 1.0],
	"camera/side": [0.0, -1.0, 1.0, 0.05],
	"camera/smooth": [1.0, 0.5, 3.0, 0.05],
	"camera/sensitivity": [1.0, 0.4, 2.5, 0.05],
}
const DEFAULTS := {"camera/follow": "stays", "camera/keep_angle": false, "camera/invert_y": false, "camera/lock": true}
const SLOTS := 3
const LOOK_KEYS := ["camera/distance", "camera/height", "camera/tilt", "camera/fov", "camera/side", "camera/keep_angle"]

## The default entries to merge into Game.settings.
static func defaults() -> Dictionary:
	var d := DEFAULTS.duplicate()
	for k in SLIDERS:
		d[k] = SLIDERS[k][0]
	for i in SLOTS:
		d["camera/view%d" % (i + 1)] = {}
	return d

static func _num(s: Dictionary, key: String) -> float:
	var r: Array = SLIDERS[key]
	return clampf(float(s.get(key, r[0])), float(r[1]), float(r[2]))

## Settings -> camera. Cheap: called every frame.
static func apply(chase, s: Dictionary) -> void:
	var f := FOLLOWS.find(str(s.get("camera/follow", "stays")))
	chase.follow_mode = maxi(f, 0)
	chase.free_orbit = bool(s.get("camera/free_orbit", false))
	chase.dist_mul = _num(s, "camera/distance")
	chase.height_deg = _num(s, "camera/height")
	chase.tilt_deg = _num(s, "camera/tilt")
	chase.fov_base = _num(s, "camera/fov")
	chase.side = _num(s, "camera/side")
	chase.turn_smooth = _num(s, "camera/smooth")
	chase.sensitivity = _num(s, "camera/sensitivity")
	chase.keep_angle = bool(s.get("camera/keep_angle", false))
	chase.invert_y = bool(s.get("camera/invert_y", false))
	chase.lock_on = bool(s.get("camera/lock", true))         # faceoff-4: a fight puts the view behind the player on the foe line

## Preset values: "close" is today's view, "landscape" is farther, low, the creature in the lower third, the horizon about the upper third.
static func preset(name: String) -> Dictionary:
	var v := {"camera/distance": 1.0, "camera/height": 0.0, "camera/tilt": 0.0, "camera/fov": 48.0, "camera/side": 0.0, "camera/keep_angle": false, "z": 0.0}
	if name == "landscape":
		v["camera/distance"] = 1.3       # the chase view's creature already sits low in the frame (aim 1.5 body heights up); a lower angle puts the horizon in the upper third
		v["camera/height"] = -4.0
		v["camera/fov"] = 60.0
		v["z"] = 0.15
	return v

## Write a preset (or a saved view's look values) into the settings and the camera; the zoom is a cut (a keyboard action never animates).
static func apply_look(chase, s: Dictionary, v: Dictionary) -> void:
	for k in LOOK_KEYS:
		if v.has(k):
			s[k] = v[k]
	apply(chase, s)
	if v.has("z"):
		chase.set_zoom(float(v.z), true)
		chase.cut()

static func use_preset(chase, s: Dictionary, name: String) -> void:
	chase.reset_behind()
	apply_look(chase, s, preset(name))

## Reset: today's camera, follow mode and input too.
static func reset(chase, s: Dictionary) -> void:
	for k in DEFAULTS:
		s[k] = DEFAULTS[k]
	for k in SLIDERS:
		s[k] = SLIDERS[k][0]
	use_preset(chase, s, "close")

static func save_view(chase, s: Dictionary, slot: int) -> void:
	var v: Dictionary = chase.view_state()
	for k in LOOK_KEYS:
		v[k] = s.get(k, SLIDERS[k][0] if SLIDERS.has(k) else false)
	s["camera/view%d" % slot] = v

static func has_view(s: Dictionary, slot: int) -> bool:
	var v = s.get("camera/view%d" % slot, {})
	return v is Dictionary and not v.is_empty()

static func recall_view(chase, s: Dictionary, slot: int) -> bool:
	if not has_view(s, slot):
		return false
	var v: Dictionary = s["camera/view%d" % slot]
	apply_look(chase, s, v)
	chase.apply_view(v)
	return true
