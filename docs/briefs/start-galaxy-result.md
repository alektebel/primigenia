# start-galaxy: result

Branch `art/start-galaxy` (from `integration/alpha-candidate-5`). Brief: `start-galaxy.md`. Tracker: ALPHA-PLAY. Owner page: `build/parts-review/pantalla-inicial/index.html` (today | a | b | c, stills at 1280x720 and 1920x1080, 10 s clips; not committed). Stills also in `docs/evidence/start-galaxy/`.

**Pick: c.** It shows the galaxy large once, in 2.2 s, then leaves the screen as calm as a (small galaxy half behind the limb, "where this world is"). b is the weakest: the planet covers most of the sky it wants, so what is left reads as a bright lamp beside the title rather than a galaxy.

**To know first:** today's screen already opens on a galaxy (the 4.2 s opening, A106: a smooth two-armed one). It plays once per launch and then the galaxy is gone. The new one is made of grain, has dust lanes and can stay. The default is still today's screen.

## Try it
`CPORE_GALAXY=a|b|c` (any build), `--galaxy=a|b|c` (debug builds), or `galaxy="c"` under `[game]` in settings.cfg; on the menu in a dev build, key G cycles off, a, b, c.

- a and b: today's opening still plays; the new galaxy arrives as the old one leaves (the a and b clips show the resting screen only).
- c: replaces the opening. Any key or button ends it in the same frame. Not replayed on returning from a game. No new text (today's "press to skip" line is not shown in c).

## Contrast (worst word against the brightest pixel behind it)
24 angles of a full turn and three pointer positions; WCAG AA asks 4.5.

| Word | today 1080p | a, c 720p / 1080p | b 720p / 1080p |
|---|---|---|---|
| Primigenia | 17.7 | 16.5 / 16.2 | 7.2 / 7.4 |
| Criatura | 17.7 | 17.5 / 17.4 | 8.7 / 9.2 |
| Continuar (copper, the lowest) | 8.8 | 8.8 / 8.8 | 5.9 / 6.0 |
| Empezar | 13.5 | 13.2 / 12.8 | 10.2 / 10.3 |
| Creador | 13.5 | 13.4 / 13.2 | 11.3 / 11.2 |
| Salir | 13.5 | 13.5 / 13.5 | 13.5 / 13.5 |

To hold this the sky is dimmed behind the text column (to 16 % in a and c, 15 % in b). That dimming is a large part of why b is weak. c's words only appear in the last 0.25 s of the move, and were measured at rest. The version label (bottom right, on the planet) was not measured: the sky is never drawn there.

## Cost
Two draw calls added (11 -> 13 on light, 13 -> 15 on the others). No texture, no 3D scene. Per pixel drawn: one `exp`, two `smoothstep`, one `length`.

| Tier | Points (a or b) | Fill, a at 720p | Fill, b at 720p |
|---|---|---|---|
| light (quality low) | 6 717 | 0.3 screens | 4.6 screens |
| medium (integrated graphics on auto) | 10 217 | 0.3 screens | 4.9 screens |
| high | 17 017 | 0.4 screens | 5.6 screens |

Fill is the sum of the point quads before clipping and before the planet mask, so it is an upper estimate. c costs like a at rest, up to about b's figure during its 2.2 s.

**Frame time: not known.** Software GL on a machine at load 75 to 130. Interleaved off | a | b, five rounds, median ratio to the "off" block beside it:

| Tier | a | b |
|---|---|---|
| light | 1.91 (0.53 to 2.35) | 2.58 (0.65 to 5.16) |
| medium | 0.99 (0.77 to 1.59) | 1.18 (1.04 to 1.63) |
| high | 1.13 (0.83 to 1.67) | 1.40 (0.85 to 2.12) |

The spreads cross 1, so only "b costs more than a" is worth reading. On light the planet stops rendering when idle, so the sky (still, but redrawn every frame) is a much larger share of that screen's work. If c or a is chosen nothing more is needed; if b, render it once into a viewport on light.

## Same on both renderers, by reading
Everything is `canvas_item` 2D: no `Environment`, tone map, texture decode or 3D blending, which are the differences `valley-look-result.md` found. `rendering/viewport/hdr_2d` is not set, so 2D blends in sRGB on both. Not seen on Forward+.

## Differs from the reference on purpose
- Flat points projected in 2D, not a 3D scene: cheap, and the same on both renderers.
- Palette colours (ochre and bone core, mist and dusk arms), not its saturated blue and white.
- No bloom; the glow is layered soft points.
- Much less depth: the tilt has a thickness and a near side, but the camera never flies among the stars. Only two arms.
- Smaller and dimmer: the planet and the words are the subject.

## Choices made without asking
- c eases in and out (a camera move), where the UI rule says ease-out.
- c waits for the planet to load before its clock starts.
- Turn 300 s and parallax 10 px: starting values, to judge on the clips. The galaxy shifts with the pointer; the planet does not.
- `quality low` and reduced motion: the galaxy is still. Reduced motion also skips c's move.

## Tests
| Test | Result |
|---|---|
| `test_galaxy_sky.gd` (new, headless) | 19 checks, 0 failures |
| `test_start_screen.gd` | 47 checks, 0 failures |
| `start_screen_gl_test.gd` (variants off) | 20 checks, 0 failures |

The full game suites were not run: only start-screen files changed (`start_screen.gd` plus new files).

## Not verified
Nothing on a real GPU; nothing on Forward+; frame time; the parallax with a real mouse; G and the skip with a real keyboard or gamepad (tests push events); 21:9 and 4:3 with a variant on; the sound was off.
