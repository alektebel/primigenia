# Brief: a galaxy of our own on the start screen (trial, owner picks)

Owner, 2026-12-24: "tenemos una galaxia tambien en arte de descargas que igual podemos usarla para la pantalla inicial". The only galaxy among the references is a video of someone else's three.js galaxy. It is a feel reference only: no frame, texture or code of it enters the repo or any page.

Tracker test: ALPHA-PLAY. Pillar: VISION 4, "Exploration pulls you": the start screen says there is a whole world, somewhere in a much larger place.
Branch `art/start-galaxy`, from `integration/alpha-candidate-5`.

## Decisions respected
A106 (planet, copper accent, galaxy opening kept), A109/A111 (the rotating planet as approved), A256 (no new on-screen text). A190 (world behind the menu) is not built and is not touched. The default stays today's screen; the variants are off until chosen.

## What the reference does well (words only)
Arms wound a bit over one turn, made of grain (thousands of separate points), not a painted texture; a warm, over-bright core with a soft glow; cool blue clouds of haze along the arms, fading to the rim; point size falls with distance from the camera, with a few large near stars; darker gaps between arms; tilted near edge-on it keeps a thickness and a thin halo, which gives depth; it turns slowly.

## Build
2D, on the canvas, not in a 3D scene: two MultiMeshes (additive light, then dust mixed over it) projected in the vertex shader. No texture, no environment, no tone map, so Compatibility and Forward+ draw the same numbers. Fixed seed. Colours from `ui/palette.gd`. Turn: 300 s. Pointer parallax up to 10 px, ease-out. Reduced motion: still. Quality low: still.

Variants (`CPORE_GALAXY=a|b|c`, `--galaxy=a|b|c` in debug builds, `[game] galaxy` in settings.cfg; key G on the menu in dev builds):
- a: small and far, half behind the planet's limb.
- b: large, near edge-on, across the top.
- c: opens on the galaxy and eases to the planet in 2.2 s, once per launch, any press ends it at once; rests as a. Replaces the 4.2 s opening in this variant only.

## Numbers that prove it
- Contrast of every menu word against the brightest pixel behind it: at least 4.5:1, over a full turn, 1280x720 and 1920x1080.
- Particles per tier and draw calls; frame time in software GL, off against a, b, c.
- `test_start_screen.gd` and `start_screen_gl_test.gd` still pass.

## Owner evidence
`build/parts-review/pantalla-inicial/index.html`: today | a | b | c, stills at both sizes and a 10 s clip each. JPG stills also in `docs/evidence/start-galaxy/`.
