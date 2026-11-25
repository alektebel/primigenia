# Brief: palette and contrast card per biome (A125; first step of G, ground materials; note e1a940)
Art and document only: no shader, scene or core edits on the shipped path; a scratch scene or offline recolour of real game captures is fine.
Owner: a step bolder than realistic on ground colour; light and materials stay realistic (A98). Read docs/LOOK.md, the G section of docs/plans/island-realism.md, godot terrain shader palette.
1. For each Star massif biome (forest, valley meadow, desert, canyon badlands, mesa tundra, snow/summit, beach/reef): 4-5 colours (soil, rock, rock shade, ground cover, accent) in hex and Lab, what each covers, real reference (geology; cite) and what is stretched.
2. Contrast: measure today's rock against soil (Lab, at the game camera, same light, noon/dusk/overcast) and give a minimum per biome as a starting value; creatures must still read on it (existing dist_contrast metric >= 0.10); check colour-blind separation (deutan/protan).
3. Three pictured versions per biome: today, "one step" (recommended), "two steps". Same camera and light, software GL, labelled sheets + one overview sheet, JPG in docs/evidence/ground-cards/. Look at every sheet.
4. docs/plans/ground-cards.md: the card, the numbers, and how G would use it (no build).
