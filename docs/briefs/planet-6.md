# Brief: planet, final fixes (A116; round 5 approved, seed 1). Small; do not change the look otherwise.
1. Home bay: not round. An open, broken bay with a wide mouth to the sea, side inlets and islets; at night it must not read as a black disc (Band to Space). Same screen position.
2. Mountains: smoother, ridge-and-valley structure from the baked heights; no crumpled paper; check at 1080p.
3. Ice edge: the bake shows a straight latitude line on the seed maps: make it irregular on sphere and poles (streaks too), if it is visible on the planet.
4. Remaining glow discs in Industry; Realm's densest dot fields thinned where the grey test allows. Drop planet_atmo.png if nothing samples it.
5. focus_home(): run the real call in frames (both directions, reduced motion jump). API unchanged for branch ui/start-planet; then merge ui/start-planet's latest commit into a throwaway branch (not pushed, deleted after) and report whether menu tests pass with this planet.
Grey test at launch unchanged and passing, else report. Evidence: launch frames, before/after crops, poles, 12 s clip /home/diego/Desarrollo/cpore-wt/_agent/planet6.mp4.
