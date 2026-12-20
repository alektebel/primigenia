extends "res://lab/blobs/core/style_base.gd"
## melee: full movement control at all times. Press an attack: it snaps in the facing direction after a turn of up to melee.aim_turn_deg toward the
## nearest foe inside a cone (0 = no help). Avoid by moving. Space dashes (short, cooldown, invulnerable frames only if melee.dash_invuln = 1).

func title() -> String:
	return "melee: move freely, snap attacks, dash"

func help() -> Array:
	return ["WASD move (camera relative)   Shift sprint   Alt walk", "1-4 attack (aim help turns you up to N degrees toward a foe in front)",
			"Space dash (cooldown, no invulnerability unless tuned)", "Hit a foe by being in the shape when it turns red; avoid by moving out of it"]
