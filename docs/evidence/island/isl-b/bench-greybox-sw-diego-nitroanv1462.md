# ISL-B island benchmark (greybox)

diego-nitroanv1462 / 2026-12-20T14-29-44 / gl_compatibility / opengl3 / llvmpipe (LLVM 23.1.4, 256 bits)

Resolution: [640, 360]. Seconds/spot: 6.0; warmup: 1.0. Smoke only: true.

Wall-clock frame intervals; avg=count/elapsed; nearest-rank p95/p99; arithmetic mean RenderingServer counters; uncapped, vsync disabled. 2 s warm-up per spot excluded, then a fixed lateral sweep of +-sweep metres. Nothing lives in the world (no creatures); grass and flora stay. Sim continues at 1x.

| Spot | Frames | Avg fps | Mean ms | p95 ms | p99 ms | Draw calls | Objects | Primitives | GPU ms | GPU p95 ms | Render CPU ms | Process CPU ms | Tex MB | Video MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| V1 nest | 2 | 0.22 | 4547.95 | 4755.78 | 4755.78 | 117 | 117 | 1514208 | 0.00 | 0.00 | 0.00 | 4547.80 | 51 | 112 |
| V2 pass out | 3 | 0.35 | 2826.46 | 3350.02 | 3350.02 | 34 | 34 | 1213972 | 5373.83 | 7973.62 | 5374.58 | 2826.27 | 51 | 112 |
| V3 ledge | 2 | 0.23 | 4309.16 | 4581.91 | 4581.91 | 46 | 46 | 1537006 | 3886.21 | 5207.48 | 3885.34 | 4308.84 | 51 | 112 |
| V4 aerial | 1 | 0.09 | 11486.83 | 11486.83 | 11486.83 | 238 | 238 | 1824828 | 2534.60 | 2534.60 | 2534.17 | 11486.52 | 51 | 112 |
