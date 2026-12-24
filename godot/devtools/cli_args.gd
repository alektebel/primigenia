extends RefCounted
## The command-line flags of this run (ALPHA-2). Static only; no autoload names here so ui/ and game/ scripts can preload it.

## Command-line flags a release build still honours after "--" (A240, ALPHA-2); every other flag is dropped.
const RELEASE_ARGS := ["--ship-check", "--menu", "--classic-menu", "--pointer", "--duel", "--grey", "--bench", "--bench-light", "--bench-medium", "--bench-high"]

## The user args of this run. In a release export only RELEASE_ARGS survive: --dev, --fast, --arena, --blob-lab,
## --play, --agent, --scenario, --cell, --zoo-case, --genome and the rest are ignored. Editor and debug runs see all of them.
static func user_args(debug_build: bool = OS.is_debug_build(), args: PackedStringArray = OS.get_cmdline_user_args()) -> PackedStringArray:
	if debug_build:
		return args
	var out := PackedStringArray()
	for a in args:
		if a in RELEASE_ARGS:
			out.append(a)
	return out
