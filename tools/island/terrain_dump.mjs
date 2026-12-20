// Reads a terrain_cli dump (CPTER10) and samples it the way the sim does (core/src/stage_world.c field_ground: cell centred
// samples, two triangles per quad, clamped at the edge). Shared by the island analysis tools.
import fs from 'node:fs';
export function loadDump(path) {
  const b = fs.readFileSync(path), dv = new DataView(b.buffer, b.byteOffset, b.byteLength);
  const n = dv.getInt32(16, true), size = dv.getFloat32(20, true);
  const h = new Float32Array(n * n);
  for (let i = 0; i < n * n; i++) h[i] = dv.getFloat32(28 + 4 * i, true);
  const cell = size / n, half = size / 2;
  const ground = (x, z) => {
    let u = (x + half) / cell - .5, v = (z + half) / cell - .5;
    u = Math.min(Math.max(u, -1), n); v = Math.min(Math.max(v, -1), n);
    const i = Math.min(Math.max(Math.floor(u), 0), n - 2), j = Math.min(Math.max(Math.floor(v), 0), n - 2);
    const fu = Math.min(Math.max(u - i, 0), 1), fv = Math.min(Math.max(v - j, 0), 1), o = j * n + i;
    return fu >= fv ? h[o] + fu * (h[o + 1] - h[o]) + fv * (h[o + n + 1] - h[o + 1]) : h[o] + fv * (h[o + n] - h[o]) + fu * (h[o + n + 1] - h[o + n]);
  };
  // gradient magnitude over the 0.5 m stencil the sim's ground_grad uses (h = 0.25)
  const grade = (x, z, s = .25) => Math.hypot((ground(x + s, z) - ground(x - s, z)) / (2 * s), (ground(x, z + s) - ground(x, z - s)) / (2 * s));
  return { n, size, cell, half, h, ground, grade };
}
export const deg = g => Math.atan(g) * 180 / Math.PI;
