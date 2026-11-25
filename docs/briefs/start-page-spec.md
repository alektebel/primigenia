# Start screen spec: one planet, six epochs, galaxy opening

For the Sonnet implementer. Godot 4.7, gl_compatibility, base 1280x720. Art direction: Fable (writes no project code).
Sources: `docs/briefs/start-page.md` (owner prompt, bans, acceptance), DESIGN A36, A98 (4), A106, W9, `docs/godot/UI-DIEGETIC.md` s2,
RESOURCES "Shared 2026-11-25", the approved demo `~/Desarrollo/cpore-refs/look/start-page-demo-2026-11-25.html` and its frames.
Decided already (A106): copper accent, galaxy opening kept. Items marked **OWNER** need the owner's answer; each has a default so work is not blocked.

Words used below. *Disc*: the planet's circle on screen, radius R. *Night zone*: disc pixels where sun·normal < -0.10.
*Day zone*: sun·normal > 0.28. *Lit fraction*: share of night-zone pixels with grey value above 100 of 255.
Grey = 0.299 R + 0.587 G + 0.114 B on the final 8-bit image.

## 1. Critique of the demo frames
Measured on the demo's own frames reduced to 200 px grey (whole frame, text included). Mean absolute difference between epochs, 0-255:
Creature-Band **8.0**, Realm-Industry **12.0**, Band-Space 14.5, every other pair 17.5 to 25.6.
The demo frames were not taken at the same cloud phase, so the true gaps are smaller than these.

| Frame | Works | Fails against the owner's list |
|---|---|---|
| e0 Cell | Unmistakable. Orange haze, dark sea, no green. | Lava is a thick neon web, brightest thing on screen, and it reads as a "glowing border" at the limb. Haze hides the continents, so it does not read as the same world. |
| e1 Creature | Clean blue air, clouds, green land. | Only about a third of the visible disc is lit; the night half is empty black. No ice cap in frame. Home coast is not identifiable. |
| e2 Band | Fires are warm and isolated. | Six dots of 2-3 px at 200 px. In grey it is Creature (gap 8.0). Fails the acceptance test. |
| e3 Realm | Tan clearings read on the day side. | Night lights are almost invisible. No rivers. In grey it is a brighter Creature. |
| e4 Industry | Brown veil and flatter clouds read. | Light network shows only as a few strokes at the limb. Ice retreat is off-frame. One outlined blob in the lower disc looks like an artefact (a clearing ring): remove. |
| e5 Space | Night web, ring and glints read at once. | Web cells are uniform bubbles (procedural look). Ring tip comes within 20 px of the text column. |
| g, a0, a1 galaxy | Core colour is right. | Arms are about 400 separate blue blobs (polka dots), no continuous haze, no dust lanes, core too small, arms not readable as a spiral. The reference video has a wide warm core, dense fine stars and a blue haze band. |
| a2 arrival | Planet grows without a fade to black. | Stars from the galaxy linger as a uniform sprinkle at the left. |
| UI in all | No boxes, left column on dark space, one accent. | Background stars sit beside text lines and read as stray full stops. Ruler labels are 14 px in `#8b979a` (too small, too dim). Focus is a copper outline box (a "bright border": banned). Quit jumps under the demo row in e3/e4. |

## 2. The six epochs
### 2.1 Value structure (what makes six silhouettes)

Three independent signals, so no pair depends on one cue:
1. **Terminator position** (new). The sun azimuth is keyed to `epoch`, so the night share of the disc grows as history moves to lights.
2. **Night-zone lit fraction and its shape**: none, dots, clusters, net, blanket, veins.
3. **Day-zone contrast**: flat mid grey under haze, or white cloud against dark sea.

| Epoch | Night share of visible disc | Night zone: lit fraction, shape | Day zone: mean grey / std | Limb |
|---|---|---|---|---|
| 0 Cell | 45 % | 6-9 %, thin veins | 95-120 / under 20, no pixel over 200 | thick, 2x, orange |
| 1 Creature | 25 % | 0 %, mean under 8 | 105-130 / over 50, whites 18-24 % | thin, blue |
| 2 Band | 40 % | 0.4-0.9 %, 7 separate blobs | as Creature | thin, blue |
| 3 Realm | 50 % | 3-5 %, 9-14 clusters on coasts and rivers | 110-135 / over 45, tan clearings 12-18 % of lowland | thin, blue |
| 4 Industry | 58 % | 12-16 %, connected net | 90-110 / 25-35 (veil), whites under 6 % | 1.5x, grey-brown |
| 5 Space | 66 % | 30-40 %, blanket plus net, lights on the sea | 100-125 / over 40 | thin, plus ring and glints outside the disc |

**OWNER (D1)**: the terminator moving with the epoch is my addition; the prompt says Band is "the same as Creature plus a few fires".
Default: keep it. Without it, Band passes the grey test only with fires of 10 px radius at 720p, which look like wildfires, not campfires.

### 2.2 Uniforms and masks
One uniform `epoch` (float 0-5). All weights derive from it inside the shader (`ss` = smoothstep):

```
prim = 1 - ss(0.0, 0.85, e)          veg  = ss(0.15, 1.0, e)
fire = ss(1.2, 2.0, e) * (1 - ss(2.3, 3.0, e))
town = ss(2.15, 3.0, e)              net  = ss(3.15, 4.0, e)
spc  = ss(4.15, 5.0, e)              smog = ss(3.1, 4.0, e) * (1 - 0.65*spc)
sun azimuth (degrees from the view axis, towards screen right): keys 0..5 = 52, 68, 56, 48, 42, 36, linear between keys
sun elevation: 30 degrees, fixed
```
Tune the six azimuth keys in step 1 until the night shares of the table hold within 4 points; the shares are the requirement, the angles a start.
Day and night factors: `day = ss(-0.10, 0.28, L)`, `night = 1 - ss(-0.16, 0.10, L)`, L = dot(normal, sun). Soft terminator, 22 degrees wide.

### 2.3 Per epoch: change from the demo, with values (linear RGB before tone mapping)
**0 Cell**
- Lava: crack mask exponent 16 -> 28 (half the width); colour (1.7, 0.42, 0.06) x 1.0 (was x 1.5); weight `0.10 + 0.90*night`. Land only.
  Fade the cracks to 0 in the outer 6 % of the disc radius so the limb never carries a glowing line.
- Haze: maximum cover 0.85 -> 0.62; colour (0.78, 0.40, 0.17). Rock under haze 0.20, sea 0.03, so coastlines still read as the same continents.
- Air (1.0, 0.45, 0.16), limb thickness 2.0. No ice, no cloud, no green.
**1 Creature**
- Cloud: cover 18-24 % of the day zone, value (0.97, 0.96, 0.94) at 0.86. Cloud shadow not needed.
- Vegetation: (0.07, 0.20, 0.06) to (0.24, 0.31, 0.10) by wetness; dry tan (0.55, 0.43, 0.25) under 30 degrees latitude where wetness > 0.6.
- Sea: deep (0.012, 0.07, 0.17), shelf (0.05, 0.30, 0.36) within 0.04 of sea level. Sun glint 0.5, exponent 28, sea only.
- Ice cap: latitude over 62 degrees (exaggerated on purpose so its retreat can be seen later). Value (0.86, 0.91, 0.95).
- Air (0.28, 0.55, 1.0), thickness 1.0. Night zone: nothing.
**2 Band** (Creature plus)
- Seven fires, authored positions on the night side within 30 degrees of the home coast, on lowland, at least 6 degrees apart, uneven spacing
  (two close pairs, three singles). At 720p: gaussian core radius 5 px, visible to 14 px. Colour (1.0, 0.50, 0.16) x 3.4.
  Flicker +-20 % from a noise sample at 3 Hz, phase per fire; off under reduced motion.
**3 Realm**
- Town lights: clusters where coast distance < 0.15 or river distance < 0.05, times a cluster mask. Colour (1.0, 0.66, 0.30) x 5.5
  (demo x 1.9 was invisible). Two scales: 9-14 clusters of 8-20 px at 720p, each with a 2-3 px grain inside.
- Rivers: 5-7 baked river lines on the main continent; visible on the day side as thin dark-blue lines 1.5 px, and at night as strings of lights.
- Clearings: tan (0.62, 0.54, 0.27) at 0.9 on lowland within coast distance 0.25, 12-18 % of lowland. Day grey: forest about 55, clearing about 140.
- Fires fade out between 2.3 and 3.0.
**4 Industry**
- Net: baked filaments joining the Realm clusters (ridged noise, two scales), on land, 12-16 % of night-zone pixels. Colour (1.0, 0.78, 0.48) x 2.6.
  Cluster cores stay 1.6x brighter than filaments so the towns are still found.
- Veil: surface mixed 0.42 towards (0.52, 0.42, 0.29) x day; cloud weight x 0.65; air mixed 0.75 towards (0.72, 0.55, 0.36); limb thickness 1.5.
- Ice cap edge 62 -> 76 degrees latitude between epoch 3.2 and 4.0. Grey land (0.33, 0.30, 0.26) on 35 % of lowland (built-over ground).
- Remove the outlined-blob artefact: clearings and built ground must have a soft edge of at least 2 px, never a ring.
**5 Space**
- Night land: base fill 0.10 + dots (0.7) + net (0.12), colour (1.0, 0.90, 0.72) x 2.2; lit fraction 30-40 %. Break the net with the wetness
  mask (x 0.5 to 1.3) so it is not a uniform bubble pattern.
- Sea lights: sparse cool points (0.75, 0.90, 1.0) x 1.4, about 14 % of cells, 2 px.
- Veil falls to 35 % of the Industry value. Ice edge 80 degrees.
- Ring: radius 1.08 R (was 1.09-1.11), tilt 20 degrees, two lines 1.5 px and 1 px at 720p, broken into segments (16 % gaps), value (0.93, 0.90, 0.84) x 0.8,
  hidden behind the disc. Seven glints with periods 5-9 s, each a 2 px point; under reduced motion they are steady.
- Ring leftmost point must stay at x >= 448 at 1280 wide (text column ends at 424).

### 2.4 Numeric test (new, `game/tests/test_start_epochs.gd` or the project's test folder)
Render the planet scene alone (no UI, no ring glint animation: time frozen at t = 20 s, libration 0) for epoch 0..5 at 640x360; reduce to 200x113
with Lanczos; convert to grey. Assert:
1. **Pair gap**: mean absolute grey difference over the disc's bounding box is at least **16** for the five adjacent pairs and at least **14** for the other ten.
2. **Signature**: night share, lit fraction, day std of the table in 2.1, each inside its range (night share within 4 points).
3. **Order**: lit fraction strictly rises Creature < Band < Realm < Industry < Space.
4. **Same world**: land mask (height > sea level) is bit-identical across the six epochs at the frozen rotation.
Save the six-up grey sheet next to the test output; it is the picture shown to the owner in step 1.

## 3. Planet geography (W9: the island is a region of this planet)
- Seed fixed. Geography is **baked**, not computed per pixel (see 6). Start from the demo's `land()` (5-octave fbm, domain warp 0.55, sea level 0.492)
  so the approved continents are kept, then edit the bake.
- **Home coast H**: a gulf on the main continent's sun-facing coast, at latitude 18 degrees north (Caribbean-like sea, A93). Carve it in the bake:
  a bay 9 degrees wide, shelf-coloured water, and an arc of 4-5 islets, the largest 1.2 degrees across. Star massif (17 km2) is far below one
  pixel from orbit, so the largest islet stands for its island group. No marker, no label, no icon on the planet.
- **Screen position of H** at rest: x = 0.69 w, y = 0.50 h (883, 360 at 1280x720), on the day side 10-14 degrees of arc from the terminator in the
  Creature epoch. It is the lit land nearest the text.
- A cloud-free hole of 12 degrees radius (soft edge 4 degrees) around H in every epoch. The first fire (Band), the first cluster (Realm) and the
  densest net node (Industry) are at H: the eye learns one place.
- **Rotation**: slow libration about H instead of a full turn: longitude offset = 28 degrees x sin(2 pi t / 240 s). Peak speed 0.73 degrees/s
  (demo: 1.03). H never leaves the frame and the lights always fall on known land. **OWNER (D2)**: libration (default) or full rotation
  (then H is out of sight about 60 % of the time and the lights test must freeze the rotation).
- Axis: tilt the north pole 24 degrees towards the camera and roll 20 degrees to the left, so the ice cap is inside the frame at the top of the lit
  area (needed for the Industry retreat). Check in step 1 that the cap is visible at both resolutions.
- Shared with O1 / A98 (4): build it as `game/planet/planet.tscn` + `planet.gdshader`, with the menu as its first user. Do not build a second planet.

## 4. Galaxy opening
Total 4.2 s. Plays once per game launch, not when returning to the menu from a stage. **OWNER (D3)**: every launch (default) or first launch only.

| Shot | Time (s) | Picture | Motion |
|---|---|---|---|
| G1 galaxy | 0.00-1.90 | Whole spiral, seen 55 degrees above its plane, 70 % of frame width, centre at (0.54 w, 0.48 h) | Present from frame 1 at 60 % brightness, to 100 % in 0.25 s. Rigid turn 6 degrees. Camera dollies towards a point on an arm at 0.62 of the disc radius, ease-in cubic |
| G2 arm | 1.60-2.70 | Inside the arm: haze thins to 0, near stars pass with parallax, one warm star (1.0, 0.93, 0.82) grows from 2 px to a 60 px glare | Haze alpha 1 -> 0 over 1.9-2.6. Star glare peaks at 2.35 |
| G3 sun and planet | 2.50-3.40 | The star slides out of frame up and right along the planet's sun direction; the planet appears at screen centre, 8 px, already lit from that side | Planet centre and radius ease-out cubic to their final values, 2.6-4.2. Glare 1 -> 0 over 2.35-2.75 |
| G4 arrival | 3.40-4.20 | Planet in place, Creature epoch (or the last played) | Text appears 3.5-3.9: title, epoch block, ruler, 80 ms apart, opacity only. Input is live from 3.5 |

- No fade to black anywhere; the galaxy's stars must be gone (alpha 0) by 3.0 so none remain as a sprinkle behind the text.
- **Skip**: any key, pad button or click during 0-3.5 s jumps to the end state with a 0.2 s opacity blend. The skipping press does nothing else.
- **Reduced motion** (use the game's setting if one exists, else add `reduce_motion`; **OWNER D4** if a new setting is needed): no opening, planet in
  place at once, epoch change is a 0.2 s blend of `epoch` with no camera move, libration and flicker stopped.
- **Build**: two draws.
  - Haze: one quad in the galaxy plane with a baked 1024x1024 texture (RGB, additive): gaussian core (sigma 0.13 of the radius, colour (1.0, 0.84, 0.60)),
    two log-spiral arms `angle = 2.7 ln(1 + 2.2 t)` of width 0.06 + 0.09 t as blue-white haze (0.55, 0.70, 1.0) at 0.35, dust lanes on the inner edge of
    each arm (multiply 0.45), faint disc 0.06. This is what the demo lacks.
  - Stars: one `MultiMeshInstance3D`, 9,000 quads, unshaded additive, billboarded in the vertex shader. 30 % core, 60 % arms (same spiral, jitter
    0.05 + 0.08 t), 10 % disc. Sizes 1-2.5 px with a cubic bias to small; 60 "bright" ones 4-6 px. Colours: warm (1.0, 0.84, 0.60) in the core;
    arms half blue (0.66, 0.80, 1.0), half white, 6 % pink (1.0, 0.55, 0.60). No sprite over 6 px: the demo's large blue blobs are removed.
  - No glow/bloom post-process; falloff is in the sprites and the baked haze.
- Free the galaxy nodes when the opening ends.

## 5. Composition, type, accent
Check `project.godot` stretch settings first. If the UI scales from the 1280x720 base, author the 720 numbers and verify the 1080 column; if not,
use the 1080 column directly (x 1.5).

| Item | 1280x720 | 1920x1080 |
|---|---|---|
| Planet centre (from top-left) | (1024, 432) | (1536, 648) |
| Planet radius | 533 (0.74 h) | 799 |
| Disc left edge | x = 491 | x = 737 |
| Text column: left, max width | 64, 360 (ends 424) | 96, 540 (ends 636) |
| Title top | y = 50 | y = 75 |
| Subtitle top, max 2 lines, width | y = 118, 300 | y = 177, 450 |
| Epoch block top (name) | y = 250 | y = 375 |
| Epoch line / data lines / actions | y = 292 / 318, 342 / 392 | y = 438 / 477, 513 / 588 |
| Ruler: line y, x range | y = 628, x 64-512 | y = 942, x 96-768 |
| Ruler labels top | y = 642 | y = 963 |
| Quit | (64, 676) | (96, 1014) |

- The disc is cropped by the top, right and bottom edges and covers a little over half of the frame. Measure the exact share in step 2. **OWNER (D5)**:
  the prompt says about 60 %; reaching it needs radius 0.80 h, which puts the dark limb under the text column. Default: keep 0.74 h, no text over the disc at all.
- The ruler (448 px) ends at x = 512; the disc's edge at that height is x = 528, so the ruler stays 16 px clear of the disc.
  Assert in a test that no text or ruler pixel overlaps a disc pixel brighter than grey 40, in all six epochs, at both resolutions.
- **Type**: Alegreya Sans, three sizes, the subtitle in Alegreya Italic as now.
  - 56 Medium: title (84 at 1080).
  - 28 Medium: epoch name and the primary action (42).
  - 18 Regular: subtitle, epoch line, data lines, secondary actions, "Coming soon", ruler labels, Quit (27). Nothing smaller than 18.
- **Colour** (UI-DIEGETIC s2): space `#05080B`; text `BONE #F4EDE0`; secondary text `FOG #C9D3D4`; inactive ruler marks and labels `FOG` at 70 %;
  accent `COPPER #E09A5F`. The demo's `#8b979a` is dropped.
- **Copper appears in exactly four places**: the active ruler mark (3 px wide, 21 px tall; inactive 1 x 13), the active ruler label (Medium),
  the primary action, and the focus tick (a 14 px copper line left of the focused text item, as in UI-DIEGETIC menus). No outline box, no underline glow.
- Ruler: 1 px line, six marks at 0, 20, ... 100 %; first label left-aligned, last right-aligned, the rest centred. Longest labels ("Creature",
  "Industry", Spanish "Industria") must clear their neighbours by 8 px at size 18; if not, widen the ruler to 480, never shrink the type.
- Epoch block content: Cell = name, one line, "Enter". Creature = name, line, "Your creature: ...", "Your cell's legacy: ..." (real values, may wrap to
  two lines, actions then move down), "Continue" primary, "Creator" and "Start plain" as text at size 18, 22 px apart. Band to Space = name, "Coming soon".
  The block's height is reserved (140 px at 720p) so the ruler and Quit never move (fixes the Quit jump in e3/e4).
- **Stars**: 45-60 in the frame, brightness = u^3.5 (most barely visible, 5 clearly bright), none over 2 px. None inside x < 440 (x < 660 at 1080)
  except at most 4 placed in the empty bands y 180-230 and 440-600. Nothing star-like within 24 px of any text.
- Epoch change: tween `epoch` 0.8 s (smoothstep), camera push `1 + 0.018 sin(pi k)`. The sun azimuth follows the same tween. No fade to black.
- Not in the shipped screen: the demo row (replay opening, gold accent, language, grey test). Keep a debug slider for `epoch` behind the dev flag.

## 6. Shader cost and bakes
Target machine: integrated AMD GPU, 1920x1080, 60 fps, with at least 40 % frame headroom (planet + background under 6 ms GPU).
The demo's per-pixel cost is the problem: `land()` is evaluated 3 times (height and two gradient taps), each 5 octaves plus a 3-noise warp,
about 190 hash evaluations per pixel before clouds and lights are added. That must not ship.

**Bake once, offline, with a tool script; commit the PNGs** (deterministic from the seed; equirectangular, mipmaps on, repeat on x):

| Texture | Size | Channels |
|---|---|---|
| `planet_geo.png` | 2048x1024 | R height (sea level at 0.5), G wetness, B coast distance (0 at the shore, 1 at 0.25 of height range, signed side from R), A river distance |
| `planet_normal.png` | 2048x1024 | RG tangent-space slope for the relief shading (replaces the two gradient taps) |
| `planet_lights.png` | 2048x1024 | R fires (7 points), G town clusters with grain, B net filaments, A space fill and sea points |
| `planet_cover.png` | 1024x512, tileable | R cloud, G clearing mask, B built ground, A lava cracks |
| `galaxy_haze.png` | 1024x1024 | RGB |

**Budget per planet fragment**: at most 8 texture samples (geo, normal, lights, cover twice for the cloud drift, one noise for flicker), no loops,
no fbm, no `pow` with a variable exponent outside the glint. Atmosphere by fresnel `pow(1 - n.z, 2.6)`.
**Background fragment** (outside the disc): halo falloff, ring, 7 glints, star hash: no texture, one hash; glint loop only when `spc > 0.01`.

**Scene**: `SubViewport` with its own `World3D`, `Camera3D`, a `SphereMesh` (128 radial segments, 64 rings) carrying the one planet `ShaderMaterial`
(spatial, unshaded, sun direction as a uniform), and one full-frame background quad behind it for halo, ring, glints and stars, also reading `epoch`.
Two shaders in total, none per epoch, no second mesh state. **OWNER (D6)**: the prompt says "a single ShaderMaterial"; the halo outside the limb needs
its own geometry. Default: two shaders as described. Alternative: one full-screen shader that ray-casts the sphere (the demo's way), which is one material
but not a reusable 3D planet for O1.

- SubViewport: MSAA off (the limb is softened in the shader over 1.5 px), no shadows, no environment glow, no tone-map node (apply
  `1 - exp(-1.25 c)` then `pow(c, 0.86)` in the shader, as the demo, so the look matches the approved frames).
- Render scale: 1.0. If the 60-frame average frame time exceeds 14 ms, drop the SubViewport to 0.75, then 0.6, with linear filtering; the UI stays native.
  Log the step taken; report the measured cost to the owner (acceptance: "tell me the shader cost if it does not reach 60").
- Update mode: always while the menu is visible; `UPDATE_DISABLED` when a stage is loading.
- Tests and captures run on software GL (SwiftShader/llvmpipe, no GPU flags): render the SubViewport at 640x360 there and never assert frame rate in CI.
- Texture memory: about 30 MB uncompressed with mipmaps; use lossless or high-quality VRAM compression only if banding is absent on the night side.

## 7. Order of work
0. Create the tracker test for this brief. Read `project.godot`, `game/menu/main_menu.gd` and the entry points (`continue_game`, `play_creature`,
   `play_plain`, `Game.goto_studio`, `_play_cell`, `Game.player_genome().name`, `Game.cell_legacy()`), then send the owner the 10-line plan.
   A106 already answers accent and opening; the plan must list D1-D6.
1. Bake tool and the five textures. Picture of each channel for review.
2. `game/planet/planet.tscn` and its shader, alone on screen with a debug slider for `epoch`. Captures: six epochs at 1280x720, the six-up 200 px grey
   sheet, the numeric test of 2.4 passing. Self-critique against the banned list and the table in 1.
   **STOP. The owner approves the planet before any interface work.**
3. Composition at both resolutions with real save data; overlap test of section 5. Capture, self-critique, show.
4. Interaction: left/right changes epoch, accept runs the primary, up/down reaches secondary actions and Quit, mouse hover is focus; pad the same.
   `test_menu.gd` and `test_entry_loading.gd` must pass unchanged in behaviour: Cell and Creature launch exactly as now.
5. Galaxy opening, skip, reduced motion. Frame sheet at 0.5, 1.5, 2.3, 2.9, 3.6, 4.2 s for review.
6. Performance on the owner's machine at 1920x1080: frame time, render scale reached, texture memory. Report numbers.
7. Remove the card menu only after the owner accepts step 4.

Rules for every step: capture, critique against the banned list, then show. No commits to main without the owner; no new fonts; no second accent.

## 8. Owner decisions (defaults in brackets)
D1 terminator moves with the epoch [yes]. D2 libration about the home coast, not a full rotation [libration, +-28 degrees, 240 s].
D3 opening on every launch or the first only [every launch, skippable]. D4 a new `reduce_motion` setting if the game has none [add it].
D5 planet share: a little over half with no text over the disc, or 60 % with the dark limb under the text [a little over half].
D6 two shaders (planet, background) or one ray-cast full-screen shader [two; reusable for O1].
D7 ice cap exaggerated to latitude 62 degrees in Creature so its retreat reads [yes]. D8 home shown as a bay with islets, no marker or label [yes].
