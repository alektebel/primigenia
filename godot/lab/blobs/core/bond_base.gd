extends RefCounted
## The base of every bonding style (bonds/<id>.gd extends it). Not a plug-in itself. A bonding style turns what the player does near a wild blob
## into trust (0..100); at 100 the blob becomes a friend. `bc` is the controller (core/bonding.gd, `sim.bonding`), `att` the running attempt
## (a Dictionary the style may fill: trust, t (seconds since J), misses, plus its own fields), `w` the wild blob.
## Override only what differs. The numbers go in data/tunables/<id>.json as "<id>.<name>".

var id := ""                       # set by the registry from the file name

func title() -> String:
	return id

## The one line shown on screen for the whole style. Keep it under about 150 characters: the owner has two minutes.
func line() -> String:
	return ""

func help() -> Array:
	return []

## Keys the style takes while it is on ("1", "2", "q", "e", "l", "space"...). `att` is {} when no attempt runs. Taken keys do not reach the fight controls.
func claims(_bc, _att: Dictionary, _key: String) -> bool:
	return false

## A key it claimed. `stamp` is the time of the press in the attempt's clock (att.t units, fractions of a tick included).
func key(_bc, _att: Dictionary, _w, _key: String, _stamp: float) -> void:
	pass

## A bonding attempt starts (J, or auto_start). Set up att fields here.
func begin(_bc, _att: Dictionary, _w) -> void:
	pass

## Every tick while the attempt runs (after att.t advanced). Raise or lower trust with bc.add_trust(att, delta), end with bc.finish("gave_up", why).
func update(_bc, _att: Dictionary, _w, _dt: float) -> void:
	pass

## The controls of the wild blob during the attempt (the dictionary a foe brain returns), or null to let its own brain act.
func wild_ctrl(_bc, _att: Dictionary, _w, _dt: float) -> Variant:
	return null

## Should an attempt start by itself when the player is near this wild blob (no J)?
func auto_start(_bc, _w) -> bool:
	return false

## A hit of the player or a friend on the wild blob during the attempt. true = the style takes it (play-fight); false = the blob turns hostile.
func on_hit(_bc, _att: Dictionary, _w, _hit: Dictionary) -> bool:
	return false

## Every hit between two blobs while an attempt runs (before on_hit). Play-fight uses it to take the damage back.
func on_any_hit(_bc, _att: Dictionary, _hit: Dictionary) -> void:
	pass

## 1 when a blob that gives up turns hostile (the style's `<id>.hostile` tunable), 0 when it walks away.
func hostile_on_give_up(bc) -> bool:
	return bc.sim.tuning.get_i("%s.hostile" % id) == 1

## What the bond HUD draws for this style. `h` is the bond HUD helper (view/bond_hud.gd): h.text(), h.panel(), h.rect(), h.size, h.bar().
func draw(_h, _bc, _att: Dictionary, _w) -> void:
	pass

## One short status line for the HUD block (what to do right now).
func status(_bc, _att: Dictionary, _w) -> String:
	return ""

## True when a left click on a calm wild blob (or a yielded foe) greets it with this style (the mouse styles: copy, gift).
func greets(_bc) -> bool:
	return false

## What a click on creature `w` does: "walk" (the blob walks to greet_m of it, then the attempt starts), "start" (the attempt starts at once), "" (nothing).
func greet(_bc, _w) -> String:
	return "walk"

## How near (surface gap, metres) the blob must be for a greeting to start the attempt.
func greet_m(_bc) -> float:
	return 4.5

## The gait of a click-move with `remaining` metres to go while this style is on (0 walk, 1 run, 2 sprint); -1 keeps the pointer's own.
func click_gait(_bc, _att: Dictionary, _remaining: float) -> int:
	return -1

## Rings and lines on the ground for the 3D view (`view._ring(c, r, col, w)`, `view._ribbon(pts, col, w, closed, dy)`). `w` is the creature of the attempt or the nearest wild one.
func ground(_view, _bc, _att: Dictionary, _w) -> void:
	pass

## Every tick while the style is on, attempt or not (the gift keeps its fruit here).
func tick(_bc, _dt: float) -> void:
	pass

## The player's left click `dn` ({pos, pick}) of this tick, before the pointer sees it. true = the style used it (the blob does not also walk there).
func clicks(_bc, _c: Dictionary, _dn) -> bool:
	return false

## A 0..1 fear meter shown over the creature during an attempt (0 calm, 1 scared); -1 = no meter.
func meter(_bc, _att: Dictionary, _w) -> float:
	return -1.0
