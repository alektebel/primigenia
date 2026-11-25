extends RefCounted
## Shared geometry of the start-screen planet (docs/briefs/start-page-spec.md s2.2 and s3).
## Used by the bake (to place fires and towns), the planet script (orientation) and the grey test (night zone).

const HOME_LAT := 18.0           # degrees north, the gulf (spec s3)
const HOME_LON := -71.0         # degrees east: the east coast of the main continent at 18 N (bay centre = largest islet)
const SEA := 0.492               # demo sea level; stored as 0.5 in planet_geo.png
const SUN_ELEVATION := 30.0
# Sun azimuth (degrees from the view axis towards screen right), one key per epoch. Spec start values 52 68 56 48 42 36;
# tuned in step 1 so the night shares of spec s2.1 hold (see docs/evidence/godot/start-planet/numbers.txt).
const SUN_AZ_KEYS := [83.8, 57.5, 64.2, 73.4, 81.0, 90.3]   # round 4 (A110): solved by tune_sun.gd for the lit shares of the brief
const TILT_DEG := 16.0           # north pole towards the camera (round 1: 24; 16 puts home at 0.636 h, see numbers.txt)
const ROLL_DEG := 20.0           # and to the left
const SPIN_PERIOD := 210.0       # seconds for one full turn, west to east (A109: 180-240 s, picked by eye; 1.71 degrees/s)
# Disc on screen as fractions of the viewport (1280x720: centre (1024,432), radius 533)
const CENTER_FRAC := Vector2(0.8, 0.6)
const RADIUS_FRAC := 0.74        # of the viewport height (D5)
const HOME_SCREEN_FRAC := Vector2(0.69, 0.636)   # x is solved; y follows from the axis (round 2 option C)

static func sun_az(e: float) -> float:
	e = clampf(e, 0.0, 5.0)
	var i := mini(int(floor(e)), 4)
	return lerpf(SUN_AZ_KEYS[i], SUN_AZ_KEYS[i + 1], e - float(i))

## Sun direction in view space (x right, y up, z towards the camera).
static func sun_view(e: float) -> Vector3:
	var az := deg_to_rad(sun_az(e))
	var el := deg_to_rad(SUN_ELEVATION)
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)).normalized()

static func dir_of(lat_deg: float, lon_deg: float) -> Vector3:
	var la := deg_to_rad(lat_deg)
	var lo := deg_to_rad(lon_deg)
	return Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))

## Object to view basis: roll about Z, tilt about X, then turn about the pole by lon_off degrees.
static func basis_of(lon_off_deg: float, tilt_deg: float = TILT_DEG, roll_deg: float = ROLL_DEG) -> Basis:
	return Basis(Vector3.BACK, deg_to_rad(roll_deg)) * Basis(Vector3.RIGHT, deg_to_rad(tilt_deg)) * Basis(Vector3.UP, deg_to_rad(lon_off_deg))

## Home cannot sit at both x = 0.69 w and y = 0.50 h while the pole is tilted 24 degrees (see docs/evidence/godot/start-planet/numbers.txt):
## the spec's axis wins (so the ice cap stays in frame) and only x is matched; home lands lower (about y = 0.70 h).
## Returns {tilt, lon0}: the turn about the pole that puts home at the home screen x at rest.
static func solve_home(h: Vector3) -> Dictionary:
	var r_px := RADIUS_FRAC * 720.0
	var target_x := (HOME_SCREEN_FRAC.x - CENTER_FRAC.x) * 1280.0 / r_px
	var best := {"tilt": TILT_DEG, "lon0": 0.0, "err": 9.0}
	for k in range(-18000, 18001):
		var a := float(k) * 0.01
		var v := basis_of(a) * h
		var ex := absf(v.x - target_x)
		if v.z > 0.3 and ex < best.err:
			best = {"tilt": TILT_DEG, "lon0": a, "err": ex}
	return best
