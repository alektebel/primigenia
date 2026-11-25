# Brief: start planet, round 4 (A109, A110). Review by Opus of round 3; compare docs/evidence/godot/start-planet/ (round 2) and round3/.
Grey test, loosened by the owner: launch longitude only (the sweep stays as a report). Creature: day whites 8-24 % (was 18-24). Space: night lit fraction 0.10-0.40 (was 0.30-0.40). Night shares: new targets from the sun below.
Every other threshold and the gaps (16 adjacent, 14 others) stay; if one blocks, report it, do not change it.
1. Light: about two thirds of the VISIBLE planet lit at launch in Creature, Band and Realm; Industry about half, Space about 40 % (its lights need night). Text column side stays the dark side. State measured lit share per epoch.
   Exposure up: Creature's lit ocean, land and cloud must sit where a photo of Earth does (cloud tops near white, ocean mid-dark blue, land clearly green/ochre). No big black shapes except true night sea.
2. Rim: thin bright blue limb on the lit side and a soft halo outside the disc, fading round to the night side; warm only at the terminator. Round 3's LUT stays, its strength is too low.
3. Land: round 2's greens and patches; 35-50 % of the visible land cloud-free at launch, home bay and islets clear.
4. Clouds: no smeared or combed strokes; swirls with broken edges, fewer (about 5 visible at most), cumulus fields, soft shadows.
5. Space: discrete city lights, veins and dark countryside, orbital ring readable; no milky blanket. Realm: no blobs. Cell: sea not flat black (faint haze-lit sheen).
6. Home: `focus_home()` eases the planet (shortest way, 0.8 s with the epoch morph, ease-out) so home is in view when Creature is chosen; reduced motion jumps. Rotation continues from there.
7. Poles and reduced motion checked by eye (frames). Rotation 210 s stays.
8. Budget as round 3 (8 samples, 40 MB).
Evidence: launch 1080p per epoch, rounds 2/3/4 side by side, 8-longitude sheets, lit-share numbers, a 20 s clip showing a faster test rotation (state the factor) plus focus_home and a morph: /home/diego/Desarrollo/cpore-wt/_agent/planet4.mp4. Planet only.
