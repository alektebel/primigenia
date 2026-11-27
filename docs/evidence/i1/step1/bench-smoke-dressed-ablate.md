# AL-5 valley benchmark

diego-nitroanv1462 / 2026-11-27T11-46-03 / gl_compatibility / llvmpipe (LLVM 23.1.4, 256 bits)

Resolution: [640, 360]. Seconds/spot: 0.5; warmup: 0.2. Smoke only: true.

Wall-clock frame intervals; avg=count/elapsed; nearest-rank p95/p99; arithmetic mean RenderingServer counters; uncapped, vsync disabled. Per-spot settling excluded. Sim continues at 1x.

| Spot | Frames | Avg fps | p95 ms | p99 ms | Draw calls | Objects | Primitives | GPU ms | GPU p95 ms | CPU ms | Tex MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nest | 1 | 0.27 | 3724.65 | 3724.65 | 1510 | 2144 | 1983152 | 0.00 | 0.00 | 0.00 | 48 |
| valley-grass | 1 | 0.39 | 2557.12 | 2557.12 | 1467 | 2071 | 1787216 | 0.00 | 0.00 | 0.00 | 48 |
| pass | 1 | 0.61 | 1627.98 | 1627.98 | 419 | 1025 | 1525212 | 3402.52 | 3402.52 | 3404.23 | 48 |
| ledge | 1 | 0.58 | 1711.21 | 1711.21 | 208 | 898 | 1459380 | 3438.84 | 3438.84 | 3439.17 | 49 |
| befriend-nest | 1 | 0.72 | 1397.66 | 1397.66 | 1214 | 1904 | 1777050 | 2706.95 | 2706.95 | 2707.38 | 49 |
| raider-nest | 1 | 0.61 | 1626.23 | 1626.23 | 2245 | 2935 | 1893654 | 1484.96 | 1484.96 | 1485.28 | 49 |
| nest off=shadows | 1 | 0.51 | 1946.23 | 1946.23 | 579 | 1299 | 1665568 | 1682.66 | 1682.66 | 1682.61 | 49 |
| valley-grass off=shadows | 1 | 0.69 | 1452.93 | 1452.93 | 519 | 1213 | 1509908 | 1234.40 | 1234.40 | 1234.64 | 49 |
| pass off=shadows | 1 | 0.61 | 1637.06 | 1637.06 | 250 | 728 | 1481120 | 12415.92 | 12415.92 | 12416.15 | 49 |
| ledge off=shadows | 1 | 0.65 | 1536.63 | 1536.63 | 182 | 660 | 1458396 | 2036.83 | 2036.83 | 2037.00 | 49 |
| befriend-nest off=shadows | 1 | 0.81 | 1238.56 | 1238.56 | 456 | 934 | 1498242 | 1755.73 | 1755.73 | 1756.03 | 49 |
| raider-nest off=shadows | 1 | 0.65 | 1533.58 | 1533.58 | 858 | 1336 | 1479702 | 1560.63 | 1560.63 | 1560.73 | 49 |
| nest off=grass | 1 | 0.44 | 2249.54 | 2249.54 | 1505 | 2013 | 1226860 | 1513.50 | 1513.50 | 1513.44 | 49 |
| valley-grass off=grass | 1 | 0.62 | 1601.04 | 1601.04 | 1351 | 1825 | 1001642 | 1121.71 | 1121.71 | 1121.92 | 49 |
| pass off=grass | 1 | 0.77 | 1299.22 | 1299.22 | 405 | 879 | 768540 | 1581.40 | 1581.40 | 1581.65 | 49 |
| ledge off=grass | 1 | 0.63 | 1578.10 | 1578.10 | 195 | 669 | 702768 | 2253.41 | 2253.41 | 2253.27 | 49 |
| befriend-nest off=grass | 1 | 1.02 | 983.97 | 983.97 | 1074 | 1548 | 971032 | 1701.47 | 1701.47 | 1701.70 | 49 |
| raider-nest off=grass | 1 | 0.46 | 2169.14 | 2169.14 | 2216 | 2606 | 1135974 | 1467.73 | 1467.73 | 1467.80 | 49 |

## Ablation: GPU ms per feature (all on minus feature off, mean over spots)

| Feature | Cost ms | Budget ms |
|---|---:|---:|
| shadows | -1608.82 | 1.5 |
| grass | 232.34 | 1.2 |

Code-reading suspects (hypotheses, not measured attribution):

- Grass: default 252,000 blades (756,000 triangles), single broad AABB; shader work even when blades are hidden. godot/game/game.gd:21; godot/game/island/grass.gd:69; godot/game/island/grass.gd:96.
- Sun shadows: medium/high reach 120/200m, two/four cascades plus blended splits. Grass does not cast shadows. godot/game/island/world_light.gd:6; godot/game/island/world_light.gd:23; godot/game/island/grass.gd:95.
- Creature updates: player and creatures within 40m update every frame; locomotion controller, rig deformation and action layer run there. godot/game/actors/actor_host.gd:24; godot/game/actors/actor_host.gd:40; godot/game/actors/actor_driver.gd:311; godot/locomotion/loco_rig_adapter.gd:172.
- Creature geometry builds on setup/load/evolve, not each frame: body uses a skinned mesh. Investigate loading spikes separately. godot/creature/creature.gd:106; godot/creature/creature.gd:369; godot/game/island/island.gd:606.
- Ground mark resampling clears and rebuilds an ArrayMesh on movement/extent changes. godot/game/island/ground_mark.gd:90; godot/game/island/ground_mark.gd:102.
- Optional physical sky refresh: up to twice/second, documented ~100ms CPU pass in software; check enabled setting. godot/game/island/atmosphere.gd:16.
- Per-frame island work updates actors, camera, pointer hover and plants; grass occluder uniforms also upload. godot/game/island/island.gd:1026; godot/game/island/grass.gd:113.
