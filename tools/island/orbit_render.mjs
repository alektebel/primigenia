#!/usr/bin/env node
// orbit_render.mjs: CPU height-field ray-marcher for review videos / stills of terrain_cli dumps (CPTER10). No dependencies
// beyond node + ffmpeg. Honest shape: flat per-triangle normals (the sim's two-triangles-per-cell surface), sun + sky light,
// one sun shadow ray, distance haze. No ambient occlusion, no relief boost.
//
// Sim coordinates: x east, z south, y height (metres). Camera `--fov` is the HORIZONTAL field of view in degrees.
// Common options:
//   --dump FILE            terrain dump (default build/isl-c2/r1-s1.dump)
//   --rotate DEG           rotate terrain about the vertical axis through (0,0). -90 turns a pass facing north (-z) to east (+x).
//   --palette natural|gate [--band lo,hi --hold deg]   gate: <51.6 green, 51.6..lo yellow, lo..hi orange, hi..hold red, >=hold dark red
//   --water H|none         flat blue water plane inside the dump window at height H (default 0 = the sea; the dump floor is -24)
//   --sun AZ,EL            sun compass azimuth (0 N, 90 E, 180 S, 225 SW = default) and elevation (default 225,32)
//   --haze K               haze extinction per metre (default 0.00018)   --aa N   N x N samples per pixel (default 1)
//   --workers N (<=6)      --scratch DIR   frame scratch dir (default <os tmp>/orbit_<name>)
// Orbit:   --orbit --radius 650 --eye 330 --target 0,120,0 --frames 240 --fps 24 --size 960x540 --fov 55 --out v.mp4
//          [--frame-range a,b]  (inclusive; renders only those, skips frames already on disk, encodes only if all exist)
//          Frame 0 is south of the target looking north; the camera then turns once (west, north, east) over the frames.
// Still:   --still --pos x,y,z --look x,y,z --fov 70 --size 1280x720 --out f.jpg      (--pos x,@2,z = 2 m above ground)
// Side by side:   --sbs left.mp4 right.mp4 out.mp4 [--labels "round 1,round 2"]
// Triptych:       --triptych a.jpg b.jpg c.jpg out.jpg
// Contact sheet:  --sheet video.mp4 out.jpg --cols 6 --count 12
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import { spawnSync } from 'node:child_process';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';

const SELF = fileURLToPath(import.meta.url);

// ------------------------------------------------------------------ scene building (main thread)
function loadScene(opt) {
  const b = fs.readFileSync(opt.dump), dv = new DataView(b.buffer, b.byteOffset, b.byteLength);
  const n = dv.getInt32(16, true), size = dv.getFloat32(20, true), nn = n * n;
  const rd = (o) => { const a = new Float32Array(nn); for (let i = 0; i < nn; i++) a[i] = dv.getFloat32(o + 4 * i, true); return a; };
  let h = rd(28), sed = b.length >= 28 + 12 * nn ? rd(28 + 8 * nn) : new Float32Array(nn);
  const cell = size / n, half = size / 2;
  if (opt.rotate) {
    const th = opt.rotate * Math.PI / 180, c = Math.cos(th), s = Math.sin(th);
    const samp = (arr, x, z) => { // same cell-centred two-triangle surface as terrain_dump.mjs ground()
      let u = (x + half) / cell - .5, v = (z + half) / cell - .5;
      u = Math.min(Math.max(u, -1), n); v = Math.min(Math.max(v, -1), n);
      const i = Math.min(Math.max(Math.floor(u), 0), n - 2), j = Math.min(Math.max(Math.floor(v), 0), n - 2);
      const fu = Math.min(Math.max(u - i, 0), 1), fv = Math.min(Math.max(v - j, 0), 1), o = j * n + i;
      return fu >= fv ? arr[o] + fu * (arr[o + 1] - arr[o]) + fv * (arr[o + n + 1] - arr[o + 1]) : arr[o] + fv * (arr[o + n] - arr[o]) + fu * (arr[o + n + 1] - arr[o + n]);
    };
    const h2 = new Float32Array(nn), s2 = new Float32Array(nn);
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
      const xp = -half + (i + .5) * cell, zp = -half + (j + .5) * cell;
      const x = xp * c - zp * s, z = xp * s + zp * c; // inverse of x' = x c + z s, z' = -x s + z c
      h2[j * n + i] = samp(h, x, z); s2[j * n + i] = samp(sed, x, z);
    }
    h = h2; sed = s2;
  }
  // max pyramid over cells (node-inclusive extents)
  const m0 = n - 1, levels = [];
  let cur = new Float32Array(m0 * m0);
  for (let j = 0; j < m0; j++) for (let i = 0; i < m0; i++) { const o = j * n + i; cur[j * m0 + i] = Math.max(h[o], h[o + 1], h[o + n], h[o + n + 1]); }
  levels.push({ m: m0, a: cur });
  while (levels[levels.length - 1].m > 1) {
    const { m, a } = levels[levels.length - 1], m2 = Math.ceil(m / 2), nx = new Float32Array(m2 * m2).fill(-1e9);
    for (let j = 0; j < m; j++) for (let i = 0; i < m; i++) { const k = (j >> 1) * m2 + (i >> 1); if (a[j * m + i] > nx[k]) nx[k] = a[j * m + i]; }
    levels.push({ m: m2, a: nx });
  }
  const share = (f32) => { const sab = new SharedArrayBuffer(f32.byteLength); new Float32Array(sab).set(f32); return sab; };
  let hmax = -1e9, smax = 0;
  for (let i = 0; i < nn; i++) { if (h[i] > hmax) hmax = h[i]; if (sed[i] > smax) smax = sed[i]; }
  return { n, size, cell, half, hmax, smax, h: share(h), sed: share(sed), levels: levels.map(l => ({ m: l.m, a: share(l.a) })) };
}

// ------------------------------------------------------------------ worker: tracing + shading
function makeTracer(sc, opt) {
  const { n, cell, half, hmax } = sc;
  const h = new Float32Array(sc.h), sed = new Float32Array(sc.sed);
  const lv = sc.levels.map(l => ({ m: l.m, a: new Float32Array(l.a) }));
  const top = lv.length - 1, x0 = -half + .5 * cell, xmin = x0, xmax = x0 + (n - 1) * cell;
  const eps = cell * 1e-3;
  const hit = { nx: 0, ny: 1, nz: 0, u: 0, v: 0 };
  // returns t of first hit in [0,tmax] or -1; any=true: first hit of any kind (shadow ray)
  function trace(ox, oy, oz, dx, dy, dz, tmax, any) {
    // clip to the window box
    let t0 = 0, t1 = tmax;
    const clip = (o, d, lo, hi) => {
      if (Math.abs(d) < 1e-12) return o >= lo && o <= hi;
      let a = (lo - o) / d, b = (hi - o) / d; if (a > b) { const q = a; a = b; b = q; }
      if (a > t0) t0 = a; if (b < t1) t1 = b; return t0 <= t1;
    };
    if (!clip(ox, dx, xmin, xmax) || !clip(oz, dz, xmin, xmax)) return -1;
    if (!clip(oy, dy, -1e4, hmax + 1)) return -1;
    let t = t0 + eps, L = top, it = 0;
    const idx = dx !== 0 ? 1 / dx : 1e30, idz = dz !== 0 ? 1 / dz : 1e30;
    while (t < t1 && it++ < 6000) {
      const px = ox + dx * t, pz = oz + dz * t;
      let i = Math.floor((px - x0) / cell), j = Math.floor((pz - x0) / cell);
      if (i < 0) i = 0; else if (i > n - 2) i = n - 2; if (j < 0) j = 0; else if (j > n - 2) j = n - 2;
      const bi = i >> L, bj = j >> L, s = (1 << L) * cell;
      const xl = x0 + bi * s, zl = x0 + bj * s;
      const tx = dx > 0 ? (xl + s - ox) * idx : dx < 0 ? (xl - ox) * idx : 1e30;
      const tz = dz > 0 ? (zl + s - oz) * idz : dz < 0 ? (zl - oz) * idz : 1e30;
      let te = tx < tz ? tx : tz; if (te > t1) te = t1;
      const ya = oy + dy * t, yb = oy + dy * te, ymin = ya < yb ? ya : yb;
      if (ymin > lv[L].a[bj * lv[L].m + bi]) { t = te + eps; if (L < top) L++; continue; }
      if (L > 0) { L--; continue; }
      // cell: two triangles
      const o = j * n + i, xa = x0 + i * cell, za = x0 + j * cell, xb = xa + cell, zb = za + cell;
      const hA = h[o], hB = h[o + 1], hC = h[o + n], hD = h[o + n + 1]; // A(i,j) B(i+1,j) C(i,j+1) D(i+1,j+1)
      let best = -1, bn = 0;
      for (let k = 0; k < 2; k++) {
        // tri0: A,B,D ; tri1: A,C,D
        const ax = xa, ay = hA, az = za, bx = k ? xa : xb, by = k ? hC : hB, bz = k ? zb : za, cx = xb, cy = hD, cz = zb;
        const e1x = bx - ax, e1y = by - ay, e1z = bz - az, e2x = cx - ax, e2y = cy - ay, e2z = cz - az;
        const px_ = dy * e2z - dz * e2y, py_ = dz * e2x - dx * e2z, pz_ = dx * e2y - dy * e2x;
        const det = e1x * px_ + e1y * py_ + e1z * pz_;
        if (Math.abs(det) < 1e-12) continue;
        const id = 1 / det, sx = ox - ax, sy = oy - ay, sz = oz - az;
        const uu = (sx * px_ + sy * py_ + sz * pz_) * id; if (uu < -1e-6 || uu > 1 + 1e-6) continue;
        const qx = sy * e1z - sz * e1y, qy = sz * e1x - sx * e1z, qz = sx * e1y - sy * e1x;
        const vv = (dx * qx + dy * qy + dz * qz) * id; if (vv < -1e-6 || uu + vv > 1 + 1e-6) continue;
        const tt = (e2x * qx + e2y * qy + e2z * qz) * id;
        if (tt < t - 2 * eps || tt > te + 2 * eps || tt < 0 || tt > tmax) continue;
        if (best < 0 || tt < best) {
          best = tt; bn = k;
          let nx = e1y * e2z - e1z * e2y, ny = e1z * e2x - e1x * e2z, nz = e1x * e2y - e1y * e2x;
          if (ny < 0) { nx = -nx; ny = -ny; nz = -nz; }
          const l = 1 / Math.hypot(nx, ny, nz); hit.nx = nx * l; hit.ny = ny * l; hit.nz = nz * l;
        }
      }
      if (best >= 0) { if (any) return best; return best; }
      t = te + eps;
    }
    return -1;
  }
  function sedAt(x, z) {
    let u = (x - x0) / cell, v = (z - x0) / cell;
    u = Math.min(Math.max(u, 0), n - 1.001); v = Math.min(Math.max(v, 0), n - 1.001);
    const i = Math.floor(u), j = Math.floor(v), fu = u - i, fv = v - j, o = j * n + i;
    return (sed[o] * (1 - fu) + sed[o + 1] * fu) * (1 - fv) + (sed[o + n] * (1 - fu) + sed[o + n + 1] * fu) * fv;
  }
  return { trace, hit, sedAt, xmin, xmax };
}

const sstep = (a, b, x) => { const t = Math.min(Math.max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t); };
const mix3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
function hash2(x, y) { let h = Math.imul(x | 0, 374761393) ^ Math.imul(y | 0, 668265263); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function vnoise(x, y) { const xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi, sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  return (hash2(xi, yi) * (1 - sx) + hash2(xi + 1, yi) * sx) * (1 - sy) + (hash2(xi, yi + 1) * (1 - sx) + hash2(xi + 1, yi + 1) * sx) * sy; }

function startWorker() {
  const { sc, opt } = workerData;
  const T = makeTracer(sc, opt);
  const sunAz = opt.sun[0] * Math.PI / 180, sunEl = opt.sun[1] * Math.PI / 180;
  const sun = [Math.sin(sunAz) * Math.cos(sunEl), Math.sin(sunEl), -Math.cos(sunAz) * Math.cos(sunEl)]; // az 0 = north (-z), 90 = east (+x)
  const SKY_TOP = [88, 128, 190], SKY_HOR = [186, 204, 222], SUN_C = [1.0, .93, .80];
  const sky = (dx, dy, dz) => {
    const t = Math.pow(Math.min(Math.max(dy, 0), 1), .55), c = mix3(SKY_HOR, SKY_TOP, t);
    const g = Math.max(0, dx * sun[0] + dy * sun[1] + dz * sun[2]), glow = Math.pow(g, 64) * 0.5 + Math.pow(g, 8) * 0.12;
    return [Math.min(255, c[0] + glow * 255), Math.min(255, c[1] + glow * 240), Math.min(255, c[2] + glow * 200)];
  };
  const waterY = opt.water; // number or null
  const rock = [112, 102, 94], scree = [168, 154, 134], grass = [98, 112, 62];
  const shade = (ox, oy, oz, dx, dy, dz) => {
    const tmax = 12000;
    let th = T.trace(ox, oy, oz, dx, dy, dz, tmax, false);
    let kind = th >= 0 ? 1 : 0, nx = 0, ny = 1, nz = 0;
    if (th >= 0) { nx = T.hit.nx; ny = T.hit.ny; nz = T.hit.nz; }
    // water plane inside window, sea plane (y=0) outside
    let tw = -1;
    const px = (t) => ox + dx * t, pz = (t) => oz + dz * t;
    const inWin = (x, z) => x >= T.xmin && x <= T.xmax && z >= T.xmin && z <= T.xmax;
    if (dy < 0) {
      const ty0 = (0 - oy) / dy;
      if (waterY !== null) {
        const tyw = (waterY - oy) / dy;
        if (tyw > 0 && inWin(px(tyw), pz(tyw))) tw = tyw;
        else if (ty0 > 0 && !inWin(px(ty0), pz(ty0))) tw = ty0;
      } else if (ty0 > 0 && !inWin(px(ty0), pz(ty0))) tw = ty0;
    }
    if (tw > 0 && (th < 0 || tw < th)) { th = tw; kind = 2; nx = 0; ny = 1; nz = 0; }
    if (kind === 0) return sky(dx, dy, dz);
    const hx = ox + dx * th, hy = oy + dy * th, hz = oz + dz * th;
    let base;
    const ang = Math.acos(Math.min(1, ny)) * 180 / Math.PI;
    if (kind === 2) base = [34, 74, 112];
    else if (opt.palette === 'gate') {
      const [lo, hi] = opt.band, hold = opt.hold;
      base = ang < 51.6 ? [96, 150, 72] : ang < lo ? [226, 204, 72] : ang < hi ? [232, 138, 48] : ang < hold ? [206, 56, 48] : [110, 24, 28];
    } else {
      const nzz = vnoise(hx / 3.1, hz / 3.1) * .6 + vnoise(hx / 0.9, hz / 0.9) * .4, tone = .86 + .28 * nzz;
      const rw = sstep(43, 47, ang);
      let sw;
      if (sc.smax > 0.5) { const sd = T.sedAt(hx, hz); sw = sstep(0.25, 1.5, sd) * sstep(10, 16, ang) * (1 - rw); } // deposited by thermal/droplet passes
      else sw = sstep(28, 32, ang) * (1 - rw);
      let c = mix3(grass, scree, sw); c = mix3(c, rock, rw);
      base = [c[0] * tone, c[1] * tone, c[2] * tone];
    }
    // light: sun diffuse with one shadow ray + sky light (hemispheric)
    let sh = 1; const nd = nx * sun[0] + ny * sun[1] + nz * sun[2];
    if (nd > 0) {
      const so = 0.3;
      if (T.trace(hx + nx * so, hy + ny * so, hz + nz * so, sun[0], sun[1], sun[2], 6000, true) >= 0) sh = 0;
    }
    const diff = Math.max(0, nd) * sh, skyl = (0.55 + 0.45 * ny) * 0.50;
    let r = base[0] * (SUN_C[0] * diff * 0.95 + skyl * .86), g = base[1] * (SUN_C[1] * diff * 0.95 + skyl * .92), b = base[2] * (SUN_C[2] * diff * 0.95 + skyl * 1.0);
    // haze
    const f = 1 - Math.exp(-th * opt.haze), hz2 = sky(dx, 0.02, dz);
    r += (hz2[0] - r) * f; g += (hz2[1] - g) * f; b += (hz2[2] - b) * f;
    return [r, g, b];
  };
  parentPort.on('message', (job) => {
    const { cam, W, H, y0, y1, buf } = job, out = new Uint8Array(buf);
    const tanH = Math.tan(cam.fov * Math.PI / 360), aa = opt.aa;
    // camera basis from eye->look
    let fx = cam.look[0] - cam.eye[0], fy = cam.look[1] - cam.eye[1], fz = cam.look[2] - cam.eye[2];
    const fl = Math.hypot(fx, fy, fz); fx /= fl; fy /= fl; fz /= fl;
    let rx = -fz, ry = 0, rz = fx; const rl = Math.hypot(rx, rz) || 1; rx /= rl; rz /= rl; // right = f x up(0,1,0) normalised: (-fz,0,fx)
    const ux = ry * fz - rz * fy, uy = rz * fx - rx * fz, uz = rx * fy - ry * fx; // up = right x f... sign fixed below
    let Ux = -ux, Uy = -uy, Uz = -uz; if (Uy < 0) { Ux = ux; Uy = uy; Uz = uz; }
    for (let y = y0; y < y1; y++) for (let x = 0; x < W; x++) {
      let R = 0, G = 0, B = 0;
      for (let sy = 0; sy < aa; sy++) for (let sx = 0; sx < aa; sx++) {
        const px = ((x + (sx + .5) / aa) / W * 2 - 1) * tanH, py = (1 - (y + (sy + .5) / aa) / H * 2) * tanH * H / W;
        let dx = fx + rx * px + Ux * py, dy = fy + ry * px + Uy * py, dz = fz + rz * px + Uz * py;
        const l = Math.hypot(dx, dy, dz); dx /= l; dy /= l; dz /= l;
        const c = shade(cam.eye[0], cam.eye[1], cam.eye[2], dx, dy, dz);
        R += c[0]; G += c[1]; B += c[2];
      }
      const o = (y * W + x) * 3, k = 1 / (aa * aa);
      out[o] = Math.min(255, R * k); out[o + 1] = Math.min(255, G * k); out[o + 2] = Math.min(255, B * k);
    }
    parentPort.postMessage({ done: job.id });
  });
}

// ------------------------------------------------------------------ main thread: CLI, pool, files
function crcTable() { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; }
const CT = crcTable();
const crc32 = (buf) => { let c = 0xffffffff; for (let i = 0; i < buf.length; i++) c = CT[(c ^ buf[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
function writePng(file, rgb, W, H) {
  const raw = Buffer.alloc((W * 3 + 1) * H);
  for (let y = 0; y < H; y++) { raw[y * (W * 3 + 1)] = 0; Buffer.from(rgb.buffer, rgb.byteOffset + y * W * 3, W * 3).copy(raw, y * (W * 3 + 1) + 1); }
  const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const c = Buffer.alloc(4); c.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, c]); };
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(W, 0); ihdr.writeUInt32BE(H, 4); ihdr[8] = 8; ihdr[9] = 2;
  fs.writeFileSync(file + '.tmp', Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 3 })), chunk('IEND', Buffer.alloc(0))]));
  fs.renameSync(file + '.tmp', file);
}

function parseArgs(argv) {
  const o = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith('--')) { const k = a.slice(2); const nx = argv[i + 1]; if (nx === undefined || nx.startsWith('--')) o[k] = true; else { o[k] = nx; i++; } } else o._.push(a);
  }
  return o;
}
const nums = (s) => String(s).split(',').map(Number);
function ff(args) { const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { stdio: ['ignore', 'inherit', 'inherit'] }); if (r.status !== 0) throw new Error('ffmpeg failed: ' + args.join(' ')); }

async function main() {
  const a = parseArgs(process.argv.slice(2));
  // --- pure ffmpeg modes
  if (a.sbs) {
    const [l, r, out] = a._.length >= 3 ? a._ : [a.sbs, ...a._];
    const labels = a.labels ? String(a.labels).split(',') : null;
    const hasDraw = spawnSync('ffmpeg', ['-hide_banner', '-filters']).stdout.toString().includes('drawtext');
    const lab = (i) => labels && hasDraw ? `,drawtext=text='${(labels[i] || '').replace(/'/g, '')}':x=12:y=10:fontsize=22:fontcolor=white:box=1:boxcolor=black@0.5:boxborderw=5` : '';
    ff(['-i', l, '-i', r, '-filter_complex', `[0:v]setsar=1${lab(0)}[a];[1:v]setsar=1${lab(1)}[b];[a][b]hstack=inputs=2,format=yuv420p`, '-c:v', 'libx264', '-crf', '26', '-preset', 'medium', out]);
    return;
  }
  if (a.triptych) { const [x, y, z, out] = a._.length >= 4 ? a._ : [a.triptych, ...a._]; ff(['-i', x, '-i', y, '-i', z, '-filter_complex', 'hstack=inputs=3', '-q:v', '3', out]); return; }
  if (a.sheet) {
    const [vid, out] = a._.length >= 2 ? a._ : [a.sheet, ...a._];
    const cols = +(a.cols || 6), count = +(a.count || 12), rows = Math.ceil(count / cols);
    const pr = spawnSync('ffprobe', ['-v', 'error', '-count_packets', '-select_streams', 'v:0', '-show_entries', 'stream=nb_read_packets', '-of', 'csv=p=0', vid]);
    const total = parseInt(pr.stdout.toString(), 10) || count, step = Math.max(1, Math.floor(total / count));
    ff(['-i', vid, '-vf', `select='not(mod(n\\,${step}))',scale=${a.tile || 480}:-2,tile=${cols}x${rows}`, '-frames:v', '1', '-q:v', '3', out]);
    return;
  }
  // --- render modes
  const opt = {
    dump: a.dump || 'build/isl-c2/r1-s1.dump', rotate: a.rotate ? +a.rotate : 0, palette: a.palette || 'natural',
    band: a.band ? nums(a.band) : [58, 68], hold: a.hold ? +a.hold : 76,
    water: a.water === 'none' ? null : a.water !== undefined ? +a.water : (a['sea-level'] !== undefined ? +a['sea-level'] : 0),
    sun: a.sun ? nums(a.sun) : [225, 32], haze: a.haze ? +a.haze : 0.00018, aa: +(a.aa || 1),
  };
  const [W, H] = String(a.size || (a.still ? '1280x720' : '960x540')).split('x').map(Number);
  const sc = loadScene(opt);
  const nw = Math.min(6, +(a.workers || 6));
  const workers = []; for (let i = 0; i < nw; i++) workers.push(new Worker(SELF, { workerData: { sc, opt } }));
  const renderFrame = (cam) => new Promise((resolve) => {
    const sab = new SharedArrayBuffer(W * H * 3), bands = 24, bh = Math.ceil(H / bands); let next = 0, pending = 0;
    const feed = (w) => { if (next >= bands) return; const y0 = next * bh, y1 = Math.min(H, y0 + bh); next++; pending++; w.postMessage({ id: next, cam, W, H, y0, y1, buf: sab }); };
    for (const w of workers) { w.removeAllListeners('message'); w.on('message', () => { pending--; if (next < bands) feed(w); else if (pending === 0) resolve(new Uint8Array(sab)); }); feed(w); }
  });
  const groundAt = (x, z) => { // for @h eye heights: trace straight down
    const T = makeTracer(sc, opt); const t = T.trace(x, sc.hmax + 10, z, 0, -1, 0, 1e5, false); return t < 0 ? 0 : sc.hmax + 10 - t;
  };
  const t0 = Date.now();
  try {
    if (a.still) {
      let pos = String(a.pos).split(','); const look = nums(a.look);
      const px = +pos[0], pz = +pos[2], py = String(pos[1]).startsWith('@') ? groundAt(px, pz) + +pos[1].slice(1) : +pos[1];
      const rgb = await renderFrame({ eye: [px, py, pz], look, fov: +(a.fov || 70) });
      const tmp = path.join(os.tmpdir(), `orbit_still_${process.pid}.png`); writePng(tmp, rgb, W, H);
      ff(['-i', tmp, '-q:v', '2', a.out]); fs.unlinkSync(tmp);
      console.log(`still ${W}x${H} aa${opt.aa}: ${((Date.now() - t0) / 1000).toFixed(1)} s -> ${a.out}`);
    } else if (a.orbit) {
      const R = +a.radius, eyeH = +a.eye, tg = nums(a.target), frames = +(a.frames || 240), fps = +(a.fps || 24), fov = +(a.fov || 55);
      const out = String(a.out), isMp4 = out.endsWith('.mp4'), name = path.basename(out, '.mp4');
      const dir = a.scratch ? String(a.scratch) : path.join(os.tmpdir(), 'orbit_' + name);
      fs.mkdirSync(dir, { recursive: true });
      const [fa, fb] = a['frame-range'] ? nums(a['frame-range']) : [0, frames - 1];
      for (let f = fa; f <= fb; f++) {
        const file = path.join(dir, `f${String(f).padStart(5, '0')}.png`);
        if (fs.existsSync(file)) continue;
        const th = 2 * Math.PI * f / frames, t1 = Date.now();
        const rgb = await renderFrame({ eye: [tg[0] + R * Math.sin(th), eyeH, tg[2] + R * Math.cos(th)], look: tg, fov });
        writePng(file, rgb, W, H);
        console.log(`frame ${f}: ${((Date.now() - t1) / 1000).toFixed(1)} s`);
      }
      let all = true; for (let f = 0; f < frames; f++) if (!fs.existsSync(path.join(dir, `f${String(f).padStart(5, '0')}.png`))) { all = false; break; }
      if (all && isMp4) {
        fs.mkdirSync(path.dirname(path.resolve(out)), { recursive: true });
        let crf = 28;
        for (let tries = 0; tries < 4; tries++, crf += 3) {
          ff(['-framerate', String(fps), '-i', path.join(dir, 'f%05d.png'), '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', String(crf), '-preset', 'medium', out]);
          if (fs.statSync(out).size <= 6e6) break;
        }
        console.log(`encoded ${out} (${(fs.statSync(out).size / 1e6).toFixed(1)} MB, crf ${crf})`);
      } else if (isMp4) console.log('not all frames present; not encoding (frames in ' + dir + ')');
      else console.log('frames in ' + dir);
    } else { console.error('need --orbit, --still, --sbs, --triptych or --sheet (see header)'); process.exitCode = 2; }
  } finally { for (const w of workers) w.terminate(); }
}

if (isMainThread) main().catch((e) => { console.error(e); process.exit(1); }); else startWorker();
