# Forest layers lab (A121, A157, A161)

Standalone Godot project (no C extension, no autoloads, no import cache). Analytic fixed-seed world (`fl_world.gd`, seed 1121): 60 x 60 m meadow patch at the origin,
a stream along its east edge, forest wall at ~47 m, hills, ridge at 1.5-3 km. It is NOT the Star massif terrain (the extension is not built in this worktree);
its rule fields (slope, moisture, distance to water, light gaps) are the ones to feed from the real fields later.

Looks (`fl_looks.gd`): `meadow` (eye 0.8 m / 3 m), `air` (150 / 220 / 300 m), `night` (ridge). Modes: `layers` (rule-based layers) and `today` (canopy + grass only, a proxy for today's flora).

Software GL stills / timings (layout only, not the final look):
    godot/labs/forest_layers/run.sh <meadow|air|night> <layers|today> <out dir> [shot ids]      # RES=1280x720 optional
    SCRIPT=fl_move.gd godot/labs/forest_layers/run.sh <meadow|air> <layers|today> <out dir>     # 10 s move, frame-diff spike test
    python3 -I godot/labs/forest_layers/tools/hist_compare.py <evidence> <refs> <metrics.json> <compare dir>

RTX tier (Forward+, SDFGI + volumetric fog + SSAO/SSIL + glow + AgX + aerial haze; UNTESTED, agents have no Vulkan driver; set up in `fl_scene.gd::_rtx_environment`):
    godot --path godot/labs/forest_layers --rendering-method forward_plus --scene res://fl_play.tscn   # fl_play.gd is not written yet: use the --script driver below
    godot --path godot/labs/forest_layers --rendering-method forward_plus --script res://fl_shoot.gd -- meadow layers /tmp/out   # on the owner's machine, with a window
Shaders switch on `RENDERER_COMPATIBILITY`: Forward+ outputs plain albedo and lets the engine light it (`FL_OUT` in `shaders/fl_look.gdshaderinc`).
