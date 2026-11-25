# Brief: start planet, round 3: slow rotation and realism (A109)
Owner: "the planet on the first menu should be rotating slowly. it should be realistic (threejs?)". Stays in Godot (gl_compatibility). Replaces D2 (libration).
1. Rotation: full, west to east about the tilted axis, one turn in 180-240 s (pick by eye, state it), constant, no jerk on epoch change; clouds drift slightly faster than the ground. Reduced motion: very slow or still (existing setting).
   The sun stays fixed for an epoch (so land passes through the terminator); home starts in view on launch and on entering Creature. Wrap-around seam invisible at every longitude; poles clean. All longitudes must look good:
   bake detail, towns, fires and lights all round the planet (today they were placed for one face).
2. Realism, reference: photographs of Earth from orbit and ZyFou/ProceduralPlanets (MIT: read its atmosphere, ocean and cloud shader source from GitHub raw; technique, keep the notice if any code is ported). In order of effect:
   a. atmosphere: single scattering, Rayleigh + Mie, our planet's parameters (godot/extension/atmosphere.cpp canon_params), precomputed into a small LUT texture (view angle x sun angle) baked by script; blue limb, thin, warm at the terminator, haze over the day side;
   b. ocean: dark blue, real sun glint with roughness, Fresnel, shallow water only near coasts; c. clouds: weather structure (bands by latitude, fronts, cyclone swirls, popcorn cumulus), self-shadow toward the sun, cast shadow, 2 layers;
   d. land: biomes by latitude, height and moisture, mountains with snow, rivers hinted, no plastic relief, muted natural colours; e. night: near black with faint airglow, less navy (round 2 is too saturated); lights warm, with halos only at big cities;
   f. tone mapping: filmic, exposure fixed per scene.
3. Industry: trunk lines follow terrain and coasts (least-cost paths on the baked slope), curved, different widths. Space: fewer, clustered dots.
4. Grey test: unchanged thresholds, run at the launch longitude AND at 8 longitudes; report each. If it conflicts with realism, do not loosen it: report which pair and longitude, the owner decides.
5. Budget: 8 samples, no per-pixel loops over 16 iterations, GPU textures at most 40 MB (round 2 was 52: compress or shrink); the 56-star and 7-glint loops go to a cheaper form.
Evidence: 8-longitude sheets per epoch at 1080p, a 10 s clip (mp4, not committed, /home/diego/Desarrollo/cpore-wt/_agent/planet3.mp4) of rotation in Creature and Space plus one epoch morph, round 2 / round 3 side by side. Planet only.
