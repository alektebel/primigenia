# ISL-B island benchmark (draft)

diego-nitroanv1462 / 2026-12-20T14-22-44 / gl_compatibility / opengl3 / llvmpipe (LLVM 23.1.4, 256 bits)

Resolution: [640, 360]. Seconds/spot: 6.0; warmup: 1.0. Smoke only: true.

Wall-clock frame intervals; avg=count/elapsed; nearest-rank p95/p99; arithmetic mean RenderingServer counters; uncapped, vsync disabled. 2 s warm-up per spot excluded, then a fixed lateral sweep of +-sweep metres. Nothing lives in the world (no creatures); grass and flora stay. Sim continues at 1x.

| Spot | Frames | Avg fps | Mean ms | p95 ms | p99 ms | Draw calls | Objects | Primitives | GPU ms | GPU p95 ms | Render CPU ms | Process CPU ms | Tex MB | Video MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| V1 nest | 3 | 0.48 | 2085.42 | 2351.68 | 2351.68 | 858 | 858 | 1136590 | 0.00 | 0.00 | 0.00 | 2085.30 | 204 | 267 |
| V2 pass out | 5 | 0.78 | 1285.41 | 1467.99 | 1467.99 | 599 | 599 | 958374 | 2011.16 | 2340.34 | 2011.97 | 1285.22 | 204 | 273 |
| V3 volcano | 4 | 0.54 | 1867.03 | 2699.20 | 2699.20 | 1025 | 1025 | 1035426 | 1252.19 | 1452.56 | 1251.27 | 1866.84 | 204 | 273 |
| V4 aerial | 6 | 0.92 | 1082.65 | 1230.15 | 1230.15 | 1137 | 1137 | 940177 | 1675.00 | 2686.63 | 1675.78 | 1082.48 | 204 | 273 |
