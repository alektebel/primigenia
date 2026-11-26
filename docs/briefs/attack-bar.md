# Brief: attack bar at the bottom with cooldown fill (A142, A143)
UI only: godot/ui/petals.gd, game_ui.gd, strings, tests. No core change.
1. Attack icons (the petals in Attack mode) go to a bottom-centre row in slot order with keys 1-4, not around or over the creature. Befriend and other modes stay as they are; check what else uses petals. Safe margins; must not cover the stats tile, quest text or health; 1024x600 to ultrawide, en + es.
2. Cooldown: icon dims on use, its colour refills from BOTTOM to TOP with a clear top edge, short soft flash when ready; early press gives a small shake. No fill on attacks without cooldown. Too little stamina and out of range have their own distinct look (shape or icon, not colour only). Fractions from set_cooldowns (1 = just used, 0 = ready); replace today's ring.
3. Motion rules of AGENTS.md (<= 250 ms, ease-out, no animation on keyboard actions: the fill is state, not animation; the shake is feedback to a refused press).
Tests: positions, no overlap at 4 resolutions, fill fraction pixels at 0/.25/.5/.75/1, states distinct in greyscale; ui_test, play-test, actions, verb_target; e2e seed 1. Evidence JPG sheets.
