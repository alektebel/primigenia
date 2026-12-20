extends RefCounted
## One blob: a capsule with a nose. Plain fields, no node. The sim owns and steps it; the view draws it.

const PH_IDLE := 0
const PH_WINDUP := 1
const PH_ACTIVE := 2
const PH_RECOVERY := 3
const PHASE_NAMES := ["idle", "windup", "active", "recovery"]

var id := 0
var team := "foe"            # "player" (blue), "foe" (red), "friend" (green)
var name := ""
var size := "medium"         # small | medium | large
var r := 0.6                 # body radius, m
var size_k := 1.0            # speed factor of the size class (A39: sqrt of the radius ratio)
var hp := 100.0
var hp_max := 100.0
var stamina := 100.0
var since_spend := 99.0
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO  # the position one step ago (the view interpolates between the two)
var prev_yaw := 0.0
var draw_pos := Vector2.ZERO  # what is drawn this frame (set by the lab from prev/pos and the physics fraction)
var draw_yaw := 0.0
var vel := Vector2.ZERO
var kb := Vector2.ZERO       # pushback velocity (decays over kb_t)
var kb_t := 0.0
var yaw := 0.0               # atan2(x, z): facing = (sin, cos)
var ground_y := 0.0
var z := 0.0                 # height above the ground (m): flying, on a branch, on a wall. 0 = on the ground
var vz := 0.0                # vertical speed (m/s, up positive)
var mode = null              # this blob's own movement mode (a foe's), or null: the sim's mode (yours)
var ms := {}                 # the mode's memory (balance, flying, wall...)
var under := false           # underground (dig) or under water (swim): hidden from foes, cone and dash moves miss
var bank := 0.0              # roll in radians (view only)
var carried_by := -1         # blob id of a flyer that drags this one (swoop_grab)
var alive := true
var kit: Array = ["", "", "", ""]
var kit_id := ""
var brain = null             # a foes/<id>.gd instance, or null (the player's blob reads the keys)
var brain_id := ""
var brain_mem := {}          # the brain's own memory
var target := -1             # blob id of the lock / target, -1 none
var locked := false          # a style sets it while it holds the blob to a face-off / lock
var lock_lost := 0.0

# combat
var move := ""               # id of the move in progress, "" none
var mv := {}                 # the numbers of that move at the moment it started
var phase := PH_IDLE
var t := 0.0                 # seconds in the phase
var dir := Vector2(0, 1)     # direction fixed at the start of a dash or a dodge
var travelled := 0.0
var hit_set := {}            # blob ids hit by this use
var spawned := false         # the projectiles of this use are out
var cd := {}                 # move id -> seconds left
var stun := 0.0              # seconds (stun status)
var stagger := 0.0           # seconds (counter stagger)
var down := 0.0              # seconds (knockdown)
var slow := 0.0
var fear := 0.0
var fear_src := -1
var bleed := 0.0
var burn := 0.0
var status_src := -1
var dash_t := 0.0            # style dash (melee, softlock)
var dash_dir := Vector2.ZERO
var dash_cd := 0.0
var invuln := 0.0
var last_hit_age := 99.0     # seconds since this blob was hit (the duel's hurt retreat)
var retreat_t := 0.0
var retreat_dir := Vector2.ZERO
var pending_slot := -1       # the kit slot of a press that waits for range (target style) or for the blob to be free (-1: a move by id)
var pending := {}            # {id, dir}: that press
var pending_t := 0.0
var flash := 0.0             # white flash on a hit
var msg := ""                # short reason shown over the blob ("no stamina", "out of range")
var msg_t := 0.0
var rs := {}                 # memory of the experience rules (rules/<id>.gd): sprint stamina, latch, flee ... (reset with the fight)

# bonding (stage 3): a wild blob is a "foe" blob that does not fight until it turns hostile
var wild := false            # grey-green, wanders, can be bonded
var passive := false         # not an enemy of friends, not attacked by their brains: wild and calm, or yielding
var yielding := false        # a foe that stopped fighting under the yield health threshold
var mood := ""               # wild blobs: calm | wary | scared | angry (shown as a ring and one word)
var lift := 0.0              # visual only: metres the body is raised (a hop)
var squash := 1.0            # visual only: height factor of the body (a bow, a throat pulse)

# stats of the current fight
var dmg_dealt := 0.0
var hits_given := 0
var hits_taken := 0
var born := 0.0
var died_at := -1.0

## Body height in metres (the capsule).
func height() -> float:
	return maxf(1.9 * r / 0.6, r * 2.2)

func fwd() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))

func busy() -> bool:
	return move != "" or stun > 0.0 or stagger > 0.0 or down > 0.0 or dash_t > 0.0

func controllable() -> bool:
	return alive and stun <= 0.0 and stagger <= 0.0 and down <= 0.0

func say(text: String) -> void:
	msg = text
	msg_t = 0.9

func is_enemy_of(o) -> bool:
	return (team == "foe") != (o.team == "foe")

func color() -> Color:
	if wild and team == "foe":
		return Color(0.55, 0.64, 0.5)
	match team:
		"player": return Color(0.25, 0.45, 0.95)
		"friend": return Color(0.3, 0.8, 0.4)
	return Color(0.9, 0.25, 0.25)
