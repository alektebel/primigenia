# Brief: H2, the real sky (docs/plans/island-realism.md section on H1-H4; owner: before the clouds)
Read sections 7.x, the H2 row, docs/evidence/sky/h0-spike.md and godot/extension/atmosphere.{h,cpp}, atmo_test.gd. Build H2 only: sky-view from the H1 tables, sun disc, into sky.gdshader + atmosphere.gd + island hookup. Not H3 (aerial perspective), not H4.
- Settings: quality low keeps today's painted sky; a dev option "sky" painted/real, DEFAULT painted until the owner approves. Today's clouds keep working on both. Night stays as it is (night-sky has its own plan).
- Updates must not stall: tables change with the sun slowly; measure ms per update and per frame.
- Owner-visible knobs (F10): exposure, sun warmth, haze. Record the neutral values.
- If the extension (C++) must change, keep it inside atmosphere.*: climate/m3-sim is in flight in core/ and the extension.
Evidence: OG2, OG3, OG8 at dawn, midday, dusk, night: painted vs real side by side (JPG); the H2 gates of the plan (zenith luminance, horizon hue) with numbers; say where the painted one looks better. Suites: atmo_test, godot-test, play-test, look tests. GPU cost cannot be measured here: give samples and a test recipe for the owner.
