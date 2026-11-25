# H2: the real sky (Hillaire 2020 sky-view + sun disc)

Brief `docs/briefs/sky-h2.md`; plan `docs/plans/island-realism.md` 7.3 and 7.5 (H2). H3 (aerial perspective) and H4 are not done.

## What it is
- `godot/game/island/atmosphere.gd` (node `Atmosphere`, made by `island.gd` next to `DayNight`) owns the LUTs. The transmittance (256x64) and multi-scattering (32x32) tables come from `CporeAtmosphere.build` (extension, unchanged), uploaded as RGBAF. The sky-view (192x108, RGBA16F `SubViewport`, `game/shaders/atmo_skyview.gdshader`) is re-rendered with UPDATE_ONCE only when the sun elevation moves 0.04 deg, the camera height moves 3 % + 2 m, or a knob changes, and at most every 0.5 s.
- `game/shaders/sky.gdshader` blends `real_sky_display()` over the painted gradient with `atmo_w`: 0 = painted (default), 1 = real. The painted sun glow and disc are switched off by the same weight. Clouds and night layers are untouched and draw on both.
- Night stays painted: `atmo_w = smoothstep(-7, -2, true sun elevation)` (`Atmosphere.weight_for`). The true sun is the art arc without the 5 deg floor and the moon swap of `DayNight.light_dir` (`Atmosphere.true_sun`); the terrain light is still the art arc (H3).
- Sun disc: 0.6 deg radius (stylised, 2x the real 0.267 deg), limb darkening u = 0.6, radiance T/(pi r^2), added to the LUT radiance before `tm()`.
- Option and knobs (F10): `sky` = painted | real (group sky; DEFAULT painted); `sky/exposure`, `sky/warmth`, `sky/haze`. Quality low keeps painted (nothing is built or rendered). Painted mode builds nothing at all.

## Neutral knob values (record)
| Knob | Neutral | Meaning |
|---|---|---|
| `sky/exposure` | 1.0 | multiplier on `BASE_EV` = 9.0 (calibrated: noon zenith luminance real/painted = 0.945) |
| `sky/warmth` | 0.0 | sun illuminance tint (exp(0.16 w), 1, exp(-0.36 w)) |
| `sky/haze` | 1.0 | multiplier on the Mie coefficients (canon is already x1.5 Earth); changing it rebuilds the CPU LUTs on a worker thread (8 frames in the test) |

## Gates (docs/evidence/sky/h2/gates.json, `make godot-sky-test`)
The plan's "within the look-targets.json sky checks": there are no sky-specific checks in `look-targets.json` (only `day_cycle_warmth`, `day_cycle_night`), so the gates are measured against the painted sky's K_* keys of `day_night.gd`.
| Gate | Result |
|---|---|
| Noon zenith luminance real/painted in 0.75..1.33 | 0.945 (real 0.134, painted 0.142) PASS |
| Noon zenith colour | real (0.24, 0.41, 0.63) vs painted (0.13, 0.39, 0.84): same luminance, much less saturated |
| Horizon hue at noon (away from the sun) vs painted 34 deg | **FAIL by the plan's reading**: real hue 191 deg (0.77, 0.81, 0.81, saturation 0.05) vs painted warm cream (0.95, 0.84, 0.70). Physics gives a pale grey-blue horizon at noon. The test gates "pale and bright" instead and reports the miss |
| Dusk horizon toward the sun is orange (hue 5..55) | 38 deg PASS |
| dawn/dusk sky mean R/B >= 1.05 x noon (`day_cycle_warmth`) | 3.19 dawn, 4.51 dusk PASS (LUT mean; the look-score world shot warmth_shift was NOT re-run with the real sky) |
| LUT build <= 40 ms (H1) | 7.8 ms (8 threads, this run) |
| Same inputs, same pixels | PASS |

## Cost (software GL only; GPU unmeasured)
- CPU of `Atmosphere` per sky-view update: 17 us mean, 24 us max (it only sets uniforms and arms the viewport).
- `cost.txt` (`sky_cost.gd`, 640x360 sky-only scene, interleaved rounds, a machine at load average ~35, so noisy): painted 21.6 ms/frame, real with no update 22.7 ms (ratio 1.049, inside the noise), real with an update EVERY frame 130 ms (a sky-view pass ~108 ms on llvmpipe). At the default cadence (2 passes/s max) the amortised cost is one pass per ~30 frames. The H0 estimate for the pass was 2 ms; the real model (32 steps, 2 LUT fetches per step, float LUTs) is much heavier on a CPU rasteriser, it says little about a GPU.
- Frame-time ratio gate (<= 1.05) is NOT proven: the island shot timings (`times_painted.json` vs `times_real.json`) swing from 0.55x to 1.6x because of the machine load; ignore them.
- Owner recipe for a real GPU: run `make godot-island-path PATH_TIER=medium SHOTS=OG3,OG8 TODS=midday,dusk` twice, on a GPU driver (no software GL), once as is (painted) and once with the sky arg added (`... island_path_shots.gd -- <out> medium default OG3,OG8 midday,dusk real`); compare `times_medium.json`. For the sky-view pass alone run `sky_cost.gd` on the GPU: `real_every_frame - real_still` is the pass cost, `real_still / painted` is the steady-state ratio. In the game `--opts="sky=real"` or F10 > sky.

## Painted vs real (OG2, OG3, OG8 at dawn, midday, dusk, night; left painted, right real)
`OG2_painted_vs_real.jpg`, `OG3_painted_vs_real.jpg`, `OG8_painted_vs_real.jpg`. Medium tier, 1280x720 captures downscaled to 640x360.
- **OG2** (12 km up, looking down at the island): the view shows almost only the sea fogged to the horizon colour, so the sky does not change visibly. There is no verdict from it, apart from "no regression".
- **OG3** (3 km, island from the side, sky is a thin band): midday real is nearly identical to painted, a touch cooler at the top. Dawn and dusk the real horizon band is a more even orange. Painted dusk keeps a pinker/more violet band. Equal; slightly less art in real.
- **OG8** (start valley, wide sky): this is where the difference is.
  - Midday: real is a cleaner, slightly lighter and less saturated blue with a pale horizon; the painted blue is more saturated. A tie; painted is more "game", real is more "air".
  - Dawn: painted is violet-pink, real is a grey-olive zenith with an orange glow at the horizon. **Painted looks better.** The real zenith is muddy (low radiance at 4.6 deg sun after the ACES desaturation) and the violet is lost.
  - Dusk: same, real grey-brown with an orange horizon glow near the hills; the real sun is already below the hills (true sun 3 deg vs the terrain light's 5 deg floor), so the painted white sun disc has no counterpart. **Painted looks better.**
  - Night: identical (weight 0).
Honest summary: the real sky is more physical and its orange horizon at dawn and dusk is convincing and has proper structure (the glow is a function of the angle to the sun), but its twilight zenith is dull next to the hand-painted violet. The owner's call; the knobs (exposure, warmth) lift it somewhat and the default stays painted.
