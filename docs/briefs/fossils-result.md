# FOS-1 · Fossil finds

The first quest points to three tall neural spines on an articulated backbone. The quill-wounds clue gets an exposed rib cage. Other fossil deposits contain a coiled shell, and old carcasses alternate between a toothed skull with a lower jaw and a three-digit claw. The stage exposes kind, clue and id before inspection. The awarded part is determined in C at inspection time. Each marker keeps its original seeded yaw, and the mesh follows the local ground slope under the upright label.

## Asset checks

1. **Turn it around.** The [comparison sheet](../evidence/look/fossils/comparison.jpg) pairs the old and new geometry for the same five find ids at four azimuths. Each pair uses the same scale, ground plane and 34° elevation. The old markers come from the parent implementation, including its extra quest spikes. The coiled shell has an expanding whorl, the ribs wrap down into the ground, and the skull's open cheek arches separate the crown from the jaw.
2. **Inspect the parts.** Each mesh has two named surfaces, Stone and Bone. Stone carries the fractured bedding and its exposed layers. Bone carries the anatomy. Both use shared, rough, vertex-coloured materials. The three quest spines grow out of the vertebrae.
3. **On the island.** The evidence driver opens Star massif seed 1 through Play and checks each actual marker against its cached mesh. All five ids were present at low, medium and high quality. The five terrain studies use those find positions, visual terrain heights, mesh transforms, the project's meadow textures and a 5 m camera at 30°. Mesa llvmpipe rendered the studies and the comparison sheet. The studies use simplified ground shading. Native framebuffer capture was blocked because Xvfb could not create its local display socket. Grass occlusion, native lighting and the final low/medium/high visual comparison still need a graphical run.
4. **Reopen from files.** A fresh headless Godot process rebuilds the five models from `fossil_models.gd`. Repeated finds resolve to the same ArrayMesh resource. The builder needs no asset imports, textures or random state.
5. **Cost.** Counts below come from the completed Godot meshes. Each uses one mesh instance, two surfaces and zero fossil texture bytes. The two draws are geometry submissions per colour pass. Shadow passes and the pre-existing interaction label have separate costs.

| Form | Seed 1 find | Triangles | Colour-pass draws |
|---|---:|---:|---:|
| [Coiled shell](../evidence/look/fossils/shell-terrain.jpg) | 3002 | 1,326 | 2 |
| [Rib cage](../evidence/look/fossils/ribs-terrain.jpg) | 3001 | 856 | 2 |
| [Quest spine](../evidence/look/fossils/spine-terrain.jpg) | 3000 | 1,184 | 2 |
| [Skull and jaw](../evidence/look/fossils/skull-terrain.jpg) | 3003 | 776 | 2 |
| [Clawed limb](../evidence/look/fossils/claw-terrain.jpg) | 3005 | 612 | 2 |

## Native capture

With the extension built, the evidence driver frames the five finds in daylight and saves the viewport as JPG. The last argument accepts `low`, `medium` or `high`. Use a separate output directory for each tier.

```sh
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 60 godot --headless --audio-driver Dummy \
  --path godot --check-only --script res://game/tests/fossil_evidence.gd
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a godot \
  --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot \
  --script res://game/tests/fossil_evidence.gd -- "$PWD/build/fossil-captures/medium" medium
```

## Verification

- All three new or changed GDScripts passed `--check-only`.
- The focused spined-fossil interaction passed 7/7 checks in Godot with the C world. A viewport E press started inspection of find 3000, the marker was visible on tick 19, and tick 20 hid it and unlocked `espinas_dorsales`. The first-quest E2E has a separate dig-bed step.
- Owner comparison in tracker FOS-1 is pending.
