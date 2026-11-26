# Brief: layered forest lab (A121 + A157)
Tracker test: owner picks a look for the island's forest and meadow from side-by-sides against three reference looks.
Where: in Godot (the real renderer), an F10 lab scene or a test map: one 60 x 60 m patch near the nest on Star massif, fixed seed, plus a 600 m view for the flyover. Earlier browser study `lab/forest` (web forest.html, Blender-grown crooked trees, ferns, Fanal-style fog) is the starting idea bank: reuse what works.
References (never commit; frames only for your own side-by-sides kept in ~/Desarrollo/cpore-refs/): `~/Desarrollo/cpore-refs/videos/landscape-2026-11-26/` planets-meadow-beach-space.mp4 (0-8 s), forest-flyover.mp4, night-ridge-lisyarus.jpg.
Three targets:
1. Flower meadow: dense grass carpet (MultiMesh, wind shader, LOD fade), noise-placed flower patches (purple spikes like fireweed, white daisies, a few yellow), lone firs in clearings, a forest wall at the meadow edge, cloudy sky. Ground eye height 0.8 m and 3 m.
2. Forest from the air (150-300 m altitude): canopy reads as one textured mass, per-tree hue jitter with sparse red/brown crowns, far trees as impostors/billboards, blue aerial haze growing with distance on ridges.
3. Night ridge: black ridge silhouettes, a single rim light on one peak, valley fog, deep blue sky gradient; uses night sky D (A149) and the sky code on main; say what needs H2 real sky.
Layers today vs rule-based: canopy, understorey, roots and litter, stream rocks, fallen logs (A121), placed by rules from slope, moisture (climate M1), distance to water and light gaps.
Measures: frame time on software GL and an estimate for the owner's RTX at 1080p (instance counts, draw calls); colour/value histogram vs the reference frame for each target; grass/flower density per m2; no popping band visible in a 10 s camera move.
Rules: software GL + --audio-driver Dummy, timeout, nice -n 10; never GPU flags; no installs, no pushes; never commit reference frames; JPG evidence in docs/evidence/forest-layers/ (ours only). Report: sheets (ours only committed; side-by-sides in cpore-refs), numbers, what each look costs, the recommended pick.
