'use strict';
// Night lab generators (pure JS, no GL): seeded RNG, star catalogue, galaxy band bake, moon albedo bake, astronomy helpers.
// Everything is a pure function of the seed so the shipped game can port it to C (docs/plans/night-sky.md section 3.1).
(function (G) {
  const PI = Math.PI, TAU = PI * 2, D2R = PI / 180;
  function rng(seed) { let a = seed >>> 0; return function () { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
  // ---- 3D value noise (seeded lattice), used for the galaxy band and the moon
  function makeNoise(seed) {
    const r = rng(seed), N = 256, perm = new Uint8Array(512), val = new Float32Array(N);
    for (let i = 0; i < N; i++) { perm[i] = i; val[i] = r(); }
    for (let i = N - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); const t = perm[i]; perm[i] = perm[j]; perm[j] = t; }
    for (let i = 0; i < N; i++) perm[N + i] = perm[i];
    const f = t => t * t * (3 - 2 * t);
    function n3(x, y, z) {
      const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z), xf = f(x - xi), yf = f(y - yi), zf = f(z - zi);
      const X = xi & 255, Y = yi & 255, Z = zi & 255;
      const h = (a, b, c) => val[perm[perm[perm[(X + a) & 255] + ((Y + b) & 255)] + ((Z + c) & 255)]];
      const x00 = h(0, 0, 0) + (h(1, 0, 0) - h(0, 0, 0)) * xf, x10 = h(0, 1, 0) + (h(1, 1, 0) - h(0, 1, 0)) * xf;
      const x01 = h(0, 0, 1) + (h(1, 0, 1) - h(0, 0, 1)) * xf, x11 = h(0, 1, 1) + (h(1, 1, 1) - h(0, 1, 1)) * xf;
      const y0 = x00 + (x10 - x00) * yf, y1 = x01 + (x11 - x01) * yf;
      return y0 + (y1 - y0) * zf;
    }
    function fbm(x, y, z, oct) { let s = 0, a = 0.5, n = 0; for (let i = 0; i < oct; i++) { s += a * n3(x, y, z); n += a; x = x * 2.03 + 11.1; y = y * 2.03 + 3.7; z = z * 2.03 + 5.3; a *= 0.5; } return s / n; }
    return { n3, fbm };
  }
  // ---- colour: B-V index -> blackbody temperature (Ballesteros 2012) -> linear RGB (Planckian fit), normalised to luminance 1
  function bvToTemp(bv) { return 4600 * (1 / (0.92 * bv + 1.7) + 1 / (0.92 * bv + 0.62)); }
  function tempToRGB(T) {
    const t = T / 100; let r, g, b;
    if (t <= 66) { r = 255; g = 99.4708025861 * Math.log(t) - 161.1195681661; } else { r = 329.698727446 * Math.pow(t - 60, -0.1332047592); g = 288.1221695283 * Math.pow(t - 60, -0.0755148492); }
    if (t >= 66) b = 255; else if (t <= 19) b = 0; else b = 138.5177312231 * Math.log(t - 10) - 305.0447927307;
    const c = v => Math.pow(Math.min(255, Math.max(0, v)) / 255, 2.2);
    r = c(r); g = c(g); b = c(b);
    const L = 0.2126 * r + 0.7152 * g + 0.0722 * b; return [r / L, g / L, b / L];
  }
  // ---- astronomy
  const A_EQ2GAL = [-0.0548755604, -0.8734370902, -0.4838350155, 0.4941094279, -0.4448296300, 0.7469822445, -0.8676661490, -0.1980763734, 0.4559837762];
  function galToEq(l, b) { // unit equatorial vector of galactic (l, b) degrees
    const g = [Math.cos(b * D2R) * Math.cos(l * D2R), Math.cos(b * D2R) * Math.sin(l * D2R), Math.sin(b * D2R)], A = A_EQ2GAL;
    return [A[0] * g[0] + A[3] * g[1] + A[6] * g[2], A[1] * g[0] + A[4] * g[1] + A[7] * g[2], A[2] * g[0] + A[5] * g[1] + A[8] * g[2]];
  }
  // celestial -> horizontal (rows East, Up, South). lst and lat in radians.
  function c2h(lst, lat) {
    const sl = Math.sin(lst), cl = Math.cos(lst), sp = Math.sin(lat), cp = Math.cos(lat);
    return [-sl, cl, 0, cp * cl, cp * sl, sp, sp * cl, sp * sl, -cp];
  }
  function mulMV(m, v) { return [m[0] * v[0] + m[1] * v[1] + m[2] * v[2], m[3] * v[0] + m[4] * v[1] + m[5] * v[2], m[6] * v[0] + m[7] * v[1] + m[8] * v[2]]; }
  function mulMM(a, b) { const o = new Array(9); for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) o[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j]; return o; }
  function transp(m) { return [m[0], m[3], m[6], m[1], m[4], m[7], m[2], m[5], m[8]]; }
  function eclVec(lon, lat, eps) { // ecliptic (lon, lat radians) -> celestial unit vector, obliquity eps
    const x = Math.cos(lat) * Math.cos(lon), y = Math.cos(lat) * Math.sin(lon), z = Math.sin(lat), ce = Math.cos(eps), se = Math.sin(eps);
    return [x, y * ce - z * se, y * se + z * ce];
  }
  function norm(v) { const l = Math.hypot(v[0], v[1], v[2]); return [v[0] / l, v[1] / l, v[2] / l]; }
  function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
  function cross(a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; }

  // ---- galaxy band bake: equirectangular (l, b), RGB = sqrt(emission / EMAX), dust already applied. Seeded.
  const MW_W = 1024, MW_H = 512, MW_EMAX = 4.0;
  function bakeGalaxy(seed) {
    const nz = makeNoise(seed ^ 0x9e37), nz2 = makeNoise(seed ^ 0x51ed), r = rng(seed ^ 0xabc);
    const neb = []; // emission nebulae: a handful of pink H-II blobs hugging the plane, mostly toward the core
    for (let i = 0; i < 9; i++) neb.push({ l: (r() < 0.6 ? (r() - 0.5) * 100 : r() * 360 - 180), b: (r() - 0.5) * 6, s: 1.2 + r() * 3.2, a: 0.4 + r() * 0.9 });
    const px = new Uint8Array(MW_W * MW_H * 4), lum = new Float32Array(MW_W * MW_H);
    for (let j = 0; j < MW_H; j++) {
      const b = ((j + 0.5) / MW_H - 0.5) * 180; // degrees
      for (let i = 0; i < MW_W; i++) {
        let l = ((i + 0.5) / MW_W - 0.5) * 360; // -180..180, l=0 at the centre column
        const cb = Math.cos(b * D2R), x = cb * Math.cos(l * D2R), y = cb * Math.sin(l * D2R), z = Math.sin(b * D2R);
        const bulge = Math.exp(-Math.pow(l / 24, 2)) * Math.exp(-Math.pow(b / 11, 2));       // central bulge, a little flattened
        const inner = Math.exp(-Math.pow(l / 62, 2));                                          // the thick inner disc
        const warp = (nz.fbm(x * 2.2 + 4, y * 2.2, z * 2.2, 3) - 0.5) * 7;                  // the band wanders: it is not a straight stripe
        const bb = b - warp * (0.4 + inner);
        const hz = 5.2 + 3.2 * inner;                                                           // scale height in degrees
        const disc = Math.exp(-Math.pow(bb / hz, 2)) * (0.30 + 0.55 * inner) + 0.14 * Math.exp(-Math.pow(bb / 14, 2)) * (0.3 + inner);
        // star clouds: big clumps along the plane (the Scutum, Sagittarius, Cygnus clouds)
        const clump = Math.pow(nz.fbm(x * 5 + 9, y * 5 + 1, z * 5 + 3, 5), 1.6) * 2.4 + 0.22;
        const fine = 0.78 + 0.44 * nz2.fbm(x * 34, y * 34, z * 34, 3);
        let em = (disc * clump + 1.35 * bulge * (0.5 + 0.8 * clump)) * fine;
        // dust: a broad Great-Rift lane splitting the band, plus filaments (ridged noise) that cross the core and fade outward
        const laneC = 1.2 + 2.6 * Math.sin(l * D2R * 2.0 + 0.7) * inner + warp * 0.35;
        const lane = Math.exp(-Math.pow((b - laneC) / (2.6 + 2.0 * bulge * 3), 2)) * (0.45 + 0.9 * inner);
        const rid = 1 - Math.abs(nz.fbm(x * 9 + 20, y * 9, z * 9 + 7, 5) * 2 - 1);
        const fil = Math.pow(rid, 4.0) * Math.exp(-Math.pow(bb / (4.5 + 3 * inner), 2)) * (0.6 + 1.1 * inner);
        const wisp = Math.max(0, nz2.fbm(x * 15 + 3, y * 15, z * 15 + 1, 4) - 0.52) * 3.4 * Math.exp(-Math.pow(bb / 9, 2)) * (0.5 + inner);
        let tau = lane * 1.6 + fil * 1.5 + wisp * 1.4;
        const tr = Math.exp(-tau * 1.0), tg = Math.exp(-tau * 1.28), tb = Math.exp(-tau * 1.75);   // dust reddens what it lets through
        // colour: warm old bulge against cool young disc
        const w = Math.min(1, bulge * 1.35 + 0.35 * inner * Math.exp(-Math.pow(b / 6, 2)));
        let R = (0.62 + 0.38 * w) * 1.0, Gc = (0.74 + 0.08 * w) * 1.0, B = 1.0 - 0.52 * w;
        let er = em * R * tr, eg = em * Gc * tg, eb = em * B * tb;
        for (let k = 0; k < neb.length; k++) {
          const n = neb[k]; let dl = l - n.l; if (dl > 180) dl -= 360; if (dl < -180) dl += 360;
          const d2 = (dl * dl + (b - n.b) * (b - n.b)) / (n.s * n.s);
          if (d2 < 9) { const a = n.a * Math.exp(-d2) * (0.4 + 0.9 * nz2.fbm(x * 22 + k, y * 22, z * 22, 3)) * 0.07; er += a * 1.0 * Math.min(1, tr + 0.3); eg += a * 0.22; eb += a * 0.36; }
        }
        const idx = (j * MW_W + i);
        lum[idx] = 0.2126 * er + 0.7152 * eg + 0.0722 * eb;
        const f = v => Math.max(0, Math.min(255, Math.round(Math.sqrt(v / MW_EMAX) * 255)));
        px[idx * 4] = f(er); px[idx * 4 + 1] = f(eg); px[idx * 4 + 2] = f(eb); px[idx * 4 + 3] = 255;
      }
    }
    return { px, lum, w: MW_W, h: MW_H, emax: MW_EMAX };
  }
  function lumAt(mw, l, b) { // l in -180..180, b in -90..90 degrees
    const i = Math.min(mw.w - 1, Math.max(0, Math.floor((l / 360 + 0.5) * mw.w))), j = Math.min(mw.h - 1, Math.max(0, Math.floor((b / 180 + 0.5) * mw.h)));
    return mw.lum[j * mw.w + i];
  }

  // ---- star catalogue. Real counts (to magnitude m): 15, 48, 171, 513, 1602, 4800, 9100 (6.5), ~28000 (7.5): they triple per magnitude.
  const BIN_COUNTS = [[-1.5, 0.5, 6], [0.5, 1.5, 14], [1.5, 2.5, 48], [2.5, 3.5, 171], [3.5, 4.5, 513], [4.5, 5.5, 1602], [5.5, 6.5, 4800], [6.5, 7.5, 14000]];
  // fictional but plausible names for the brightest stars; they get fixed magnitudes and temperatures
  const NAMED = [
    { n: 'Vesper', m: -1.35, bv: 0.0 }, { n: 'Arkos', m: -0.55, bv: 1.35 }, { n: 'Nahar', m: -0.1, bv: -0.2 }, { n: 'Tavane', m: 0.2, bv: 0.6 },
    { n: 'Orun', m: 0.75, bv: 1.75 }, { n: 'Lyth', m: 0.95, bv: -0.18 }, { n: 'Cetis', m: 1.25, bv: 0.05 }, { n: 'Solm', m: 1.55, bv: 0.7 }, { n: 'Ilth', m: 1.8, bv: 1.1 }
  ];
  function genCatalogue(seed, mw) {
    const r = rng(seed ^ 0x57a45), out = [];
    const pick = function (mag) { // direction: uniform sphere, with faint stars concentrated toward the band (rejection against the baked emission)
      const wBand = Math.min(1, Math.max(0, (mag - 2.5) / 4.0));
      for (let t = 0; t < 60; t++) {
        const z = r() * 2 - 1, a = r() * TAU, s = Math.sqrt(1 - z * z), v = [s * Math.cos(a), s * Math.sin(a), z]; // galactic frame vector
        const l = Math.atan2(v[1], v[0]) / D2R, b = Math.asin(v[2]) / D2R;
        const e = lumAt(mw, l, b);
        const acc = (1 - wBand) * 0.25 + wBand * Math.min(1, 0.04 + e * 0.9);
        if (r() < acc) return v;
      }
      const z = r() * 2 - 1, a = r() * TAU, s = Math.sqrt(1 - z * z); return [s * Math.cos(a), s * Math.sin(a), z];
    };
    BIN_COUNTS.forEach(function (bin) {
      for (let i = 0; i < bin[2]; i++) {
        // magnitude within the bin, density rising 10^(0.48 m)
        const k = 0.48 * Math.LN10, u = r(), m = bin[0] + Math.log(1 + u * (Math.exp(k * (bin[1] - bin[0])) - 1)) / k;
        out.push({ m: m, v: pick(m), bv: sampleBV(r, m), named: null });
      }
    });
    // named bright stars overwrite the brightest slots
    out.sort(function (a, b) { return a.m - b.m; });
    NAMED.forEach(function (nm, i) { out[i].m = nm.m; out[i].bv = nm.bv; out[i].named = nm.n; });
    // pole star: magnitude 2.0 within 3 deg of the north celestial pole (celestial frame is converted by the caller; marked here)
    return out;
  }
  function sampleBV(r, m) {
    // mostly white to yellow-white (B-V 0..0.8), a thin blue tail and an orange/red giant tail; bright stars skew toward giants and hot stars
    const u = r(); let bv;
    if (u < 0.10) bv = -0.25 + r() * 0.25;            // hot blue-white
    else if (u < 0.55) bv = 0.0 + r() * 0.5;          // white
    else if (u < 0.82) bv = 0.5 + r() * 0.35;         // yellow-white to yellow
    else if (u < 0.95) bv = 0.85 + r() * 0.5;         // orange
    else bv = 1.35 + r() * 0.5;                        // red giants
    return bv;
  }

  // ---- moon albedo bake (orthographic disc, 3D craters so the limb foreshortens correctly). Output RGBA8: albedo in R=G=B.
  function bakeMoon(seed, size) {
    const nz = makeNoise(seed ^ 0xc0ffee), r = rng(seed ^ 0x4d00), px = new Uint8Array(size * size * 4);
    const craters = [];
    const addCrater = function (rad, rays) { const z = r() * 2 - 1, a = r() * TAU, s = Math.sqrt(1 - z * z); craters.push({ c: [s * Math.cos(a), s * Math.sin(a), z], r: rad, rays: rays }); };
    for (let i = 0; i < 70; i++) addCrater(0.05 + Math.pow(r(), 2.6) * 0.17, false);
    for (let i = 0; i < 330; i++) addCrater(0.012 + Math.pow(r(), 2.2) * 0.05, false);
    for (let i = 0; i < 6; i++) addCrater(0.02 + r() * 0.025, true);                          // bright ray craters
    // maria: a few big dark seas on the near side, in front of the disc centre
    const mare = [[-0.30, 0.45, 0.42], [0.18, 0.30, 0.34], [0.38, -0.05, 0.28], [-0.45, -0.1, 0.26], [0.0, -0.45, 0.30], [0.55, 0.38, 0.12], [-0.12, 0.05, 0.16]];
    for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
      const x = ((i + 0.5) / size - 0.5) * 2, y = (0.5 - (j + 0.5) / size) * 2, d2 = x * x + y * y;
      const idx = (j * size + i) * 4;
      if (d2 > 1.0) { px[idx + 3] = 0; continue; }
      const z = Math.sqrt(1 - d2), p = [x, y, z];
      let alb = 0.78 + 0.16 * (nz.fbm(x * 6 + 2, y * 6, z * 6, 4) - 0.5);
      let m = 0;
      for (let k = 0; k < mare.length; k++) { const dx = x - mare[k][0], dy = y - mare[k][1]; const dd = Math.sqrt(dx * dx + dy * dy) / mare[k][2]; const edge = 0.25 * nz.fbm(x * 9 + k, y * 9, z * 9, 3); m = Math.max(m, 1 - Math.min(1, Math.max(0, (dd - 0.55 - edge) / 0.4))); }
      alb = alb * (1 - 0.52 * m) ;
      let dark = 0, bright = 0;
      for (let k = 0; k < craters.length; k++) {
        const cr = craters[k], ang = Math.acos(Math.min(1, Math.max(-1, dot(p, cr.c)))); const q = ang / cr.r;
        if (q < 1.0) { dark += (1 - q * q) * 0.35; }
        if (q > 0.85 && q < 1.18) bright += Math.exp(-Math.pow((q - 1.0) / 0.1, 2)) * 0.5 * Math.min(1, cr.r * 12);
        if (cr.rays && q < 12) { // rays: bright spokes
          const ax = Math.atan2(p[1] - cr.c[1], p[0] - cr.c[0]);
          bright += Math.pow(Math.max(0, Math.sin(ax * 7 + cr.r * 90)), 6) * Math.exp(-q * 0.28) * 0.16 + (q < 0.9 ? 0.25 * (0.9 - q) : 0);
        }
      }
      alb = alb - dark * 0.30 * (1 - 0.6 * m) + bright * 0.20;
      const v = Math.max(0, Math.min(1, alb * 1.08));
      const c = Math.round(Math.pow(v, 0.8) * 255);
      px[idx] = c; px[idx + 1] = c; px[idx + 2] = c; px[idx + 3] = 255;
    }
    return px;
  }

  G.NLGEN = { PI, TAU, D2R, rng, makeNoise, bvToTemp, tempToRGB, A_EQ2GAL, galToEq, c2h, mulMV, mulMM, transp, eclVec, norm, dot, cross, bakeGalaxy, lumAt, genCatalogue, bakeMoon, NAMED, MW_W, MW_H, MW_EMAX };
})(window);
