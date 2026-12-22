extends RefCounted
## A tail made of extra spine nodes BEHIND the body (A254 follow-up, owner 2026-12-22: Espinodo, "perhaps tail longer, so that the mazo
## makes more sense"). The body's own proportions must not read the tail as body: the locomotion regions, the foot size and the part
## proportions measure the body as if the tail nodes were not there. Selected by creature name. Look only.

const EXTRA := {"Espinodo": 2, "Espinodo jabalí": 2}   ## tail nodes prepended to the 7 of the body
const BODY_NODES := 7

static func nodes_of(genome: Dictionary) -> int:
	var k: int = EXTRA.get(str(genome.get("name", "")), 0)
	return k if genome.get("nodes", []).size() == BODY_NODES + k else 0

## The nodes of the body without the tail: what the size measure reads, so a longer tail does not change a creature's radius.
static func core_nodes(genome: Dictionary) -> Variant:
	var nodes = genome.get("nodes")
	return nodes.slice(nodes_of(genome)) if typeof(nodes) == TYPE_ARRAY else nodes

## Spine parameter of the body without the tail (negative inside the tail). `ns`, `nc`: Creature.NS, Creature.NC.
static func body_t(t: float, k: int, ns: int, nc: int) -> float:
	if k == 0:
		return t
	var nsp := ns - 2 * nc
	var u := (t * (ns - 1) - nc) / (nsp - 1)
	var u_body := (u * (BODY_NODES - 1 + k) - k) / (BODY_NODES - 1)
	return (nc + (nsp - 1) * u_body) / (ns - 1)

## First ring of the body (0 without a tail): the body's length is measured from here.
static func first_ring(k: int, ns: int, nc: int) -> int:
	return 0 if k == 0 else int(round(nc + (ns - 2 * nc - 1) * float(k) / (BODY_NODES - 1 + k)))
