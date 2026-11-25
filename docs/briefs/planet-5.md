# Brief: planet, round 5 (A112): round 2's look + realistic continents + rotation
Round 2 = commit 099d3af4 (frames docs/evidence/godot/start-planet/epoch*-1920x1080.jpg and compare/); round 4 = 8cfa5c46. Owner: likes round 2 better, wants more realistic continents, likes the spin.
1. Look back to round 2: cloud softness and structure, sharp vivid land, greens, contrast, night tone, exposure, limb. Put both versions side by side and name each difference before changing. Keep from later rounds only: rotation (210 s), everything placed all round the planet,
   seam and pole fixes, no combed clouds, focus_home(), loop-free stars, 8 samples, 40 MB. Where round 4 is clearly better (Realm towns, Industry roads on coasts, separate Space lights) keep it, in round 2's tones.
   Round 2 was too navy at night and a bit olive in Creature (Opus review): a small correction only.
2. Realistic continents (bake): plate-like structure, not noise blobs: 8-12 plates on the sphere; continental crust with shelves; fold mountain belts along convergent edges with a rain shadow, rifts, island arcs and hotspot chains, old worn shields, inland seas few and with outlets;
   coastlines with fractal detail that varies (ragged fjords at high latitude, smooth sandy stretches, deltas, peninsulas, gulfs); land about 29 %, unevenly spread; ice sheets; deserts near 20-30 degrees on west sides, forests at the equator and mid-latitudes.
   Real basis named in comments. Same geography in all epochs. The home coast keeps its bay with islets in view at launch and looks natural inside it; the round 2 "black oval" basin must not come back.
   Compare silhouettes of four seeds at thumbnail size and pick the one that reads most like a real planet; show all four.
3. Rivers, towns, roads, fires are re-placed on the new geography.
4. Grey test (A110 thresholds plus Band day whites 0.08-0.24) at launch; report the sweep; if round 2's look conflicts with a threshold report which, do not change it.
5. Files: godot/game/planet/** and its bakes only. Branch ui/start-planet (menu, opening) is in flight and treats the planet as a black box: keep node paths, script API (go_to, focus_home, epoch, reduced motion) and texture names.
Evidence: launch 1080p per epoch, round 2/4/5 side by side, eight longitudes, four seeds, a 20 s clip (12x rotation) /home/diego/Desarrollo/cpore-wt/_agent/planet5.mp4. test_start_epochs, godot-test.
