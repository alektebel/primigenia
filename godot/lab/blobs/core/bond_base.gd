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
