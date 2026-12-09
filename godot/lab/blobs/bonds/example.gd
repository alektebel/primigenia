extends "res://lab/blobs/core/bond_base.gd"
## A bonding style: the smallest one. Copy this file to bonds/<id>.gd, change title and line, and trust moves with whatever you decide.
## (It is skipped by N: a file whose id begins with "example" never shows in the cycle.)

func title() -> String:
	return "example: stand near it and trust grows"

func line() -> String:
	return "EXAMPLE: stay near the wild blob and trust rises slowly (no rules)."

func update(bc, att: Dictionary, w, dt: float) -> void:
	if bc.sim.gap(bc.sim.player, w) < 4.0:
		bc.add_trust(att, 4.0 * dt)
