# Brief: vertebrae, joints, shoulders, nest texture (playtest 456212, e165fe, 72aad0)
Owner: "vertebras are too big, so are joints"; "the shoulders of the creature seem weird and detached from the creature"; "texture looks a bit wrong" (nest view). Open the three screenshots first, reproduce each from the note.
1. Vertebra and joint meshes: find sizes and who sets them; 3 levels (about 75 %, 55 %, 40 % of today's excess) behind F10 option "joints" for the owner to pick; every body, no gaps opening at bends (walk, run, climb).
2. Shoulders: find why the limb reads detached (root offset, blend radius, skin weights); fix for all bodies, front and hind, at rest and at stride extremes.
3. 72aad0: say what is wrong; fix if clear, otherwise report with crops.
No C change; not posture (godot/locomotion, actor_driver), not hatch. Evidence: before/after crops of the notes' views plus 4 bodies, JPG. Suites: godot-test, play-test, devtools, look tests, studio tests if parts change. Frame cost and triangle counts.
