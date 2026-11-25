# H2 round 2 (A111): why dawn and dusk were muddy, and the fix
Brief `docs/briefs/sky-h2-2.md`. Painted stays the default.

## Diagnosis (`diag_round1.json`, `diag_oz0.json`, `diag_oz2.json`, `diag_round2.json`; probe `godot/game/tests/sky_diag.gd`)
- The LUT is right; the display chain was not. Zenith radiance (luminance) falls 14x from sun 38 deg (0.0142) to the horizon (0.00097 at ozone x2): 60 deg 0.0192, 20 deg 0.0101, 10 deg 0.0071, 5 deg 0.0046, 3 deg 0.0033, 1 deg 0.0019, 0 deg 0.0013 (ozone x1).
- Round 1 used one fixed exposure (BASE_EV 9), so the 5 deg zenith displayed (0.12, 0.17, 0.25) and the 3 deg zenith (0.10, 0.12, 0.18): dark grey-blue, against the painted (0.30, 0.33, 0.58). Horizon away from the sun at 3 deg (0.42, 0.23, 0.13) brown. That is the "grey-olive, grey-brown".
- ACES + sRGB desaturate: noon zenith saturation 0.80 in radiance becomes 0.62 on screen (5 deg: 0.60 -> 0.54).
- Ozone (CPU transmittance, rebuilt at x0/x1/x2): zenith blue/red at 5 deg sun 2.36 / 2.53 / 2.72, luminance 0.0055 / 0.0046 / 0.0038. Real but small; the sun-side transmittance carries it, not the view ray. Removing multiple scattering darkens the 5 deg zenith 29 % (0.0033 vs 0.0046) and drops its saturation to 0.37: MS is needed and present.
- Not a problem: no double sRGB (the sky returns display space, `display_out` decodes once, like the painted gradient); LUT resolution near the horizon is fine (v = sqrt(l/M)); the clouds were painted colours (pink/violet, unrelated to the LUT) over a different sky.

## Changes
- `atmosphere.gd`: `ev_for()` exposure curve (BASE_EV * (Lz38/Lz)^adapt, Catmull-Rom on ln, nodes -3..60 deg, soft cap 150); `land_sun()`; `sat_for()`; ozone knob/const; per-frame `_apply_look()`.
- `sky.gdshader`: saturation after tone map, disc at the land direction with true-elevation colour and fade, real cloud lit/shade colours, disc radius.
- `day_night.gd`: `LIGHT_FLOOR_DEG` constant (value unchanged, 5). Terrain light untouched.
- F10: `sky/saturation`, `sky/adapt`.

## Artistic multipliers (neutral value in brackets; defaults are the artistic ones)
| Name | Default | Neutral |
|---|---|---|
| OZONE_ART | 2.0 | 1.0 (standard column; real ~0.6..1.6) |
| SAT_ART (`sky/saturation`) | 1.3 (fades to 1.0 below the horizon) | 1.0 |
| ADAPT_ART (`sky/adapt`) | 0.75 | 1.0 = full adaptation (0 = round 1) |
| EV_MAX | 150 | none (a safety cap) |
| atmo_sun_rad | 0.02 rad = 1.15 deg | 0.00465 rad (real 0.267 deg); round 1 was 0.6 deg |
| cloud lit gain 1.25 and shade mix 0.8/0.2/0.35 | as written in sky.gdshader | none |

## Sun agreement
The disc is drawn at `land_sun()`: the same art arc and the same 5 deg floor as `DayNight.light_dir` (tested equal to 1e-4 deg every 15 min). While the true sun is >= 5 deg the sky sun, land sun and shadows are one direction (max difference 0.0 deg). Between 5 and -2 deg of true elevation the disc stays at the floor with the terrain light (max 5.2 deg apart from the LUT's glow centre, which follows the true sun) and fades out between +0.5 and -2 deg true elevation. Terrain shadows are not touched, so they cannot jump.

## Output
`strip_12_elevations.jpg`: columns sun 60, 38, 20, 10, 5, 3, 1, 0, -2, -4, -6, -8 deg; rows painted (toward the sun), real round 2 (toward), real round 2 (away). `OG8_..` and `OGW_painted_round1_round2.jpg`: rows dawn (6:30), +20 min, midday, dusk-20 min, dusk (18:40), after sunset (19:24); columns painted, round 1, round 2. OGW stands on the island's west beach (z = -200) looking west (toward the dawn sun, away from the dusk sun).
