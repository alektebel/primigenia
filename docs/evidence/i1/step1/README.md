# I1-1 step evidence (software GL, 640x360, agents only; not the look verdict)

Stills from `godot/devtools/tools/i1_stills.gd` (fixed cameras at nest, pass, ledge; seed 1 greybox valley).
- `baseline-before-i1-*`: Compatibility, grey valley, before any I1-1 change (the first run of the tool).
- `light-grey-today-*`: Compatibility, grey valley, after steps 1-6. Light tier unchanged: pixels outside the noise floor of the sky
  (clouds and birds move between two runs of the same build; two baseline runs differ in 4,240 to 110,000 px, all in sky/UI rows) are identical;
  on the ledge view the terrain rows (y >= 250) differ in 3 px of 226,160.
- `light-dressed-selflit-*`: Compatibility, `valley/look=dressed` (the new default): today's self-lit terrain materials.
- `lit-compat-CPORE_LIT1-dressed-*`: Compatibility with `CPORE_LIT=1`: the engine-lit path (`terrain_lit.gdshader`, sky ambient, AgX, fog) laid out
  on software GL. Layout only. Forward+ (SDFGI, volumetric fog, SSAO, glow, SSR) was NOT seen.
- `bench-smoke-software-gl.txt`, `bench-smoke-dressed-ablate.md`: bench smoke (0.5 s per spot, one frame each: the timings mean nothing on software GL;
  GPU/CPU ms read 0 or the whole frame there). In Compatibility the ablation skips ssao/sdfgi/vfog/glow (already off) and measures shadows and grass.
