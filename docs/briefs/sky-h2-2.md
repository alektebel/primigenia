# Brief: H2 real sky, round 2 (A111). Review of 1b3d83df: midday close, dawn and dusk muddy (grey-olive, grey-brown); painted wins there.
1. Find out why, with numbers, before tuning: sky radiance at zenith/horizon/toward and away from the sun at 12 sun elevations (60..-8), before and after exposure and tone mapping; hypothesis: fixed midday exposure (BASE_EV 9) plus
   desaturation in tone mapping; check also ozone, multiple scattering at low sun, LUT resolution near the horizon, display conversion (sRGB twice?), the cloud colours laid over it.
2. Exposure that follows the sun: a curve of EV against sun elevation (physically: the sky's own luminance), smooth, no pumping, same for sky only. Terrain light is not changed in this round.
3. Sky sun and land sun agree: 3 degrees vs the 5 degree floor. Same direction wherever both are visible; state how; shadows must not jump.
4. Warmth: tune dawn and dusk against the painted frames: orange-pink toward the sun, violet-blue opposite (Belt of Venus), zenith blue from ozone; noon less grey (painted (0.13,0.39,0.84), real (0.24,0.41,0.63)). Stay within physical parameters where possible; list any artistic multiplier as such with its neutral value.
5. Clouds over the real sky: their lit/shade colours come from the same transmittance so they do not look pasted.
Painted stays the default. Evidence: OG8 and a west-facing coast view, painted/round 1/round 2 at dawn, +20 min, midday, -20 min, dusk, after sunset; 12-elevation strip; the gates again. Say plainly which one wins per hour. Extension untouched (climate/m3-sim in flight).
