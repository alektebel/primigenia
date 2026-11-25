# Brief: foliage hides the creature (70bc78) and flat brown slopes (e1a940)
Owner: "leaves and stuff should be transparent when the creature is under them"; "texture feels wrong" (a steep slope of one flat brown soil colour).
Open both notes' screenshots first (feedback/notes in /home/diego/Desarrollo/cpore, read only).
Files: godot/game/shaders/flora*.gdshader, prop/flora material code, terrain_body.gdshaderinc. Do not edit player_input, stage_ui, devtools, terrain_chunks.
Commit A (70bc78): screen-door dither (no alpha sort) on foliage between camera and player, in a soft cone around the player. Leaves fade, trunks fade
  less or stay. Never below about 25% coverage, eased, works on MultiMesh, no change when nothing blocks. Shadows unchanged. Report frame cost.
Commit B (e1a940): find which weight paints that slope (rock_debug modes 10/11). Suspect w_soil (PH_SOIL_SHARE) or turf_slope; unverified. Quick rule
  so steep soil turns to rock and the soil band has variation. No regeneration, no new taps on low tier. G (ground materials) does the real job later.
Star massif AND layout-0 captures before/after, day and night, JPG in docs/evidence/godot/foliage-fade/. Suites: godot-test, play-test, look/rock tests.
