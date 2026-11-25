extends RefCounted
## What the player's body does while C runs the dig order (docs/briefs/dig-look.md). Presentation only: C keeps the dig, its ~2 s and
## the hole; this reads ctx.dig = {on, t, ticks} and bends the locomotion pose after the action layer and before the rig is written:
## the body lowers and pitches, forelegs (or the hind legs, or the mouth on a body without legs to spare) rake the ground, soil flies.
## Three versions behind the F10 option "dig" (devtools/tuning/option_defs.gd); the owner picks, none is final (D-06 stays open):
##   A  alternate rake   forelegs claw one after the other, steady pace, small nod
##   B  double scoop     both forelegs scoop together, the body rocks and the head goes deep, a burst of soil per stroke
##   C  dog kick         forelegs braced, body low and wiggling, the hind legs kick the soil out behind, fast
## Start and stop: k eases 0..1 over START s when C starts the dig and back over STOP s when it ends or is cancelled; nothing is touched
## at k = 0, and the stroke phase restarts from the pose of rest each time.

const VERSIONS := ["A rake", "B scoop", "C kick"]
static var version := "A rake"
## Where the soil leaves this frame, for dig_site.gd: {on, pos (world), dir (unit, world), power, size}. One per creature (instance
## state); only the player's driver gets ctx.dig (island.gd), so only it ever creates one. `source()` is the instance that is digging now
## (a weak reference: a freed driver or a scene change leaves nothing behind), and it is cleared the moment the dig eases out.
var kick := {"on": false, "pos": Vector3.ZERO, "dir": Vector3.UP, "power": 1.0, "size": 1.0}
static var _src: WeakRef = null

static func source():
	var o = _src.get_ref() if _src != null else null
	return o if o != null and o.kick.on else null

func _set_source(on: bool) -> void:
	var cur = _src.get_ref() if _src != null else null
	if on:
		_src = weakref(self)
	elif cur == self:
		_src = null

const START := 0.25
const STOP := 0.3
const PARAMS := {
	"A": {"who": "front", "sync": false, "hz": 1.8, "drop": 0.14, "pitch": 0.10, "sway": 0.0, "roll": 0.0, "fwd": 0.50, "back": 0.45, "lift": 0.35, "nod": 0.25, "power": 1.0},
	"B": {"who": "front", "sync": true, "hz": 1.1, "drop": 0.14, "pitch": 0.14, "sway": 0.07, "roll": 0.0, "fwd": 0.75, "back": 0.60, "lift": 0.50, "nod": 0.6, "power": 1.8},
	"C": {"who": "hind", "sync": false, "hz": 3.0, "drop": 0.17, "pitch": 0.10, "sway": 0.0, "roll": 0.05, "fwd": 0.12, "back": 0.85, "lift": 0.45, "nod": 0.35, "power": 1.4},
}
const MAX_NOD := 0.8
## How far a leg may fold or reach, as shares of ITS OWN length (upper + lower): the hip-to-ankle distance stays between FOLD_MIN and
## REACH_MAX, and the ankle stays at least BELOW_MIN below the hip, so no knee is pushed up past the spine or into the trunk. The crouch
## is the share P.drop of the SHORTEST leg and never lower than the fold limit lets every leg go (starter B has fore and hind legs of
## very different length: a mean length folded the hind legs under the body and threw the fore knees over the back).
const FOLD_MIN := 0.7
const REACH_MAX := 0.97
const BELOW_MIN := 0.7
const STROKE := 0.6                  # share of the cycle the paw is on the ground, pulling

var k := 0.0
var t := 0.0
var _front := []                     # leg indices (in the described legs) of the foreleg pair
var _hind := []
var _sig := -1
var _hip_off := []                  # per described leg: where the rig's hip really is (spine bend, girdle) minus root * described hip, taken as the dig starts

static func key() -> String:
	return String(version).left(1)

func active() -> bool:
	return k > 0.0

func _legs_of(desc: Dictionary) -> void:
	var legs: Array = desc.get("legs", [])
	if _sig == legs.size():
		return
	_sig = legs.size()
	_front = []
	_hind = []
	if legs.size() < 4:
		return                       # a biped keeps its legs under it: the mouth digs
	var zs := []
	for l in legs:
		zs.append(float((l.hip as Vector3).z))
	var zmax: float = zs.max()
	var zmin: float = zs.min()
	if zmax - zmin < 0.05:
		return
	for side in [1, -1]:
		var f := -1
		var h := -1
		for j in legs.size():
			if int(legs[j].side) != side:
				continue
			if f < 0 or zs[j] > zs[f]:
				f = j
			if h < 0 or zs[j] < zs[h]:
				h = j
		if f >= 0:
			_front.append(f)
		if h >= 0:
			_hind.append(h)

## pose: LocoController.pose (edited in place); layer: the action layer (or null); ground: func(x, z) -> y.
func apply(pose: Dictionary, desc: Dictionary, ground: Callable, layer, dt: float, dig: Dictionary, body = null) -> void:
	var on := bool(dig.get("on", false))
	if on:
		k = minf(1.0, k + dt / START)
	else:
		k = maxf(0.0, k - dt / STOP)
	if k <= 0.0:
		t = 0.0
		_hip_off = []
		kick.on = false
		_set_source(false)
		return
	if desc.has("radial") or not pose.has("root") or not pose.has("feet"):
		kick.on = false
		_set_source(false)
		return
	t += dt
	var e := 1.0 - (1.0 - k) * (1.0 - k)                      # ease-out
	var P: Dictionary = PARAMS[key()]
	_legs_of(desc)
	var legs: Array = desc.get("legs", [])
	var root: Transform3D = pose.root
	var fwd := Vector3(root.basis.z.x, 0.0, root.basis.z.z).normalized()
	var raking: Array = _front if P.who == "front" else _hind
	var has_legs := not raking.is_empty()
	var ref := 0.0                                            # a leg length: the scale of the motion
	for l in legs:
		ref += float(l.upper) + float(l.lower)
	ref = ref / maxf(1.0, float(legs.size())) if not legs.is_empty() else 0.25
	var ph := t * float(P.hz)
	# --- the body: lower, pitch the nose down, rock with the stroke ---
	var mouth_only := not has_legs
	var lmin := 1e9
	for l in legs:
		lmin = minf(lmin, float(l.upper) + float(l.lower))
	var drop: float = float(P.drop) * (lmin if lmin < 1e8 else ref) * (0.6 if mouth_only else 1.0)
	var pmax: float = (float(P.pitch) + absf(float(P.sway))) * (0.8 if mouth_only else 1.0)       # the worst of the stroke: q must not flicker
	var pitch: float = (float(P.pitch) + float(P.sway) * sin(TAU * ph)) * (0.8 if mouth_only else 1.0)
	var roll: float = float(P.roll) * sin(TAU * ph * 0.5)
	# the crouch, the nose-down pitch and the roll are scaled together until no leg is folded past FOLD_MIN of its own length with its
	# foot where the controller planted it (the pitch lowers a front hip by z * sin(pitch) on top of the crouch)
	var hips0 := PackedVector3Array()                        # the hips from the body description (rest space) through the root: the controller's own list can lag the root
	if _hip_off.size() != legs.size():
		_hip_off = []
		for j in legs.size():
			var off := Vector3.ZERO
			if body != null and j < desc.get("leg_ids", []).size():
				var rl = body.legs[desc.leg_ids[j]]
				off = (body.global_transform * (rl.hip as Vector3)) - root * (legs[j].hip as Vector3)
			_hip_off.append(off)
	for j in legs.size():
		hips0.append(root * (legs[j].hip as Vector3) + (_hip_off[j] as Vector3))
	var q := 1.0
	for it in 14:
		var rb := root.basis * Basis(Vector3.RIGHT, pmax * e * q) * Basis(Vector3.BACK, float(P.roll) * e * q)
		var rt := Transform3D(rb, root.origin - Vector3.UP * drop * e * q)
		var to_n := rt * root.affine_inverse()
		var fits := true
		for j in mini(legs.size(), hips0.size()):
			var lj: float = float(legs[j].upper) + float(legs[j].lower)
			var dn: float = ((to_n * hips0[j]) - (pose.feet[j] as Vector3)).length()
			if dn < FOLD_MIN * lj and dn < (hips0[j] - (pose.feet[j] as Vector3)).length():
				fits = false
				break
		if fits:
			break
		q *= 0.8
	if q < 0.2:
		q = 0.0
	drop *= q
	pitch *= q
	roll *= q
	var b := root.basis * Basis(Vector3.RIGHT, pitch * e) * Basis(Vector3.BACK, roll * e)
	var o := root.origin - Vector3.UP * drop * e
	pose.root = Transform3D(b, o)
	# --- the paws ---
	var hips := hips0
	var to_new: Transform3D = pose.root * root.affine_inverse()      # the hips ride the new root
	var centre := Vector3.ZERO
	var n_in := 0
	for idx in raking.size():
		var j: int = raking[idx]
		var u := fposmod(ph + (0.0 if (P.sync or idx % 2 == 0) else 0.5), 1.0)
		var base: Vector3 = pose.feet[j]
		var gy: float = float(ground.call(base.x, base.z))
		var above := base.y - gy
		var lj: float = float(legs[j].upper) + float(legs[j].lower) if j < legs.size() else ref
		var off := 0.0
		var lift := 0.0
		var contact := true
		var sw := 0.0
		if u < STROKE:
			off = lerpf(float(P.fwd), -float(P.back), u / STROKE) * lj
		else:
			sw = (u - STROKE) / (1.0 - STROKE)
			off = lerpf(-float(P.back), float(P.fwd), sw) * lj
			lift = float(P.lift) * lj * sin(PI * sw)
			contact = false
		var tgt := base + fwd * off * e
		var hipn: Vector3 = to_new * hips[j] if j < hips.size() else Vector3(0, 1e9, 0)
		# how far under its hip the ankle may be: BELOW_MIN of the leg, but never more than the planted foot has on this ground (uphill the
		# hip is close to the ground and the planted foot itself is only so far below it)
		var need: float = minf(BELOW_MIN * lj, maxf(hipn.y - base.y, 0.0))
		if j < hips.size() and j < legs.size():
			for it in 5:                                          # the ground in front rises toward the hip: shorten the stroke until it fits
				if float(ground.call(tgt.x, tgt.z)) + above <= hipn.y - need:
					break
				off *= 0.6
				tgt = base + fwd * off * e
		tgt.y = float(ground.call(tgt.x, tgt.z)) + above + lift * e
		if j < hips.size() and j < legs.size():              # stay inside the leg's own range: not folded up, not overstretched, below the hip
			var floor_y: float = float(ground.call(tgt.x, tgt.z)) + above
			tgt.y = maxf(minf(tgt.y, hipn.y - need), floor_y)
			var d: Vector3 = tgt - hipn
			var dl := d.length()
			if dl > REACH_MAX * lj:
				tgt = hipn + d / dl * (REACH_MAX * lj)
			elif dl < FOLD_MIN * lj and dl > 1e-5:
				tgt = hipn + d / dl * (FOLD_MIN * lj)
			tgt.y = maxf(tgt.y, floor_y)                      # and never into the ground
		pose.feet[j] = pose.feet[j].lerp(tgt, minf(1.0, e * 1.0))
		if k > 0.05 or on:
			pose.contact[j] = contact
			pose.swing_u[j] = sw
		if contact:
			centre += pose.feet[j]
			n_in += 1
	# --- the head: the mouth digs on a body with no forelegs, a nod on the others ---
	if layer != null and pose.has("act") and layer.map != null:
		var total: float = minf(float(P.nod) * (1.4 if mouth_only else 1.0), MAX_NOD) * e     # rad over the whole chain: the eat action's head dip is 0.85
		var nod: float = total * (0.55 + 0.45 * sin(TAU * ph * (1.0 if P.sync else 2.0) - 1.2))
		var hc: Array = layer.map.head_chain
		var arc: PackedFloat32Array = layer.map.head_arc
		var lim: PackedFloat32Array = layer.map.head_limit
		var wsum := 0.0
		for i in hc.size():
			wsum += 0.4 + 0.6 * (float(arc[i]) if i < arc.size() else 0.5)
		var dp = pose.act.bone_dp
		for i in hc.size():
			var bi: int = hc[i]
			var w := (0.4 + 0.6 * (float(arc[i]) if i < arc.size() else 0.5)) / maxf(wsum, 0.001)
			var add := nod * w
			if i < lim.size():
				add = clampf(add, -float(lim[i]), float(lim[i]))
			dp[bi] = float(dp[bi]) + add
		pose.act.bone_dp = dp
	# --- the soil ---
	var at := root.origin + fwd * 0.5 * ref
	if n_in > 0:
		at = centre / float(n_in)
	elif layer != null and layer._mouth_world != Vector3.ZERO:
		at = layer._mouth_world
	at.y = float(ground.call(at.x, at.z)) + 0.05
	kick.pos = at
	kick.dir = (-fwd * 0.8 + Vector3.UP * (0.35 if mouth_only else 0.7)).normalized()
	kick.power = float(P.power)
	kick.size = clampf(ref / 0.7, 0.3, 1.5)
	kick.on = k > 0.3
	_set_source(kick.on)
