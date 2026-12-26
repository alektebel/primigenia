extends RefCounted
## What the player knows about each species (info card, A202/A204). One bit per fact, keyed by the species id.
## TODO(AT-3 part 2): this store is GDScript-side only. When the C fact-learning rules land (atlas 8.1: one C event per
## fact learned, journal storage from AT-1), replace `see`, `ate_near` and `weak_hit` by the C events and read the bits from
## the C journal; the card reads only `has()` and `mask()`, so nothing else changes. The thresholds below mirror the atlas
## starting values (seen: in view within 25 m for 1.5 s; temperament: within 20 m; diet: an eat event within 30 m).

const SEEN := 1
const DIET := 2
const TEMPER := 4
const WEAK := 8
const ALL := 15
const SEEN_M := 25.0
const SEEN_S := 1.5
const TEMPER_M := 20.0
const DIET_M := 30.0

var _mask := {}          # species id -> bits
var _watch := {}         # species id -> seconds in view within SEEN_M
var learned_log: Array = []   # [{species, fact}] in order: stands in for the C events until part 2

func mask(species: int) -> int:
	return int(_mask.get(species, 0))

func has(species: int, fact: int) -> bool:
	return (mask(species) & fact) != 0

func count(species: int) -> int:
	var n := 0
	for b in [SEEN, DIET, TEMPER, WEAK]:
		if has(species, b):
			n += 1
	return n

func understood(species: int) -> bool:
	return mask(species) & ALL == ALL

## Learn a fact once. True the first time only.
func learn(species: int, fact: int) -> bool:
	if species < 0 or has(species, fact):
		return false
	_mask[species] = mask(species) | fact
	learned_log.append({"species": species, "fact": fact})
	return true

func to_dict() -> Dictionary:
	return _mask.duplicate()

func from_dict(d: Dictionary) -> void:
	_mask = {}
	_watch = {}
	for k in d:
		_mask[int(k)] = int(d[k])

## The player sees a living creature of `species` at `dist` metres for `dt` seconds (call it every frame it is in view).
func see(species: int, dist: float, dt: float) -> void:
	if dist <= TEMPER_M:
		learn(species, TEMPER)
	if dist <= SEEN_M:
		_watch[species] = float(_watch.get(species, 0.0)) + dt
		if float(_watch[species]) >= SEEN_S:
			learn(species, SEEN)

## A creature of `species` was seen eating, `dist` metres from the player.
func ate_near(species: int, dist: float) -> void:
	if dist <= DIET_M:
		learn(species, DIET)

## First weak hit (or its readable cue, or a bonded packmate) teaches the weakness.
func weak_hit(species: int) -> void:
	learn(species, WEAK)

## Bonded and pack creatures are known through and through.
func befriended(species: int) -> void:
	learn(species, ALL)
